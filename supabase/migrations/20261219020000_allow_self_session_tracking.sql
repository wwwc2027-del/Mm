-- Allow an authenticated user to create and maintain only their own admin-console session record.
-- This is intentionally limited to the isolated system-administration test project.
drop policy if exists sys_sessions_self_insert on public.sys_user_sessions;
create policy sys_sessions_self_insert
on public.sys_user_sessions
for insert
to authenticated
with check (auth_user_id = (select auth.uid()));

drop policy if exists sys_sessions_self_update on public.sys_user_sessions;
create policy sys_sessions_self_update
on public.sys_user_sessions
for update
to authenticated
using (auth_user_id = (select auth.uid()))
with check (auth_user_id = (select auth.uid()));
