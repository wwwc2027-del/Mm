-- Platform owner, per-company license and POS quota, and scalable group + per-user permissions.
-- Targets the live ERP data model (erp_workspaces / erp_user_access), not the separate sys_* pilot model.
begin;

create schema if not exists private;

create table if not exists public.erp_platform_control (
  singleton boolean primary key default true check (singleton),
  owner_user_id uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
alter table public.erp_platform_control enable row level security;
revoke all on public.erp_platform_control from anon, authenticated;

-- Deliberately do not infer the platform owner from erp_workspaces.owner_id,
-- the Supabase project owner, or the first administrator. The singleton remains
-- empty (and owner-only operations fail closed) until an operator explicitly
-- provisions the verified platform owner's Auth UUID out-of-band:
--   insert into public.erp_platform_control(singleton, owner_user_id)
--   values (true, '<EXPLICITLY_VERIFIED_AUTH_USER_UUID>');
-- This mapping must be performed only after the product owner identity is
-- independently verified; never derive it from tenant/workspace ownership.

create or replace function private.erp_is_platform_owner()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.erp_platform_control c
    where c.singleton = true and c.owner_user_id = (select auth.uid())
  );
$$;

create or replace function private.erp_is_workspace_member(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or exists (
    select 1 from public.erp_user_access a
    where a.workspace_id = p_workspace_id and a.user_id = (select auth.uid())
  );
$$;

create or replace function private.erp_is_workspace_admin(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or exists (
    select 1 from public.erp_user_access a
    where a.workspace_id = p_workspace_id and a.user_id = (select auth.uid())
      and a.role = 'admin'
  );
$$;

create table if not exists public.erp_company_licenses (
  workspace_id uuid primary key references public.erp_workspaces(id) on delete cascade,
  starts_at timestamptz not null,
  expires_at timestamptz not null,
  pos_limit integer not null default 1 check (pos_limit >= 0),
  is_suspended boolean not null default false,
  updated_at timestamptz not null default now(),
  constraint erp_company_licenses_dates check (expires_at > starts_at)
);
alter table public.erp_company_licenses enable row level security;
drop policy if exists erp_company_licenses_owner_all on public.erp_company_licenses;
create policy erp_company_licenses_owner_all on public.erp_company_licenses
  for all to authenticated using (private.erp_is_platform_owner())
  with check (private.erp_is_platform_owner());

create table if not exists public.erp_pos_points (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
  point_code text not null,
  point_name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(workspace_id, point_code)
);
create index if not exists erp_pos_points_workspace_idx on public.erp_pos_points(workspace_id);
alter table public.erp_pos_points enable row level security;
drop policy if exists erp_pos_points_member_read on public.erp_pos_points;
create policy erp_pos_points_member_read on public.erp_pos_points
  for select to authenticated using (private.erp_is_workspace_member(workspace_id));
drop policy if exists erp_pos_points_admin_write on public.erp_pos_points;
create policy erp_pos_points_admin_write on public.erp_pos_points
  for all to authenticated using (private.erp_is_workspace_admin(workspace_id))
  with check (private.erp_is_workspace_admin(workspace_id));

alter table public.erp_user_access add column if not exists group_id uuid;

create table if not exists public.erp_user_groups (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
  group_name text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(workspace_id, group_name)
);
create index if not exists erp_user_groups_workspace_idx on public.erp_user_groups(workspace_id);

create table if not exists public.erp_group_permissions (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.erp_user_groups(id) on delete cascade,
  permission_key text not null,
  is_allowed boolean not null default true,
  unique(group_id, permission_key)
);

create table if not exists public.erp_user_permission_overrides (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  permission_key text not null,
  is_allowed boolean not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(workspace_id, user_id, permission_key)
);
create index if not exists erp_user_permission_overrides_user_idx
  on public.erp_user_permission_overrides(workspace_id,user_id);

alter table public.erp_user_groups enable row level security;
alter table public.erp_group_permissions enable row level security;
alter table public.erp_user_permission_overrides enable row level security;

drop policy if exists erp_user_groups_admin_all on public.erp_user_groups;
create policy erp_user_groups_admin_all on public.erp_user_groups
  for all to authenticated using (private.erp_is_workspace_admin(workspace_id))
  with check (private.erp_is_workspace_admin(workspace_id));

drop policy if exists erp_group_permissions_admin_all on public.erp_group_permissions;
create policy erp_group_permissions_admin_all on public.erp_group_permissions
  for all to authenticated using (exists (
    select 1 from public.erp_user_groups g
    where g.id = group_id and private.erp_is_workspace_admin(g.workspace_id)
  )) with check (exists (
    select 1 from public.erp_user_groups g
    where g.id = group_id and private.erp_is_workspace_admin(g.workspace_id)
  ));

drop policy if exists erp_user_permission_overrides_admin_all on public.erp_user_permission_overrides;
create policy erp_user_permission_overrides_admin_all on public.erp_user_permission_overrides
  for all to authenticated using (private.erp_is_workspace_admin(workspace_id))
  with check (private.erp_is_workspace_admin(workspace_id));

create or replace function private.erp_has_active_license(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or exists (
    select 1 from public.erp_company_licenses l
    where l.workspace_id = p_workspace_id and not l.is_suspended
      and now() >= l.starts_at and now() < l.expires_at
  );
$$;

create or replace function private.erp_has_permission(p_user_id uuid, p_workspace_id uuid, p_permission_key text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select case
    when private.erp_is_platform_owner() then true
    when not private.erp_has_active_license(p_workspace_id) then false
    when exists (
      select 1 from public.erp_user_permission_overrides o
      where o.user_id = p_user_id and o.workspace_id = p_workspace_id
        and o.permission_key = p_permission_key
    ) then exists (
      select 1 from public.erp_user_permission_overrides o
      where o.user_id = p_user_id and o.workspace_id = p_workspace_id
        and o.permission_key = p_permission_key and o.is_allowed = true
    )
    else (
      exists (
        select 1 from public.erp_user_access a
        where a.user_id = p_user_id and a.workspace_id = p_workspace_id
          and a.permissions ->> p_permission_key = 'true'
      )
      or exists (
        select 1 from public.erp_user_access a
        join public.erp_user_groups g on g.id = a.group_id and g.workspace_id = a.workspace_id
        join public.erp_group_permissions gp on gp.group_id = g.id
        where a.user_id = p_user_id and a.workspace_id = p_workspace_id
          and g.is_active and gp.permission_key = p_permission_key and gp.is_allowed
      )
      or exists (
        select 1 from public.erp_user_access a
        where a.user_id = p_user_id and a.workspace_id = p_workspace_id and a.role = 'admin'
      )
    )
  end;
$$;

create or replace function private.erp_enforce_pos_limit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_limit integer;
  v_count integer;
begin
  if tg_op = 'DELETE' then return old; end if;
  if not new.is_active then return new; end if;
  perform pg_advisory_xact_lock(hashtext(new.workspace_id::text));
  select l.pos_limit into v_limit from public.erp_company_licenses l
  where l.workspace_id = new.workspace_id and not l.is_suspended
    and now() >= l.starts_at and now() < l.expires_at for update;
  if v_limit is null then
    raise exception 'COMPANY_LICENSE_NOT_ACTIVE' using errcode='42501';
  end if;
  select count(*) into v_count from public.erp_pos_points p
  where p.workspace_id = new.workspace_id and p.is_active
    and (tg_op <> 'UPDATE' or p.id <> old.id);
  if v_count >= v_limit then
    raise exception 'POS_POINT_LIMIT_REACHED' using errcode='23514';
  end if;
  return new;
end;
$$;
drop trigger if exists erp_pos_point_limit_guard on public.erp_pos_points;
create trigger erp_pos_point_limit_guard
before insert or update or delete on public.erp_pos_points
for each row execute function private.erp_enforce_pos_limit();

-- Admins can promote ordinary users to admin, but only platform owner can modify
-- the owner or an existing admin account. Edge Function checks mirror this rule.
create or replace function private.erp_guard_user_access_role()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_owner_id uuid;
  v_actor_role text;
begin
  select owner_user_id into v_owner_id from public.erp_platform_control where singleton;
  if auth.role() = 'service_role' then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;
  if auth.uid() = v_owner_id then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;
  select a.role into v_actor_role from public.erp_user_access a
  where a.user_id = auth.uid() and a.workspace_id = coalesce(new.workspace_id,old.workspace_id);
  -- NULL must fail closed: <> yields NULL and would otherwise skip the guard.
  if v_actor_role is distinct from 'admin' then
    raise exception 'ADMIN_REQUIRED' using errcode='42501';
  end if;
  if tg_op = 'INSERT' then
    if new.user_id = v_owner_id then raise exception 'OWNER_ACCOUNT_PROTECTED' using errcode='42501'; end if;
    return new;
  elsif tg_op = 'UPDATE' then
    if old.user_id = v_owner_id or new.user_id = v_owner_id then
      raise exception 'OWNER_ACCOUNT_PROTECTED' using errcode='42501';
    end if;
    if old.role = 'admin' then raise exception 'ONLY_OWNER_CAN_MODIFY_ADMIN_USERS' using errcode='42501'; end if;
    if old.user_id is distinct from new.user_id or old.workspace_id is distinct from new.workspace_id then
      raise exception 'ADMIN_CANNOT_CHANGE_USER_IDENTITY' using errcode='42501';
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if old.user_id = v_owner_id or old.role = 'admin' then
      raise exception 'ONLY_OWNER_CAN_DELETE_ADMIN_USERS' using errcode='42501';
    end if;
    return old;
  end if;
  return null;
end;
$$;
drop trigger if exists erp_user_access_role_guard on public.erp_user_access;
create trigger erp_user_access_role_guard
before insert or update or delete on public.erp_user_access
for each row execute function private.erp_guard_user_access_role();

commit;
