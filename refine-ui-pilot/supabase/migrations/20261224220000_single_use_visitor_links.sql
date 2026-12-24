-- One-time, view-only visitor links. No Auth identity and no ERP data access.
create table if not exists public.erp_visitor_links (
  id uuid primary key default gen_random_uuid(),
  token_hash text not null unique,
  claim_hash text,
  created_at timestamptz not null default now(),
  claimed_at timestamptz,
  expires_at timestamptz not null,
  revoked_at timestamptz
);
alter table public.erp_visitor_links enable row level security;
revoke all on table public.erp_visitor_links from anon, authenticated;
grant all on table public.erp_visitor_links to service_role;
create index if not exists erp_visitor_links_expiry_idx on public.erp_visitor_links(expires_at);
