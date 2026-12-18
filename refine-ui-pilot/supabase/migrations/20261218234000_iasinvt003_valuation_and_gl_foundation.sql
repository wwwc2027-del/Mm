-- IASINVT003 inventory valuation and general-ledger foundation.
-- Additive only: existing quantities and documents are preserved.
-- Existing balances remain explicitly unvalued until verified opening costs are entered.

alter table public.stock_balances
  add column if not exists average_unit_cost numeric(18,6),
  add column if not exists inventory_value numeric(18,2),
  add column if not exists valuation_status text not null default 'unvalued',
  add column if not exists valuation_updated_at timestamptz;

alter table public.stock_balances
  add constraint stock_balances_valuation_status_ck
  check (valuation_status in ('unvalued','valued')) not valid;

alter table public.stock_balances
  add constraint stock_balances_valuation_values_ck
  check (
    (valuation_status = 'unvalued' and average_unit_cost is null and inventory_value is null)
    or
    (valuation_status = 'valued' and average_unit_cost is not null
      and average_unit_cost >= 0 and inventory_value is not null and inventory_value >= 0)
  ) not valid;

alter table public.stock_movements
  add column if not exists unit_cost numeric(18,6),
  add column if not exists total_cost numeric(18,2),
  add column if not exists journal_entry_id uuid;

alter table public.stock_issue_orders
  add column if not exists posting_cycle integer not null default 0;

create table if not exists public.inventory_item_account_map (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
  item_code text not null,
  inventory_account_code text not null,
  issue_expense_account_code text not null,
  created_by uuid not null references auth.users(id),
  updated_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint inventory_item_account_map_item_uq unique (workspace_id,item_code),
  constraint inventory_item_account_map_codes_ck check (
    length(btrim(item_code)) > 0
    and length(btrim(inventory_account_code)) > 0
    and length(btrim(issue_expense_account_code)) > 0
  )
);

create table if not exists public.gl_journal_entries (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.erp_workspaces(id) on delete cascade,
  journal_no text not null,
  journal_date date not null,
  description text not null,
  source_type text not null,
  source_id uuid not null,
  source_cycle integer not null default 1,
  reversal_of uuid references public.gl_journal_entries(id),
  status text not null default 'posted' check (status in ('posted','reversed')),
  total_debit numeric(18,2) not null check (total_debit > 0),
  total_credit numeric(18,2) not null check (total_credit > 0),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  constraint gl_journal_entries_balanced_ck check (total_debit = total_credit),
  constraint gl_journal_entries_source_cycle_uq unique (workspace_id,source_type,source_id,source_cycle)
);

create table if not exists public.gl_journal_lines (
  id uuid primary key default gen_random_uuid(),
  journal_entry_id uuid not null references public.gl_journal_entries(id) on delete cascade,
  line_no integer not null check (line_no > 0),
  account_code text not null,
  description text,
  debit numeric(18,2) not null default 0 check (debit >= 0),
  credit numeric(18,2) not null default 0 check (credit >= 0),
  cost_center_code text,
  constraint gl_journal_lines_one_side_ck check (
    (debit > 0 and credit = 0) or (credit > 0 and debit = 0)
  ),
  constraint gl_journal_lines_line_uq unique (journal_entry_id,line_no)
);

alter table public.stock_movements
  add constraint stock_movements_journal_entry_fk
  foreign key (journal_entry_id) references public.gl_journal_entries(id);

create index if not exists inventory_item_account_map_workspace_idx
  on public.inventory_item_account_map(workspace_id,item_code);
create index if not exists gl_journal_entries_workspace_date_idx
  on public.gl_journal_entries(workspace_id,journal_date,journal_no);
create index if not exists gl_journal_lines_account_idx
  on public.gl_journal_lines(account_code,journal_entry_id);

alter table public.inventory_item_account_map enable row level security;
alter table public.gl_journal_entries enable row level security;
alter table public.gl_journal_lines enable row level security;

revoke all on public.inventory_item_account_map from anon, authenticated;
revoke all on public.gl_journal_entries from anon, authenticated;
revoke all on public.gl_journal_lines from anon, authenticated;

grant select on public.inventory_item_account_map to authenticated;
grant select on public.gl_journal_entries to authenticated;
grant select on public.gl_journal_lines to authenticated;

drop policy if exists inventory_item_account_map_read on public.inventory_item_account_map;
create policy inventory_item_account_map_read on public.inventory_item_account_map
  for select to authenticated
  using (private.has_stock_issue_permission(workspace_id,'stock_issue_view'));

drop policy if exists gl_journal_entries_read on public.gl_journal_entries;
create policy gl_journal_entries_read on public.gl_journal_entries
  for select to authenticated
  using (private.has_stock_issue_permission(workspace_id,'stock_issue_view'));

drop policy if exists gl_journal_lines_read on public.gl_journal_lines;
create policy gl_journal_lines_read on public.gl_journal_lines
  for select to authenticated
  using (exists (
    select 1 from public.gl_journal_entries e
    where e.id = journal_entry_id
      and private.has_stock_issue_permission(e.workspace_id,'stock_issue_view')
  ));

comment on table public.inventory_item_account_map is
  'Per-workspace posting accounts for each inventory item; both codes must resolve to postable leaf accounts in the workspace chart.';
comment on table public.gl_journal_entries is
  'Double-entry journal headers, including source-cycle uniqueness and reversal linkage.';
comment on table public.gl_journal_lines is
  'Double-entry journal lines; each line is debit or credit, never both.';
comment on column public.stock_balances.average_unit_cost is
  'Moving weighted-average unit cost per item and warehouse; NULL means opening valuation is not yet verified.';
comment on column public.stock_balances.inventory_value is
  'Verified inventory carrying value for the item and warehouse.';
