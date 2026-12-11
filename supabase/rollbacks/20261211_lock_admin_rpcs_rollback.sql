-- דרך חזרה למיגרציה 20261211_lock_admin_rpcs.sql.
-- מחזיר את שתי הפונקציות בדיוק למצב שלפני (כפי שנקרא מבסיס הנתונים ב-11.12.2026).
-- שימו לב: זה פותח מחדש את החור. להריץ רק אם הנעילה שברה משהו בפאנל הניהול.

create or replace function public.admin_add_reward(target_user_id uuid, points_to_add integer, galleons_to_add integer)
returns void
language plpgsql
security definer
as $function$
BEGIN
  UPDATE profiles
  SET
    points_contributed = points_contributed + points_to_add,
    galleons = galleons + galleons_to_add
  WHERE id = target_user_id;
END;
$function$;

create or replace function public.admin_delete_comment(comment_id uuid)
returns void
language plpgsql
security definer
as $function$
BEGIN
  DELETE FROM comments WHERE id = comment_id;
END;
$function$;

alter function public.admin_add_reward(uuid, integer, integer) reset search_path;
alter function public.admin_delete_comment(uuid) reset search_path;

grant execute on function public.admin_add_reward(uuid, integer, integer) to public, anon, authenticated;
grant execute on function public.admin_delete_comment(uuid) to public, anon, authenticated;
