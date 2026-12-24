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
  if p_actor_id is distinct from v_owner_id then raise exception 'PLATFORM_OWNER_ONLY'; end if;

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

-- Resolve module access using the same precedence as effective permissions:
-- owner/unrestricted admin, user override, direct user grant, legacy direct grant,
-- then group grant. Read and write actions remain separate.
create or replace function private.erp_has_module_permission(
  p_workspace_id uuid,
  p_module_key text,
  p_action text
)
returns boolean
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_user uuid := (select auth.uid());
  v_access record;
  v_key text := lower(p_module_key || '_' || p_action);
  v_base text := lower(p_module_key);
  v_allowed boolean;
begin
  if v_user is null or p_workspace_id is null or p_module_key is null or p_action is null then
    return false;
  end if;
  if exists (
    select 1 from public.erp_platform_control pc
    where pc.singleton=true and pc.owner_user_id=v_user
  ) or exists (
    select 1 from public.erp_workspaces w
    where w.id=p_workspace_id and w.owner_id=v_user
  ) then
    return true;
  end if;

  select a.* into v_access
  from public.erp_user_access a
  where a.user_id=v_user and a.workspace_id=p_workspace_id
    and a.is_active is distinct from false
  limit 1;
  if not found then return false; end if;
  if v_access.role='admin' and v_access.permissions_enforced is not true then
    return true;
  end if;

  if exists (
    select 1 from public.erp_user_permission_overrides o
    where o.workspace_id=p_workspace_id and o.user_id=v_user
      and lower(o.permission_key)=v_key
  ) then
    select o.is_allowed into v_allowed
    from public.erp_user_permission_overrides o
    where o.workspace_id=p_workspace_id and o.user_id=v_user
      and lower(o.permission_key)=v_key limit 1;
    return coalesce(v_allowed,false);
  end if;

  if exists (
    select 1 from public.erp_user_screen_permissions sp
    where sp.workspace_id=p_workspace_id and sp.user_id=v_user
      and lower(sp.permission_key)=v_key
  ) then
    select sp.is_allowed into v_allowed
    from public.erp_user_screen_permissions sp
    where sp.workspace_id=p_workspace_id and sp.user_id=v_user
      and lower(sp.permission_key)=v_key limit 1;
    return coalesce(v_allowed,false);
  end if;

  if v_access.permissions ? v_key then
    return coalesce((v_access.permissions->>v_key)::boolean,false);
  end if;
  if v_access.permissions ? v_base then
    return coalesce((v_access.permissions->>v_base)::boolean,false);
  end if;

  if v_access.group_id is not null then
    if exists (
      select 1 from public.erp_group_screen_permissions gp
      where gp.workspace_id=p_workspace_id and gp.group_id=v_access.group_id
        and lower(gp.permission_key)=v_key
    ) then
      select gp.is_allowed into v_allowed
      from public.erp_group_screen_permissions gp
      where gp.workspace_id=p_workspace_id and gp.group_id=v_access.group_id
        and lower(gp.permission_key)=v_key limit 1;
      return coalesce(v_allowed,false);
    end if;
    if exists (
      select 1 from public.erp_group_permissions gp
      where gp.group_id=v_access.group_id and lower(gp.permission_key)=v_key
    ) then
      select gp.is_allowed into v_allowed
      from public.erp_group_permissions gp
      where gp.group_id=v_access.group_id and lower(gp.permission_key)=v_key limit 1;
      return coalesce(v_allowed,false);
    end if;
  end if;
  return false;
end;
$function$;

drop policy if exists erp_module_data_select on public.erp_module_data;
create policy erp_module_data_select on public.erp_module_data
for select to authenticated using (
  private.erp_has_module_permission(workspace_id,module_key,'view')
);

drop policy if exists erp_module_data_insert on public.erp_module_data;
create policy erp_module_data_insert on public.erp_module_data
for insert to authenticated with check (
  updated_by=(select auth.uid())
  and private.erp_has_module_permission(workspace_id,module_key,'create')
);

