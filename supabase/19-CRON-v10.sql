-- Run after SQL 18, in Supabase SQL Editor as postgres. Named scheduling is repeatable.
begin;
create extension if not exists pg_cron;
select cron.schedule('mcms-v10-close-activities','* * * * *','select public.mcms_v10_close_due();');
commit;
