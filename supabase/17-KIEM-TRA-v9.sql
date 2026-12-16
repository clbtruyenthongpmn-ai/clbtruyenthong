-- Read-only checks. Expected: every ok = true.
select 'RPC đồng bộ v9' as item, to_regprocedure('public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean)') is not null as ok
union all select 'Authenticated được gọi',has_function_privilege('authenticated','public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean)','EXECUTE')
union all select 'Anon không được gọi',not has_function_privilege('anon','public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean)','EXECUTE')
union all select 'RPC đọc hiện hữu',to_regprocedure('public.mcms_read()') is not null
union all select 'Dữ liệu CLB hiện hữu',exists(select 1 from public.mcms_state where id=1)
union all select 'Chat v8 hiện hữu',to_regprocedure('public.mcms_v8_chat_read(uuid,bigint)') is not null
union all select 'Giới hạn phiên 18 giờ',position('18 hours' in pg_get_functiondef('public.mcms_current_role()'::regprocedure))>0;
