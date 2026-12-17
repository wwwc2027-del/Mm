-- IASINVT003: Supabase stock issue order header and line tables.
-- Applied to project yxmgswnywqimaekfsbhe on 2026-12-17.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create or replace function private.can_manage_stock_issues(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
 select exists (
   select 1 from public.erp_workspaces w
   where w.id=p_workspace_id and w.owner_id=(select auth.uid())
 ) or exists (
   select 1 from public.erp_user_access a
   where a.user_id=(select auth.uid()) and a.workspace_id=p_workspace_id
     and (a.role='admin' or coalesce((a.permissions->>'stores')::boolean,false))
 );
$$;
revoke all on function private.can_manage_stock_issues(uuid) from public;
grant execute on function private.can_manage_stock_issues(uuid) to authenticated;

create table if not exists public.stock_issue_orders (
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
 issue_type text not null default '1',
 issue_no text not null,
 issue_date date not null,
 posted boolean not null default false,
 print_count integer not null default 0 check (print_count>=0),
 cost_center_code text, cost_center_name text, memo text, reference_no text,
 beneficiary text not null,
 from_request boolean not null default false,
 automatic boolean not null default false,
 document_type text, document_no text,
 cost_method text not null default '1',
 total_qty numeric(18,3) not null default 0 check (total_qty>=0),
 created_by uuid not null references auth.users(id),
 updated_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint stock_issue_orders_workspace_issue_no_uq unique(workspace_id,issue_no)
);
create table if not exists public.stock_issue_items (
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null references public.stock_issue_orders(id) on delete cascade,
 line_no integer not null check(line_no>0),
 item_code text not null, item_name text not null, unit text,
 warehouse text not null, expiry_date date, batch_no text,
 quantity numeric(18,3) not null check(quantity>0),
 created_at timestamptz not null default now(),
 constraint stock_issue_items_order_line_uq unique(order_id,line_no)
);
create index if not exists stock_issue_orders_workspace_date_idx on public.stock_issue_orders(workspace_id,issue_date desc);
create index if not exists stock_issue_items_order_id_idx on public.stock_issue_items(order_id);

alter table public.stock_issue_orders enable row level security;
alter table public.stock_issue_items enable row level security;
drop policy if exists stock_issue_orders_select on public.stock_issue_orders;
create policy stock_issue_orders_select on public.stock_issue_orders for select to authenticated using ((select private.can_manage_stock_issues(workspace_id)));
drop policy if exists stock_issue_orders_insert on public.stock_issue_orders;
create policy stock_issue_orders_insert on public.stock_issue_orders for insert to authenticated with check (created_by=(select auth.uid()) and updated_by=(select auth.uid()) and (select private.can_manage_stock_issues(workspace_id)));
drop policy if exists stock_issue_orders_update on public.stock_issue_orders;
create policy stock_issue_orders_update on public.stock_issue_orders for update to authenticated using ((select private.can_manage_stock_issues(workspace_id))) with check (updated_by=(select auth.uid()) and (select private.can_manage_stock_issues(workspace_id)));
drop policy if exists stock_issue_orders_delete on public.stock_issue_orders;
create policy stock_issue_orders_delete on public.stock_issue_orders for delete to authenticated using ((select private.can_manage_stock_issues(workspace_id)));

drop policy if exists stock_issue_items_select on public.stock_issue_items;
create policy stock_issue_items_select on public.stock_issue_items for select to authenticated using (exists(select 1 from public.stock_issue_orders o where o.id=order_id and (select private.can_manage_stock_issues(o.workspace_id))));
drop policy if exists stock_issue_items_insert on public.stock_issue_items;
create policy stock_issue_items_insert on public.stock_issue_items for insert to authenticated with check (exists(select 1 from public.stock_issue_orders o where o.id=order_id and (select private.can_manage_stock_issues(o.workspace_id))));
drop policy if exists stock_issue_items_update on public.stock_issue_items;
create policy stock_issue_items_update on public.stock_issue_items for update to authenticated using (exists(select 1 from public.stock_issue_orders o where o.id=order_id and (select private.can_manage_stock_issues(o.workspace_id)))) with check (exists(select 1 from public.stock_issue_orders o where o.id=order_id and (select private.can_manage_stock_issues(o.workspace_id))));
drop policy if exists stock_issue_items_delete on public.stock_issue_items;
create policy stock_issue_items_delete on public.stock_issue_items for delete to authenticated using (exists(select 1 from public.stock_issue_orders o where o.id=order_id and (select private.can_manage_stock_issues(o.workspace_id))));
grant select,insert,update,delete on public.stock_issue_orders to authenticated;
grant select,insert,update,delete on public.stock_issue_items to authenticated;

create or replace function public.save_stock_issue_order(p_order jsonb,p_items jsonb)
returns uuid language plpgsql security invoker set search_path = ''
as $$
declare
 v_id uuid; v_user uuid := (select auth.uid());
 v_workspace uuid := (p_order->>'workspace_id')::uuid;
 v_existing_id uuid := nullif(p_order->>'id','')::uuid;
 v_issue_no text := nullif(p_order->>'issue_no','');
begin
 if v_user is null then raise exception 'AUTH_REQUIRED'; end if;
 if v_workspace is null or v_issue_no is null then raise exception 'WORKSPACE_AND_ISSUE_NO_REQUIRED'; end if;
 if jsonb_typeof(p_items)<>'array' then raise exception 'ITEMS_MUST_BE_ARRAY'; end if;
 if v_existing_id is not null then
  update public.stock_issue_orders set issue_type=coalesce(p_order->>'issue_type','1'),
   issue_no=v_issue_no,issue_date=(p_order->>'issue_date')::date,
   posted=coalesce((p_order->>'posted')::boolean,false),
   print_count=greatest(coalesce((p_order->>'print_count')::integer,0),0),
   cost_center_code=nullif(p_order->>'cost_center_code',''),
   cost_center_name=nullif(p_order->>'cost_center_name',''),
   memo=nullif(p_order->>'memo',''),reference_no=nullif(p_order->>'reference_no',''),
   beneficiary=nullif(p_order->>'beneficiary',''),
   from_request=coalesce((p_order->>'from_request')::boolean,false),
   automatic=coalesce((p_order->>'automatic')::boolean,false),
   document_type=nullif(p_order->>'document_type',''),document_no=nullif(p_order->>'document_no',''),
   cost_method=coalesce(p_order->>'cost_method','1'),
   total_qty=coalesce((p_order->>'total_qty')::numeric,0),
   updated_by=v_user,updated_at=now()
  where id=v_existing_id and workspace_id=v_workspace returning id into v_id;
  if v_id is null then raise exception 'STOCK_ISSUE_NOT_FOUND_OR_FORBIDDEN'; end if;
 else
  insert into public.stock_issue_orders(workspace_id,issue_type,issue_no,issue_date,posted,print_count,
   cost_center_code,cost_center_name,memo,reference_no,beneficiary,from_request,automatic,
   document_type,document_no,cost_method,total_qty,created_by,updated_by)
  values(v_workspace,coalesce(p_order->>'issue_type','1'),v_issue_no,(p_order->>'issue_date')::date,
   coalesce((p_order->>'posted')::boolean,false),greatest(coalesce((p_order->>'print_count')::integer,0),0),
   nullif(p_order->>'cost_center_code',''),nullif(p_order->>'cost_center_name',''),
   nullif(p_order->>'memo',''),nullif(p_order->>'reference_no',''),nullif(p_order->>'beneficiary',''),
   coalesce((p_order->>'from_request')::boolean,false),coalesce((p_order->>'automatic')::boolean,false),
   nullif(p_order->>'document_type',''),nullif(p_order->>'document_no',''),
   coalesce(p_order->>'cost_method','1'),coalesce((p_order->>'total_qty')::numeric,0),v_user,v_user)
  returning id into v_id;
 end if;
 delete from public.stock_issue_items where order_id=v_id;
 insert into public.stock_issue_items(order_id,line_no,item_code,item_name,unit,warehouse,expiry_date,batch_no,quantity)
 select v_id,(x.value->>'line_no')::integer,nullif(x.value->>'item_code',''),
  nullif(x.value->>'item_name',''),nullif(x.value->>'unit',''),nullif(x.value->>'warehouse',''),
  nullif(x.value->>'expiry_date','')::date,nullif(x.value->>'batch_no',''),(x.value->>'quantity')::numeric
 from jsonb_array_elements(p_items) as x(value);
 return v_id;
end;
$$;
revoke all on function public.save_stock_issue_order(jsonb,jsonb) from public;
grant execute on function public.save_stock_issue_order(jsonb,jsonb) to authenticated;
