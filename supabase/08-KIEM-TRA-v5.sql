-- Read-only diagnostics after running 07. No personal information is returned.
select revision,jsonb_array_length(data->'members') members,jsonb_array_length(data->'finance') finance,jsonb_array_length(data->'activities') activities,jsonb_array_length(data->'announcements') notices from public.mcms_state where id=1;
select role,disabled,count(*) from public.mcms_roles group by role,disabled order by role,disabled;
select tablename,rowsecurity from pg_tables where schemaname='public' and tablename like 'mcms_v5_%' order by tablename;
select tgname,tgenabled from pg_trigger where tgrelid='public.mcms_state'::regclass and tgname='mcms_v5_schedule_notice';
select id,public,file_size_limit from storage.buckets where id='mcms-v5-private';
select
 has_function_privilege('authenticated','public.mcms_v5_account_role(uuid,uuid,text,text,text,boolean,boolean)','EXECUTE') as auth_direct_assign_must_false,
 has_function_privilege('authenticated','public.mcms_v5_finance_reset(uuid,bigint,text,uuid)','EXECUTE') as auth_direct_reset_must_false,
 has_function_privilege('authenticated','public.mcms_v5_restore_tx(uuid,bigint,uuid,text)','EXECUTE') as auth_direct_restore_must_false,
 has_function_privilege('service_role','public.mcms_v5_account_role(uuid,uuid,text,text,text,boolean,boolean)','EXECUTE') as server_assign_must_true,
 has_function_privilege('authenticated','public.mcms_v5_accounts()','EXECUTE') as admin_guarded_directory_must_true,
 has_function_privilege('anon','public.mcms_v5_accounts()','EXECUTE') as guest_directory_must_false,
 has_function_privilege('authenticated','public.mcms_v4_finance_delete(uuid,bigint,text,text)','EXECUTE') as auth_direct_delete_must_false;
