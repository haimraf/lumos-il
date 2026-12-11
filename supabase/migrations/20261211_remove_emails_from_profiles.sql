-- מסיר את כתובות המייל של המשתמשים מטבלת profiles, שכל אחד יכול לקרוא.
-- שני מקומות החזיקו את המייל:
--   1. profiles.email: עותק ישן (מאז מרץ 2026 שום קוד לא כותב אליו). המקור נשאר ב-auth.users.
--   2. profiles.username: הטריגר handle_new_user שם שם את new.email. האתר מציג username
--      כגיבוי כשאין full_name, כך שאצל מי שאין לו שם מלא המייל הופיע על המסך.
-- לפני הניקוי שומרים גיבוי בסכמה פרטית שלא נגישה דרך ה-API, כדי שתהיה דרך חזרה.

create schema if not exists lumos_private;
revoke all on schema lumos_private from public, anon, authenticated;

create table if not exists lumos_private.profiles_email_backup (
  id uuid primary key,
  email text,
  username text,
  backed_up_at timestamptz not null default now()
);
revoke all on lumos_private.profiles_email_backup from public, anon, authenticated;

insert into lumos_private.profiles_email_backup (id, email, username)
select p.id, p.email, p.username
from public.profiles p
where p.email is not null or p.username like '%@%'
on conflict (id) do nothing;

update public.profiles set email = null where email is not null;

update public.profiles p
set username = null
from auth.users u
where u.id = p.id
  and p.username is not null
  and lower(p.username) = lower(u.email);

-- משתמשים חדשים: לא מעתיקים יותר את המייל לפרופיל.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
begin
  insert into public.profiles (id, full_name, house, status)
  values (
    new.id,
    new.raw_user_meta_data->>'full_name',
    'Unsorted',
    'active'
  );
  return new;
end;
$function$;