drop policy if exists erp_module_data_update on public.erp_module_data;
create policy erp_module_data_update on public.erp_module_data
for update to authenticated using (
  private.erp_has_module_permission(workspace_id,module_key,'create')
  or private.erp_has_module_permission(workspace_id,module_key,'edit')
  or private.erp_has_module_permission(workspace_id,module_key,'delete')
  or private.erp_has_module_permission(workspace_id,module_key,'post')
  or private.erp_has_module_permission(workspace_id,module_key,'unpost')
) with check (
  updated_by=(select auth.uid())
  and (
    private.erp_has_module_permission(workspace_id,module_key,'create')
    or private.erp_has_module_permission(workspace_id,module_key,'edit')
    or private.erp_has_module_permission(workspace_id,module_key,'delete')
    or private.erp_has_module_permission(workspace_id,module_key,'post')
    or private.erp_has_module_permission(workspace_id,module_key,'unpost')
  )
);

drop policy if exists erp_module_data_delete on public.erp_module_data;
create policy erp_module_data_delete on public.erp_module_data
for delete to authenticated using (
  private.erp_has_module_permission(workspace_id,module_key,'delete')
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

-- Chart of accounts writes are permission-scoped for owner-restricted administrators.
create or replace function private.manage_chart_account(p_workspace_id uuid,p_action text,p_data jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_user uuid:=auth.uid();
 v_code text:=nullif(trim(p_data->>'account_code'),'');
 v_parent text:=nullif(trim(p_data->>'parent_code'),'');
 v_row public.chart_of_accounts%rowtype;
 v_nature text:=coalesce(nullif(p_data->>'nature',''),'مدين');
 v_report text:=coalesce(nullif(p_data->>'report_type',''),'الميزانية العمومية');
 v_name text:=nullif(trim(p_data->>'account_name'),'');
 v_type text:=coalesce(nullif(p_data->>'account_type',''),case when nullif(trim(p_data->>'parent_code'),'') is null then 'رئيسي' else 'فرعي' end);
 v_postable boolean:=coalesce((p_data->>'is_postable')::boolean,false);
 v_permission text;
begin
 if p_action not in ('upsert','toggle','delete') then raise exception 'CHART_ACCOUNT_INVALID_ACTION'; end if;
 if v_code is null then raise exception 'CHART_ACCOUNT_CODE_REQUIRED'; end if;
 if p_action='delete' then
  v_permission:='accounts_delete';
 elsif p_action='toggle' then
  v_permission:='accounts_edit';
 elsif exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code) then
  v_permission:='accounts_edit';
 else
  v_permission:='accounts_create';
 end if;
 if v_user is null or not (
   private.erp_is_platform_owner()
   or private.erp_is_admin()
   or exists(
     select 1 from public.erp_user_access a
     where a.user_id=v_user and a.workspace_id=p_workspace_id
       and a.role='admin' and a.is_active is distinct from false
       and a.permissions_enforced is true
       and coalesce((a.permissions->>v_permission)::boolean,false)
   )
   or exists(
     select 1 from public.erp_user_screen_permissions sp
     where sp.workspace_id=p_workspace_id and sp.user_id=v_user
       and sp.permission_key=v_permission and sp.is_allowed is true
   )
 ) then raise exception 'CHART_ACCOUNT_PERMISSION_REQUIRED' using errcode='42501'; end if;
 if p_action='delete' then
  if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.parent_code=v_code) then raise exception 'CHART_ACCOUNT_HAS_CHILDREN'; end if;
  if exists(select 1 from public.gl_journal_lines l join public.gl_journal_entries e on e.id=l.journal_entry_id where e.workspace_id=p_workspace_id and l.account_code=v_code) then raise exception 'CHART_ACCOUNT_LINKED_TO_JOURNALS'; end if;
  if exists(select 1 from public.inventory_item_account_map m where m.workspace_id=p_workspace_id and (m.inventory_account_code=v_code or m.issue_expense_account_code=v_code)) then raise exception 'CHART_ACCOUNT_LINKED_TO_INVENTORY'; end if;
  if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code and c.structural_repair) then raise exception 'CHART_ACCOUNT_STRUCTURAL_NODE_LOCKED'; end if;
  delete from public.chart_of_accounts where workspace_id=p_workspace_id and account_code=v_code;
  if not found then raise exception 'CHART_ACCOUNT_NOT_FOUND'; end if;
  return jsonb_build_object('ok',true,'action','delete','account_code',v_code);
 end if;
 if p_action='toggle' then
  update public.chart_of_accounts set is_active=coalesce((p_data->>'is_active')::boolean,not is_active),updated_at=now()
  where workspace_id=p_workspace_id and account_code=v_code returning * into v_row;
  if not found then raise exception 'CHART_ACCOUNT_NOT_FOUND'; end if;
  return jsonb_build_object('ok',true,'account',to_jsonb(v_row));
 end if;
 if v_name is null then raise exception 'CHART_ACCOUNT_NAME_REQUIRED'; end if;
 if v_nature not in ('مدين','دائن') then raise exception 'CHART_ACCOUNT_INVALID_NATURE'; end if;
 if v_report not in ('الميزانية العمومية','الأرباح والخسائر') then raise exception 'CHART_ACCOUNT_INVALID_REPORT_TYPE'; end if;
 if v_type not in ('رئيسي','فرعي') then raise exception 'CHART_ACCOUNT_INVALID_ACCOUNT_TYPE'; end if;
 if v_parent is not null then
  if not exists(select 1 from public.chart_of_accounts p where p.workspace_id=p_workspace_id and p.account_code=v_parent and p.is_active) then raise exception 'CHART_ACCOUNT_PARENT_NOT_FOUND'; end if;
  if left(v_code,length(v_parent))<>v_parent or v_parent=v_code then raise exception 'CHART_ACCOUNT_CODE_PARENT_MISMATCH'; end if;
 end if;
 if v_parent is null and v_type='فرعي' then raise exception 'CHART_ACCOUNT_SUBSIDIARY_REQUIRES_PARENT'; end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code and c.structural_repair) then raise exception 'CHART_ACCOUNT_STRUCTURAL_NODE_LOCKED'; end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.parent_code=v_code) then v_postable:=false; end if;
 insert into public.chart_of_accounts(workspace_id,account_code,parent_code,account_name,nature,report_type,account_type,is_postable,is_active,source,source_data)
 values(p_workspace_id,v_code,v_parent,v_name,v_nature,v_report,v_type,v_postable,coalesce((p_data->>'is_active')::boolean,true),'custom','{}'::jsonb)
 on conflict(workspace_id,account_code) do update set parent_code=excluded.parent_code,account_name=excluded.account_name,nature=excluded.nature,report_type=excluded.report_type,account_type=excluded.account_type,is_postable=excluded.is_postable,is_active=excluded.is_active,updated_at=now()
 returning * into v_row;
 if v_parent is not null then update public.chart_of_accounts set is_postable=false,account_type='رئيسي',updated_at=now() where workspace_id=p_workspace_id and account_code=v_parent; end if;
 return jsonb_build_object('ok',true,'account',to_jsonb(v_row));
