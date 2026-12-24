create table if not exists public.erp_user_launch_links (
  id uuid primary key default gen_random_uuid(),
  token_hash text not null unique,
  user_no bigint not null,
  login_email text not null,
  created_by uuid not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  claimed_at timestamptz,
  revoked_at timestamptz
);
alter table public.erp_user_launch_links enable row level security;
revoke all on public.erp_user_launch_links from anon, authenticated;
grant all on public.erp_user_launch_links to service_role;
create index if not exists erp_user_launch_links_expiry_idx on public.erp_user_launch_links(expires_at);
