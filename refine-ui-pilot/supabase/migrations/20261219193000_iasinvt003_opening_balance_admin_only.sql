-- IASINVT003: separate stock visibility from opening-balance administration.
-- Opening balance creation and valuation are restricted to workspace owners/admins,
-- matching create_stock_opening_balance. This migration is intentionally not applied
-- to production until authenticated role tests pass.

create or replace function private.can_manage_stock_opening_balances(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select
    exists (
      select 1
      from public.erp_workspaces w
      where w.id = p_workspace_id
        and w.owner_id = (select auth.uid())
    )
    or exists (
      select 1
      from public.erp_user_access a
      where a.user_id = (select auth.uid())
        and a.workspace_id = p_workspace_id
        and a.role = 'admin'
    );
$function$;

revoke all on function private.can_manage_stock_opening_balances(uuid) from public;
grant execute on function private.can_manage_stock_opening_balances(uuid) to authenticated;

create or replace function public.set_stock_balance_opening(
  p_workspace_id uuid,
  p_item_code text,
  p_item_name text,
  p_unit text,
  p_warehouse text,
  p_quantity numeric
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_id uuid;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  if not private.can_manage_stock_opening_balances(p_workspace_id) then
    raise exception 'STOCK_OPENING_ADMIN_PERMISSION_DENIED' using errcode = '42501';
  end if;

  if coalesce(trim(p_item_code), '') = ''
     or coalesce(trim(p_item_name), '') = ''
     or coalesce(trim(p_warehouse), '') = ''
     or p_quantity is null
     or p_quantity < 0 then
    raise exception 'INVALID_OPENING_BALANCE' using errcode = '22023';
  end if;

  insert into public.stock_balances (
    workspace_id, item_code, item_name, unit, warehouse,
    opening_qty, available_qty, created_by, updated_by
  )
  values (
    p_workspace_id, trim(p_item_code), trim(p_item_name),
    nullif(trim(p_unit), ''), trim(p_warehouse),
    p_quantity, p_quantity, v_user, v_user
  )
  returning id into v_id;

  if p_quantity > 0 then
    insert into public.stock_movements (
      workspace_id, item_code, item_name, unit, warehouse,
      quantity, direction, source_type, created_by
    )
    values (
      p_workspace_id, trim(p_item_code), trim(p_item_name),
      nullif(trim(p_unit), ''), trim(p_warehouse),
      p_quantity, 'in', 'opening', v_user
    );
  end if;

  return v_id;
exception
  when unique_violation then
    raise exception 'STOCK_OPENING_BALANCE_ALREADY_EXISTS' using errcode = '23505';
end;
$function$;

create or replace function public.set_stock_opening_valuation(
  p_balance_id uuid,
  p_unit_cost numeric
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_balance public.stock_balances%rowtype;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  if p_unit_cost is null or p_unit_cost < 0 then
    raise exception 'INVALID_OPENING_UNIT_COST';
  end if;

  select *
    into v_balance
    from public.stock_balances
   where id = p_balance_id
   for update;

  if not found then
    raise exception 'STOCK_BALANCE_NOT_FOUND';
  end if;

  if not private.can_manage_stock_opening_balances(v_balance.workspace_id) then
    raise exception 'STOCK_VALUATION_ADMIN_PERMISSION_DENIED' using errcode = '42501';
  end if;

  if exists (
    select 1
      from public.stock_movements m
     where m.workspace_id = v_balance.workspace_id
       and m.item_code = v_balance.item_code
       and m.warehouse = v_balance.warehouse
       and m.source_type <> 'opening'
  ) then
    raise exception 'OPENING_VALUATION_LOCKED_AFTER_TRANSACTIONS';
  end if;

  update public.stock_balances
     set average_unit_cost = p_unit_cost,
         inventory_value = round(available_qty * p_unit_cost, 2),
         valuation_status = 'valued',
         valuation_updated_at = clock_timestamp(),
         updated_by = v_user,
         updated_at = clock_timestamp()
   where id = p_balance_id;

  insert into public.erp_audit_log(actor_id, action, details)
  values (
    v_user,
    'stock_opening_valued',
    jsonb_build_object(
      'balance_id', p_balance_id,
      'item_code', v_balance.item_code,
      'warehouse', v_balance.warehouse,
      'quantity', v_balance.available_qty,
      'unit_cost', p_unit_cost,
      'inventory_value', round(v_balance.available_qty * p_unit_cost, 2)
    )
  );

  return jsonb_build_object(
    'success', true,
    'balance_id', p_balance_id,
    'valuation_status', 'valued',
    'inventory_value', round(v_balance.available_qty * p_unit_cost, 2)
  );
end;
$function$;

-- Keep visibility permissions independent; only the opening-balance write paths
-- use the new owner/admin-only helper.
