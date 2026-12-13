select tablename,rowsecurity from pg_tables where schemaname='public' and tablename like 'mcms_%' order by tablename;
select proname,pg_get_function_identity_arguments(oid) from pg_proc where pronamespace='public'::regnamespace and proname like 'mcms_v3_%' order by proname;
select pubname,tablename from pg_publication_tables where pubname='supabase_realtime' and tablename like 'mcms_%';
select revision,updated_at,jsonb_array_length(data->'members') as members,jsonb_array_length(data->'finance') as finance from public.mcms_state where id=1;
select kind,period_start,period_end,generated_at from public.mcms_report_archive order by period_start desc;
-- After enabling Cron: select jobname,schedule,active from cron.job where jobname='mcms-v3-periodic-reports';
