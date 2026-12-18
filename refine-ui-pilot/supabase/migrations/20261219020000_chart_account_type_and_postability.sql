-- Keep hierarchy classification separate from posting eligibility.
create or replace function private.manage_chart_account(
 p_workspace_id uuid,p_action text,p_data jsonb
) returns jsonb language plpgsql security definer set search_path=''
as $$
declare
 v_user uuid:=auth.uid(); v_code text:=nullif(trim(p_data->>'account_code'),'');
 v_parent text:=nullif(trim(p_data->>'parent_code'),''); v_row public.chart_of_accounts%rowtype;
 v_nature text:=coalesce(nullif(p_data->>'nature',''),'مدين');
 v_report text:=coalesce(nullif(p_data->>'report_type',''),'الميزانية العمومية');
 v_name text:=nullif(trim(p_data->>'account_name'),'');
 v_type text:=coalesce(nullif(p_data->>'account_type',''),case when nullif(trim(p_data->>'parent_code'),'') is null then 'رئيسي' else 'فرعي' end);
 v_postable boolean:=coalesce((p_data->>'is_postable')::boolean,false);
begin
 if v_user is null or not exists(select 1 from public.erp_user_access a where a.user_id=v_user and a.workspace_id=p_workspace_id and a.role='admin') then raise exception 'CHART_ACCOUNT_ADMIN_REQUIRED'; end if;
 if p_action not in ('upsert','toggle','delete') then raise exception 'CHART_ACCOUNT_INVALID_ACTION'; end if;
 if v_code is null then raise exception 'CHART_ACCOUNT_CODE_REQUIRED'; end if;
 if p_action='delete' then
  if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.parent_code=v_code) then raise exception 'CHART_ACCOUNT_HAS_CHILDREN'; end if;
  if exists(select 1 from public.gl_journal_lines l join public.gl_journal_entries e on e.id=l.journal_entry_id where e.workspace_id=p_workspace_id and l.account_code=v_code) then raise exception 'CHART_ACCOUNT_LINKED_TO_JOURNALS'; end if;
  if exists(select 1 from public.inventory_item_account_map m where m.workspace_id=p_workspace_id and (m.inventory_account_code=v_code or m.issue_expense_account_code=v_code)) then raise exception 'CHART_ACCOUNT_LINKED_TO_INVENTORY'; end if;
  if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code and c.structural_repair) then raise exception 'CHART_ACCOUNT_STRUCTURAL_NODE_LOCKED'; end if;
  delete from public.chart_of_accounts where workspace_id=p_workspace_id and account_code=v_code;
  if not found then raise exception 'CHART_ACCOUNT_NOT_FOUND'; end if;
  return jsonb_build_object('ok',true,'action','delete','account_code',v_code);
 end if;
 if p_action='toggle' then update public.chart_of_accounts set is_active=coalesce((p_data->>'is_active')::boolean,not is_active),updated_at=now() where workspace_id=p_workspace_id and account_code=v_code returning * into v_row; if not found then raise exception 'CHART_ACCOUNT_NOT_FOUND'; end if; return jsonb_build_object('ok',true,'account',to_jsonb(v_row)); end if;
 if v_name is null then raise exception 'CHART_ACCOUNT_NAME_REQUIRED'; end if;
 if v_nature not in ('مدين','دائن') then raise exception 'CHART_ACCOUNT_INVALID_NATURE'; end if;
 if v_report not in ('الميزانية العمومية','الأرباح والخسائر') then raise exception 'CHART_ACCOUNT_INVALID_REPORT_TYPE'; end if;
 if v_type not in ('رئيسي','فرعي') then raise exception 'CHART_ACCOUNT_INVALID_ACCOUNT_TYPE'; end if;
 if v_parent is not null then if not exists(select 1 from public.chart_of_accounts p where p.workspace_id=p_workspace_id and p.account_code=v_parent and p.is_active) then raise exception 'CHART_ACCOUNT_PARENT_NOT_FOUND'; end if; if left(v_code,length(v_parent))<>v_parent or v_parent=v_code then raise exception 'CHART_ACCOUNT_CODE_PARENT_MISMATCH'; end if; end if;
 if v_parent is null and v_type='فرعي' then raise exception 'CHART_ACCOUNT_SUBSIDIARY_REQUIRES_PARENT'; end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code and c.structural_repair) then raise exception 'CHART_ACCOUNT_STRUCTURAL_NODE_LOCKED'; end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.parent_code=v_code) then v_postable:=false; end if;
 insert into public.chart_of_accounts(workspace_id,account_code,parent_code,account_name,nature,report_type,account_type,is_postable,is_active,source,source_data)
 values(p_workspace_id,v_code,v_parent,v_name,v_nature,v_report,v_type,v_postable,coalesce((p_data->>'is_active')::boolean,true),'custom','{}'::jsonb)
 on conflict(workspace_id,account_code) do update set parent_code=excluded.parent_code,account_name=excluded.account_name,nature=excluded.nature,report_type=excluded.report_type,account_type=excluded.account_type,is_postable=excluded.is_postable,is_active=excluded.is_active,updated_at=now()
 returning * into v_row;
 if v_parent is not null then update public.chart_of_accounts set is_postable=false,account_type='رئيسي',updated_at=now() where workspace_id=p_workspace_id and account_code=v_parent; end if;
 return jsonb_build_object('ok',true,'account',to_jsonb(v_row));
end $$;
grant execute on function private.manage_chart_account(uuid,text,jsonb) to authenticated;
