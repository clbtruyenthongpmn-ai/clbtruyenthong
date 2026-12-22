-- MCMS v10: policy enforced at the shared state boundary, no business data deletion.
begin;
select pg_advisory_xact_lock(3002026);
do $check$ begin
 if to_regprocedure('public.mcms_v9_sync(bigint,text,text,text,jsonb,boolean)') is null
 or to_regprocedure('public.mcms_v3_store(jsonb,text)') is null
 or to_regprocedure('public.mcms_v7_attendance_issue(text)') is null
 or to_regprocedure('public.mcms_v3_redeem_qr(uuid,text)') is null then
   raise exception 'Cần hoàn tất SQL v9 trước';
 end if;
end $check$;
-- Compare local Vietnam time. Legacy date-only values mean end of that day.
create or replace function public.mcms_v10_end(p text) returns timestamp language plpgsql immutable set search_path='' as $v10$
begin
 if p ~ '^\d{4}-\d{2}-\d{2}$' then return p::date+interval '1 day'; end if;
 if p ~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2})?$' then return p::timestamp; end if;
 return null;
exception when datetime_field_overflow or invalid_datetime_format then return null;
end $v10$;
create or replace function public.mcms_v10_due(a jsonb) returns boolean language sql stable set search_path='' as $v10$
 select coalesce(a->>'status' in ('Sắp diễn ra','Đang thực hiện') and public.mcms_v10_end(a->>'end') <= (now() at time zone 'Asia/Ho_Chi_Minh'),false);
$v10$;
-- Protect the attendance record even if a caller bypasses the new UI or submits a v9 full-state write.
create or replace function public.mcms_v10_guard() returns trigger language plpgsql set search_path='' as $v10$
begin
 if new.data->'registrations' is distinct from old.data->'registrations' then
  if public.mcms_current_role() <> 'leader' and exists(
   select 1 from jsonb_array_elements(old.data->'registrations') o full join jsonb_array_elements(new.data->'registrations') n on o->>'id'=n->>'id'
   where (o->>'status'='Đã điểm danh' or n->>'status'='Đã điểm danh')
    and jsonb_build_array(o->'id',o->'activity',o->'member',o->'guestName',o->'phone',o->'status',o->'attendedAt',o->'attendanceMethod',o->'attendedBy')
        is distinct from jsonb_build_array(n->'id',n->'activity',n->'member',n->'guestName',n->'phone',n->'status',n->'attendedAt',n->'attendanceMethod',n->'attendedBy')
  ) then raise exception 'Chỉ tài khoản Ban Chủ nhiệm được xác nhận hoặc thay đổi điểm danh' using errcode='42501'; end if;
 end if;
 return new;
end $v10$;
create or replace function public.mcms_v10_normalize() returns trigger language plpgsql set search_path='' as $v10$
declare a jsonb; prev jsonb; out_a jsonb:='[]'::jsonb; changed_a boolean;
begin
 if new.data->'activities' is distinct from old.data->'activities' then
  for a in select value from jsonb_array_elements(new.data->'activities') loop
   select x into prev from jsonb_array_elements(old.data->'activities') x where x->>'id'=a->>'id';
   changed_a:=prev is null or (a-array['status','updatedAt','public']::text[]) is distinct from (prev-array['status','updatedAt','public']::text[])
     or (auth.uid() is not null and a is distinct from prev and not (public.mcms_v10_due(prev) and a->>'status'='Hoàn thành' and (a-array['status','updatedAt']::text[]) is not distinct from (prev-array['status','updatedAt']::text[])));
   if changed_a then a:=a||jsonb_build_object('public','Có'); end if;
   if public.mcms_v10_due(a) then a:=a||jsonb_build_object('status','Hoàn thành'); end if;
   out_a:=out_a||jsonb_build_array(a);
  end loop;
  new.data:=jsonb_set(new.data,'{activities}',out_a);
 end if;
 return new;
