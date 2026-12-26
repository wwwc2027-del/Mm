create schema if not exists private;

create table if not exists private.erp_guest_links (
  token_hash text primary key,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  link_expires_at timestamptz not null,
  redeemed_at timestamptz,
  session_expires_at timestamptz,
  constraint erp_guest_link_token_hash_format check (token_hash ~ '^[0-9a-f]{64}$'),
  constraint erp_guest_link_session_window check (
    session_expires_at is null or
    (redeemed_at is not null and session_expires_at = redeemed_at + interval '30 seconds')
  )
);

alter table private.erp_guest_links enable row level security;
revoke all on private.erp_guest_links from public, anon, authenticated;
grant usage on schema private to service_role;
grant all on private.erp_guest_links to service_role;

comment on table private.erp_guest_links is
  'Single-use, owner-issued guest links. Redeemed sessions last exactly 30 seconds and have no ERP data permissions.';
