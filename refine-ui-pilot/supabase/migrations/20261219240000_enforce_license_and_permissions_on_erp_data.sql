-- Apply license and effective permissions to the existing ERP data paths, not only the new UI.
begin;

create or replace function private.erp_is_admin()
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or exists (
    select 1 from public.erp_user_access a
    where a.user_id = (select auth.uid()) and a.role = 'admin'
      and private.erp_has_active_license(a.workspace_id)
  );
$$;

create or replace function private.has_stock_issue_permission(p_workspace_id uuid, p_permission text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner()
    or (
      private.erp_has_active_license(p_workspace_id)
      and exists (
        select 1 from public.erp_user_access a
        where a.user_id = (select auth.uid()) and a.workspace_id = p_workspace_id
          and (
            a.role = 'admin'
            or private.erp_has_permission(a.user_id,p_workspace_id,p_permission)
            or (
              p_permission in ('stock_issue_view','stock_issue_create','stock_issue_edit','stock_issue_delete','stock_issue_print')
              and coalesce((a.permissions->>'stores')::boolean,false)
              and not (a.permissions ?| array[
                'stock_issue_view','stock_issue_create','stock_issue_edit','stock_issue_delete',
                'stock_issue_print','stock_issue_post','stock_issue_unpost'
              ])
              and not exists (
                select 1 from public.erp_group_permissions gp
                where gp.group_id = a.group_id and gp.permission_key in (
                  'stock_issue_view','stock_issue_create','stock_issue_edit','stock_issue_delete',
                  'stock_issue_print','stock_issue_post','stock_issue_unpost'
                )
              )
              and not exists (
                select 1 from public.erp_user_permission_overrides o
                where o.user_id = a.user_id and o.workspace_id = p_workspace_id and o.permission_key = p_permission
              )
            )
          )
      )
    );
$$;

drop policy if exists chart_accounts_read_member on public.chart_of_accounts;
create policy chart_accounts_read_member on public.chart_of_accounts
for select to authenticated
using (private.erp_has_permission((select auth.uid()),workspace_id,'accounting'));

drop policy if exists erp_module_data_select on public.erp_module_data;
create policy erp_module_data_select on public.erp_module_data
for select to authenticated
using (private.erp_has_permission((select auth.uid()),workspace_id,module_key));

drop policy if exists erp_module_data_insert on public.erp_module_data;
create policy erp_module_data_insert on public.erp_module_data
for insert to authenticated
with check (
  updated_by = (select auth.uid())
  and private.erp_has_permission((select auth.uid()),workspace_id,module_key)
);

drop policy if exists erp_module_data_update on public.erp_module_data;
create policy erp_module_data_update on public.erp_module_data
for update to authenticated
using (private.erp_has_permission((select auth.uid()),workspace_id,module_key))
with check (
  updated_by = (select auth.uid())
  and private.erp_has_permission((select auth.uid()),workspace_id,module_key)
);

drop policy if exists erp_module_data_delete on public.erp_module_data;
create policy erp_module_data_delete on public.erp_module_data
for delete to authenticated
using (private.erp_has_permission((select auth.uid()),workspace_id,module_key));

commit;
