-- One-time, server-mediated platform-owner bootstrap.
-- The Edge Function validates the authenticated JWT and a separately provisioned
-- ERP_OWNER_BOOTSTRAP_TOKEN before invoking this service_role-only RPC.
begin;

create or replace function public.erp_bootstrap_platform_owner(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_workspace_id uuid;
  v_existing_owner uuid;
begin
  if p_user_id is null then
    raise exception 'OWNER_USER_REQUIRED' using errcode = '22023';
  end if;

  -- Bootstrap is permitted only while the singleton has no row.
  select c.owner_user_id into v_existing_owner
    from public.erp_platform_control c
   where c.singleton = true
   for update;
  if found then
    raise exception 'PLATFORM_OWNER_ALREADY_INITIALIZED' using errcode = '23505';
  end if;

  -- The caller must already be an authenticated ERP account in a workspace.
  -- Only an existing ERP administrator may be promoted to platform owner.
  -- The one-time bootstrap token is an additional gate, not a substitute for
  -- checking the caller's existing administrative status.
  select a.workspace_id into v_workspace_id
    from public.erp_user_access a
   where a.user_id = p_user_id
     and a.role = 'admin'
   order by a.created_at
   limit 1;
  if v_workspace_id is null then
    raise exception 'OWNER_ADMIN_ACCESS_REQUIRED' using errcode = '42501';
  end if;

  insert into public.erp_platform_control(singleton, owner_user_id)
  values (true, p_user_id);

  -- The number guard now permits the reserved identity only for this UUID.
  -- SECURITY DEFINER + service_role invocation bypasses the ordinary admin guard.
  update public.erp_user_access
     set user_no = 900000001,
         role = 'admin',
         updated_at = now()
   where user_id = p_user_id;

  if not found then
    raise exception 'OWNER_ERP_ACCESS_REQUIRED' using errcode = '23503';
  end if;

  return jsonb_build_object('success', true, 'owner_number', 900000001);
end;
$$;

revoke all on function public.erp_bootstrap_platform_owner(uuid) from public, anon, authenticated;
grant execute on function public.erp_bootstrap_platform_owner(uuid) to service_role;

commit;
