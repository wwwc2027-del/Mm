-- Avoid referencing OLD during INSERT in the POS quota trigger.
-- The previous predicate relied on SQL boolean short-circuiting for OLD.id.
begin;

create or replace function private.erp_enforce_pos_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limit integer;
  v_count integer;
  v_exclude_id uuid := null;
begin
  if tg_op = 'DELETE' then
    return old;
  end if;

  if tg_op = 'UPDATE' then
    v_exclude_id := old.id;
  end if;

  if not new.is_active then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext(new.workspace_id::text));

  select l.pos_limit
    into v_limit
    from public.erp_company_licenses l
   where l.workspace_id = new.workspace_id
     and not l.is_suspended
     and now() >= l.starts_at
     and now() < l.expires_at
   for update;

  if v_limit is null then
    raise exception 'COMPANY_LICENSE_NOT_ACTIVE' using errcode = '42501';
  end if;

  select count(*)
    into v_count
    from public.erp_pos_points p
   where p.workspace_id = new.workspace_id
     and p.is_active
     and (v_exclude_id is null or p.id <> v_exclude_id);

  if v_count >= v_limit then
    raise exception 'POS_POINT_LIMIT_REACHED' using errcode = '23514';
  end if;

  return new;
end;
$$;

commit;
