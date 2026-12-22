-- Read only checks after 18 and 19. All ok should be true.
select 'RPC đăng ký' item, to_regprocedure('public.mcms_v10_register(text)') is not null ok
union all select 'RPC điểm danh',to_regprocedure('public.mcms_v10_attendance(text)') is not null
union all select 'Khách không được duyệt',not has_function_privilege('anon','public.mcms_v10_attendance(text)','EXECUTE')
union all select 'Khóa QR cá nhân',not has_function_privilege('authenticated','public.mcms_v7_attendance_issue(text)','EXECUTE')
union all select 'Khóa QR bàn điểm danh',not has_function_privilege('authenticated','public.mcms_v7_attendance_scan(uuid,text)','EXECUTE')
union all select 'Guard điểm danh',exists(select 1 from pg_trigger where tgrelid='public.mcms_state'::regclass and tgname='mcms_v10_guard' and tgenabled='O')
union all select 'Thông báo công khai',not exists(select 1 from public.mcms_state s,jsonb_array_elements(s.data->'announcements') a where a->>'public' is distinct from 'Có')
union all select 'Không còn lịch quá hạn mở',not exists(select 1 from public.mcms_state s,jsonb_array_elements(s.data->'activities') a where public.mcms_v10_due(a))
union all select 'Cron tự động',exists(select 1 from cron.job where jobname='mcms-v10-close-activities' and active)
union all select 'Đồng bộ v9',to_regprocedure('public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean)') is not null;
select 'Mốc giờ Việt Nam' item,
 public.mcms_v10_due(jsonb_build_object('status','Sắp diễn ra','end',to_char((now() at time zone 'Asia/Ho_Chi_Minh')-interval '1 minute','YYYY-MM-DD"T"HH24:MI')))
 and not public.mcms_v10_due(jsonb_build_object('status','Đã hủy','end','2000-01-01T08:00'))
 and not public.mcms_v10_due(jsonb_build_object('status','Sắp diễn ra','end',to_char((now() at time zone 'Asia/Ho_Chi_Minh')+interval '2 minutes','YYYY-MM-DD"T"HH24:MI'))) ok;
