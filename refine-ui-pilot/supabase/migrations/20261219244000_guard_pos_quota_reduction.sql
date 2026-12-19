-- Prevent license POS quota reductions below the currently active point count.
begin;
create or replace function private.erp_validate_company_pos_limit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare v_active_count integer;
begin
  perform pg_advisory_xact_lock(hashtext(new.workspace_id::text));
  select count(*) into v_active_count from public.erp_pos_points p
  where p.workspace_id = new.workspace_id and p.is_active = true;
  if new.pos_limit < v_active_count then
    raise exception 'POS_LIMIT_BELOW_ACTIVE_POINTS' using errcode='23514';
  end if;
  return new;
end;
$$;
drop trigger if exists erp_company_license_pos_limit_guard on public.erp_company_licenses;
create trigger erp_company_license_pos_limit_guard
before update of pos_limit on public.erp_company_licenses
for each row execute function private.erp_validate_company_pos_limit();
commit;
