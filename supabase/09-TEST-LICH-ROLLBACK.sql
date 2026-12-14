-- OPTIONAL: run only on a STAGING Supabase project. Test the real trigger in PostgreSQL.
-- All changes in this transaction are rolled back. No push is sent by this SQL.
begin;
do $test$
declare d jsonb; aid text:=gen_random_uuid()::text; n integer; n2 integer; a jsonb;
begin
 select data into strict d from public.mcms_state where id=1 for update;
 n:=jsonb_array_length(d->'announcements');
 a:=jsonb_build_object('id',aid,'code','TEST-LICH','name','TEST LỊCH V5','type','Tập huấn','start','2099-01-01T08:00','end','2099-01-01T10:00','location','Địa điểm A','capacity',1,'status','Sắp diễn ra','public','Không','note','');
 d:=jsonb_set(d,'{activities}',jsonb_build_array(a)||(d->'activities'));
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 select data into d from public.mcms_state where id=1;
 if jsonb_array_length(d->'announcements')<>n+1 or not exists(select 1 from jsonb_array_elements(d->'announcements') x where x->>'activity'=aid and x->>'public'='Không' and x->>'name' like 'Lịch mới:%') then raise exception 'FAIL create notice'; end if;
 d:=jsonb_set(d,'{activities,0,location}','"Địa điểm B"'::jsonb);
 update public.mcms_state set data=d,revision=revision+1 where id=1;
 select data into d from public.mcms_state where id=1;
 if jsonb_array_length(d->'announcements')<>n+2 or not exists(select 1 from jsonb_array_elements(d->'announcements') x where x->>'activity'=aid and x->>'name' like 'Cập nhật lịch:%' and x->>'note' like '%Địa điểm B%') then raise exception 'FAIL update notice'; end if;
 update public.mcms_state set data=d,revision=revision+1 where id=1;
 select data into d from public.mcms_state where id=1;
 if jsonb_array_length(d->'announcements')<>n+2 then raise exception 'FAIL duplicate notice'; end if;
 d:=jsonb_set(d,'{activities,0,status}','"Đã hủy"'::jsonb);
 update public.mcms_state set data=d,revision=revision+1 where id=1;
 select data into d from public.mcms_state where id=1;
 if jsonb_array_length(d->'announcements')<>n+3 or not exists(select 1 from jsonb_array_elements(d->'announcements') x where x->>'activity'=aid and x->>'name' like 'Hủy lịch:%') then raise exception 'FAIL cancel notice'; end if;
 raise notice 'PASS create/update/no-duplicate/cancel; rolling back';
end $test$;
rollback;