end $v10$;
-- v5 schedule notices are generated after normalization and before the public flag trigger.
-- Avoid a flood of completion messages and avoid publishing previously private schedule details.
create or replace function public.mcms_v5_schedule_notice() returns trigger language plpgsql set search_path='' as $v5$
declare a jsonb; b jsonb; n jsonb; extra jsonb:='[]'::jsonb; seq bigint; title text; body text; aid text; stamp text:=to_char(now() at time zone 'Asia/Ho_Chi_Minh','YYYY-MM-DD HH24:MI');
begin
 if new.data->'activities' is not distinct from old.data->'activities' then return new; end if;
 seq:=greatest(coalesce((new.data->'seq'->>'announcements')::bigint,0),coalesce((old.data->'seq'->>'announcements')::bigint,0));
 for aid in select distinct z->>'id' from jsonb_array_elements((old.data->'activities')||(new.data->'activities')) z loop
  select x into a from jsonb_array_elements(old.data->'activities') x where x->>'id'=aid;
  select x into b from jsonb_array_elements(new.data->'activities') x where x->>'id'=aid;
  if a is not null and b is not null and public.mcms_pick(a,array['name','start','end','location','status','public','capacity','deadline','note','type','neighborhood','lat','lng','leader','budget']) is not distinct from public.mcms_pick(b,array['name','start','end','location','status','public','capacity','deadline','note','type','neighborhood','lat','lng','leader','budget']) then continue; end if;
  if a is not null and b is not null and public.mcms_v10_due(a) and b->>'status'='Hoàn thành' and (a-array['status','updatedAt']::text[]) is not distinct from (b-array['status','updatedAt']::text[]) then continue; end if;
  if (a is null or a->>'public' is distinct from 'Có') and (b is null or b->>'public' is distinct from 'Có') then continue; end if;
  title:=case when b is null or b->>'status'='Đã hủy' then 'Hủy lịch: ' when a is null then 'Lịch mới: ' else 'Cập nhật lịch: ' end || coalesce(b->>'name',a->>'name','Hoạt động');
  body:='Cập nhật lúc '||stamp||' (giờ Việt Nam). Mở lịch để xem nội dung và phân công hiện tại.';
  if a is not null and a->>'public'='Có' then body:=body||E'\nTrước: '||coalesce(a->>'start','')||' – '||coalesce(a->>'end','')||' | '||coalesce(a->>'location','')||' | '||coalesce(a->>'status',''); end if;
  if b is not null and b->>'public'='Có' then body:=body||E'\nHiện tại: '||coalesce(b->>'start','')||' – '||coalesce(b->>'end','')||' | '||coalesce(b->>'location','')||' | '||coalesce(b->>'status',''); end if;
  seq:=seq+1;
  n:=jsonb_build_object('id',gen_random_uuid()::text,'code','TBao-'||lpad(seq::text,greatest(4,length(seq::text)),'0'),'name',left(title,300),'date',(now() at time zone 'Asia/Ho_Chi_Minh')::date,'note',left(body,2000),'public','Có','activity',aid,'createdAt',now());
  extra:=jsonb_build_array(n)||extra;
 end loop;
 if jsonb_array_length(extra)>0 then
  new.data:=jsonb_set(new.data,'{announcements}',extra||(new.data->'announcements'));
  new.data:=jsonb_set(new.data,'{seq,announcements}',to_jsonb(seq));
  perform public.mcms_validate(new.data);
 end if;
 return new;
end $v5$;
create or replace function public.mcms_v10_public_notice() returns trigger language plpgsql set search_path='' as $v10$
begin
 if new.data->'announcements' is distinct from old.data->'announcements' then
  new.data:=jsonb_set(new.data,'{announcements}',coalesce((select jsonb_agg(x||jsonb_build_object('public','Có') order by ord) from jsonb_array_elements(new.data->'announcements') with ordinality t(x,ord)),'[]'::jsonb));
 end if;
 return new;
