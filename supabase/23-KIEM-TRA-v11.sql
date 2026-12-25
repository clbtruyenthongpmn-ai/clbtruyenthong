select to_regprocedure('public.mcms_v11_chat_send(uuid,text,uuid,bigint,text,boolean,boolean,boolean,text,text,text,text)') is not null as chat_rpc,
 to_regprocedure('public.mcms_v11_attachment_get(bigint)') is not null as file_rpc,
 to_regprocedure('public.mcms_v11_is_chief()') is not null as chief_rpc,
 exists(select 1 from public.mcms_v11_chief) as chief_configured,
 not has_table_privilege('authenticated','public.mcms_v11_chat_meta','SELECT') as attachment_private,
 not has_function_privilege('authenticated','public.mcms_v11_purge()','EXECUTE') as purge_server_only;
select jobname,schedule,active from cron.job where jobname in ('mcms-v10-close-activities','mcms-v11-expire-files');