end
$function$;


-- Stock-issue permission gates: keep owner/workspace-owner and unrestricted-admin
-- access, but enforce explicit grants for administrators restricted by the platform owner.
-- Unpost remains a separate permission from post.
create or replace function private.has_stock_issue_permission(
  p_workspace_id uuid,
  p_permission text
)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select
    exists (
      select 1 from public.erp_platform_control pc
      where pc.singleton = true and pc.owner_user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.erp_workspaces w
      where w.id = p_workspace_id and w.owner_id = (select auth.uid())
    )
    or exists (
      select 1 from public.erp_user_access a
      where a.user_id = (select auth.uid())
        and a.workspace_id = p_workspace_id
        and a.role = 'admin'
        and a.is_active is distinct from false
        and a.permissions_enforced is not true
    )
    or coalesce((
      select case
        when exists (
          select 1 from public.erp_user_permission_overrides o
          where o.workspace_id = p_workspace_id
            and o.user_id = (select auth.uid())
            and lower(o.permission_key) = lower(p_permission)
        ) then (
          select o.is_allowed from public.erp_user_permission_overrides o
          where o.workspace_id = p_workspace_id
            and o.user_id = (select auth.uid())
            and lower(o.permission_key) = lower(p_permission)
          limit 1
        )
        when exists (
          select 1 from public.erp_user_screen_permissions sp
          where sp.workspace_id = p_workspace_id
            and sp.user_id = (select auth.uid())
            and lower(sp.permission_key) = lower(p_permission)
        ) then (
          select sp.is_allowed from public.erp_user_screen_permissions sp
          where sp.workspace_id = p_workspace_id
            and sp.user_id = (select auth.uid())
            and lower(sp.permission_key) = lower(p_permission)
          limit 1
        )
        when exists (
          select 1 from public.erp_user_operation_permissions op
          where op.workspace_id = p_workspace_id
            and op.user_id = (select auth.uid())
            and lower(op.operation_key) = lower(p_permission)
        ) then (
          select op.is_allowed from public.erp_user_operation_permissions op
          where op.workspace_id = p_workspace_id
            and op.user_id = (select auth.uid())
            and lower(op.operation_key) = lower(p_permission)
          limit 1
        )
        when exists (
          select 1 from public.erp_user_access a
          join public.erp_group_screen_permissions gp
            on gp.workspace_id = a.workspace_id and gp.group_id = a.group_id
          where a.user_id = (select auth.uid())
            and a.workspace_id = p_workspace_id
            and lower(gp.permission_key) = lower(p_permission)
        ) then (
          select gp.is_allowed
          from public.erp_user_access a
          join public.erp_group_screen_permissions gp
            on gp.workspace_id = a.workspace_id and gp.group_id = a.group_id
          where a.user_id = (select auth.uid())
            and a.workspace_id = p_workspace_id
            and lower(gp.permission_key) = lower(p_permission)
          limit 1
        )
        when exists (
          select 1 from public.erp_user_access a
          where a.user_id = (select auth.uid())
            and a.workspace_id = p_workspace_id
            and a.permissions ? p_permission
        ) then (
          select coalesce((a.permissions->>p_permission)::boolean, false)
          from public.erp_user_access a
          where a.user_id = (select auth.uid())
            and a.workspace_id = p_workspace_id
          limit 1
        )
        else (
          p_permission in (
            'stock_issue_view','stock_issue_create','stock_issue_edit',
            'stock_issue_delete','stock_issue_print'
          )
          and exists (
            select 1 from public.erp_user_access a
            where a.user_id = (select auth.uid())
              and a.workspace_id = p_workspace_id
              and coalesce((a.permissions->>'stores')::boolean, false)
              and a.permissions_enforced is not true
              and not (a.permissions ?| array[
                'stock_issue_view','stock_issue_create','stock_issue_edit',
                'stock_issue_delete','stock_issue_print','stock_issue_post',
                'stock_issue_unpost'
              ])
          )
        )
      end
    ), false);
