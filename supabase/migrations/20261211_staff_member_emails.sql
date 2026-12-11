-- Staff-only access to member emails (2026-12-11)
-- profiles.email was cleared on 2026-12-11 (20261211_remove_emails_from_profiles.sql).
-- Staff screens and the broadcast tool read emails from auth.users through this
-- function, which checks for staff inside the database.
-- Rollback: supabase/rollbacks/20261211_staff_member_emails_rollback.sql

begin;

create or replace function public.admin_list_member_emails()
returns table (user_id uuid, email text)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if not public.is_staff_user() then
    raise exception 'הפעולה זמינה לצוות בלבד.' using errcode = '42501';
  end if;

  return query
  select u.id, u.email::text
  from auth.users u
  where u.email is not null;
end;
$$;

revoke execute on function public.admin_list_member_emails() from public, anon;
grant execute on function public.admin_list_member_emails() to authenticated;

commit;
