-- נועל שתי פונקציות ניהול שהיו פתוחות לכל קורא, כולל אורחים לא מחוברים.
-- עד עכשיו כל מי שהחזיק במפתח הציבורי יכל להוסיף נקודות וגליונים לכל משתמש
-- או למחוק כל תגובה. מעכשיו רק צוות (is_staff_user) יכול להפעיל אותן.

create or replace function public.admin_add_reward(
  target_user_id uuid,
  points_to_add integer,
  galleons_to_add integer
)
returns void
language plpgsql
security definer
set search_path = public
as $function$
begin
  if not public.is_staff_user() then
    raise exception 'Only staff can grant rewards.' using errcode = '42501';
  end if;

  update public.profiles
  set
    points_contributed = coalesce(points_contributed, 0) + coalesce(points_to_add, 0),
    galleons = coalesce(galleons, 0) + coalesce(galleons_to_add, 0)
  where id = target_user_id;
end;
$function$;

create or replace function public.admin_delete_comment(comment_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $function$
begin
  if not public.is_staff_user() then
    raise exception 'Only staff can delete comments.' using errcode = '42501';
  end if;

  delete from public.comments where id = comment_id;
end;
$function$;

revoke execute on function public.admin_add_reward(uuid, integer, integer) from public, anon;
revoke execute on function public.admin_delete_comment(uuid) from public, anon;
grant execute on function public.admin_add_reward(uuid, integer, integer) to authenticated;
grant execute on function public.admin_delete_comment(uuid) to authenticated;
