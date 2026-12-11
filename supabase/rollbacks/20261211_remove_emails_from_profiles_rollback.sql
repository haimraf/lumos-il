-- דרך חזרה ל-20261211_remove_emails_from_profiles.sql.
-- מחזיר את המיילים ואת שמות המשתמש מהגיבוי, ואת הטריגר לגרסה הקודמת.
-- זה מחזיר גם את החשיפה. להריץ רק אם משהו נשבר.

update public.profiles p
set email = b.email
from lumos_private.profiles_email_backup b
where b.id = p.id and b.email is not null;

update public.profiles p
set username = b.username
from lumos_private.profiles_email_backup b
where b.id = p.id and b.username is not null and p.username is null;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
as $function$
  BEGIN
    INSERT INTO public.profiles (id, full_name, username, house, status)
    VALUES (
      new.id,
      new.raw_user_meta_data->>'full_name',
      new.email,
      'Unsorted',
      'active'
    );
    RETURN new;
  END;
$function$;
alter function public.handle_new_user() reset search_path;
