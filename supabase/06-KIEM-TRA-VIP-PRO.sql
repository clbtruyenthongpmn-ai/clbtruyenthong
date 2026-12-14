-- Read-only diagnostics. No passwords or personal records returned.
select revision, jsonb_array_length(data->'members') as members,
       jsonb_array_length(data->'equipment') as equipment_records,
       jsonb_array_length(data->'finance') as finance_records,
       jsonb_array_length(data->'activities') as activities
from public.mcms_state where id=1;

select tablename, rowsecurity
from pg_tables where schemaname='public' and tablename in
('mcms_state','mcms_roles','mcms_signal','mcms_report_archive','mcms_qr_sessions','mcms_v4_notice_reads','mcms_v4_finance_history') order by tablename;

select role,count(*) as account_count from public.mcms_roles group by role order by role;

select
 has_function_privilege('authenticated','public.mcms_v4_finance(bigint,text,jsonb,text)','EXECUTE') as authenticated_finance_entry,
 has_function_privilege('authenticated','public.mcms_v4_finance_delete(uuid,bigint,text,text)','EXECUTE') as authenticated_direct_delete_MUST_BE_FALSE,
 has_function_privilege('anon','public.mcms_v4_finance_delete(uuid,bigint,text,text)','EXECUTE') as anon_direct_delete_MUST_BE_FALSE,
 has_function_privilege('service_role','public.mcms_v4_finance_delete(uuid,bigint,text,text)','EXECUTE') as service_delete_MUST_BE_TRUE,
 has_function_privilege('authenticated','public.mcms_v3_store(jsonb,text)','EXECUTE') as internal_store_MUST_BE_FALSE,
 has_function_privilege('authenticated','public.mcms_v4_mark_read(text)','EXECUTE') as mark_read_MUST_BE_TRUE;

select to_regprocedure('public.mcms_v4_summary(jsonb)') is not null as vip_summary_ready,
 to_regprocedure('public.mcms_v4_notice_status(text)') is not null as read_receipts_ready,
 to_regprocedure('public.mcms_v4_can_manage()') is not null as reauth_role_ready;
