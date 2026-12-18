create or replace function public.set_stock_opening_valuation(p_balance_id uuid,p_unit_cost numeric)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid := auth.uid(); v_balance public.stock_balances%rowtype;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_unit_cost is null or p_unit_cost < 0 then raise exception 'INVALID_OPENING_UNIT_COST'; end if;
 select * into v_balance from public.stock_balances where id=p_balance_id for update;
 if not found then raise exception 'STOCK_BALANCE_NOT_FOUND'; end if;
 if not private.can_manage_stock_issues(v_balance.workspace_id) then raise exception 'STOCK_VALUATION_PERMISSION_DENIED' using errcode='42501'; end if;
 if exists(select 1 from public.stock_movements m where m.workspace_id=v_balance.workspace_id and m.item_code=v_balance.item_code and m.warehouse=v_balance.warehouse and m.source_type<>'opening') then raise exception 'OPENING_VALUATION_LOCKED_AFTER_TRANSACTIONS'; end if;
 update public.stock_balances set average_unit_cost=p_unit_cost,inventory_value=round(available_qty*p_unit_cost,2),valuation_status='valued',valuation_updated_at=clock_timestamp(),updated_by=v_user,updated_at=clock_timestamp() where id=p_balance_id;
 insert into public.erp_audit_log(actor_id,action,details) values(v_user,'stock_opening_valued',jsonb_build_object('balance_id',p_balance_id,'item_code',v_balance.item_code,'warehouse',v_balance.warehouse,'quantity',v_balance.available_qty,'unit_cost',p_unit_cost,'inventory_value',round(v_balance.available_qty*p_unit_cost,2)));
 return jsonb_build_object('success',true,'balance_id',p_balance_id,'valuation_status','valued','inventory_value',round(v_balance.available_qty*p_unit_cost,2));
end; $$;

