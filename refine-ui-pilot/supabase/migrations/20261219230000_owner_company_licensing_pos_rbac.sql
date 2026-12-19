-- Owner-only company licensing, POS limits, hidden owner identity and per-user screen overrides.
-- Test-branch foundation. Apply to an isolated test project only after review.
begin;

create schema if not exists private;

create table if not exists public.sys_company_licenses (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null unique,
  company_name text not null,
  starts_at timestamptz not null,
  expires_at timestamptz not null,
  pos_limit integer not null default 1 check (pos_limit >= 0),
  is_suspended boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sys_company_licenses_dates check (expires_at > starts_at)
);

create table if not exists public.sys_pos_points (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null,
  point_code text not null,
  point_name text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (workspace_id, point_code)
);
create index if not exists sys_pos_points_workspace_idx on public.sys_pos_points(workspace_id);

create table if not exists public.sys_user_screen_overrides (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.sys_users(id) on delete cascade,
  screen_code text not null,
  action_code text not null check (action_code in ('view','add','edit','delete','post','unpost','print')),
  is_allowed boolean not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, screen_code, action_code)
);
create index if not exists sys_user_screen_overrides_user_idx on public.sys_user_screen_overrides(user_id);

create or replace function private.sys_is_owner()
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.sys_users u
    where u.auth_user_id = (select auth.uid())
      and u.is_active = true
      and (u.user_no = 1 or u.role = 'owner')
  );
$$;

create or replace function private.sys_has_active_license(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.sys_company_licenses l
    where l.workspace_id = p_workspace_id
      and l.is_suspended = false
      and now() >= l.starts_at
      and now() < l.expires_at
  );
$$;

create or replace function private.sys_can_manage_company_licenses()
returns boolean language sql stable security definer set search_path = ''
as $$ select private.sys_is_owner(); $$;

alter table public.sys_company_licenses enable row level security;
alter table public.sys_pos_points enable row level security;
alter table public.sys_user_screen_overrides enable row level security;

drop policy if exists sys_company_licenses_owner_all on public.sys_company_licenses;
create policy sys_company_licenses_owner_all on public.sys_company_licenses
  for all to authenticated using (private.sys_can_manage_company_licenses())
  with check (private.sys_can_manage_company_licenses());

drop policy if exists sys_pos_points_owner_all on public.sys_pos_points;
create policy sys_pos_points_owner_all on public.sys_pos_points
  for all to authenticated using (private.sys_can_manage_company_licenses())
  with check (private.sys_can_manage_company_licenses());

drop policy if exists sys_user_screen_overrides_admin_all on public.sys_user_screen_overrides;
create policy sys_user_screen_overrides_admin_all on public.sys_user_screen_overrides
  for all to authenticated using (private.sys_is_admin())
  with check (private.sys_is_admin());

-- The owner can see their own record. Everyone else, including admins, cannot.
drop policy if exists sys_users_select_self_or_admin on public.sys_users;
create policy sys_users_select_self_or_admin on public.sys_users
  for select to authenticated
  using (
    auth_user_id = (select auth.uid())
    or (
      private.sys_is_admin()
      and user_no <> 1
      and role <> 'owner'
    )
  );

-- Enforce the active company license for all non-owner screen permission checks.
-- Per-user explicit allow/deny overrides the inherited group permission.
create or replace function private.sys_has_screen_permission(p_screen_code text, p_action text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select case
    when private.sys_is_owner() then true
    when not exists (
      select 1 from public.sys_users u
      where u.auth_user_id = (select auth.uid()) and u.is_active = true
        and private.sys_has_active_license(u.workspace_id)
    ) then false
    else (
      coalesce((
        select o.is_allowed
        from public.sys_users u
        join public.sys_user_screen_overrides o on o.user_id = u.id
        where u.auth_user_id = (select auth.uid()) and u.is_active = true
          and o.screen_code = p_screen_code and o.action_code = lower(p_action)
        limit 1
      ), false)
      or (
        not exists (
          select 1 from public.sys_users u
          join public.sys_user_screen_overrides o on o.user_id = u.id
          where u.auth_user_id = (select auth.uid()) and u.is_active = true
            and o.screen_code = p_screen_code and o.action_code = lower(p_action)
        )
        and (
          private.sys_is_admin()
          or exists (
            select 1 from public.sys_users u
            join public.sys_screen_permissions p on p.group_id = u.group_id
            where u.auth_user_id = (select auth.uid()) and u.is_active
              and p.screen_code = p_screen_code
              and case lower(p_action)
                when 'view' then p.can_view
                when 'add' then p.can_add
                when 'edit' then p.can_edit
                when 'delete' then p.can_delete
                when 'post' then p.can_post
                when 'unpost' then p.can_unpost
                when 'print' then p.can_print
                else false end
          )
        )
      )
    )
  end;
$$;

-- Managers may promote ordinary users to admin. Only the protected owner can
-- create/change/delete the owner or modify an existing admin account.
create or replace function public.guard_sys_user_role_hierarchy()
returns trigger language plpgsql security definer
set search_path to 'pg_catalog','public'
as $$
declare
  v_actor_role text;
  v_actor_no integer;
begin
  if auth.role() = 'service_role' then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  select u.role,u.user_no into v_actor_role,v_actor_no
  from public.sys_users u
  where u.auth_user_id = auth.uid() and u.is_active = true;

  if v_actor_no = 1 or v_actor_role = 'owner' then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if v_actor_role <> 'admin' or v_actor_role is null then
    raise exception 'SYS_ADMIN_REQUIRED' using errcode='42501';
  end if;

  if tg_op = 'INSERT' then
    if new.role = 'owner' or new.user_no = 1 then
      raise exception 'ONLY_OWNER_CAN_ASSIGN_OWNER_ROLE' using errcode='42501';
    end if;
    return new;
  elsif tg_op = 'UPDATE' then
    if old.role = 'owner' or new.role = 'owner' or old.user_no = 1 or new.user_no = 1 then
      raise exception 'OWNER_ACCOUNT_PROTECTED' using errcode='42501';
    end if;
    if old.role = 'admin' then
      raise exception 'ONLY_OWNER_CAN_MODIFY_ADMIN_USERS' using errcode='42501';
    end if;
    if old.id is distinct from new.id
      or old.auth_user_id is distinct from new.auth_user_id
      or old.user_no is distinct from new.user_no
      or old.workspace_id is distinct from new.workspace_id then
      raise exception 'ADMIN_CANNOT_CHANGE_USER_IDENTITY' using errcode='42501';
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if old.role in ('owner','admin') or old.user_no = 1 then
      raise exception 'ONLY_OWNER_CAN_DELETE_ADMIN_USERS' using errcode='42501';
    end if;
    return old;
  end if;
  return null;
end;
$$;

commit;
