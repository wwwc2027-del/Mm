-- Live Chart of Accounts table, scoped per workspace.
create table if not exists public.chart_of_accounts (
  workspace_id uuid not null,
  account_code text not null,
  parent_code text null,
  account_name text not null,
  nature text not null check (nature in ('مدين','دائن')),
  report_type text not null check (report_type in ('الميزانية العمومية','الأرباح والخسائر')),
  account_type text not null check (account_type in ('رئيسي','فرعي')),
  is_postable boolean not null default false,
  is_active boolean not null default true,
  source text,
  source_data jsonb not null default '{}'::jsonb,
  structural_repair boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (workspace_id,account_code),
  constraint chart_accounts_parent_fk foreign key (workspace_id,parent_code)
    references public.chart_of_accounts(workspace_id,account_code)
    deferrable initially deferred,
  constraint chart_accounts_not_self_parent check (parent_code is null or parent_code<>account_code)
);
create index if not exists chart_accounts_parent_idx on public.chart_of_accounts(workspace_id,parent_code);
create index if not exists chart_accounts_name_idx on public.chart_of_accounts using gin(to_tsvector('simple',account_name));
alter table public.chart_of_accounts enable row level security;
drop policy if exists chart_accounts_read_member on public.chart_of_accounts;
create policy chart_accounts_read_member on public.chart_of_accounts for select to authenticated
using (exists(select 1 from public.erp_user_access a where a.user_id=(select auth.uid()) and a.workspace_id=chart_of_accounts.workspace_id));
revoke all on public.chart_of_accounts from anon,authenticated;
grant select on public.chart_of_accounts to authenticated;
grant all on public.chart_of_accounts to service_role;

insert into public.chart_of_accounts
(workspace_id,account_code,parent_code,account_name,nature,report_type,account_type,is_postable,is_active,source,source_data,structural_repair)
select m.workspace_id,a->>'code',nullif(a->>'parent',''),coalesce(a->>'name',''),
case when coalesce(a->>'nature','مدين')='دائن' then 'دائن' else 'مدين' end,
case when coalesce(a->>'reportCode',a->>'report') in ('2','الأرباح والخسائر') then 'الأرباح والخسائر' else 'الميزانية العمومية' end,
case when coalesce(a->>'typeCode','1')='2' then 'فرعي' else 'رئيسي' end,
(coalesce(a->>'typeCode','1')='2' and coalesce((a->>'structuralRepair')::boolean,false)=false),
true,a->>'source',a,coalesce((a->>'structuralRepair')::boolean,false)
from public.erp_module_data m cross join lateral jsonb_array_elements(m.payload->'accounts') a
where m.module_key='accounting' and jsonb_typeof(m.payload->'accounts')='array'
on conflict(workspace_id,account_code) do update set
parent_code=excluded.parent_code,account_name=excluded.account_name,nature=excluded.nature,
report_type=excluded.report_type,account_type=excluded.account_type,is_postable=excluded.is_postable,
source=excluded.source,source_data=excluded.source_data,structural_repair=excluded.structural_repair,updated_at=now();
update public.chart_of_accounts c set is_postable=false
where exists(select 1 from public.chart_of_accounts child where child.workspace_id=c.workspace_id and child.parent_code=c.account_code);

create or replace function private.chart_account_delete_guard()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 if exists(select 1 from public.gl_journal_lines l join public.gl_journal_entries e on e.id=l.journal_entry_id
   where e.workspace_id=old.workspace_id and l.account_code=old.account_code and e.status in ('posted','ترحيل','مُرحّل','مُرحل'))
 then raise exception 'CHART_ACCOUNT_HAS_POSTED_JOURNALS'; end if;
 if exists(select 1 from public.erp_module_data m cross join lateral jsonb_array_elements(coalesce(m.payload->'journals','[]'::jsonb)) j
   cross join lateral jsonb_array_elements(coalesce(j->'lines','[]'::jsonb)) l
   where m.workspace_id=old.workspace_id and m.module_key='accounting'
   and (coalesce(j->>'posted','false')='true' or j->>'status'='posted')
   and coalesce(l->>'code',l->>'accountCode')=old.account_code)
 then raise exception 'CHART_ACCOUNT_HAS_POSTED_JOURNALS'; end if;
 if exists(select 1 from public.erp_module_data m cross join lateral jsonb_array_elements(coalesce(m.payload->'opening','[]'::jsonb)) o
   where m.workspace_id=old.workspace_id and m.module_key='accounting'
   and (o->>'code'=old.account_code or o->>'accountCode'=old.account_code))
 then raise exception 'CHART_ACCOUNT_HAS_OPENING_BALANCE'; end if;
 if exists(select 1 from public.inventory_item_account_map x where x.workspace_id=old.workspace_id
   and old.account_code in (x.inventory_account_code,x.issue_expense_account_code))
 then raise exception 'CHART_ACCOUNT_HAS_INVENTORY_MAPPING'; end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=old.workspace_id and c.parent_code=old.account_code)
 then raise exception 'CHART_ACCOUNT_HAS_CHILDREN'; end if;
 return old;
