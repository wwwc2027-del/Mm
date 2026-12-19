-- Prevent tenant admins from reading the platform owner's identifier through workspace or audit rows.
begin;
revoke all on public.erp_workspaces from anon, authenticated;
grant select (id,name,data,created_at,updated_at) on public.erp_workspaces to authenticated;

drop policy if exists erp_audit_admin_read on public.erp_audit_log;
create policy erp_audit_admin_read on public.erp_audit_log
for select to authenticated
using (
  private.erp_is_platform_owner()
  or (
    private.erp_is_admin()
    and not private.erp_is_platform_owner_row(actor_id)
    and not private.erp_is_platform_owner_row(target_user_id)
  )
);
commit;
