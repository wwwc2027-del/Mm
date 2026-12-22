-- IASGLT005 standalone payment voucher: isolated data, permissions and atomic posting.
create table public.iasglt005_payments (
 id uuid primary key default gen_random_uuid(), workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
 branch_id uuid not null, fiscal_year text not null, payment_no text not null, payment_date date not null,
 voucher_type text, payment_method text not null default 'cash', amount numeric(18,2) not null check(amount>=0),
 header_data jsonb not null default '{}'::jsonb, status text not null default 'draft' check(status in ('draft','posted','unposted')),
 edit_count integer not null default 0 check(edit_count>=0), print_count integer not null default 0 check(print_count>=0),
 created_by uuid not null references auth.users(id), updated_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), last_printed_at timestamptz,
 posting_cycle integer not null default 0 check(posting_cycle>=0), journal_entry_id uuid references public.gl_journal_entries(id),
 reversal_journal_entry_id uuid references public.gl_journal_entries(id), posted_at timestamptz, posted_by uuid references auth.users(id),
 unposted_at timestamptz, unposted_by uuid references auth.users(id), unpost_reason text,
 constraint iasglt005_payments_branch_workspace_fk foreign key(branch_id,workspace_id) references public.erp_branches(id,workspace_id),
 constraint iasglt005_payments_scope_unique unique(id,workspace_id,branch_id,fiscal_year),
 constraint iasglt005_payments_number_unique unique(workspace_id,branch_id,fiscal_year,payment_no)
);
create index iasglt005_payments_list_idx on public.iasglt005_payments(workspace_id,branch_id,fiscal_year,payment_date desc,created_at desc);
create table public.iasglt005_payment_lines (
 id uuid primary key default gen_random_uuid(), payment_id uuid not null, workspace_id uuid not null, branch_id uuid not null,
 fiscal_year text not null, line_no integer not null check(line_no>0), account_code text not null, account_name text,
 analytic_account text, memo text, debit numeric(18,2) not null default 0 check(debit>=0), cost_center_code text,
 created_at timestamptz not null default now(),
 constraint iasglt005_payment_lines_scope_fk foreign key(payment_id,workspace_id,branch_id,fiscal_year)
  references public.iasglt005_payments(id,workspace_id,branch_id,fiscal_year) on delete cascade,
 constraint iasglt005_payment_lines_account_fk foreign key(workspace_id,account_code)
  references public.chart_of_accounts(workspace_id,account_code),
 constraint iasglt005_payment_lines_number_unique unique(payment_id,line_no)
);
create index iasglt005_payment_lines_scope_idx on public.iasglt005_payment_lines(payment_id,workspace_id,branch_id,fiscal_year,line_no);
create table public.iasglt005_payment_sequences (
 workspace_id uuid not null references public.erp_workspaces(id) on delete cascade, branch_id uuid not null,
 fiscal_year text not null, last_number bigint not null default 0 check(last_number>=0), updated_at timestamptz not null default now(),
 primary key(workspace_id,branch_id,fiscal_year),
 constraint iasglt005_payment_sequences_branch_workspace_fk foreign key(branch_id,workspace_id) references public.erp_branches(id,workspace_id)
);
alter table public.iasglt005_payments enable row level security;
alter table public.iasglt005_payment_lines enable row level security;
alter table public.iasglt005_payment_sequences enable row level security;
CREATE OR REPLACE FUNCTION private.iasglt005_can(p_workspace uuid, p_branch uuid, p_action text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); v_role text;
begin
 if u is null then return false; end if;
 if private.erp_is_platform_owner() then return true; end if;
 select a.role into v_role
 from public.erp_user_access a
 where a.user_id=u and a.workspace_id=p_workspace
   and a.is_active is distinct from false
   and (a.branch_id is null or a.branch_id=p_branch)
 limit 1;
 if v_role is null then return false; end if;
 if v_role='admin' then return true; end if;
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
$function$


CREATE OR REPLACE FUNCTION public.iasglt005_validate_payment_line(p_workspace_id uuid, p_account_code text, p_analytic_code text, p_line_no integer)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_account public.chart_of_accounts%rowtype;
        v_analytic public.chart_of_accounts%rowtype;
        v_flag text; v_type text;
