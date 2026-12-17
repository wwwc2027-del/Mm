-- Protect JSONB module sync from stale devices overwriting newer workspace data.
create or replace function public.save_erp_module_data(
  p_workspace_id uuid,
  p_module_key text,
  p_payload jsonb,
  p_expected_updated_at timestamptz default null
)
returns timestamptz
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_updated_at timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;
  if p_workspace_id is null or p_module_key not in ('accounting','stores','purchases','sales','hr','assets','projects','manufacturing','settings','generalLedgerSetup') or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'INVALID_MODULE_PAYLOAD' using errcode = '22023';
  end if;
  if p_expected_updated_at is null then
    insert into public.erp_module_data(workspace_id,module_key,payload,updated_by,updated_at)
    values(p_workspace_id,p_module_key,p_payload,(select auth.uid()),clock_timestamp())
    on conflict(workspace_id,module_key) do nothing
    returning updated_at into v_updated_at;
  else
    update public.erp_module_data
       set payload=p_payload,updated_by=(select auth.uid()),updated_at=clock_timestamp()
     where workspace_id=p_workspace_id and module_key=p_module_key
       and updated_at=p_expected_updated_at
    returning updated_at into v_updated_at;
  end if;
  if v_updated_at is null then
    raise exception 'ERP_MODULE_CONFLICT: data changed on another device or module not accessible'
      using errcode = '40001';
  end if;
  return v_updated_at;
end;
$$;
revoke all on function public.save_erp_module_data(uuid,text,jsonb,timestamptz) from public, anon;
grant execute on function public.save_erp_module_data(uuid,text,jsonb,timestamptz) to authenticated;