$function$;

create or replace function private.can_unpost_stock_issues(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select private.has_stock_issue_permission(p_workspace_id, 'stock_issue_unpost');
$function$;

create or replace function private.can_manage_stock_issues(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select
    exists (
      select 1 from public.erp_platform_control pc
      where pc.singleton = true and pc.owner_user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.erp_workspaces w
      where w.id = p_workspace_id and w.owner_id = (select auth.uid())
    )
    or exists (
      select 1 from public.erp_user_access a
      where a.user_id = (select auth.uid())
        and a.workspace_id = p_workspace_id
        and a.role = 'admin'
        and a.is_active is distinct from false
        and a.permissions_enforced is not true
    )
    or private.has_stock_issue_permission(p_workspace_id, 'stock_issue_manage_accounts');
$function$;


-- Enforce owner-defined permissions for stock opening balance creation.
CREATE OR REPLACE FUNCTION public.create_stock_opening_balance(p_workspace_id uuid, p_item_code text, p_item_name text, p_unit text, p_warehouse text, p_quantity numeric, p_unit_cost numeric, p_inventory_account_code text, p_issue_expense_account_code text, p_opening_offset_account_code text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_user uuid := (select auth.uid()); v_balance_id uuid; v_journal_id uuid; v_movement_id uuid; v_value numeric(18,2); v_accounts jsonb;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_workspace_id is null or nullif(btrim(p_item_code),'') is null or nullif(btrim(p_item_name),'') is null or nullif(btrim(p_warehouse),'') is null or nullif(btrim(p_inventory_account_code),'') is null or nullif(btrim(p_issue_expense_account_code),'') is null or nullif(btrim(p_opening_offset_account_code),'') is null then raise exception 'OPENING_BALANCE_REQUIRED_FIELDS'; end if;
 if p_quantity is null or p_quantity<=0 or p_unit_cost is null or p_unit_cost<=0 then raise exception 'OPENING_QUANTITY_AND_COST_MUST_BE_POSITIVE'; end if;
 if p_reason is null or length(btrim(p_reason))<5 or length(btrim(p_reason))>500 then raise exception 'OPENING_BALANCE_REASON_REQUIRED_5_TO_500'; end if;
 if not (exists(select 1 from public.erp_platform_control pc where pc.singleton=true and pc.owner_user_id=v_user) or exists(select 1 from public.erp_workspaces w where w.id=p_workspace_id and w.owner_id=v_user) or exists(select 1 from public.erp_user_access a where a.user_id=v_user and a.workspace_id=p_workspace_id and a.role='admin' and a.is_active is distinct from false and a.permissions_enforced is not true) or private.has_stock_issue_permission(p_workspace_id,'stock_opening_create')) then raise exception 'OPENING_BALANCE_ADMIN_ONLY' using errcode='42501'; end if;
 select d.payload->'accounts' into v_accounts from public.erp_module_data d where d.workspace_id=p_workspace_id and d.module_key='accounting';
 if jsonb_typeof(v_accounts)<>'array' then raise exception 'ACCOUNT_CHART_NOT_AVAILABLE'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_inventory_account_code and a->>'typeCode'='2' and a->>'report'='الميزانية العمومية' and a->>'nature'='مدين') then raise exception 'INVALID_INVENTORY_ACCOUNT'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_issue_expense_account_code and a->>'typeCode'='2' and a->>'report'='الأرباح والخسائر' and a->>'nature'='مدين') then raise exception 'INVALID_ISSUE_EXPENSE_ACCOUNT'; end if;
 if not exists(select 1 from jsonb_array_elements(v_accounts) a where a->>'code'=p_opening_offset_account_code and a->>'typeCode'='2' and a->>'report'='الميزانية العمومية' and a->>'nature'='دائن') then raise exception 'INVALID_OPENING_OFFSET_ACCOUNT'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_workspace_id::text||'|'||btrim(p_item_code)||'|'||btrim(p_warehouse),0));
 if exists(select 1 from public.stock_balances b where b.workspace_id=p_workspace_id and b.item_code=btrim(p_item_code) and b.warehouse=btrim(p_warehouse)) then raise exception 'STOCK_BALANCE_ALREADY_EXISTS'; end if;
 v_value:=round(p_quantity*p_unit_cost,2); if v_value<=0 then raise exception 'OPENING_VALUE_MUST_BE_POSITIVE'; end if;
 insert into public.stock_balances(workspace_id,item_code,item_name,unit,warehouse,opening_qty,available_qty,created_by,updated_by,average_unit_cost,inventory_value,valuation_status,valuation_updated_at)
 values(p_workspace_id,btrim(p_item_code),btrim(p_item_name),nullif(btrim(coalesce(p_unit,'')),''),btrim(p_warehouse),p_quantity,p_quantity,v_user,v_user,p_unit_cost,v_value,'valued',clock_timestamp()) returning id into v_balance_id;
 insert into public.gl_journal_entries(workspace_id,journal_no,journal_date,description,source_type,source_id,source_cycle,status,total_debit,total_credit,created_by)
 values(p_workspace_id,'JV-OPEN-'||replace(substr(v_balance_id::text,1,12),'-',''),current_date,'رصيد افتتاحي للمخزون: '||btrim(p_item_name)||' - '||btrim(p_warehouse),'stock_opening',v_balance_id,1,'posted',v_value,v_value,v_user) returning id into v_journal_id;
 insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit)
 values(v_journal_id,1,p_inventory_account_code,'إثبات رصيد افتتاحي للمخزون',v_value,0),(v_journal_id,2,p_opening_offset_account_code,'مقابل الرصيد الافتتاحي للمخزون',0,v_value);
 insert into public.stock_movements(workspace_id,order_id,order_no,line_no,item_code,item_name,unit,warehouse,quantity,direction,source_type,created_by,created_at,unit_cost,total_cost,journal_entry_id)
 values(p_workspace_id,null,'OPEN-'||replace(substr(v_balance_id::text,1,12),'-',''),null,btrim(p_item_code),btrim(p_item_name),nullif(btrim(coalesce(p_unit,'')),''),btrim(p_warehouse),p_quantity,'in','opening',v_user,clock_timestamp(),p_unit_cost,v_value,v_journal_id) returning id into v_movement_id;
 insert into public.inventory_item_account_map(workspace_id,item_code,inventory_account_code,issue_expense_account_code,created_by,updated_by)
 values(p_workspace_id,btrim(p_item_code),p_inventory_account_code,p_issue_expense_account_code,v_user,v_user)
 on conflict(workspace_id,item_code) do update set inventory_account_code=excluded.inventory_account_code,issue_expense_account_code=excluded.issue_expense_account_code,updated_by=v_user,updated_at=clock_timestamp();
 insert into public.erp_audit_log(actor_id,action,details)
 values(v_user,'stock_opening_balance_created',jsonb_build_object('workspace_id',p_workspace_id,'balance_id',v_balance_id,'item_code',p_item_code,'warehouse',p_warehouse,'quantity',p_quantity,'unit_cost',p_unit_cost,'inventory_value',v_value,'journal_entry_id',v_journal_id,'movement_id',v_movement_id,'inventory_account_code',p_inventory_account_code,'issue_expense_account_code',p_issue_expense_account_code,'opening_offset_account_code',p_opening_offset_account_code,'reason',btrim(p_reason)));
 return jsonb_build_object('success',true,'balance_id',v_balance_id,'journal_entry_id',v_journal_id,'movement_id',v_movement_id,'inventory_value',v_value,'valuation_status','valued');
