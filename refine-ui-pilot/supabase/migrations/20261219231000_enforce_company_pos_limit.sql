-- Enforce POS point limits atomically and prevent lowering a limit below active points.
begin;

create or replace function private.sys_enforce_pos_point_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer;
  v_active_count integer;
  v_workspace_id uuid;
begin
  v_workspace_id := coalesce(new.workspace_id, old.workspace_id);
  perform pg_advisory_xact_lock(hashtext(v_workspace_id::text));

  select l.pos_limit into v_limit
  from public.sys_company_licenses l
  where l.workspace_id = v_workspace_id
    and l.is_suspended = false
    and now() >= l.starts_at
    and now() < l.expires_at
  for update;

  if v_limit is null then
    raise exception 'COMPANY_LICENSE_NOT_ACTIVE' using errcode='42501';
  end if;

  select count(*) into v_active_count
  from public.sys_pos_points p
  where p.workspace_id = v_workspace_id
    and p.is_active = true
    and (tg_op <> 'UPDATE' or p.id <> old.id);

  if tg_op <> 'DELETE' and new.is_active and v_active_count >= v_limit then
    raise exception 'POS_POINT_LIMIT_REACHED' using errcode='23514';
  end if;

  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;

drop trigger if exists sys_pos_point_limit_guard on public.sys_pos_points;
create trigger sys_pos_point_limit_guard
before insert or update or delete on public.sys_pos_points
for each row execute function private.sys_enforce_pos_point_limit();

create or replace function private.sys_validate_license_pos_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_active_count integer;
begin
  perform pg_advisory_xact_lock(hashtext(new.workspace_id::text));
  select count(*) into v_active_count
  from public.sys_pos_points p
  where p.workspace_id = new.workspace_id and p.is_active = true;

  if new.pos_limit < v_active_count then
    raise exception 'POS_LIMIT_BELOW_ACTIVE_POINTS' using errcode='23514';
  end if;
  return new;
end;
$$;

drop trigger if exists sys_company_license_pos_limit_guard on public.sys_company_licenses;
create trigger sys_company_license_pos_limit_guard
before update of pos_limit on public.sys_company_licenses
for each row execute function private.sys_validate_license_pos_limit();

commit;
