-- Align chart-of-accounts and IASBLT001 authorization with the same effective permission resolver used by the app.
create or replace function private.has_manual_journal_permission(
  p_workspace_id uuid,
  p_action text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (
      private.erp_has_module_permission(p_workspace_id, 'gl_operations', p_action)
      or private.erp_has_module_permission(p_workspace_id, 'journal', p_action)
      or private.erp_has_module_permission(p_workspace_id, 'accounting', p_action)
      or private.erp_has_module_permission(p_workspace_id, 'iasblt001', p_action)
    )
    and
    (
      private.erp_has_module_permission(p_workspace_id, 'accounts', 'view')
      or private.erp_has_module_permission(p_workspace_id, 'accounting', 'view')
    );
$function$;

drop policy if exists chart_accounts_read_permission on public.chart_of_accounts;
create policy chart_accounts_read_permission
on public.chart_of_accounts
for select
to authenticated
using (
  private.erp_has_module_permission(workspace_id, 'accounts', 'view')
  or private.erp_has_module_permission(workspace_id, 'accounting', 'view')
);
