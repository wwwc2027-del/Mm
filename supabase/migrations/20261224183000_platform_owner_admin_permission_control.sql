-- Owner-controlled permission enforcement for administrator accounts.
-- Existing administrators remain unrestricted until the platform owner saves their permissions.
alter table public.erp_user_access
  add column if not exists permissions_enforced boolean not null default false;

create or replace function private.erp_is_admin()
returns boolean
language sql
stable
security definer
set search_path to 'pg_catalog','public'
as $function$
  select exists (
    select 1 from public.erp_user_access a
    where a.user_id = auth.uid()
      and a.role = 'admin'
      and a.is_active is distinct from false
      and a.permissions_enforced is not true
  );
$function$;

-- The atomic save remains owner-only for admin targets and marks the target
-- administrator as governed by the permissions selected by the platform owner.
create or replace function public.erp_save_user_permissions(
  p_workspace_id uuid,
  p_user_id uuid,
  p_actor_id uuid,
  p_permissions jsonb,
  p_overrides jsonb
)
returns void
language plpgsql
security definer
set search_path to 'public','pg_temp'
as $function$
declare
  v_role text;
  v_old_permissions jsonb;
  v_old_enforced boolean;
  v_owner_id uuid;
  v_permissions jsonb:=coalesce(p_permissions,'{}'::jsonb);
  v_overrides jsonb:=coalesce(p_overrides,'{}'::jsonb);
  v_effective jsonb;
