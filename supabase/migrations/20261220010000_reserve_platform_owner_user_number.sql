-- Reserve the platform owner's numeric identity at the database boundary.
-- The owner UUID remains unset until it is explicitly verified and provisioned.
create or replace function public.erp_guard_reserved_platform_owner_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner_id uuid;
begin
  select pc.owner_user_id
    into v_owner_id
    from public.erp_platform_control pc
   where pc.singleton = true;

  if new.user_no = 900000001 and (v_owner_id is null or new.user_id is distinct from v_owner_id) then
    raise exception 'PLATFORM_OWNER_NUMBER_RESERVED'
      using errcode = '23514';
  end if;

  if v_owner_id is not null and new.user_id = v_owner_id and new.user_no is distinct from 900000001 then
    raise exception 'PLATFORM_OWNER_NUMBER_REQUIRED'
      using errcode = '23514';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_erp_guard_reserved_platform_owner_number on public.erp_user_access;
create trigger trg_erp_guard_reserved_platform_owner_number
before insert or update of user_id, user_no
on public.erp_user_access
for each row
execute function public.erp_guard_reserved_platform_owner_number();

revoke all on function public.erp_guard_reserved_platform_owner_number() from public, anon, authenticated;
