-- Security hardening: stock balances and movement reads must use the
-- same dedicated view permission as stock issue headers and lines.
-- This narrows read access; it does not change posting, unposting, saving,
-- inventory valuation, or IASINVT003 business logic.
begin;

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

commit;
