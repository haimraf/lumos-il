-- Rollback for supabase/migrations/20261211_security_stage1.sql
-- Restores the state of 2026-12-11 before stage 1, including its open access.

begin;

-- 3. house_stats
drop policy if exists "Staff can manage house stats" on public.house_stats;
create policy "Allow trigger updates on house_stats"
  on public.house_stats
  for all
  to public
  using (true)
  with check (true);

-- 2. Profile guard and related functions
drop function if exists public.clear_expired_cooling_secure();

alter function public.handle_forum_post_logic() security invoker;
alter function public.handle_forum_post_logic() reset search_path;
alter function public.handle_news_post_logic() security invoker;
alter function public.handle_news_post_logic() reset search_path;

create or replace function public.guard_profile_sensitive_fields()
returns trigger
language plpgsql
security definer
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
    'year',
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
  if auth.uid() is null
    or public.is_staff_user()
    or current_setting('app.allow_event_point_write', true) = '1'
    or current_user <> session_user
  then
    return new;
  end if;

  foreach v_key in array v_protected_keys loop
    if (v_old -> v_key) is distinct from (v_new -> v_key) then
      raise exception 'Direct update to protected profile field "%" is not allowed.', v_key;
    end if;
  end loop;

  return new;
end;
$$;

-- 1. Admin-only functions
grant execute on function public.reset_house_cup() to public, anon, authenticated;
grant execute on function public.reset_house_cup(uuid) to public, anon, authenticated;
grant execute on function public.distribute_event_rewards() to public, anon, authenticated;
grant execute on function public.distribute_passover_rewards() to public, anon, authenticated;
alter function public.reset_house_cup() reset search_path;

drop function if exists public.admin_reset_house_cup();
drop function if exists public.admin_distribute_event_rewards();

commit;