begin
  if jsonb_typeof(v_permissions)<>'object' or jsonb_typeof(v_overrides)<>'object' then
    raise exception 'INVALID_PERMISSIONS';
  end if;
  if exists (
    select 1 from jsonb_each(v_permissions||v_overrides) e
    where jsonb_typeof(e.value)<>'boolean'
      or (e.key not in ('dashboard','stock_issue_manage_accounts') and not exists (
        select 1 from public.erp_screen_permission_catalog c
        where c.permission_key=e.key and c.is_active=true
      ))
  ) then raise exception 'INVALID_PERMISSION_KEY_OR_VALUE'; end if;

  select owner_user_id into v_owner_id
  from public.erp_platform_control where singleton=true;
  if v_owner_id is null then raise exception 'PLATFORM_OWNER_NOT_CONFIGURED'; end if;
  if p_user_id=v_owner_id then raise exception 'OWNER_ACCOUNT_PROTECTED'; end if;
  if p_actor_id<>v_owner_id then raise exception 'PLATFORM_OWNER_ONLY'; end if;

  select role,permissions,permissions_enforced
    into v_role,v_old_permissions,v_old_enforced
  from public.erp_user_access
  where user_id=p_user_id and workspace_id=p_workspace_id
  for update;
  if not found then raise exception 'TARGET_USER_NOT_FOUND'; end if;

  update public.erp_user_access
  set permissions=v_permissions,
      permissions_enforced=(v_role='admin'),
      updated_at=now()
  where user_id=p_user_id and workspace_id=p_workspace_id;

  delete from public.erp_user_permission_overrides
  where workspace_id=p_workspace_id and user_id=p_user_id;
  insert into public.erp_user_permission_overrides(workspace_id,user_id,permission_key,is_allowed)
  select p_workspace_id,p_user_id,key,(value #>> '{}')::boolean
  from jsonb_each(v_overrides);

  v_effective:=v_permissions||v_overrides;
  delete from public.erp_user_screen_permissions
  where workspace_id=p_workspace_id and user_id=p_user_id;
  insert into public.erp_user_screen_permissions(
    workspace_id,user_id,permission_key,is_allowed,created_by,updated_by
  )
  select p_workspace_id,p_user_id,e.key,(e.value #>> '{}')::boolean,p_actor_id,p_actor_id
  from jsonb_each(v_effective) e
  join public.erp_screen_permission_catalog c
    on c.permission_key=e.key and c.is_active=true;

  insert into public.erp_audit_log(
    actor_id,target_user_id,workspace_id,action,details,before_data,after_data
  )
  values(
    p_actor_id,p_user_id,p_workspace_id,'permissions_updated',
    jsonb_build_object('permissions',v_permissions,'overrides',v_overrides,
      'permissions_enforced',(v_role='admin')),
    jsonb_build_object('permissions',coalesce(v_old_permissions,'{}'::jsonb),
      'permissions_enforced',coalesce(v_old_enforced,false)),
    jsonb_build_object('permissions',v_permissions,'overrides',v_overrides,
      'permissions_enforced',(v_role='admin'))
  );
end;
$function$;

-- Permission writes must go through the authenticated Edge Function, which derives
-- the actor from the verified JWT. Do not expose the SECURITY DEFINER RPC directly.
revoke execute on function public.erp_save_user_permissions(uuid,uuid,uuid,jsonb,jsonb) from public, anon, authenticated;
grant execute on function public.erp_save_user_permissions(uuid,uuid,uuid,jsonb,jsonb) to service_role;

-- Keep the owner/admin list of permission rows scoped to full administrators;
-- each account can always read its own effective screen-permission rows.
drop policy if exists erp_user_screen_permissions_admin_select on public.erp_user_screen_permissions;
create policy erp_user_screen_permissions_admin_select
on public.erp_user_screen_permissions for select to authenticated
using (
  private.erp_is_admin()
  or private.erp_is_platform_owner()
  or user_id=(select auth.uid())
);

drop policy if exists erp_user_permission_overrides_admin_select on public.erp_user_permission_overrides;
create policy erp_user_permission_overrides_admin_select
on public.erp_user_permission_overrides for select to authenticated
using (
  private.erp_is_admin()
  or private.erp_is_platform_owner()
  or user_id=(select auth.uid())
);

-- Module payload access now honours the explicit module grant for restricted admins.
drop policy if exists erp_module_data_select on public.erp_module_data;
create policy erp_module_data_select on public.erp_module_data
for select to authenticated using (
  exists (
    select 1 from public.erp_user_access a
    where a.user_id=(select auth.uid())
      and a.workspace_id=erp_module_data.workspace_id
      and a.is_active is distinct from false
      and (
        private.erp_is_admin()
        or coalesce((a.permissions->>erp_module_data.module_key)::boolean,false)
      )
  )
);

drop policy if exists erp_module_data_insert on public.erp_module_data;
create policy erp_module_data_insert on public.erp_module_data
for insert to authenticated with check (
  updated_by=(select auth.uid())
  and exists (
    select 1 from public.erp_user_access a
    where a.user_id=(select auth.uid())
      and a.workspace_id=erp_module_data.workspace_id
      and a.is_active is distinct from false
      and (
        private.erp_is_admin()
        or coalesce((a.permissions->>erp_module_data.module_key)::boolean,false)
      )
  )
);

drop policy if exists erp_module_data_update on public.erp_module_data;
create policy erp_module_data_update on public.erp_module_data
for update to authenticated using (
  exists (
    select 1 from public.erp_user_access a
    where a.user_id=(select auth.uid())
      and a.workspace_id=erp_module_data.workspace_id
      and a.is_active is distinct from false
      and (
        private.erp_is_admin()
        or coalesce((a.permissions->>erp_module_data.module_key)::boolean,false)
      )
  )
) with check (
  updated_by=(select auth.uid())
  and exists (
    select 1 from public.erp_user_access a
    where a.user_id=(select auth.uid())
      and a.workspace_id=erp_module_data.workspace_id
      and a.is_active is distinct from false
      and (
        private.erp_is_admin()
        or coalesce((a.permissions->>erp_module_data.module_key)::boolean,false)
      )
  )
);

drop policy if exists erp_module_data_delete on public.erp_module_data;
create policy erp_module_data_delete on public.erp_module_data
for delete to authenticated using (
  exists (
    select 1 from public.erp_user_access a
    where a.user_id=(select auth.uid())
      and a.workspace_id=erp_module_data.workspace_id
      and a.is_active is distinct from false
      and (
        private.erp_is_admin()
        or coalesce((a.permissions->>erp_module_data.module_key)::boolean,false)
      )
  )
);

-- Journal and voucher authorization helpers preserve the platform-owner bypass,
-- but no longer grant automatic admin bypass after the owner enforces permissions.
create or replace function private.has_manual_journal_permission(p_workspace_id uuid,p_action text)
returns boolean
language sql stable security definer set search_path to ''
as $function$
 select
  exists(select 1 from public.erp_platform_control pc where pc.singleton=true and pc.owner_user_id=(select auth.uid()))
  or exists(select 1 from public.erp_workspaces w where w.id=p_workspace_id and w.owner_id=(select auth.uid()))
  or exists(select 1 from public.erp_user_access a where a.user_id=(select auth.uid()) and a.workspace_id=p_workspace_id and a.is_active is true and a.role='admin' and a.permissions_enforced is not true)
  or exists(
   select 1 from public.erp_user_access a
   where a.user_id=(select auth.uid()) and a.workspace_id=p_workspace_id and a.is_active is true
   and (
    (coalesce((a.permissions->>('gl_operations_'||p_action))::boolean,false)
     or coalesce((a.permissions->>('journal_'||p_action))::boolean,false)
     or coalesce((a.permissions->>('accounting_'||p_action))::boolean,false)
     or coalesce((a.permissions->>('iasblt001_'||p_action))::boolean,false)
     or exists(select 1 from public.erp_user_screen_permissions u where u.workspace_id=p_workspace_id and u.user_id=(select auth.uid()) and u.permission_key in ('gl_operations_'||p_action,'journal_'||p_action,'IASBLT001_'||upper(p_action)) and u.is_allowed)
     or exists(select 1 from public.erp_group_screen_permissions g where g.workspace_id=p_workspace_id and g.group_id=a.group_id and g.permission_key in ('gl_operations_'||p_action,'journal_'||p_action,'IASBLT001_'||upper(p_action)) and g.is_allowed))
    and
    (coalesce((a.permissions->>'accounts_view')::boolean,false)
     or coalesce((a.permissions->>'accounting_view')::boolean,false)
     or exists(select 1 from public.erp_user_screen_permissions u where u.workspace_id=p_workspace_id and u.user_id=(select auth.uid()) and u.permission_key in ('accounts_view','accounting_view','ACCOUNTS_VIEW','CHART_OF_ACCOUNTS_VIEW') and u.is_allowed)
     or exists(select 1 from public.erp_group_screen_permissions g where g.workspace_id=p_workspace_id and g.group_id=a.group_id and g.permission_key in ('accounts_view','accounting_view','ACCOUNTS_VIEW','CHART_OF_ACCOUNTS_VIEW') and g.is_allowed))
   )
  );
$function$;

create or replace function private.iasglt004_can(p_workspace uuid,p_branch uuid,p_action text)
returns boolean language plpgsql stable security definer set search_path to ''
as $function$
declare u uuid := auth.uid(); v_role text; v_enforced boolean;
begin
 if u is null then return false; end if;
 if private.erp_is_platform_owner() then return true; end if;
 select a.role,a.permissions_enforced into v_role,v_enforced
 from public.erp_user_access a
 where a.user_id=u and a.workspace_id=p_workspace and a.is_active is distinct from false
   and (a.branch_id is null or a.branch_id=p_branch) limit 1;
 if v_role is null then return false; end if;
 if v_role='admin' and v_enforced is not true then return true; end if;
 return exists(
  select 1 from public.erp_user_operation_permissions op
  where op.workspace_id=p_workspace and op.user_id=u and op.is_allowed
  and lower(op.operation_key) in (lower('iasglt004_'||p_action),lower('iasglt004:'||p_action),lower('IASGLT004.'||p_action))
 ) or exists(
  select 1 from public.erp_user_screen_permissions sp
  where sp.workspace_id=p_workspace and sp.user_id=u and sp.is_allowed
  and lower(sp.permission_key) in (lower('iasglt004_'||p_action),lower('iasglt004:'||p_action),lower('IASGLT004.'||p_action))
 );
end
$function$;

create or replace function private.iasglt005_can(p_workspace uuid,p_branch uuid,p_action text)
returns boolean language plpgsql stable security definer set search_path to ''
as $function$
declare u uuid:=auth.uid(); v_role text; v_enforced boolean;
begin
 if u is null then return false; end if;
 if private.erp_is_platform_owner() then return true; end if;
 select a.role,a.permissions_enforced into v_role,v_enforced
 from public.erp_user_access a
 where a.user_id=u and a.workspace_id=p_workspace
   and a.is_active is distinct from false
   and (a.branch_id is null or a.branch_id=p_branch)
 limit 1;
 if v_role is null then return false; end if;
 if v_role='admin' and v_enforced is not true then return true; end if;
 return
 exists(select 1 from public.erp_user_operation_permissions op
  where op.workspace_id=p_workspace and op.user_id=u and op.is_allowed
   and lower(op.operation_key) in
    (lower('iasglt005_'||p_action),lower('iasglt005:'||p_action),
     lower('IASGLT005.'||p_action),lower('cash_payment_voucher_'||p_action)))
 or exists(select 1 from public.erp_user_screen_permissions sp
  where sp.workspace_id=p_workspace and sp.user_id=u and sp.is_allowed
   and lower(sp.permission_key) in
    (lower('iasglt005_'||p_action),lower('iasglt005:'||p_action),
     lower('IASGLT005.'||p_action),lower('cash_payment_voucher_'||p_action)));
end
$function$;

-- Admin-only configuration tables remain available only to unrestricted admins.
-- Restricted admins cannot bypass their grants through direct Data API access.
drop policy if exists erp_branches_admin_all on public.erp_branches;
create policy erp_branches_admin_all on public.erp_branches
for all to authenticated
using (exists (
  select 1 from public.erp_user_access a
  where a.user_id=(select auth.uid()) and a.workspace_id=erp_branches.workspace_id
    and a.role='admin' and a.is_active is distinct from false
    and a.permissions_enforced is not true
))
with check (exists (
  select 1 from public.erp_user_access a
  where a.user_id=(select auth.uid()) and a.workspace_id=erp_branches.workspace_id
    and a.role='admin' and a.is_active is distinct from false
    and a.permissions_enforced is not true
));

drop policy if exists erp_companies_admin_all on public.erp_companies;
create policy erp_companies_admin_all on public.erp_companies
for all to authenticated
using (exists (
  select 1 from public.erp_user_access a
  where a.user_id=(select auth.uid()) and a.workspace_id=erp_companies.workspace_id
    and a.role='admin' and a.is_active is distinct from false
    and a.permissions_enforced is not true
))
with check (exists (
  select 1 from public.erp_user_access a
  where a.user_id=(select auth.uid()) and a.workspace_id=erp_companies.workspace_id
    and a.role='admin' and a.is_active is distinct from false
    and a.permissions_enforced is not true
));

drop policy if exists erp_group_screen_permissions_admin_all on public.erp_group_screen_permissions;
create policy erp_group_screen_permissions_admin_all on public.erp_group_screen_permissions
for all to authenticated
using (private.erp_is_admin())
with check (private.erp_is_admin());

drop policy if exists erp_user_account_scope_admin_all on public.erp_user_account_scope;
create policy erp_user_account_scope_admin_all on public.erp_user_account_scope
for all to authenticated
using (private.erp_is_admin())
with check (private.erp_is_admin());

drop policy if exists erp_user_operation_permissions_admin_all on public.erp_user_operation_permissions;
create policy erp_user_operation_permissions_admin_all on public.erp_user_operation_permissions
for all to authenticated
using (private.erp_is_admin())
with check (private.erp_is_admin());

drop policy if exists erp_user_party_scope_admin_all on public.erp_user_party_scope;
create policy erp_user_party_scope_admin_all on public.erp_user_party_scope
for all to authenticated
using (private.erp_is_admin())
with check (private.erp_is_admin());

drop policy if exists erp_user_sessions_select_scoped on public.erp_user_sessions;
create policy erp_user_sessions_select_scoped on public.erp_user_sessions
for select to authenticated
using (
  user_id=(select auth.uid())
  or private.erp_is_platform_owner()
  or private.erp_is_admin()
);
