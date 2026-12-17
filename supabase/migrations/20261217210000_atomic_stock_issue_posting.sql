-- Atomic IASINVT003 stock issue posting.
-- Explicit warehouse-level opening balances are required because legacy stores JSON has no warehouse dimension.
create table if not exists public.stock_balances (
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
 item_code text not null,item_name text not null,unit text,warehouse text not null,
 opening_qty numeric(18,3) not null check(opening_qty>=0),
 available_qty numeric(18,3) not null check(available_qty>=0),
 created_by uuid not null references auth.users(id),updated_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),updated_at timestamptz not null default now(),
 constraint stock_balances_workspace_item_warehouse_uq unique(workspace_id,item_code,warehouse)
);
create table if not exists public.stock_movements (
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
 order_id uuid references public.stock_issue_orders(id) on delete restrict,order_no text,line_no integer,
 item_code text not null,item_name text not null,unit text,warehouse text not null,
 quantity numeric(18,3) not null check(quantity>0),direction text not null check(direction in ('in','out')),
 source_type text not null check(source_type in ('opening','stock_issue')),
 created_by uuid not null references auth.users(id),created_at timestamptz not null default now(),
 constraint stock_movements_order_line_ck check(
  (source_type='opening' and order_id is null and line_no is null and direction='in')
  or (source_type='stock_issue' and order_id is not null and line_no is not null and direction='out'))
);
create unique index if not exists stock_movements_issue_line_uq on public.stock_movements(order_id,line_no) where order_id is not null;
create index if not exists stock_movements_workspace_item_wh_idx on public.stock_movements(workspace_id,item_code,warehouse,created_at);
create index if not exists stock_balances_workspace_idx on public.stock_balances(workspace_id,item_code,warehouse);

alter table public.stock_balances enable row level security;
alter table public.stock_movements enable row level security;
drop policy if exists stock_balances_select on public.stock_balances;
create policy stock_balances_select on public.stock_balances for select to authenticated using((select private.can_manage_stock_issues(workspace_id)));
drop policy if exists stock_movements_select on public.stock_movements;
create policy stock_movements_select on public.stock_movements for select to authenticated using((select private.can_manage_stock_issues(workspace_id)));
revoke all on public.stock_balances,public.stock_movements from anon,authenticated;
grant select on public.stock_balances,public.stock_movements to authenticated;

-- Only the atomic RPC may set posted=true; posted orders and lines cannot be changed or deleted.
revoke update on public.stock_issue_orders from authenticated;
grant update(issue_type,issue_no,issue_date,print_count,cost_center_code,cost_center_name,memo,reference_no,
 beneficiary,from_request,automatic,document_type,document_no,cost_method,total_qty,updated_by,updated_at)
 on public.stock_issue_orders to authenticated;
revoke insert on public.stock_issue_orders from authenticated;
grant insert(workspace_id,issue_type,issue_no,issue_date,print_count,cost_center_code,cost_center_name,memo,
 reference_no,beneficiary,from_request,automatic,document_type,document_no,cost_method,total_qty,created_by,updated_by)
 on public.stock_issue_orders to authenticated;
drop policy if exists stock_issue_orders_update on public.stock_issue_orders;
create policy stock_issue_orders_update on public.stock_issue_orders for update to authenticated
 using((select private.can_manage_stock_issues(workspace_id)) and not posted)
 with check((select private.can_manage_stock_issues(workspace_id)) and not posted and updated_by=(select auth.uid()));
drop policy if exists stock_issue_orders_delete on public.stock_issue_orders;
create policy stock_issue_orders_delete on public.stock_issue_orders for delete to authenticated
 using((select private.can_manage_stock_issues(workspace_id)) and not posted);
drop policy if exists stock_issue_items_insert on public.stock_issue_items;
create policy stock_issue_items_insert on public.stock_issue_items for insert to authenticated with check(
 exists(select 1 from public.stock_issue_orders o where o.id=order_id and not o.posted and (select private.can_manage_stock_issues(o.workspace_id))));
drop policy if exists stock_issue_items_update on public.stock_issue_items;
create policy stock_issue_items_update on public.stock_issue_items for update to authenticated using(
 exists(select 1 from public.stock_issue_orders o where o.id=order_id and not o.posted and (select private.can_manage_stock_issues(o.workspace_id))))
 with check(exists(select 1 from public.stock_issue_orders o where o.id=order_id and not o.posted and (select private.can_manage_stock_issues(o.workspace_id))));
