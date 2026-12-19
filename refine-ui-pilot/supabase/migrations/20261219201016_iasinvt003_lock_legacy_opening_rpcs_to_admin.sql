-- IASINVT003 security fix:
-- The legacy opening-balance RPCs call this helper. It must not equate
-- stock visibility permission with authority to create or value opening stock.
-- Only the workspace owner or an ERP admin may pass this guard.

create or replace function private.can_manage_stock_issues(p_workspace_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select
    exists (
      select 1
      from public.erp_workspaces w
      where w.id = p_workspace_id
        and w.owner_id = (select auth.uid())
    )
    or exists (
      select 1
      from public.erp_user_access a
      where a.user_id = (select auth.uid())
        and a.workspace_id = p_workspace_id
        and a.role = 'admin'
    );
$function$;

-- This is an internal guard called from SECURITY DEFINER RPCs, not a client API.
revoke all on function private.can_manage_stock_issues(uuid)
  from public, anon, authenticated;
