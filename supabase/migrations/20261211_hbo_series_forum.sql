-- פורום אחד לסדרה של HBO, באותה קטגוריה ובאותן הרשאות כמו שאר פורומי "עולם הקסמים".
-- הוחל על בסיס הנתונים החי ב-11.12.2026.
insert into public.forums (name, slug, description, house_restriction, min_year, category_id, staff_only_create)
select 'הסדרה של HBO', 'hbo-series',
       'דיון בסדרת הארי פוטר של HBO, פרק אחרי פרק. בלי ספוילרים בכותרות, ובאשכול של כל פרק מדברים רק עד אותו פרק.',
       null, 1, '9e6aa986-d60d-41ef-b76f-c5aaefb30c9c', false
where not exists (select 1 from public.forums where slug = 'hbo-series');