drop policy if exists stock_issue_items_delete on public.stock_issue_items;
create policy stock_issue_items_delete on public.stock_issue_items for delete to authenticated using(
 exists(select 1 from public.stock_issue_orders o where o.id=order_id and not o.posted and (select private.can_manage_stock_issues(o.workspace_id))));

create or replace function public.save_stock_issue_order(p_order jsonb,p_items jsonb)
returns uuid language plpgsql security invoker set search_path=''
as $$
declare v_id uuid;v_user uuid:=(select auth.uid());v_workspace uuid:=(p_order->>'workspace_id')::uuid;
 v_existing_id uuid:=nullif(p_order->>'id','')::uuid;v_issue_no text:=nullif(p_order->>'issue_no','');
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000';end if;
 if v_workspace is null or v_issue_no is null then raise exception 'WORKSPACE_AND_ISSUE_NO_REQUIRED';end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'ITEMS_MUST_BE_NONEMPTY_ARRAY';end if;
 if coalesce((p_order->>'posted')::boolean,false) then raise exception 'POSTING_ONLY_ALLOWED_THROUGH_ATOMIC_RPC';end if;
 if v_existing_id is not null then
  update public.stock_issue_orders set issue_type=coalesce(p_order->>'issue_type','1'),issue_no=v_issue_no,
   issue_date=(p_order->>'issue_date')::date,print_count=greatest(coalesce((p_order->>'print_count')::integer,0),0),
   cost_center_code=nullif(p_order->>'cost_center_code',''),cost_center_name=nullif(p_order->>'cost_center_name',''),
   memo=nullif(p_order->>'memo',''),reference_no=nullif(p_order->>'reference_no',''),beneficiary=nullif(p_order->>'beneficiary',''),
   from_request=coalesce((p_order->>'from_request')::boolean,false),automatic=coalesce((p_order->>'automatic')::boolean,false),
   document_type=nullif(p_order->>'document_type',''),document_no=nullif(p_order->>'document_no',''),
   cost_method=coalesce(p_order->>'cost_method','1'),total_qty=coalesce((p_order->>'total_qty')::numeric,0),
   updated_by=v_user,updated_at=now()
  where id=v_existing_id and workspace_id=v_workspace and not posted returning id into v_id;
  if v_id is null then raise exception 'STOCK_ISSUE_NOT_FOUND_FORBIDDEN_OR_ALREADY_POSTED';end if;
 else
  insert into public.stock_issue_orders(workspace_id,issue_type,issue_no,issue_date,print_count,cost_center_code,cost_center_name,
   memo,reference_no,beneficiary,from_request,automatic,document_type,document_no,cost_method,total_qty,created_by,updated_by)
  values(v_workspace,coalesce(p_order->>'issue_type','1'),v_issue_no,(p_order->>'issue_date')::date,
   greatest(coalesce((p_order->>'print_count')::integer,0),0),nullif(p_order->>'cost_center_code',''),
   nullif(p_order->>'cost_center_name',''),nullif(p_order->>'memo',''),nullif(p_order->>'reference_no',''),
   nullif(p_order->>'beneficiary',''),coalesce((p_order->>'from_request')::boolean,false),
   coalesce((p_order->>'automatic')::boolean,false),nullif(p_order->>'document_type',''),
   nullif(p_order->>'document_no',''),coalesce(p_order->>'cost_method','1'),
   coalesce((p_order->>'total_qty')::numeric,0),v_user,v_user) returning id into v_id;
 end if;
 delete from public.stock_issue_items where order_id=v_id;
 insert into public.stock_issue_items(order_id,line_no,item_code,item_name,unit,warehouse,expiry_date,batch_no,quantity)
 select v_id,(x.value->>'line_no')::integer,nullif(x.value->>'item_code',''),nullif(x.value->>'item_name',''),
  nullif(x.value->>'unit',''),nullif(x.value->>'warehouse',''),nullif(x.value->>'expiry_date','')::date,
  nullif(x.value->>'batch_no',''),(x.value->>'quantity')::numeric from jsonb_array_elements(p_items) x(value);
 return v_id;
end;$$;
revoke all on function public.save_stock_issue_order(jsonb,jsonb) from public,anon;
grant execute on function public.save_stock_issue_order(jsonb,jsonb) to authenticated;