begin
 select * into v_account from public.chart_of_accounts
 where workspace_id=p_workspace_id and account_code=btrim(coalesce(p_account_code,''));
 if not found or v_account.is_active is not true then
  raise exception 'PAYMENT_LINE_ACCOUNT_INVALID: السطر % — الحساب غير موجود أو غير نشط',p_line_no;
 end if;
 v_type:=lower(btrim(coalesce(v_account.account_type,'')));
 if v_type in ('تحليلي','analytic','analytical')
    or coalesce(v_account.source_data->>'is_analytic',v_account.source_data->>'isAnalytic','false') in ('true','1','yes') then
  raise exception 'PAYMENT_GENERAL_ACCOUNT_REQUIRED: السطر % — اختر حساباً عاماً/فئوياً',p_line_no;
 end if;
 v_flag:=lower(btrim(coalesce(v_account.source_data->>'requires_analysis',v_account.source_data->>'requiresAnalysis','')));
 if nullif(btrim(coalesce(p_analytic_code,'')),'') is null then
  raise exception 'PAYMENT_ANALYTIC_REQUIRED: يجب تحديد الحساب التحليلي في السطر % — الحساب %',p_line_no,p_account_code;
 end if;
 select * into v_analytic from public.chart_of_accounts
 where workspace_id=p_workspace_id and account_code=btrim(p_analytic_code)
  and parent_code=btrim(p_account_code) and is_active is true and is_postable is true;
 if not found then
  raise exception 'PAYMENT_ANALYTIC_NOT_CHILD: السطر % — الحساب التحليلي لا يتبع الحساب العام مباشرة',p_line_no;
 end if;
 return v_analytic.account_name;
end
$function$


CREATE OR REPLACE FUNCTION public.iasglt005_payment_lines_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 new.account_name:=public.iasglt005_validate_payment_line(
  new.workspace_id,new.account_code,new.analytic_account,new.line_no);
 return new;
end
$function$


CREATE OR REPLACE FUNCTION public.iasglt005_enforce_contiguous_payment_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_last bigint; v_max bigint; v_expected bigint;
begin
 perform pg_advisory_xact_lock(hashtextextended(
  new.workspace_id::text||':'||new.branch_id::text||':'||new.fiscal_year,0));
 insert into public.iasglt005_payment_sequences(workspace_id,branch_id,fiscal_year,last_number)
 values(new.workspace_id,new.branch_id,new.fiscal_year,0)
 on conflict(workspace_id,branch_id,fiscal_year) do nothing;
 select last_number into v_last from public.iasglt005_payment_sequences
 where workspace_id=new.workspace_id and branch_id=new.branch_id and fiscal_year=new.fiscal_year for update;
 select coalesce(max(payment_no::bigint),0) into v_max from public.iasglt005_payments
 where workspace_id=new.workspace_id and branch_id=new.branch_id and fiscal_year=new.fiscal_year
  and payment_no ~ '^[0-9]+$';
 v_expected:=greatest(coalesce(v_last,0),v_max)+1;
 if new.payment_no !~ '^[0-9]+$' or new.payment_no::bigint<>v_expected then
  raise exception 'PAYMENT_SEQUENCE_GAP: expected %, received %',v_expected,new.payment_no using errcode='23514';
 end if;
 update public.iasglt005_payment_sequences set last_number=v_expected,updated_at=clock_timestamp()
 where workspace_id=new.workspace_id and branch_id=new.branch_id and fiscal_year=new.fiscal_year;
 return new;
end
$function$


