-- Only the platform owner may create or promote administrator accounts.
-- Company admins may create ordinary users and manage their permitted user records.
begin;

create or replace function private.erp_guard_user_access_role()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  v_owner_id uuid;
  v_actor_role text;
  v_workspace_id uuid;
begin
  select owner_user_id into v_owner_id
  from public.erp_platform_control
  where singleton = true;

  if auth.role() = 'service_role' then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if auth.uid() = v_owner_id then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op = 'DELETE' then
    v_workspace_id := old.workspace_id;
  else
    v_workspace_id := new.workspace_id;
  end if;

  select a.role into v_actor_role
  from public.erp_user_access a
  where a.user_id = auth.uid()
    and a.workspace_id = v_workspace_id;

  if v_actor_role is distinct from 'admin' then
    raise exception 'ADMIN_REQUIRED' using errcode = '42501';
  end if;

  if tg_op = 'INSERT' then
    if new.user_id = v_owner_id then
      raise exception 'OWNER_ACCOUNT_PROTECTED' using errcode = '42501';
    end if;
    if new.role = 'admin' then
      raise exception 'ONLY_PLATFORM_OWNER_CAN_CREATE_ADMINS' using errcode = '42501';
    end if;
    return new;
  elsif tg_op = 'UPDATE' then
    if old.user_id = v_owner_id or new.user_id = v_owner_id then
      raise exception 'OWNER_ACCOUNT_PROTECTED' using errcode = '42501';
    end if;
    if old.role = 'admin' then
      raise exception 'ONLY_OWNER_CAN_MODIFY_ADMIN_USERS' using errcode = '42501';
    end if;
    if new.role = 'admin' then
      raise exception 'ONLY_PLATFORM_OWNER_CAN_CREATE_ADMINS' using errcode = '42501';
    end if;
    if old.user_id is distinct from new.user_id
       or old.workspace_id is distinct from new.workspace_id then
      raise exception 'ADMIN_CANNOT_CHANGE_USER_IDENTITY' using errcode = '42501';
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if old.user_id = v_owner_id or old.role = 'admin' then
      raise exception 'ONLY_OWNER_CAN_DELETE_ADMIN_USERS' using errcode = '42501';
    end if;
    return old;
  end if;

  return null;
end;
$$;

commit;
