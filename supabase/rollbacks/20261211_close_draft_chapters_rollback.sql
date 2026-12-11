-- דרך חזרה ל-20261211_close_draft_chapters.sql.
-- מחזיר את המדיניות הפתוחה כפי שהייתה ב-11.12.2026. זה פותח מחדש את הגישה לטיוטות לכולם.
-- להריץ רק אם הסגירה שברה קריאה של פרק שפורסם.

create policy "Anyone can view chapters"
  on public.chapters
  for select
  to public
  using (true);
