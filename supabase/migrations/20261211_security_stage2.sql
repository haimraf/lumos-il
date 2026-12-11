-- Security stage 2 (2026-12-11)
-- 1. Shop: the price and the new inventory came from the browser. The server
--    now reads the item from shop_items and builds the inventory entry itself.
-- 2. Wands: the cost came from the browser (0 = free). Minimum is now 15.
-- 3. Ghost: a member could clear their own is_ghost flag at sign-in.
-- 4. Polls: increment_vote added +1 for anyone, any number of times. It now
--    recounts the real votes in poll_votes (one per member per poll).
-- 5. complete_quiz_reward: unused by the site, let anyone grant themselves
--    galleons. Closed.
-- 6. Profile guard: inventory is now protected too (only the shop changes it).
-- 7. Table policies that let anyone insert as someone else, or edit anything:
--    threads, forum_posts, chapter_comments, notifications, reward_logs, duel_moves.
-- Rollback: supabase/rollbacks/20261211_security_stage2_rollback.sql

begin;

-- 1. Shop ------------------------------------------------------------------
create or replace function public.purchase_item_secure(p_item_id uuid, p_price integer, p_new_inventory jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_item record;
  v_galleons integer;
  v_year integer;
  v_inventory jsonb;
  v_items jsonb;
  v_price integer;
begin
  -- p_price and p_new_inventory are kept for compatibility and ignored.
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select id, name, rarity, image_url, stats_boost, category, price, min_year, is_one_time,
         coalesce(is_available, true) as is_available
    into v_item
  from public.shop_items
  where id = p_item_id;

  if not found or not v_item.is_available then
    raise exception 'החפץ לא זמין לרכישה.';
  end if;

  select coalesce(galleons, 0), coalesce(year, 1), inventory
    into v_galleons, v_year, v_inventory
  from public.profiles
  where id = v_user_id
  for update;

  if jsonb_typeof(v_inventory) is distinct from 'object' then
    v_inventory := jsonb_build_object(
      'items', case when jsonb_typeof(v_inventory) = 'array' then v_inventory else '[]'::jsonb end,
      'equipped_pet', null
    );
  end if;
  v_items := case when jsonb_typeof(v_inventory -> 'items') = 'array' then v_inventory -> 'items' else '[]'::jsonb end;

  if v_year < coalesce(v_item.min_year, 1) then
    raise exception 'החפץ דורש שנת לימוד % ומעלה.', v_item.min_year;
  end if;

  if coalesce(v_item.is_one_time, false)
    and exists (select 1 from jsonb_array_elements(v_items) e where e ->> 'id' = v_item.id::text)
  then
    raise exception 'חפץ זה ניתן לרכישה פעם אחת בלבד.';
  end if;

  v_price := greatest(coalesce(v_item.price, 0), 0);
  if v_galleons < v_price then
    raise exception 'אין לך מספיק גליאונים בקופת גרינגוטס!';
  end if;

  update public.profiles
  set galleons = coalesce(galleons, 0) - v_price,
      inventory = jsonb_set(
        v_inventory,
        '{items}',
        v_items || jsonb_build_array(jsonb_build_object(
          'id', v_item.id,
          'name', v_item.name,
          'rarity', v_item.rarity,
          'image_url', v_item.image_url,
          'boosts', v_item.stats_boost,
          'equipped', false,
          'category', v_item.category
        )),
        true
      )
  where id = v_user_id;
end;
$$;

-- 2. Wands -----------------------------------------------------------------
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
  v_cost integer := greatest(coalesce(p_cost, 15), 15);
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  if nullif(btrim(coalesce(p_wand_type, '')), '') is null then
    raise exception 'Wand type is required';
  end if;

  if char_length(p_wand_type) > 300 then
    raise exception 'Wand type is too long';
  end if;

  select coalesce(galleons, 0), nullif(btrim(coalesce(wand_type, '')), '')
    into v_galleons, v_existing_wand
  from public.profiles
  where id = v_user_id;

  if v_existing_wand is not null then
    raise exception 'כבר יש לך שרביט רשום בפרופיל.';
  end if;

  if v_galleons < v_cost then
    raise exception 'חסרים גליאונים לרכישת השרביט.';
  end if;

  update public.profiles
  set wand_type = btrim(p_wand_type),
      galleons = coalesce(galleons, 0) - v_cost
  where id = v_user_id;

  return jsonb_build_object('success', true);
end;
$$;

-- 3. Ghost -----------------------------------------------------------------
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

  -- A member can be marked as a ghost here, never unmarked. Only staff clear it.
  update public.profiles
  set fingerprint = nullif(btrim(coalesce(p_fingerprint, '')), ''),
      is_ghost = coalesce(is_ghost, false) or coalesce(p_is_ghost, false)
  where id = v_user_id;

  return jsonb_build_object('success', true);
end;
$$;

-- 4. Polls -----------------------------------------------------------------
create or replace function public.increment_vote(p_option_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Recount instead of +1, so the number always equals the votes in poll_votes.
  update public.poll_options
  set votes_count = (select count(*) from public.poll_votes v where v.option_id = p_option_id)
  where id = p_option_id;
end;
$$;

-- 5. Unused reward function --------------------------------------------------
revoke execute on function public.complete_quiz_reward(uuid, uuid, integer, integer, integer) from public, anon, authenticated;

-- 6. Profile guard: add inventory ------------------------------------------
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
    'newt_passed_at',
    'inventory'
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

-- 7. Table policies ----------------------------------------------------------
-- Each of these let a signed-in member insert a row in someone else's name.
-- A narrower policy on the same table stays in place.
drop policy if exists "Allow authenticated insert for threads" on public.threads;
drop policy if exists "Allow authenticated insert for forum_posts" on public.forum_posts;
drop policy if exists "Allow authenticated users to insert posts" on public.forum_posts;
drop policy if exists "Allow auth insert" on public.chapter_comments;
drop policy if exists "Allow authenticated users to insert comments" on public.chapter_comments;
drop policy if exists "insert notifications" on public.notifications;
drop policy if exists "users can insert notifications" on public.notifications;

-- Let anyone, even a guest, read, change or delete every row.
drop policy if exists "Allow trigger access on reward_logs" on public.reward_logs;
drop policy if exists "users see duel moves" on public.duel_moves;

commit;
