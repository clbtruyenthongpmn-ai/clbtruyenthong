-- Expected values: TRUE in every column of this read-only check.
select
 (select count(*)=5 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname in ('mcms_v7_chat_reads','mcms_v7_presence','mcms_v7_links','mcms_v7_attendance_codes','mcms_v7_revoked_sessions') and c.relrowsecurity) as five_rls_tables,
 not has_table_privilege('authenticated','public.mcms_v7_chat_reads','SELECT') as read_table_private,
 not has_table_privilege('anon','public.mcms_v7_links','SELECT') as drive_guest_blocked,
 has_function_privilege('authenticated','public.mcms_v7_workspace(boolean)','EXECUTE') as workspace_rpc,
 not has_function_privilege('anon','public.mcms_v7_workspace(boolean)','EXECUTE') as workspace_guest_blocked,
 has_function_privilege('authenticated','public.mcms_v7_assign(text[],text,date,text,text,text)','EXECUTE') as assignment_rpc,
 not has_function_privilege('anon','public.mcms_v7_attendance_scan(uuid,text)','EXECUTE') as qr_guest_blocked,
 exists(select 1 from information_schema.columns where table_schema='public' and table_name='mcms_v6_chat' and column_name='reply_to') as reply_column,
 exists(select 1 from information_schema.columns where table_schema='public' and table_name='mcms_v6_chat' and column_name='recalled_at') as recall_column,
 not has_table_privilege('authenticated','public.mcms_v7_revoked_sessions','SELECT') as session_table_private,
 has_function_privilege('authenticated','public.mcms_v7_sessions()','EXECUTE') as own_sessions_rpc,
 not has_function_privilege('anon','public.mcms_v7_revoke_session(uuid)','EXECUTE') as session_guest_blocked;
