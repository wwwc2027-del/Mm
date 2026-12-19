-- Apply existing row policies by enabling RLS on these exposed public tables.
alter table public.chart_of_accounts enable row level security;
alter table public.erp_audit_log enable row level security;
alter table public.erp_module_data enable row level security;
