-- Rollback for supabase/migrations/20261211_security_stage2.sql
-- Restores the state after stage 1, including the open access stage 2 closed.

begin;

-- 7. Table policies
create policy "Allow authenticated insert for threads" on public.threads
  for insert to authenticated with check (true);
create policy "Allow authenticated insert for forum_posts" on public.forum_posts
  for insert to authenticated with check (true);
create policy "Allow authenticated users to insert posts" on public.forum_posts
  for insert to authenticated with check (auth.uid() = user_id);
create policy "Allow auth insert" on public.chapter_comments
  for insert to authenticated with check (true);
create policy "Allow authenticated users to insert comments" on public.chapter_comments
  for insert to authenticated with check (true);
create policy "insert notifications" on public.notifications
  for insert to public with check (true);
create policy "users can insert notifications" on public.notifications
  for insert to authenticated with check (true);
create policy "Allow trigger access on reward_logs" on public.reward_logs
  for all to public using (true) with check (true);
create policy "users see duel moves" on public.duel_moves
  for all to authenticated using (true);

-- 6. Profile guard as after stage 1 (without inventory)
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
    'role', 'status', 'group_id', 'duel_badge', 'event_points', 'passover_points',
    'points_contributed', 'daily_points_earned', 'last_point_at', 'is_ghost',
    'ban_reason', 'ban_expires_at', 'house', 'galleons', 'house_changes_count',
    'learned_spells', 'wand_type', 'magic_traits', 'found_lost_card',
    'last_trivia_date', 'owl_passed', 'owl_passed_at', 'newt_passed', 'newt_passed_at'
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

-- 5. Unused reward function
grant execute on function public.complete_quiz_reward(uuid, uuid, integer, integer, integer) to public, anon, authenticated;

-- 4. Polls
create or replace function public.increment_vote(p_option_id uuid)
returns void
language plpgsql
security definer
as $$
BEGIN
  UPDATE poll_options
  SET votes_count = COALESCE(votes_count, 0) + 1
  WHERE id = p_option_id;
END;
$$;
alter function public.increment_vote(uuid) reset search_path;

-- 3. Ghost
create or replace function public.sync_profile_fingerprint_secure(p_fingerprint text, p_is_ghost boolean default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  update public.profiles
  set fingerprint = nullif(btrim(coalesce(p_fingerprint, '')), ''),
      is_ghost = coalesce(p_is_ghost, is_ghost)
  where id = v_user_id;

  return jsonb_build_object('success', true);
end;
$$;

-- 2. Wands
create or replace function public.purchase_wand_secure(p_wand_type text, p_cost integer default 15)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_galleons integer;
  v_existing_wand text;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if nullif(btrim(coalesce(p_wand_type, '')), '') is null then
    raise exception 'Wand type is required';
  end if;

  select coalesce(galleons, 0), nullif(btrim(coalesce(wand_type, '')), '')
    into v_galleons, v_existing_wand
  from public.profiles
  where id = v_user_id;

  if v_existing_wand is not null then
    raise exception 'כבר יש לך שרביט רשום בפרופיל.';
  end if;

  if v_galleons < greatest(coalesce(p_cost, 15), 0) then
    raise exception 'חסרים גליאונים לרכישת השרביט.';
  end if;

  update public.profiles
  set wand_type = btrim(p_wand_type),
      galleons = coalesce(galleons, 0) - greatest(coalesce(p_cost, 15), 0)
  where id = v_user_id;

  return jsonb_build_object('success', true);
end;
$$;

-- 1. Shop
create or replace function public.purchase_item_secure(p_item_id uuid, p_price integer, p_new_inventory jsonb)
returns void
language plpgsql
security definer
as $$
BEGIN
  IF (SELECT galleons FROM profiles WHERE id = auth.uid()) < p_price THEN
    RAISE EXCEPTION 'אין לך מספיק גליאונים בקופת גרינגוטס!';
  END IF;

  UPDATE profiles
  SET
    galleons = galleons - p_price,
    inventory = p_new_inventory
  WHERE id = auth.uid();
END;
$$;
alter function public.purchase_item_secure(uuid, integer, jsonb) reset search_path;

commit;
