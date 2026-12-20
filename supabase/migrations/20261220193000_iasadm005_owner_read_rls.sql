-- Allow the authenticated platform owner to read tenant user rows and per-user permissions.
-- Company admins retain their existing tenant-scoped SELECT policies; writes remain behind the existing atomic permission RPC.
create or replace function private.erp_is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public
as $function$
  select exists (
    select 1
    from public.erp_platform_control pc
    where pc.singleton = true
      and pc.owner_user_id = auth.uid()
  );
$function$;

revoke all on function private.erp_is_platform_owner() from public;
grant execute on function private.erp_is_platform_owner() to authenticated;

drop policy if exists erp_access_platform_owner_select on public.erp_user_access;
create policy erp_access_platform_owner_select
on public.erp_user_access
for select
to authenticated
using (private.erp_is_platform_owner());

drop policy if exists erp_user_screen_permissions_platform_owner_select on public.erp_user_screen_permissions;
create policy erp_user_screen_permissions_platform_owner_select
on public.erp_user_screen_permissions
for select
to authenticated
using (private.erp_is_platform_owner());