end $$;
drop trigger if exists chart_account_delete_guard on public.chart_of_accounts;
create trigger chart_account_delete_guard before delete on public.chart_of_accounts
for each row execute function private.chart_account_delete_guard();

create or replace function private.manage_chart_account(p_workspace_id uuid,p_action text,p_data jsonb)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare
 v_user uuid:=auth.uid(); v_code text:=nullif(trim(p_data->>'account_code'),'');
 v_parent text:=nullif(trim(p_data->>'parent_code'),''); v_row public.chart_of_accounts%rowtype;
 v_nature text:=coalesce(nullif(p_data->>'nature',''),'مدين');
 v_report text:=coalesce(nullif(p_data->>'report_type',''),'الميزانية العمومية');
 v_name text:=nullif(trim(p_data->>'account_name'),'');
 v_type text; v_postable boolean:=coalesce((p_data->>'is_postable')::boolean,false);
begin
 if v_user is null or not exists(select 1 from public.erp_user_access a where a.user_id=v_user and a.workspace_id=p_workspace_id and a.role='admin')
 then raise exception 'CHART_ACCOUNT_ADMIN_REQUIRED'; end if;
 if p_action not in ('upsert','toggle','delete') then raise exception 'CHART_ACCOUNT_INVALID_ACTION'; end if;
 if v_code is null then raise exception 'CHART_ACCOUNT_CODE_REQUIRED'; end if;
 if p_action='delete' then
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
 if v_parent is not null then
  if not exists(select 1 from public.chart_of_accounts p where p.workspace_id=p_workspace_id and p.account_code=v_parent and p.is_active)
  then raise exception 'CHART_ACCOUNT_PARENT_NOT_FOUND'; end if;
  if left(v_code,length(v_parent))<>v_parent or v_parent=v_code then raise exception 'CHART_ACCOUNT_CODE_PARENT_MISMATCH'; end if;
 end if;
 if exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.account_code=v_code and c.structural_repair)
 then raise exception 'CHART_ACCOUNT_STRUCTURAL_NODE_LOCKED'; end if;
 if v_parent is null or exists(select 1 from public.chart_of_accounts c where c.workspace_id=p_workspace_id and c.parent_code=v_code) then v_postable:=false; end if;
 v_type:=case when v_parent is null then 'رئيسي' else 'فرعي' end;
 insert into public.chart_of_accounts(workspace_id,account_code,parent_code,account_name,nature,report_type,account_type,is_postable,is_active,source,source_data)
 values(p_workspace_id,v_code,v_parent,v_name,v_nature,v_report,v_type,v_postable,coalesce((p_data->>'is_active')::boolean,true),'custom','{}'::jsonb)
 on conflict(workspace_id,account_code) do update set parent_code=excluded.parent_code,account_name=excluded.account_name,
 nature=excluded.nature,report_type=excluded.report_type,account_type=excluded.account_type,
 is_postable=excluded.is_postable,is_active=excluded.is_active,updated_at=now()
 returning * into v_row;
 if v_parent is not null then update public.chart_of_accounts set is_postable=false,updated_at=now()
 where workspace_id=p_workspace_id and account_code=v_parent; end if;
 return jsonb_build_object('ok',true,'account',to_jsonb(v_row));
end $$;
create or replace function public.manage_chart_account(p_workspace_id uuid,p_action text,p_data jsonb)
returns jsonb language sql security invoker set search_path=''
as $$ select private.manage_chart_account(p_workspace_id,p_action,p_data); $$;
revoke all on function private.manage_chart_account(uuid,text,jsonb) from public,anon,authenticated;
grant usage on schema private to authenticated;
grant execute on function private.manage_chart_account(uuid,text,jsonb) to authenticated;
revoke all on function public.manage_chart_account(uuid,text,jsonb) from public,anon;
grant execute on function public.manage_chart_account(uuid,text,jsonb) to authenticated;
