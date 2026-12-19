-- Fix UUID owner bootstrap selection without relying on an aggregate over UUID.
begin;
do $$
declare
  v_workspace_count integer;
  v_owner_id uuid;
begin
  select count(*) into v_workspace_count from public.erp_workspaces;
  if v_workspace_count <> 1 then
    raise exception 'PLATFORM_OWNER_BOOTSTRAP_REQUIRES_EXACTLY_ONE_VERIFIED_WORKSPACE';
  end if;
  select owner_id into v_owner_id from public.erp_workspaces limit 1;
  if v_owner_id is null then
    raise exception 'PLATFORM_OWNER_BOOTSTRAP_REQUIRES_EXACTLY_ONE_VERIFIED_WORKSPACE';
  end if;
  insert into public.erp_platform_control(singleton, owner_user_id)
  values(true, v_owner_id)
  on conflict(singleton) do nothing;
end;
$$;
commit;