create or replace function public.set_inventory_item_accounts(p_workspace_id uuid,p_item_code text,p_inventory_account_code text,p_issue_expense_account_code text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid := auth.uid(); v_accounts jsonb; v_inv jsonb; v_exp jsonb;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if not private.can_manage_stock_issues(p_workspace_id) then raise exception 'STOCK_ACCOUNT_MAP_PERMISSION_DENIED' using errcode='42501'; end if;
 if coalesce(btrim(p_item_code),'')='' then raise exception 'ITEM_CODE_REQUIRED'; end if;
 select payload->'accounts' into v_accounts from public.erp_module_data where workspace_id=p_workspace_id and module_key='accounting';
 if v_accounts is null or jsonb_typeof(v_accounts)<>'array' then raise exception 'CHART_OF_ACCOUNTS_NOT_FOUND'; end if;
 select a into v_inv from jsonb_array_elements(v_accounts) a where a->>'code'=p_inventory_account_code and coalesce(a->>'typeCode','')='2' limit 1;
 select a into v_exp from jsonb_array_elements(v_accounts) a where a->>'code'=p_issue_expense_account_code and coalesce(a->>'typeCode','')='2' limit 1;
 if v_inv is null then raise exception 'INVENTORY_ACCOUNT_NOT_POSTABLE_LEAF'; end if;
 if v_exp is null then raise exception 'ISSUE_EXPENSE_ACCOUNT_NOT_POSTABLE_LEAF'; end if;
 insert into public.inventory_item_account_map(workspace_id,item_code,inventory_account_code,issue_expense_account_code,created_by,updated_by)
 values(p_workspace_id,btrim(p_item_code),btrim(p_inventory_account_code),btrim(p_issue_expense_account_code),v_user,v_user)
 on conflict(workspace_id,item_code) do update set inventory_account_code=excluded.inventory_account_code,issue_expense_account_code=excluded.issue_expense_account_code,updated_by=v_user,updated_at=clock_timestamp();
 insert into public.erp_audit_log(actor_id,action,details) values(v_user,'stock_item_accounts_mapped',jsonb_build_object('workspace_id',p_workspace_id,'item_code',p_item_code,'inventory_account',p_inventory_account_code,'issue_expense_account',p_issue_expense_account_code));
 return jsonb_build_object('success',true,'item_code',p_item_code,'inventory_account_code',p_inventory_account_code,'issue_expense_account_code',p_issue_expense_account_code);
end; $$;

create or replace function public.post_stock_issue_order(p_order_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_order public.stock_issue_orders%rowtype; v_line record; v_balance public.stock_balances%rowtype; v_cycle integer; v_journal_id uuid; v_total numeric(18,2):=0; v_count integer:=0;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 select * into v_order from public.stock_issue_orders where id=p_order_id for update;
 if not found then raise exception 'STOCK_ISSUE_NOT_FOUND'; end if;
 if not private.has_stock_issue_permission(v_order.workspace_id,'stock_issue_post') then raise exception 'STOCK_ISSUE_POST_PERMISSION_DENIED' using errcode='42501'; end if;
 if v_order.posted then raise exception 'STOCK_ISSUE_ALREADY_POSTED'; end if;
 if not exists(select 1 from public.stock_issue_items where order_id=p_order_id) then raise exception 'STOCK_ISSUE_HAS_NO_LINES'; end if;
 v_cycle:=v_order.posting_cycle+1;
 for v_line in select item_code,warehouse,sum(quantity)::numeric(18,3) required_qty from public.stock_issue_items where order_id=p_order_id group by item_code,warehouse order by item_code,warehouse loop
  select * into v_balance from public.stock_balances where workspace_id=v_order.workspace_id and item_code=v_line.item_code and warehouse=v_line.warehouse for update;
  if not found then raise exception 'STOCK_BALANCE_NOT_INITIALIZED|%|%',v_line.item_code,v_line.warehouse; end if;
  if v_balance.available_qty<v_line.required_qty then raise exception 'INSUFFICIENT_STOCK|%|%|%|%',v_line.item_code,v_line.warehouse,v_balance.available_qty,v_line.required_qty; end if;
  if v_balance.valuation_status<>'valued' or v_balance.average_unit_cost is null then raise exception 'STOCK_ITEM_NOT_VALUED|%|%',v_line.item_code,v_line.warehouse; end if;
  if not exists(select 1 from public.inventory_item_account_map where workspace_id=v_order.workspace_id and item_code=v_line.item_code) then raise exception 'STOCK_ITEM_ACCOUNTS_NOT_MAPPED|%',v_line.item_code; end if;
 end loop;
 select coalesce(sum(round(i.quantity*b.average_unit_cost,2)),0)::numeric(18,2) into v_total from public.stock_issue_items i join public.stock_balances b on b.workspace_id=v_order.workspace_id and b.item_code=i.item_code and b.warehouse=i.warehouse where i.order_id=p_order_id;
 if v_total<=0 then raise exception 'STOCK_ISSUE_COST_MUST_BE_POSITIVE'; end if;
 insert into public.gl_journal_entries(workspace_id,journal_no,journal_date,description,source_type,source_id,source_cycle,status,total_debit,total_credit,created_by)
 values(v_order.workspace_id,'JV-SI-'||v_order.issue_no||'-'||v_cycle,v_order.issue_date,'صرف مخزني رقم '||v_order.issue_no,'stock_issue',p_order_id,v_cycle,'posted',v_total,v_total,v_user) returning id into v_journal_id;
 insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code)
 select v_journal_id,row_number() over(order by account_code)::integer,account_code,'تكلفة صرف مخزني',sum(amount),0,v_order.cost_center_code from (
  select m.issue_expense_account_code account_code,round(i.quantity*b.average_unit_cost,2) amount from public.stock_issue_items i join public.stock_balances b on b.workspace_id=v_order.workspace_id and b.item_code=i.item_code and b.warehouse=i.warehouse join public.inventory_item_account_map m on m.workspace_id=v_order.workspace_id and m.item_code=i.item_code where i.order_id=p_order_id
 ) x group by account_code;
 insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code)
 select v_journal_id,100000+row_number() over(order by account_code)::integer,account_code,'تخفيض قيمة المخزون',0,sum(amount),v_order.cost_center_code from (
  select m.inventory_account_code account_code,round(i.quantity*b.average_unit_cost,2) amount from public.stock_issue_items i join public.stock_balances b on b.workspace_id=v_order.workspace_id and b.item_code=i.item_code and b.warehouse=i.warehouse join public.inventory_item_account_map m on m.workspace_id=v_order.workspace_id and m.item_code=i.item_code where i.order_id=p_order_id
 ) x group by account_code;
 insert into public.stock_movements(workspace_id,order_id,order_no,line_no,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by,created_at,unit_cost,total_cost,journal_entry_id)
 select v_order.workspace_id,p_order_id,v_order.issue_no,i.line_no,i.item_code,i.item_name,i.unit,i.warehouse,i.quantity,'out','stock_issue',v_user,clock_timestamp(),b.average_unit_cost,round(i.quantity*b.average_unit_cost,2),v_journal_id from public.stock_issue_items i join public.stock_balances b on b.workspace_id=v_order.workspace_id and b.item_code=i.item_code and b.warehouse=i.warehouse where i.order_id=p_order_id order by i.line_no;
 update public.stock_balances b set available_qty=b.available_qty-x.qty,inventory_value=round((b.available_qty-x.qty)*b.average_unit_cost,2),updated_by=v_user,updated_at=clock_timestamp() from (select item_code,warehouse,sum(quantity)::numeric(18,3) qty from public.stock_issue_items where order_id=p_order_id group by item_code,warehouse) x where b.workspace_id=v_order.workspace_id and b.item_code=x.item_code and b.warehouse=x.warehouse;
 update public.stock_issue_orders set posted=true,posting_cycle=v_cycle,updated_by=v_user,updated_at=clock_timestamp() where id=p_order_id and not posted;
 if not found then raise exception 'STOCK_ISSUE_ALREADY_POSTED'; end if;
 select count(*) into v_count from public.stock_issue_items where order_id=p_order_id;
 insert into public.erp_audit_log(actor_id,action,details) values(v_user,'stock_issue_posted',jsonb_build_object('order_id',p_order_id,'issue_no',v_order.issue_no,'workspace_id',v_order.workspace_id,'movement_count',v_count,'journal_entry_id',v_journal_id,'total_cost',v_total,'posting_cycle',v_cycle));
 return jsonb_build_object('success',true,'order_id',p_order_id,'issue_no',v_order.issue_no,'movement_count',v_count,'journal_entry_id',v_journal_id,'total_cost',v_total,'status','posted');
