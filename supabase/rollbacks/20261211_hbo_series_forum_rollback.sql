-- מסיר את פורום הסדרה. שים לב: מחיקת פורום מוחקת גם את האשכולות שבו (ON DELETE CASCADE).
delete from public.forums where slug = 'hbo-series';
