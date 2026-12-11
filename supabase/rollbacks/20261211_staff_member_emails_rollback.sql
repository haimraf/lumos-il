-- Rollback for supabase/migrations/20261211_staff_member_emails.sql
drop function if exists public.admin_list_member_emails();
