-- Use a SECURITY DEFINER accessor inside RLS policies; authenticated users must not read the control table directly.
begin;
create or replace function private.erp_platform_owner_id()
returns uuid language sql stable security definer set search_path = ''
as $$
  select c.owner_user_id from public.erp_platform_control c where c.singleton = true;
$$;

drop policy if exists erp_access_select on public.erp_user_access;
create policy erp_access_select on public.erp_user_access
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.erp_is_platform_owner()
  or (
    private.erp_is_workspace_admin(workspace_id)
    and user_id <> private.erp_platform_owner_id()
  )
);

drop policy if exists erp_audit_admin_read on public.erp_audit_log;
create policy erp_audit_admin_read on public.erp_audit_log
for select to authenticated
using (
  private.erp_is_platform_owner()
  or (
    private.erp_is_admin()
    and actor_id is distinct from private.erp_platform_owner_id()
    and target_user_id is distinct from private.erp_platform_owner_id()
  )
);
commit;