end; $$;

create or replace function public.unpost_stock_issue_order(p_order_id uuid,p_reason text)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid(); v_order public.stock_issue_orders%rowtype; v_line record; v_journal public.gl_journal_entries%rowtype; v_reverse_id uuid; v_latest_post timestamptz; v_count integer:=0;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_reason is null or length(btrim(p_reason))<5 or length(btrim(p_reason))>500 then raise exception 'UNPOST_REASON_REQUIRED_5_TO_500'; end if;
 select * into v_order from public.stock_issue_orders where id=p_order_id for update;
 if not found then raise exception 'STOCK_ISSUE_NOT_FOUND'; end if;
 if not private.can_unpost_stock_issues(v_order.workspace_id) then raise exception 'STOCK_UNPOST_PERMISSION_DENIED' using errcode='42501'; end if;
 if not v_order.posted then raise exception 'STOCK_ISSUE_NOT_POSTED'; end if;
 select * into v_journal from public.gl_journal_entries where workspace_id=v_order.workspace_id and source_type='stock_issue' and source_id=p_order_id and source_cycle=v_order.posting_cycle and status='posted' for update;
 if not found then raise exception 'STOCK_ISSUE_JOURNAL_NOT_FOUND'; end if;
 select min(created_at) into v_latest_post from public.stock_movements where order_id=p_order_id and source_type='stock_issue' and direction='out' and journal_entry_id=v_journal.id;
 if v_latest_post is null then raise exception 'STOCK_ISSUE_MOVEMENTS_INCOMPLETE'; end if;
 select count(*) into v_count from public.stock_movements where order_id=p_order_id and source_type='stock_issue' and direction='out' and journal_entry_id=v_journal.id;
 if v_count<>(select count(*) from public.stock_issue_items where order_id=p_order_id) then raise exception 'STOCK_ISSUE_MOVEMENTS_INCOMPLETE'; end if;
 for v_line in select item_code,warehouse,sum(quantity)::numeric(18,3) qty from public.stock_movements where order_id=p_order_id and source_type='stock_issue' and direction='out' and journal_entry_id=v_journal.id group by item_code,warehouse order by item_code,warehouse loop
  perform 1 from public.stock_balances b where b.workspace_id=v_order.workspace_id and b.item_code=v_line.item_code and b.warehouse=v_line.warehouse for update;
  if not found then raise exception 'STOCK_BALANCE_MISSING_DURING_UNPOST|%|%',v_line.item_code,v_line.warehouse; end if;
  if exists(select 1 from public.stock_movements later where later.workspace_id=v_order.workspace_id and later.item_code=v_line.item_code and later.warehouse=v_line.warehouse and later.created_at>v_latest_post and later.id not in (select id from public.stock_movements where order_id=p_order_id and journal_entry_id=v_journal.id)) then raise exception 'STOCK_ISSUE_HAS_SUBSEQUENT_MOVEMENTS|%|%',v_line.item_code,v_line.warehouse; end if;
 end loop;
 insert into public.gl_journal_entries(workspace_id,journal_no,journal_date,description,source_type,source_id,source_cycle,reversal_of,status,total_debit,total_credit,created_by)
 values(v_order.workspace_id,'JV-SIU-'||v_order.issue_no||'-'||v_order.posting_cycle,v_order.issue_date,'عكس قيد صرف مخزني رقم '||v_order.issue_no,'stock_issue_unpost',p_order_id,v_order.posting_cycle,v_journal.id,'posted',v_journal.total_credit,v_journal.total_debit,v_user) returning id into v_reverse_id;
 insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code) select v_reverse_id,line_no,account_code,'عكس: '||coalesce(description,''),credit,debit,cost_center_code from public.gl_journal_lines where journal_entry_id=v_journal.id order by line_no;
 update public.gl_journal_entries set status='reversed' where id=v_journal.id;
 update public.stock_balances b set available_qty=b.available_qty+x.qty,inventory_value=round((b.available_qty+x.qty)*b.average_unit_cost,2),updated_by=v_user,updated_at=clock_timestamp() from (select item_code,warehouse,sum(quantity)::numeric(18,3) qty from public.stock_movements where order_id=p_order_id and source_type='stock_issue' and direction='out' and journal_entry_id=v_journal.id group by item_code,warehouse) x where b.workspace_id=v_order.workspace_id and b.item_code=x.item_code and b.warehouse=x.warehouse;
 insert into public.stock_movements(workspace_id,order_id,order_no,line_no,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by,created_at,unit_cost,total_cost,journal_entry_id)
 select v_order.workspace_id,p_order_id,v_order.issue_no,original.line_no,original.item_code,original.item_name,original.unit,original.warehouse,original.quantity,'in','stock_issue_unpost',v_user,clock_timestamp(),original.unit_cost,original.total_cost,v_reverse_id from public.stock_movements original where original.order_id=p_order_id and original.source_type='stock_issue' and original.direction='out' and original.journal_entry_id=v_journal.id order by original.line_no;
 update public.stock_issue_orders set posted=false,unposted_at=clock_timestamp(),unposted_by=v_user,unpost_reason=btrim(p_reason),updated_by=v_user,updated_at=clock_timestamp() where id=p_order_id and posted=true;
 if not found then raise exception 'STOCK_ISSUE_UNPOST_STATE_CHANGED'; end if;
 insert into public.erp_audit_log(actor_id,action,details) values(v_user,'stock_issue_unposted',jsonb_build_object('order_id',p_order_id,'issue_no',v_order.issue_no,'workspace_id',v_order.workspace_id,'reason',btrim(p_reason),'restored_movement_count',v_count,'reversal_journal_id',v_reverse_id,'reversed_journal_id',v_journal.id,'status','returned_to_draft'));
 return jsonb_build_object('success',true,'order_id',p_order_id,'issue_no',v_order.issue_no,'restored_movement_count',v_count,'reversal_journal_id',v_reverse_id,'status','draft_editable');
end; $$;

revoke all on function public.set_stock_opening_valuation(uuid,numeric) from public,anon;
revoke all on function public.set_inventory_item_accounts(uuid,text,text,text) from public,anon;
revoke all on function public.post_stock_issue_order(uuid) from public,anon;
revoke all on function public.unpost_stock_issue_order(uuid,text) from public,anon;
grant execute on function public.set_stock_opening_valuation(uuid,numeric) to authenticated;
grant execute on function public.set_inventory_item_accounts(uuid,text,text,text) to authenticated;
grant execute on function public.post_stock_issue_order(uuid) to authenticated;
grant execute on function public.unpost_stock_issue_order(uuid,text) to authenticated;