create or replace function public.set_stock_balance_opening(
 p_workspace_id uuid,p_item_code text,p_item_name text,p_unit text,p_warehouse text,p_quantity numeric)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=(select auth.uid());v_id uuid;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000';end if;
 if not private.can_manage_stock_issues(p_workspace_id) then raise exception 'STOCK_PERMISSION_DENIED' using errcode='42501';end if;
 if coalesce(trim(p_item_code),'')='' or coalesce(trim(p_item_name),'')='' or coalesce(trim(p_warehouse),'')=''
  or p_quantity is null or p_quantity<0 then raise exception 'INVALID_OPENING_BALANCE' using errcode='22023';end if;
 insert into public.stock_balances(workspace_id,item_code,item_name,unit,warehouse,opening_qty,available_qty,created_by,updated_by)
 values(p_workspace_id,trim(p_item_code),trim(p_item_name),nullif(trim(p_unit),''),trim(p_warehouse),p_quantity,p_quantity,v_user,v_user)
 returning id into v_id;
 if p_quantity>0 then
  insert into public.stock_movements(workspace_id,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by)
  values(p_workspace_id,trim(p_item_code),trim(p_item_name),nullif(trim(p_unit),''),trim(p_warehouse),p_quantity,'in','opening',v_user);
 end if;
 return v_id;
exception when unique_violation then raise exception 'STOCK_OPENING_BALANCE_ALREADY_EXISTS' using errcode='23505';
end;$$;
revoke all on function public.set_stock_balance_opening(uuid,text,text,text,text,numeric) from public,anon;
grant execute on function public.set_stock_balance_opening(uuid,text,text,text,text,numeric) to authenticated;

create or replace function public.post_stock_issue_order(p_order_id uuid)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=(select auth.uid());v_order public.stock_issue_orders%rowtype;v_line record;v_balance public.stock_balances%rowtype;v_count integer:=0;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000';end if;
 select * into v_order from public.stock_issue_orders where id=p_order_id for update;
 if not found then raise exception 'STOCK_ISSUE_NOT_FOUND';end if;
 if not private.can_manage_stock_issues(v_order.workspace_id) then raise exception 'STOCK_PERMISSION_DENIED' using errcode='42501';end if;
 if v_order.posted then raise exception 'STOCK_ISSUE_ALREADY_POSTED';end if;
 if not exists(select 1 from public.stock_issue_items where order_id=p_order_id) then raise exception 'STOCK_ISSUE_HAS_NO_LINES';end if;
 for v_line in select item_code,warehouse,sum(quantity)::numeric(18,3) required_qty
  from public.stock_issue_items where order_id=p_order_id group by item_code,warehouse order by item_code,warehouse loop
  select * into v_balance from public.stock_balances where workspace_id=v_order.workspace_id
   and item_code=v_line.item_code and warehouse=v_line.warehouse for update;
  if not found then raise exception 'STOCK_BALANCE_NOT_INITIALIZED|%|%|0|%',v_line.item_code,v_line.warehouse,v_line.required_qty using errcode='P0001';end if;
  if v_balance.available_qty<v_line.required_qty then
   raise exception 'INSUFFICIENT_STOCK|%|%|%|%',v_line.item_code,v_line.warehouse,v_balance.available_qty,v_line.required_qty using errcode='P0001';
  end if;
 end loop;
 for v_line in select item_code,warehouse,sum(quantity)::numeric(18,3) required_qty
  from public.stock_issue_items where order_id=p_order_id group by item_code,warehouse order by item_code,warehouse loop
  update public.stock_balances set available_qty=available_qty-v_line.required_qty,updated_by=v_user,updated_at=clock_timestamp()
   where workspace_id=v_order.workspace_id and item_code=v_line.item_code and warehouse=v_line.warehouse;
 end loop;
 insert into public.stock_movements(workspace_id,order_id,order_no,line_no,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by)
 select v_order.workspace_id,p_order_id,v_order.issue_no,i.line_no,i.item_code,i.item_name,i.unit,i.warehouse,i.quantity,'out','stock_issue',v_user
 from public.stock_issue_items i where i.order_id=p_order_id order by i.line_no;
 update public.stock_issue_orders set posted=true,updated_by=v_user,updated_at=clock_timestamp()
  where id=p_order_id and not posted;
 if not found then raise exception 'STOCK_ISSUE_ALREADY_POSTED';end if;
 select count(*) into v_count from public.stock_issue_items where order_id=p_order_id;
 return jsonb_build_object('success',true,'order_id',p_order_id,'issue_no',v_order.issue_no,'movement_count',v_count);
end;$$;
revoke all on function public.post_stock_issue_order(uuid) from public,anon;
grant execute on function public.post_stock_issue_order(uuid) to authenticated;