end $v10$;
drop trigger if exists mcms_v10_guard on public.mcms_state;
create trigger mcms_v10_guard before update of data on public.mcms_state for each row execute function public.mcms_v10_guard();
drop trigger if exists mcms_v10_normalize on public.mcms_state;
create trigger mcms_v10_normalize before update of data on public.mcms_state for each row execute function public.mcms_v10_normalize();
drop trigger if exists zz_mcms_v10_public_notice on public.mcms_state;
create trigger zz_mcms_v10_public_notice before update of data on public.mcms_state for each row execute function public.mcms_v10_public_notice();
-- One-click registration; serialized state lock, capacity and duplicate enforcement.
create or replace function public.mcms_v10_register(p_activity text) returns jsonb language plpgsql security definer set search_path='' as $v10$
declare d jsonb; a jsonb; m text; n bigint; existing jsonb; idx integer; r text;
begin
 if auth.uid() is null then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1 for update;
 r:=public.mcms_current_role(); if r not in ('admin','leader','manager','member') then raise exception 'Không có quyền đăng ký' using errcode='42501'; end if;
 select member_id into m from public.mcms_roles where user_id=auth.uid();
 if m is null or not exists(select 1 from jsonb_array_elements(d->'members') x where x->>'id'=m and x->>'status'='Đang hoạt động') then raise exception 'Tài khoản chưa liên kết hồ sơ thành viên đang hoạt động'; end if;
 select x into a from jsonb_array_elements(d->'activities') x where x->>'id'=p_activity;
 if a is null or a->>'public' is distinct from 'Có' or a->>'status' not in ('Sắp diễn ra','Đang thực hiện') or public.mcms_v10_end(a->>'end') is null or public.mcms_v10_due(a) then raise exception 'Lịch không còn mở đăng ký'; end if;
 select x,(ord-1)::int into existing,idx from jsonb_array_elements(d->'registrations') with ordinality t(x,ord) where x->>'activity'=p_activity and x->>'member'=m and x->>'status'<>'Từ chối';
 if existing is not null then
  if existing->>'status'='Chờ duyệt' then
   d:=jsonb_set(d,array['registrations',idx::text],existing||jsonb_build_object('status','Đã xác nhận','updatedAt',now()));
   return public.mcms_v3_store(d,'Xác nhận đăng ký tham gia');
  end if;
  return public.mcms_read();
 end if;
 if (select count(*) from jsonb_array_elements(d->'registrations') x where x->>'activity'=p_activity and x->>'status'<>'Từ chối') >= (a->>'capacity')::numeric then raise exception 'Hoạt động đã đủ số lượng'; end if;
 n:=coalesce((d->'seq'->>'registrations')::bigint,0)+1;
 d:=jsonb_set(d,'{seq,registrations}',to_jsonb(n));
 d:=jsonb_set(d,'{registrations}',jsonb_build_array(jsonb_build_object('id',gen_random_uuid()::text,'code','TG-'||lpad(n::text,greatest(4,length(n::text)),'0'),'activity',p_activity,'member',m,'guestName','','phone','','note','','status','Đã xác nhận','createdAt',now()))||(d->'registrations'));
 return public.mcms_v3_store(d,'Đăng ký tham gia');
end $v10$;
-- One-click approval by leader only, including after the event ends.
create or replace function public.mcms_v10_attendance(p_id text) returns jsonb language plpgsql security definer set search_path='' as $v10$
declare d jsonb; x jsonb; a jsonb; idx int;
begin
 if auth.uid() is null then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1 for update;
 if public.mcms_current_role()<>'leader' then raise exception 'Chỉ Ban Chủ nhiệm được duyệt điểm danh' using errcode='42501'; end if;
 select r,(ord-1)::int into x,idx from jsonb_array_elements(d->'registrations') with ordinality t(r,ord) where r->>'id'=p_id;
 if x is null then raise exception 'Không tìm thấy đăng ký'; end if;
 if x->>'status'='Đã điểm danh' then return public.mcms_read(); end if;
 if x->>'status' not in ('Chờ duyệt','Đã xác nhận') then raise exception 'Đăng ký không hợp lệ'; end if;
 select r into a from jsonb_array_elements(d->'activities') r where r->>'id'=x->>'activity';
 if a is null or a->>'status'='Đã hủy' or public.mcms_v10_end(a->>'start') is null or (now() at time zone 'Asia/Ho_Chi_Minh') < (a->>'start')::timestamp then raise exception 'Chưa đến giờ hoặc hoạt động đã hủy'; end if;
 d:=jsonb_set(d,array['registrations',idx::text],x||jsonb_build_object('status','Đã điểm danh','attendedAt',now(),'attendanceMethod','manual','attendedBy',auth.uid()));
 return public.mcms_v3_store(d,'Ban Chủ nhiệm duyệt điểm danh');
