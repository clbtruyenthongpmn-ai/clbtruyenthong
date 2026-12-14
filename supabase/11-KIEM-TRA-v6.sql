-- Read-only checks: expected true, true, false, true, false, true.
select
 exists(select 1 from pg_tables where schemaname='public' and tablename='mcms_v6_chat' and rowsecurity) as chat_rls_must_true,
 to_regprocedure('public.mcms_v6_chat_send(uuid,text,uuid)') is not null as chat_rpc_exists_must_true,
 has_table_privilege('authenticated','public.mcms_v6_chat','SELECT') as direct_read_must_false,
 has_function_privilege('authenticated','public.mcms_v6_chat_read(uuid,bigint)','EXECUTE') as auth_rpc_must_true,
 has_function_privilege('anon','public.mcms_v6_chat_read(uuid,bigint)','EXECUTE') as guest_rpc_must_false,
 position('18 hours' in pg_get_functiondef('public.mcms_current_role()'::regprocedure))>0 as session_limit_must_true;
