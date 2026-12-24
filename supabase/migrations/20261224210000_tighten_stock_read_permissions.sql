-- Security hardening for direct database access.
-- Explicit module permissions, scoped branch reads, and secure helper grants.
-- Does not alter login, stock posting/unposting, or voucher business logic.
begin;

-- Chart of accounts: membership alone must never grant account data access.
drop policy if exists chart_accounts_read_member on public.chart_of_accounts;
drop policy if exists chart_accounts_read_permission on public.chart_of_accounts;
create policy chart_accounts_read_permission
  on public.chart_of_accounts
  for select
  to authenticated
  using (private.erp_has_module_permission(workspace_id, 'accounts', 'view'));

-- Stock balances and movements use the dedicated view permission.
drop policy if exists stock_balances_select on public.stock_balances;
create policy stock_balances_select
  on public.stock_balances
  for select
  to authenticated
  using (private.has_stock_issue_permission(workspace_id, 'stock_issue_view'));

drop policy if exists stock_movements_select on public.stock_movements;
create policy stock_movements_select
  on public.stock_movements
  for select
  to authenticated
  using (private.has_stock_issue_permission(workspace_id, 'stock_issue_view'));

-- A NULL branch assignment is not an all-branches grant.
drop policy if exists erp_branches_iasglt004_scoped_read on public.erp_branches;
create policy erp_branches_assigned_only_read
  on public.erp_branches
  for select
  to authenticated
  using (
    private.erp_is_platform_owner()
    or (
      is_active is true
      and exists (
        select 1
        from public.erp_user_access a
        where a.user_id = (select auth.uid())
          and a.workspace_id = erp_branches.workspace_id
          and a.is_active is distinct from false
          and a.branch_id = erp_branches.id
      )
    )
  );

-- Cash receipt permissions must fail closed when no branch is assigned
-- or when the request has no branch. Owners retain the explicit bypass.
create or replace function private.iasglt004_can(p_workspace uuid, p_branch uuid, p_action text)
returns boolean
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  u uuid := (select auth.uid());
  v_role text;
  v_enforced boolean;
begin
  if u is null then return false; end if;
  if private.erp_is_platform_owner() then return true; end if;
  if p_workspace is null or p_branch is null then return false; end if;

  select a.role, a.permissions_enforced
    into v_role, v_enforced
  from public.erp_user_access a
  where a.user_id = u
    and a.workspace_id = p_workspace
    and a.is_active is distinct from false
    and a.branch_id = p_branch
  limit 1;

  if v_role is null then return false; end if;
  if v_role = 'admin' and v_enforced is not true then return true; end if;

  return exists (
    select 1 from public.erp_user_operation_permissions op
    where op.workspace_id = p_workspace and op.user_id = u and op.is_allowed
      and lower(op.operation_key) in (
        lower('iasglt004_' || p_action),
        lower('iasglt004:' || p_action),
        lower('IASGLT004.' || p_action)
      )
  ) or exists (
    select 1 from public.erp_user_screen_permissions sp
    where sp.workspace_id = p_workspace and sp.user_id = u and sp.is_allowed
      and lower(sp.permission_key) in (
        lower('iasglt004_' || p_action),
        lower('iasglt004:' || p_action),
        lower('IASGLT004.' || p_action)
      )
  );
end
$function$;

-- Cash payment permissions follow the same fail-closed branch rule.
create or replace function private.iasglt005_can(p_workspace uuid, p_branch uuid, p_action text)
returns boolean
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  u uuid := (select auth.uid());
  v_role text;
  v_enforced boolean;
begin
  if u is null then return false; end if;
  if private.erp_is_platform_owner() then return true; end if;
  if p_workspace is null or p_branch is null then return false; end if;

  select a.role, a.permissions_enforced
    into v_role, v_enforced
  from public.erp_user_access a
  where a.user_id = u
    and a.workspace_id = p_workspace
    and a.is_active is distinct from false
    and a.branch_id = p_branch
  limit 1;

  if v_role is null then return false; end if;
  if v_role = 'admin' and v_enforced is not true then return true; end if;

  return exists (
    select 1 from public.erp_user_operation_permissions op
    where op.workspace_id = p_workspace and op.user_id = u and op.is_allowed
      and lower(op.operation_key) in (
        lower('iasglt005_' || p_action),
        lower('iasglt005:' || p_action),
        lower('IASGLT005.' || p_action),
        lower('cash_payment_voucher_' || p_action)
      )
  ) or exists (
    select 1 from public.erp_user_screen_permissions sp
    where sp.workspace_id = p_workspace and sp.user_id = u and sp.is_allowed
      and lower(sp.permission_key) in (
        lower('iasglt005_' || p_action),
        lower('iasglt005:' || p_action),
        lower('IASGLT005.' || p_action),
        lower('cash_payment_voucher_' || p_action)
      )
  );
end
$function$;

-- Policy helper execution: authenticated sessions only, never anonymous.
grant usage on schema private to authenticated;

revoke execute on function private.erp_has_module_permission(uuid, text, text) from public, anon;
grant execute on function private.erp_has_module_permission(uuid, text, text) to authenticated;

revoke execute on function private.erp_is_unrestricted_admin(uuid) from public, anon;
grant execute on function private.erp_is_unrestricted_admin(uuid) to authenticated;

revoke execute on function private.erp_is_platform_owner() from public, anon;
grant execute on function private.erp_is_platform_owner() to authenticated;

revoke execute on function private.has_stock_issue_permission(uuid, text) from public, anon;
grant execute on function private.has_stock_issue_permission(uuid, text) to authenticated;

revoke execute on function private.can_manage_stock_issues(uuid) from public, anon;
grant execute on function private.can_manage_stock_issues(uuid) to authenticated;

revoke execute on function private.iasglt004_can(uuid, uuid, text) from public, anon;
grant execute on function private.iasglt004_can(uuid, uuid, text) to authenticated;

revoke execute on function private.iasglt005_can(uuid, uuid, text) from public, anon;
grant execute on function private.iasglt005_can(uuid, uuid, text) to authenticated;

commit;
