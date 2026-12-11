-- Security stage 1 (2026-12-11)
-- 1. Admin-only functions were callable by anyone, even without signing in.
--    New wrappers check for staff; the originals are closed to anon/authenticated.
-- 2. guard_profile_sensitive_fields was skipped for every API request
--    (current_user <> session_user is always true behind PostgREST).
--    It now runs as the caller and skips only for server-side code.
-- 3. house_stats was writable by anyone. Writes are now staff-only.
-- Rollback: supabase/rollbacks/20261211_security_stage1_rollback.sql

begin;

-- 1. Admin-only functions ---------------------------------------------------

create or replace function public.admin_reset_house_cup()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff_user() then
    raise exception 'הפעולה זמינה לצוות בלבד.' using errcode = '42501';
  end if;
  perform public.reset_house_cup();
end;
$$;

create or replace function public.admin_distribute_event_rewards()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_staff_user() then
    raise exception 'הפעולה זמינה לצוות בלבד.' using errcode = '42501';
  end if;
  perform public.distribute_event_rewards();
end;
$$;

revoke execute on function public.admin_reset_house_cup() from public, anon;
revoke execute on function public.admin_distribute_event_rewards() from public, anon;
grant execute on function public.admin_reset_house_cup() to authenticated;
grant execute on function public.admin_distribute_event_rewards() to authenticated;

alter function public.reset_house_cup() set search_path = public;

revoke execute on function public.reset_house_cup() from public, anon, authenticated;
revoke execute on function public.reset_house_cup(uuid) from public, anon, authenticated;
revoke execute on function public.distribute_event_rewards() from public, anon, authenticated;
revoke execute on function public.distribute_passover_rewards() from public, anon, authenticated;

-- 2. Profile guard ----------------------------------------------------------
-- Server-side code (security definer functions, triggers running as their
-- owner, service role) runs as a role other than anon/authenticated.
-- 'year' is left out: the auto_update_year trigger recomputes it on every
-- update, before this guard runs, so a user cannot choose it anyway.

create or replace function public.guard_profile_sensitive_fields()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_old jsonb := to_jsonb(old);
  v_new jsonb := to_jsonb(new);
  v_key text;
  v_protected_keys text[] := array[
    'role',
    'status',
    'group_id',
    'duel_badge',
    'event_points',
    'passover_points',
    'points_contributed',
    'daily_points_earned',
    'last_point_at',
    'is_ghost',
    'ban_reason',
    'ban_expires_at',
    'house',
    'galleons',
    'house_changes_count',
    'learned_spells',
    'wand_type',
    'magic_traits',
    'found_lost_card',
    'last_trivia_date',
    'owl_passed',
    'owl_passed_at',
    'newt_passed',
    'newt_passed_at'
  ];
begin
  if current_user not in ('anon', 'authenticated')
    or public.is_staff_user()
    or current_setting('app.allow_event_point_write', true) = '1'
  then
    return new;
  end if;

  foreach v_key in array v_protected_keys loop
    if (v_old -> v_key) is distinct from (v_new -> v_key) then
      raise exception 'Direct update to protected profile field "%" is not allowed.', v_key
        using errcode = '42501';
    end if;
  end loop;

  return new;
end;
$$;

-- Reward triggers that ran as the posting user now run as their owner,
-- so the guard lets their point updates through.
alter function public.handle_forum_post_logic() security definer;
alter function public.handle_forum_post_logic() set search_path = public;
alter function public.handle_news_post_logic() security definer;
alter function public.handle_news_post_logic() set search_path = public;

-- The site cleared an expired "cooling" status straight from the browser.
create or replace function public.clear_expired_cooling_secure()
returns setof public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  return query
  update public.profiles
  set status = 'active',
      ban_reason = null,
      ban_expires_at = null
  where id = v_user_id
    and status = 'cooling'
    and ban_expires_at is not null
    and ban_expires_at <= now()
  returning *;
end;
$$;

revoke execute on function public.clear_expired_cooling_secure() from public, anon;
grant execute on function public.clear_expired_cooling_secure() to authenticated;

-- 3. house_stats ------------------------------------------------------------

drop policy if exists "Allow trigger updates on house_stats" on public.house_stats;

create policy "Staff can manage house stats"
  on public.house_stats
  for all
  to authenticated
  using (public.is_staff_user())
  with check (public.is_staff_user());

commit;
