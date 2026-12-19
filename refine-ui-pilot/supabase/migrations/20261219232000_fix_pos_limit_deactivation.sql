-- Allow point deactivation/deletion even after expiry; enforce active license only on activation.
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
begin
  if tg_op = 'DELETE' then return old; end if;
  if new.is_active = false then return new; end if;

  perform pg_advisory_xact_lock(hashtext(new.workspace_id::text));
  select l.pos_limit into v_limit
  from public.sys_company_licenses l
  where l.workspace_id = new.workspace_id
    and l.is_suspended = false
    and now() >= l.starts_at
    and now() < l.expires_at
  for update;

  if v_limit is null then
    raise exception 'COMPANY_LICENSE_NOT_ACTIVE' using errcode='42501';
  end if;

  select count(*) into v_active_count
  from public.sys_pos_points p
  where p.workspace_id = new.workspace_id
    and p.is_active = true
    and (tg_op <> 'UPDATE' or p.id <> old.id);

  if v_active_count >= v_limit then
    raise exception 'POS_POINT_LIMIT_REACHED' using errcode='23514';
  end if;
  return new;
end;
$$;
commit;
