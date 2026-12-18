-- Opening movements are not tied to a stock issue document; line_no must remain NULL.
create or replace function public.create_stock_opening_balance(
 p_workspace_id uuid,p_item_code text,p_item_name text,p_unit text,p_warehouse text,
 p_quantity numeric,p_unit_cost numeric,p_inventory_account_code text,
 p_issue_expense_account_code text,p_opening_offset_account_code text,p_reason text
) returns jsonb language plpgsql security definer set search_path=''
as $function$
declare
 v_user uuid := (select auth.uid()); v_balance_id uuid; v_journal_id uuid; v_movement_id uuid; v_value numeric(18,2); v_accounts jsonb;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_workspace_id is null or nullif(btrim(p_item_code),'') is null or nullif(btrim(p_item_name),'') is null or nullif(btrim(p_warehouse),'') is null or nullif(btrim(p_inventory_account_code),'') is null or nullif(btrim(p_issue_expense_account_code),'') is null or nullif(btrim(p_opening_offset_account_code),'') is null then raise exception 'OPENING_BALANCE_REQUIRED_FIELDS'; end if;
 if p_quantity is null or p_quantity<=0 or p_unit_cost is null or p_unit_cost<=0 then raise exception 'OPENING_QUANTITY_AND_COST_MUST_BE_POSITIVE'; end if;
 if p_reason is null or length(btrim(p_reason))<5 or length(btrim(p_reason))>500 then raise exception 'OPENING_BALANCE_REASON_REQUIRED_5_TO_500'; end if;
 if not (exists(select 1 from public.erp_workspaces w where w.id=p_workspace_id and w.owner_id=v_user) or exists(select 1 from public.erp_user_access a where a.user_id=v_user and a.workspace_id=p_workspace_id and a.role='admin')) then raise exception 'OPENING_BALANCE_ADMIN_ONLY' using errcode='42501'; end if;
 select d.payload->'accounts' into v_accounts from public.erp_module_data d where d.workspace_id=p_workspace_id and d.module_key='accounting';
 if jsonb_typeof(v_accounts)<>'array' then raise exception 'ACCOUNT_CHART_NOT_AVAILABLE'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_inventory_account_code and a->>'typeCode'='2' and a->>'report'='الميزانية العمومية' and a->>'nature'='مدين') then raise exception 'INVALID_INVENTORY_ACCOUNT'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_issue_expense_account_code and a->>'typeCode'='2' and a->>'report'='الأرباح والخسائر' and a->>'nature'='مدين') then raise exception 'INVALID_ISSUE_EXPENSE_ACCOUNT'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_opening_offset_account_code and a->>'typeCode'='2' and a->>'report'='الميزانية العمومية' and a->>'nature'='دائن') then raise exception 'INVALID_OPENING_OFFSET_ACCOUNT'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_workspace_id::text||'|'||btrim(p_item_code)||'|'||btrim(p_warehouse),0));
 if exists(select 1 from public.stock_balances b where b.workspace_id=p_workspace_id and b.item_code=btrim(p_item_code) and b.warehouse=btrim(p_warehouse)) then raise exception 'STOCK_BALANCE_ALREADY_EXISTS'; end if;
 v_value:=round(p_quantity*p_unit_cost,2); if v_value<=0 then raise exception 'OPENING_VALUE_MUST_BE_POSITIVE'; end if;
 insert into public.stock_balances(workspace_id,item_code,item_name,unit,warehouse,opening_qty,available_qty,created_by,updated_by,average_unit_cost,inventory_value,valuation_status,valuation_updated_at)
 values(p_workspace_id,btrim(p_item_code),btrim(p_item_name),nullif(btrim(coalesce(p_unit,'')),''),btrim(p_warehouse),p_quantity,p_quantity,v_user,v_user,p_unit_cost,v_value,'valued',clock_timestamp()) returning id into v_balance_id;
 insert into public.gl_journal_entries(workspace_id,journal_no,journal_date,description,source_type,source_id,source_cycle,status,total_debit,total_credit,created_by)
 values(p_workspace_id,'JV-OPEN-'||replace(substr(v_balance_id::text,1,12),'-',''),current_date,'رصيد افتتاحي للمخزون: '||btrim(p_item_name)||' - '||btrim(p_warehouse),'stock_opening',v_balance_id,1,'posted',v_value,v_value,v_user) returning id into v_journal_id;
 insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit)
 values(v_journal_id,1,p_inventory_account_code,'إثبات رصيد افتتاحي للمخزون',v_value,0),(v_journal_id,2,p_opening_offset_account_code,'مقابل الرصيد الافتتاحي للمخزون',0,v_value);
 insert into public.stock_movements(workspace_id,order_id,order_no,line_no,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by,created_at,unit_cost,total_cost,journal_entry_id)
 values(p_workspace_id,null,'OPEN-'||replace(substr(v_balance_id::text,1,12),'-',''),null,btrim(p_item_code),btrim(p_item_name),nullif(btrim(coalesce(p_unit,'')),''),btrim(p_warehouse),p_quantity,'in','opening',v_user,clock_timestamp(),p_unit_cost,v_value,v_journal_id) returning id into v_movement_id;
 insert into public.inventory_item_account_map(workspace_id,item_code,inventory_account_code,issue_expense_account_code,created_by,updated_by)
 values(p_workspace_id,btrim(p_item_code),p_inventory_account_code,p_issue_expense_account_code,v_user,v_user)
 on conflict(workspace_id,item_code) do update set inventory_account_code=excluded.inventory_account_code,issue_expense_account_code=excluded.issue_expense_account_code,updated_by=v_user,updated_at=clock_timestamp();
 insert into public.erp_audit_log(actor_id,action,details)
 values(v_user,'stock_opening_balance_created',jsonb_build_object('workspace_id',p_workspace_id,'balance_id',v_balance_id,'item_code',p_item_code,'warehouse',p_warehouse,'quantity',p_quantity,'unit_cost',p_unit_cost,'inventory_value',v_value,'journal_entry_id',v_journal_id,'movement_id',v_movement_id,'inventory_account_code',p_inventory_account_code,'issue_expense_account_code',p_issue_expense_account_code,'opening_offset_account_code',p_opening_offset_account_code,'reason',btrim(p_reason)));
 return jsonb_build_object('success',true,'balance_id',v_balance_id,'journal_entry_id',v_journal_id,'movement_id',v_movement_id,'inventory_value',v_value,'valuation_status','valued');
end;
$function$;
revoke all on function public.create_stock_opening_balance(uuid,text,text,text,text,numeric,numeric,text,text,text,text) from public,anon;
grant execute on function public.create_stock_opening_balance(uuid,text,text,text,text,numeric,numeric,text,text,text,text) to authenticated;