end $v10$;
-- Disable both generations of attendance QR while leaving equipment QR untouched.
revoke all on function public.mcms_v7_attendance_issue(text),public.mcms_v7_attendance_scan(uuid,text) from public,anon,authenticated;
create or replace function public.mcms_v10_block_qr() returns trigger language plpgsql set search_path='' as $v10$
begin if new.kind='attendance' then raise exception 'Điểm danh QR đã ngừng hỗ trợ' using errcode='42501'; end if; return new; end $v10$;
drop trigger if exists mcms_v10_block_qr on public.mcms_qr_sessions;
create trigger mcms_v10_block_qr before insert or update on public.mcms_qr_sessions for each row execute function public.mcms_v10_block_qr();
create or replace function public.mcms_v3_redeem_qr(p_token uuid,p_condition text default '') returns jsonb language plpgsql security definer set search_path='' as $fn$
declare d jsonb; q public.mcms_qr_sessions%rowtype; m text; a jsonb; x jsonb; e jsonb; idx int; outstanding numeric; dt date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date;
begin
 select data into strict d from public.mcms_state where id=1 for update;
 if public.mcms_current_role()='guest' then raise exception 'Cần tài khoản đã cấp quyền' using errcode='42501'; end if;
 select member_id into m from public.mcms_roles where user_id=auth.uid();
 if m is null or not exists(select 1 from jsonb_array_elements(d->'members') x where x->>'id'=m and x->>'status'='Đang hoạt động') then raise exception 'Tài khoản chưa gắn hồ sơ thành viên'; end if;
 select * into q from public.mcms_qr_sessions where token=p_token for update;
 if not found or q.expires_at<=now() or q.used_at is not null then raise exception 'QR hết hạn hoặc không hợp lệ'; end if;
 -- Re-check issuer role; revocation invalidates outstanding QR.
 if not exists(select 1 from public.mcms_roles where user_id=q.issued_by and role in ('admin','leader') and not disabled) then raise exception 'QR đã bị thu hồi'; end if;
 if q.kind='attendance' then raise exception 'Điểm danh QR đã ngừng hỗ trợ' using errcode='42501';
 else
   select value,(ordinality-1)::int into x,idx from jsonb_array_elements(d->'loans') with ordinality where value->>'id'=q.target_id and value->>'member'=m;
   if x is null then raise exception 'Phiếu không thuộc tài khoản' using errcode='42501'; end if;
   if q.kind='checkout' then
     if x->>'status'<>'Chờ duyệt' or dt not between (x->>'start')::date and (x->>'end')::date then raise exception 'Phiếu không trong thời gian nhận'; end if;
     select y into e from jsonb_array_elements(d->'equipment') y where y->>'id'=x->>'equipment' and y->>'status'='Sẵn sàng';
     select coalesce(sum((y->>'quantity')::numeric),0) into outstanding from jsonb_array_elements(d->'loans') y where y->>'equipment'=x->>'equipment' and y->>'status'='Đang mượn';
     if e is null or outstanding+(x->>'quantity')::numeric>(e->>'quantity')::numeric then raise exception 'Thiết bị không đủ khả dụng'; end if;
     x:=x||jsonb_build_object('status','Đang mượn','before',left(coalesce(p_condition,''),200),'checkoutAt',now());
   else
     if x->>'status'<>'Đang mượn' then raise exception 'Phiếu đã trả hoặc chưa nhận'; end if;
     x:=x||jsonb_build_object('status','Đã trả','after',left(coalesce(p_condition,''),200),'returned',dt,'returnAt',now());
   end if;
   d:=jsonb_set(d,array['loans',idx::text],x); update public.mcms_qr_sessions set used_at=now() where token=q.token;
 end if;
 return public.mcms_v3_store(d,'Xác nhận QR: '||q.kind);
end $fn$;
-- Scheduled completion persists statuses and advances revision only when necessary.
create or replace function public.mcms_v10_close_due() returns integer language plpgsql set search_path='' as $v10$
declare d jsonb; n int;
begin
 select data into d from public.mcms_state where id=1 and exists(select 1 from jsonb_array_elements(data->'activities') a where public.mcms_v10_due(a)) for update;
 if not found then return 0; end if;
 select count(*) into n from jsonb_array_elements(d->'activities') a where public.mcms_v10_due(a);
 if n=0 then return 0; end if;
 d:=jsonb_set(d,'{activities}',(select jsonb_agg(case when public.mcms_v10_due(a) then a||jsonb_build_object('status','Hoàn thành') else a end order by ord) from jsonb_array_elements(d->'activities') with ordinality t(a,ord)));
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 return n;
end $v10$;
revoke all on function public.mcms_v10_end(text),public.mcms_v10_due(jsonb),public.mcms_v10_guard(),public.mcms_v10_normalize(),public.mcms_v10_public_notice(),public.mcms_v10_block_qr(),public.mcms_v10_close_due(),public.mcms_v10_register(text),public.mcms_v10_attendance(text) from public,anon,authenticated;
grant execute on function public.mcms_v10_register(text),public.mcms_v10_attendance(text) to authenticated;
-- Existing announcements become public as requested; preserve existing per-user read state.
update public.mcms_v4_notice_reads r set fingerprint=md5((a||jsonb_build_object('public','Có'))::text)
 from public.mcms_state s cross join lateral jsonb_array_elements(s.data->'announcements') a
 where s.id=1 and a->>'public' is distinct from 'Có' and r.notice_id=a->>'id' and r.fingerprint=md5(a::text);
update public.mcms_state s set data=jsonb_set(data,'{announcements}',(select jsonb_agg(a||jsonb_build_object('public','Có') order by ord) from jsonb_array_elements(s.data->'announcements') with ordinality t(a,ord))),revision=revision+1,updated_at=now()
 where id=1 and exists(select 1 from jsonb_array_elements(data->'announcements') a where a->>'public' is distinct from 'Có');
select public.mcms_v10_close_due();
notify pgrst,'reload schema';
commit;
