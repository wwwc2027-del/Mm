-- Fail closed for expired tenants across membership/admin helpers and POS reads.
begin;
create or replace function private.erp_is_workspace_member(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or (
    private.erp_has_active_license(p_workspace_id)
    and exists (
      select 1 from public.erp_user_access a
      where a.workspace_id = p_workspace_id and a.user_id = (select auth.uid())
    )
  );
$$;

create or replace function private.erp_is_workspace_admin(p_workspace_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.erp_is_platform_owner() or (
    private.erp_has_active_license(p_workspace_id)
    and exists (
      select 1 from public.erp_user_access a
      where a.workspace_id = p_workspace_id and a.user_id = (select auth.uid())
        and a.role = 'admin'
    )
  );
$$;

drop policy if exists erp_pos_points_member_read on public.erp_pos_points;
create policy erp_pos_points_member_read on public.erp_pos_points
  for select to authenticated
  using (private.erp_is_workspace_member(workspace_id));
commit;
