-- IASADM005: grant authenticated users SELECT on RLS-protected permission read tables.
-- Row visibility remains controlled by the existing policies; no write grant is added.
grant select on table public.erp_screen_permission_catalog to authenticated;
grant select on table public.erp_user_screen_permissions to authenticated;
