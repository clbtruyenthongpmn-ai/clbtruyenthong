-- Run separately after enabling the pg_cron extension in Supabase Dashboard (Integrations > Cron).
-- 00:15 Vietnam time daily = 17:15 UTC previous day (default pg_cron timezone UTC).
-- Verify timezone via SHOW cron.timezone; adjust schedule if not UTC.
select cron.schedule('mcms-v3-periodic-reports','15 17 * * *',$job$select public.mcms_v3_run_reports();$job$);
-- Initial snapshots of the most recent closed month, quarter and year.
select public.mcms_v3_run_reports();
