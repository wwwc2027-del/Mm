-- Atomically persist related ERP module payloads during financial postings.
create or replace function public.save_erp_modules_atomic(
 p_workspace_id uuid,
 p_modules jsonb,
 p_expected_versions jsonb
)
returns jsonb language plpgsql security invoker set search_path=''
as $$
declare
 v_user uuid := (select auth.uid());
 v_key text; v_payload jsonb; v_expected timestamptz; v_updated timestamptz;
 v_results jsonb := '{}'::jsonb;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_workspace_id is null or jsonb_typeof(p_modules)<>'object' or not exists(select 1 from jsonb_each(p_modules))
    or jsonb_typeof(p_expected_versions)<>'object' then
  raise exception 'INVALID_ATOMIC_MODULE_PAYLOAD' using errcode='22023';
 end if;
 for v_key,v_payload in select key,value from jsonb_each(p_modules) order by key loop
  if v_key not in ('accounting','stores','purchases','sales','hr','assets','projects','manufacturing','settings','generalLedgerSetup') then
   raise exception 'MODULE_NOT_ALLOWED: %',v_key using errcode='22023';
  end if;
  if jsonb_typeof(v_payload)<>'object' then raise exception 'MODULE_PAYLOAD_MUST_BE_OBJECT: %',v_key using errcode='22023'; end if;
  v_expected := nullif(p_expected_versions->>v_key,'')::timestamptz;
  if v_expected is null then
   insert into public.erp_module_data(workspace_id,module_key,payload,updated_by,updated_at)
   values(p_workspace_id,v_key,v_payload,v_user,clock_timestamp())
   on conflict(workspace_id,module_key) do nothing returning updated_at into v_updated;
  else
   update public.erp_module_data set payload=v_payload,updated_by=v_user,updated_at=clock_timestamp()
   where workspace_id=p_workspace_id and module_key=v_key and updated_at=v_expected
   returning updated_at into v_updated;
  end if;
  if v_updated is null then raise exception 'ERP_MODULE_CONFLICT: atomic save rejected for module %',v_key using errcode='40001'; end if;
  v_results:=v_results||jsonb_build_object(v_key,v_updated);v_updated:=null;
 end loop;
 return v_results;
end;
$$;
revoke all on function public.save_erp_modules_atomic(uuid,jsonb,jsonb) from public,anon;
grant execute on function public.save_erp_modules_atomic(uuid,jsonb,jsonb) to authenticated;
