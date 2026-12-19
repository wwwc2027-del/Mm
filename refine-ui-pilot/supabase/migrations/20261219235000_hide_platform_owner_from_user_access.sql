-- Hide the platform owner's access row from every other authenticated user at RLS level.
begin;
drop policy if exists erp_access_select on public.erp_user_access;
create policy erp_access_select on public.erp_user_access
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.erp_is_platform_owner()
  or (
    private.erp_is_workspace_admin(workspace_id)
    and user_id <> (select owner_user_id from public.erp_platform_control where singleton = true)
  )
);
commit;