end;
$function$
;


-- Workspace-scoped RLS gate for legacy policies that checked role='admin' directly.
create or replace function private.erp_is_unrestricted_admin(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select private.erp_is_platform_owner()
    or exists (
      select 1
      from public.erp_user_access a
      where a.user_id = (select auth.uid())
        and a.workspace_id = p_workspace_id
        and a.role = 'admin'
        and a.is_active is distinct from false
        and a.permissions_enforced is not true
    );
$function$;

drop policy if exists erp_branches_admin_all on public.erp_branches;
create policy erp_branches_admin_all on public.erp_branches
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_companies_admin_all on public.erp_companies;
create policy erp_companies_admin_all on public.erp_companies
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_group_screen_permissions_admin_all on public.erp_group_screen_permissions;
create policy erp_group_screen_permissions_admin_all on public.erp_group_screen_permissions
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_account_scope_admin_all on public.erp_user_account_scope;
create policy erp_user_account_scope_admin_all on public.erp_user_account_scope
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_operation_permissions_admin_all on public.erp_user_operation_permissions;
create policy erp_user_operation_permissions_admin_all on public.erp_user_operation_permissions
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_party_scope_admin_all on public.erp_user_party_scope;
create policy erp_user_party_scope_admin_all on public.erp_user_party_scope
for all using (private.erp_is_unrestricted_admin(workspace_id))
with check (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_permission_overrides_admin_select on public.erp_user_permission_overrides;
create policy erp_user_permission_overrides_admin_select on public.erp_user_permission_overrides
for select using (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_screen_permissions_admin_select on public.erp_user_screen_permissions;
create policy erp_user_screen_permissions_admin_select on public.erp_user_screen_permissions
for select using (private.erp_is_unrestricted_admin(workspace_id));

drop policy if exists erp_user_sessions_select_scoped on public.erp_user_sessions;
create policy erp_user_sessions_select_scoped on public.erp_user_sessions
for select using (
  user_id = (select auth.uid())
  or private.erp_is_platform_owner()
  or private.erp_is_unrestricted_admin(workspace_id)
);

-- The platform owner must be able to read the selected target user's access row
-- in IASADM005; restricted administrators must not inherit this read privilege.
drop policy if exists erp_access_select on public.erp_user_access;
create policy erp_access_select on public.erp_user_access
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.erp_is_platform_owner()
  or private.erp_is_unrestricted_admin(workspace_id)
);
