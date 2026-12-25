-- SQL Editor postgres. pg_cron must already be enabled; do not CREATE EXTENSION or revoke grants.
begin;
do $$ begin
 if to_regnamespace('cron') is null then raise exception 'Bật Cron trong Supabase Integrations trước, không cài lại extension'; end if;
end $$;
select cron.schedule('mcms-v10-close-activities','* * * * *','select public.mcms_v10_close_due();');
select cron.schedule('mcms-v11-expire-files','15 * * * *','select public.mcms_v11_purge();');
commit;