CREATE OR REPLACE FUNCTION public.iasglt005_next_payment_no(p_workspace_id uuid, p_branch_id uuid, p_fiscal_year text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_user uuid:=auth.uid();v_max bigint;v_last bigint;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if p_workspace_id is null or p_branch_id is null or nullif(btrim(p_fiscal_year),'') is null then
  raise exception 'WORKSPACE_BRANCH_YEAR_REQUIRED';
 end if;
 if not exists(select 1 from public.erp_user_access a where a.user_id=v_user
  and a.workspace_id=p_workspace_id and a.is_active is distinct from false
  and (a.branch_id is null or a.branch_id=p_branch_id))
  and not private.erp_is_platform_owner() then
  raise exception 'PAYMENT_SCOPE_DENIED' using errcode='42501';
 end if;
 if not exists(select 1 from public.erp_branches b where b.id=p_branch_id
  and b.workspace_id=p_workspace_id and b.is_active) then raise exception 'BRANCH_SCOPE_INVALID'; end if;
 if not private.iasglt005_can(p_workspace_id,p_branch_id,'create') then
  raise exception 'IASGLT005_PERMISSION_DENIED' using errcode='42501';
 end if;
 select coalesce(max(payment_no::bigint),0) into v_max from public.iasglt005_payments
 where workspace_id=p_workspace_id and branch_id=p_branch_id and fiscal_year=p_fiscal_year
  and payment_no ~ '^[0-9]+$';
 select coalesce(max(last_number),0) into v_last from public.iasglt005_payment_sequences
 where workspace_id=p_workspace_id and branch_id=p_branch_id and fiscal_year=p_fiscal_year;
 return (greatest(coalesce(v_max,0),coalesce(v_last,0))+1)::text;
end
$function$


CREATE OR REPLACE FUNCTION public.iasglt005_payment_action(p_action text, p_payload jsonb DEFAULT '{}'::jsonb, p_lines jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_user uuid:=auth.uid();
 v_action text:=lower(coalesce(p_action,''));
 v_id uuid:=nullif(p_payload->>'id','')::uuid;
 v_workspace uuid:=nullif(p_payload->>'workspace_id','')::uuid;
 v_branch uuid:=nullif(p_payload->>'branch_id','')::uuid;
 v_year text:=nullif(btrim(p_payload->>'fiscal_year'),'');
 v_payment public.iasglt005_payments%rowtype;
 v_settings public.iasglt004_posting_settings%rowtype;
 v_journal_id uuid;v_reversal_id uuid;v_journal_no text;v_cycle integer;
 v_total numeric(18,2);v_count integer;v_commission numeric(18,4);
 v_missing text[]:=array[]::text[];v_cash_account text;
begin
 if v_user is null then raise exception 'AUTH_REQUIRED' using errcode='28000'; end if;
 if v_action not in ('save','delete','print','validate_posting','post','unpost') then raise exception 'INVALID_ACTION'; end if;
 if v_id is not null then
  select * into v_payment from public.iasglt005_payments where id=v_id for update;
  if not found then raise exception 'PAYMENT_NOT_FOUND'; end if;
  v_workspace:=v_payment.workspace_id;v_branch:=v_payment.branch_id;v_year:=v_payment.fiscal_year;
 elsif v_action='save' then
  if v_workspace is null or v_branch is null or v_year is null then raise exception 'WORKSPACE_BRANCH_YEAR_REQUIRED'; end if;
 else raise exception 'PAYMENT_ID_REQUIRED';
 end if;
 if not exists(select 1 from public.erp_user_access a where a.user_id=v_user
  and a.workspace_id=v_workspace and a.is_active is distinct from false
  and (a.branch_id is null or a.branch_id=v_branch))
  and not private.erp_is_platform_owner() then
  raise exception 'PAYMENT_SCOPE_DENIED' using errcode='42501';
 end if;
 if not exists(select 1 from public.erp_branches b where b.id=v_branch
  and b.workspace_id=v_workspace and b.is_active) then raise exception 'BRANCH_SCOPE_INVALID'; end if;
 if not private.iasglt005_can(v_workspace,v_branch,
  case when v_action='save' and v_id is null then 'create'
       when v_action='save' then 'edit'
       when v_action='validate_posting' then 'post' else v_action end) then
  raise exception 'IASGLT005_PERMISSION_DENIED' using errcode='42501';
 end if;

 if v_action='save' then
  if v_payment.id is not null and btrim(coalesce(p_payload->>'payment_no',''))<>v_payment.payment_no then
   raise exception 'PAYMENT_NUMBER_IMMUTABLE: لا يمكن تغيير رقم سند صرف محفوظ.';
  end if;
  if v_payment.id is not null and v_payment.status<>'draft' then raise exception 'ONLY_DRAFT_PAYMENTS_EDITABLE'; end if;
  if v_payment.id is not null and v_payment.workspace_id<>v_workspace then raise exception 'PAYMENT_SCOPE_MISMATCH'; end if;
  if nullif(btrim(p_payload->>'payment_no'),'') is null
    or nullif(p_payload->>'payment_date','') is null
    or coalesce((p_payload->>'amount')::numeric,0)<=0 then raise exception 'PAYMENT_REQUIRED_FIELDS'; end if;
  if jsonb_typeof(p_lines)<>'array' then raise exception 'INVALID_PAYMENT_LINES'; end if;
  select coalesce(sum(coalesce((x->>'debit')::numeric,0)),0),count(*) into v_total,v_count
  from jsonb_array_elements(p_lines) x;
  if v_count=0 or exists(select 1 from jsonb_array_elements(p_lines) x
   where coalesce((x->>'debit')::numeric,0)<=0 or nullif(btrim(x->>'account_code'),'') is null) then
   raise exception 'PAYMENT_LINES_INVALID';
  end if;
  if abs(v_total-(p_payload->>'amount')::numeric)>0.001 then raise exception 'PAYMENT_LINES_NOT_BALANCED'; end if;
  if exists(select 1 from jsonb_array_elements(p_lines) x
   left join public.chart_of_accounts a on a.workspace_id=v_workspace and a.account_code=x->>'account_code'
   where a.account_code is null or not a.is_active) then raise exception 'PAYMENT_INVALID_OR_NONPOSTABLE_ACCOUNT'; end if;
  if v_id is null then
   insert into public.iasglt005_payments(workspace_id,branch_id,fiscal_year,payment_no,payment_date,
    amount,voucher_type,payment_method,header_data,created_by,updated_by)
   values(v_workspace,v_branch,v_year,btrim(p_payload->>'payment_no'),(p_payload->>'payment_date')::date,
    (p_payload->>'amount')::numeric,nullif(p_payload->>'voucher_type',''),
    coalesce(nullif(p_payload->>'payment_method',''),'cash'),coalesce(p_payload->'header_data','{}'::jsonb),v_user,v_user)
   returning * into v_payment;
   v_id:=v_payment.id;
  else
   update public.iasglt005_payments set payment_no=btrim(p_payload->>'payment_no'),
    payment_date=(p_payload->>'payment_date')::date,amount=(p_payload->>'amount')::numeric,
    voucher_type=nullif(p_payload->>'voucher_type',''),
    payment_method=coalesce(nullif(p_payload->>'payment_method',''),'cash'),
    header_data=coalesce(p_payload->'header_data','{}'::jsonb),
    edit_count=edit_count+1,updated_by=v_user,updated_at=clock_timestamp()
   where id=v_id returning * into v_payment;
   delete from public.iasglt005_payment_lines where payment_id=v_id;
  end if;
  insert into public.iasglt005_payment_lines(payment_id,workspace_id,branch_id,fiscal_year,line_no,
   account_code,account_name,analytic_account,memo,debit,cost_center_code)
  select v_id,v_workspace,v_branch,v_year,(x->>'line_no')::int,x->>'account_code',
   nullif(x->>'account_name',''),nullif(x->>'analytic_account',''),nullif(x->>'memo',''),
   (x->>'debit')::numeric,nullif(x->>'cost_center_code','')
  from jsonb_array_elements(p_lines) x;
  insert into public.erp_audit_log(actor_id,action,details,workspace_id,branch_id,screen_key,operation_type,after_data)
  values(v_user,case when v_payment.created_by=v_user and v_payment.edit_count=0
    then 'iasglt005_payment_saved' else 'iasglt005_payment_updated' end,
   jsonb_build_object('payment_id',v_id,'payment_no',v_payment.payment_no),
   v_workspace,v_branch,'IASGLT005','save',jsonb_build_object('header',p_payload,'lines',p_lines));
  return jsonb_build_object('success',true,'id',v_id,'status','draft','edit_count',v_payment.edit_count);

 elsif v_action='delete' then
  if v_payment.status<>'draft' then raise exception 'ONLY_DRAFT_PAYMENTS_DELETABLE'; end if;
  delete from public.iasglt005_payments where id=v_id;
  insert into public.erp_audit_log(actor_id,action,details,workspace_id,branch_id,screen_key,operation_type,before_data)
  values(v_user,'iasglt005_payment_deleted',jsonb_build_object('payment_id',v_id,'payment_no',v_payment.payment_no),
   v_workspace,v_branch,'IASGLT005','delete',to_jsonb(v_payment));
  return jsonb_build_object('success',true,'status','deleted');

 elsif v_action='print' then
  update public.iasglt005_payments set print_count=print_count+1,last_printed_at=clock_timestamp()
   where id=v_id returning * into v_payment;
  insert into public.erp_audit_log(actor_id,action,details,workspace_id,branch_id,screen_key,operation_type,after_data)
  values(v_user,'iasglt005_payment_printed',jsonb_build_object('payment_id',v_id,'payment_no',v_payment.payment_no),
   v_workspace,v_branch,'IASGLT005','print',jsonb_build_object('print_count',v_payment.print_count));
  return jsonb_build_object('success',true,'print_count',v_payment.print_count);

 elsif v_action in ('validate_posting','post') then
  if v_payment.status<>'draft' then
   if v_action='post' then raise exception 'PAYMENT_ALREADY_POSTED'; end if;
   return jsonb_build_object('success',true,'ready',false,'message','السند ليس مسودة.','missing',jsonb_build_array('حالة السند يجب أن تكون مسودة'));
  end if;
  perform public.iasglt005_validate_payment_line(v_workspace,l.account_code,l.analytic_account,l.line_no)
  from public.iasglt005_payment_lines l where l.payment_id=v_id and l.workspace_id=v_workspace
   and l.branch_id=v_branch and l.fiscal_year=v_year order by l.line_no;
  select * into v_settings from public.iasglt004_posting_settings s
  where s.workspace_id=v_workspace and s.branch_id=v_branch
   and s.cashbox_code=nullif(btrim(v_payment.header_data->>'cashbox_no'),'')
   and s.is_active is true
   and s.voucher_type in (coalesce(nullif(v_payment.voucher_type,''),'*'),'*')
  order by (s.voucher_type=coalesce(nullif(v_payment.voucher_type,''),'*')) desc limit 1;
  if not found then
   v_missing:=array_append(v_missing,'إعداد ترحيل نشط مطابق للمؤسسة والفرع ورقم الصندوق ونوع السند');
  else
   v_cash_account:=v_settings.cash_account_code;
   if not exists(select 1 from public.chart_of_accounts a where a.workspace_id=v_workspace
    and a.account_code=v_cash_account and a.is_active and a.is_postable) then
    v_missing:=array_append(v_missing,'حساب صندوق/بنك نشط وتحليلي وقابل للترحيل');
   end if;
   if v_settings.offset_account_code is not null and not exists(select 1 from public.chart_of_accounts a
    where a.workspace_id=v_workspace and a.account_code=v_settings.offset_account_code and a.is_active and a.is_postable) then
    v_missing:=array_append(v_missing,'الحساب المقابل المحدد في إعدادات الترحيل غير نشط أو غير تحليلي');
   end if;
  end if;
  select coalesce(sum(l.debit),0),count(*) into v_total,v_count from public.iasglt005_payment_lines l
  where l.payment_id=v_id and l.workspace_id=v_workspace and l.branch_id=v_branch and l.fiscal_year=v_year;
  if v_count=0 or abs(v_total-v_payment.amount)>0.001 then
   v_missing:=array_append(v_missing,'تفاصيل مدينة متوازنة مع إجمالي سند الصرف');
  end if;
  if exists(select 1 from public.iasglt005_payment_lines l
   left join public.chart_of_accounts a on a.workspace_id=v_workspace
    and a.account_code=coalesce(nullif(l.analytic_account,''),l.account_code)
   where l.payment_id=v_id and (a.account_code is null or not a.is_active or not a.is_postable or l.debit<=0)) then
   v_missing:=array_append(v_missing,'كل حسابات تفاصيل السند يجب أن تكون نشطة وتحليلية وقابلة للترحيل');
  end if;
  v_commission:=coalesce(nullif(v_payment.header_data->>'commission','')::numeric,0);
  if v_commission<>0 then
   if v_settings.fee_account_code is null or not exists(select 1 from public.chart_of_accounts a
    where a.workspace_id=v_workspace and a.account_code=v_settings.fee_account_code and a.is_active and a.is_postable) then
    v_missing:=array_append(v_missing,'حساب رسوم نشط وتحليلي للعمولة');
   end if;
   v_missing:=array_append(v_missing,'تحديد قاعدة احتساب العمولة ومبلغها قبل ترحيلها محاسبياً؛ لم يتم افتراض قيد رسوم');
  end if;
  if cardinality(v_missing)>0 then
   return jsonb_build_object('success',false,'ready',false,'message','تعذر الترحيل: توجد إعدادات أو حسابات أو تفاصيل ناقصة.','missing',v_missing);
  end if;
  if v_action='validate_posting' then
   return jsonb_build_object('success',true,'ready',true,'message','اكتملت فحوص الترحيل ويمكن إنشاء القيد المحاسبي.','settings_id',v_settings.id);
  end if;
  v_cycle:=v_payment.posting_cycle+1;v_journal_id:=gen_random_uuid();
  v_journal_no:='PAY-'||replace(v_id::text,'-','')||'-'||v_cycle::text;
  insert into public.gl_journal_entries(id,workspace_id,journal_no,journal_date,description,source_type,source_id,
   source_cycle,status,total_debit,total_credit,created_by,document_type,reference_no,beneficiary,branch_id)
  values(v_journal_id,v_workspace,v_journal_no,v_payment.payment_date,
   'ترحيل سند صرف رقم '||v_payment.payment_no,'iasglt005_payment',v_id,v_cycle,'posted',
   v_payment.amount,v_payment.amount,v_user,'IASGLT005',v_payment.payment_no,
   nullif(v_payment.header_data->>'reference_name',''),v_branch);
  insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code)
  select v_journal_id,l.line_no,coalesce(nullif(l.analytic_account,''),l.account_code),
   coalesce(l.memo,'تفاصيل سند صرف '||v_payment.payment_no),l.debit,0,l.cost_center_code
  from public.iasglt005_payment_lines l where l.payment_id=v_id order by l.line_no;
  insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code)
  values(v_journal_id,v_count+1,v_cash_account,'الصندوق/البنك — سند صرف '||v_payment.payment_no,
   0,v_payment.amount,nullif(v_payment.header_data->>'cost_center',''));
  update public.iasglt005_payments set status='posted',posting_cycle=v_cycle,journal_entry_id=v_journal_id,
   reversal_journal_entry_id=null,posted_at=clock_timestamp(),posted_by=v_user,
   updated_by=v_user,updated_at=clock_timestamp() where id=v_id;
  insert into public.erp_audit_log(actor_id,action,details,workspace_id,branch_id,screen_key,operation_type,after_data)
  values(v_user,'iasglt005_payment_posted',jsonb_build_object('payment_id',v_id,'journal_id',v_journal_id,'cycle',v_cycle),
   v_workspace,v_branch,'IASGLT005','post',jsonb_build_object('journal_no',v_journal_no,'amount',v_payment.amount));
  return jsonb_build_object('success',true,'ready',true,'status','posted','journal_id',v_journal_id,'posting_cycle',v_cycle);

 elsif v_action='unpost' then
  if v_payment.status<>'posted' or v_payment.journal_entry_id is null then raise exception 'PAYMENT_NOT_POSTED'; end if;
  if nullif(btrim(p_payload->>'reason'),'') is null or length(btrim(p_payload->>'reason'))<5 then
   raise exception 'PAYMENT_UNPOST_REASON_REQUIRED';
  end if;
  select id into v_reversal_id from public.gl_journal_entries
   where workspace_id=v_workspace and source_type='iasglt005_payment_reversal'
    and source_id=v_id and source_cycle=v_payment.posting_cycle;
  if v_reversal_id is not null then raise exception 'PAYMENT_ALREADY_UNPOSTED'; end if;
  v_reversal_id:=gen_random_uuid();
  v_journal_no:='RPAY-'||replace(v_id::text,'-','')||'-'||v_payment.posting_cycle::text;
  insert into public.gl_journal_entries(id,workspace_id,journal_no,journal_date,description,source_type,source_id,
   source_cycle,reversal_of,status,total_debit,total_credit,created_by,document_type,reference_no,branch_id)
  values(v_reversal_id,v_workspace,v_journal_no,v_payment.payment_date,
   'قيد عكسي لسند صرف رقم '||v_payment.payment_no,'iasglt005_payment_reversal',v_id,v_payment.posting_cycle,
   v_payment.journal_entry_id,'posted',v_payment.amount,v_payment.amount,v_user,'IASGLT005',v_payment.payment_no,v_branch);
  insert into public.gl_journal_lines(journal_entry_id,line_no,account_code,description,debit,credit,cost_center_code)
  select v_reversal_id,l.line_no,l.account_code,'عكس: '||coalesce(l.description,''),l.credit,l.debit,l.cost_center_code
  from public.gl_journal_lines l where l.journal_entry_id=v_payment.journal_entry_id order by l.line_no;
  update public.gl_journal_entries set status='reversed' where id=v_payment.journal_entry_id and status='posted';
  if not found then raise exception 'PAYMENT_ORIGINAL_JOURNAL_NOT_POSTED'; end if;
  update public.iasglt005_payments set status='draft',reversal_journal_entry_id=v_reversal_id,
   unposted_at=clock_timestamp(),unposted_by=v_user,unpost_reason=btrim(p_payload->>'reason'),
   updated_by=v_user,updated_at=clock_timestamp() where id=v_id;
  insert into public.erp_audit_log(actor_id,action,details,workspace_id,branch_id,screen_key,operation_type,after_data)
  values(v_user,'iasglt005_payment_unposted',jsonb_build_object('payment_id',v_id,'journal_id',v_payment.journal_entry_id,
   'reversal_id',v_reversal_id,'reason',btrim(p_payload->>'reason')),
   v_workspace,v_branch,'IASGLT005','unpost',jsonb_build_object('status','draft','reversal_journal_id',v_reversal_id));
  return jsonb_build_object('success',true,'status','draft','reversal_journal_id',v_reversal_id,'posting_cycle',v_payment.posting_cycle);
 end if;
