-- Hide the platform owner's access row from every other authenticated user at RLS level.
begin;
create or replace function private.erp_is_platform_owner_row(p_user_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $body$
  select exists (
    select 1 from public.erp_platform_control c
    where c.singleton = true and c.owner_user_id = p_user_id
  );
$body$;

drop policy if exists erp_access_select on public.erp_user_access;
create policy erp_access_select on public.erp_user_access
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.erp_is_platform_owner()
  or (
    private.erp_is_workspace_admin(workspace_id)
    and not private.erp_is_platform_owner_row(user_id)
  )
);
commit;
