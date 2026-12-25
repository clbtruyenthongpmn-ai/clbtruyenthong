-- Run after SQL 18, in Supabase SQL Editor as postgres. Named scheduling is repeatable.
begin;
-- pg_cron must already be enabled in Supabase Integrations.
select cron.schedule('mcms-v10-close-activities','* * * * *','select public.mcms_v10_close_due();');
commit;