end
$function$

create trigger trg_iasglt005_payment_lines_guard before insert or update on public.iasglt005_payment_lines
 for each row execute function public.iasglt005_payment_lines_guard();
create trigger iasglt005_payment_contiguous_number before insert on public.iasglt005_payments
 for each row execute function public.iasglt005_enforce_contiguous_payment_number();
create policy iasglt005_payments_read on public.iasglt005_payments for select to authenticated
 using(private.iasglt005_can(workspace_id,branch_id,'view'));
create policy iasglt005_payment_lines_read on public.iasglt005_payment_lines for select to authenticated
 using(private.iasglt005_can(workspace_id,branch_id,'view'));
revoke all on table public.iasglt005_payments,public.iasglt005_payment_lines,public.iasglt005_payment_sequences from public,anon,authenticated;
grant select on public.iasglt005_payments,public.iasglt005_payment_lines to authenticated;
grant all on public.iasglt005_payments,public.iasglt005_payment_lines,public.iasglt005_payment_sequences to service_role;
grant usage on schema private to authenticated;
revoke all on function private.iasglt005_can(uuid,uuid,text) from public,anon;
grant execute on function private.iasglt005_can(uuid,uuid,text) to authenticated;
revoke all on function public.iasglt005_validate_payment_line(uuid,text,text,integer) from public,anon,authenticated;
revoke all on function public.iasglt005_payment_lines_guard() from public,anon,authenticated;
revoke all on function public.iasglt005_enforce_contiguous_payment_number() from public,anon,authenticated;
revoke all on function public.iasglt005_next_payment_no(uuid,uuid,text) from public,anon;
grant execute on function public.iasglt005_next_payment_no(uuid,uuid,text) to authenticated;
revoke all on function public.iasglt005_payment_action(text,jsonb,jsonb) from public,anon;
grant execute on function public.iasglt005_payment_action(text,jsonb,jsonb) to authenticated;
insert into public.erp_screen_permission_catalog(permission_key,screen_key,screen_name,action_key,is_active)
select 'IASGLT005.'||a,'IASGLT005','سند الصرف',a,true
from unnest(array['view','create','edit','delete','print','post','unpost','export']) a
on conflict(permission_key) do update set screen_key=excluded.screen_key,screen_name=excluded.screen_name,action_key=excluded.action_key,is_active=true;
