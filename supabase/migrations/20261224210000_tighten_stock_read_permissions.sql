-- Security hardening for direct database access.
-- 1) Require explicit account-view permission for chart of accounts.
-- 2) Align stock balance/movement reads with stock_issue_view.
-- 3) Ensure RLS helper functions are callable by authenticated users,
--    while removing default PUBLIC/anon execution from these helpers.
-- No production database changes are applied by committing this file.
begin;

drop policy if exists chart_accounts_read_member on public.chart_of_accounts;
create policy chart_accounts_read_permission
  on public.chart_of_accounts
  for select
  to authenticated
  using (private.erp_has_module_permission(workspace_id, 'accounts', 'view'));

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

-- Private schema is not intended as a PostgREST exposed schema.
-- These grants are for policy/helper evaluation in authenticated sessions.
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
