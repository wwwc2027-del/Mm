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
    and actor_id is distinct from (select owner_user_id from public.erp_platform_control where singleton = true)
    and target_user_id is distinct from (select owner_user_id from public.erp_platform_control where singleton = true)
  )
);
commit;
