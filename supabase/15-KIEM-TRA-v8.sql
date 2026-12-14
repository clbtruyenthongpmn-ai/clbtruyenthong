-- Read-only verification. Every column should be TRUE.
select
 (select count(*)=4 from pg_class c join pg_namespace n on c.relnamespace=n.oid where n.nspname='public' and c.relname in ('mcms_v8_documents','mcms_v8_pins','mcms_v8_task_reviews','mcms_v8_resources') and c.relrowsecurity) as four_tables_rls,
 not has_table_privilege('authenticated','public.mcms_v8_documents','SELECT') and not has_table_privilege('authenticated','public.mcms_v8_documents','INSERT') as document_direct_blocked,
 not has_function_privilege('anon','public.mcms_v8_doc_get(bigint)','EXECUTE') and not has_function_privilege('anon','public.mcms_v8_doc_send(uuid,text,text,text,uuid,bigint,text)','EXECUTE') as guest_documents_blocked,
 has_function_privilege('authenticated','public.mcms_v8_doc_get(bigint)','EXECUTE') as document_rpc_granted,
 has_function_privilege('authenticated','public.mcms_v8_chat_search(uuid,text,boolean)','EXECUTE') and has_function_privilege('authenticated','public.mcms_v8_chat_pin(bigint,boolean)','EXECUTE') as chat_rpc_granted,
 has_function_privilege('authenticated','public.mcms_v8_task_review(text,boolean,text,integer)','EXECUTE') as review_rpc_granted,
 not has_function_privilege('authenticated','public.mcms_v8_push_pending(bigint)','EXECUTE') and has_function_privilege('service_role','public.mcms_v8_push_pending(bigint)','EXECUTE') as push_server_only,
 exists(select 1 from pg_trigger where tgname='mcms_v8_recall_cleanup' and tgrelid='public.mcms_v6_chat'::regclass and not tgisinternal) as recall_trigger_exists,
 exists(select 1 from pg_trigger where tgname='mcms_v8_push_reset' and tgrelid='public.mcms_v5_push_subscriptions'::regclass and not tgisinternal) as push_reset_trigger_exists,
 to_regprocedure('public.mcms_v8_resources_read()') is not null as resource_catalog_exists;
