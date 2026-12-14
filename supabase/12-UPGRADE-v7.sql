begin;
select pg_advisory_xact_lock(7002026);
do $check$ begin
 if to_regprocedure('public.mcms_v6_chat_send(uuid,text,uuid)') is null or to_regprocedure('public.mcms_v3_store(jsonb,text)') is null or not exists(select 1 from public.mcms_state where id=1) then raise exception 'Cần hoàn tất v6.0 trước'; end if;
end $check$;
-- Only additive schema changes. Existing messages, tasks, ledger and settings remain in place.
alter table public.mcms_v6_chat add column if not exists reply_to bigint;
alter table public.mcms_v6_chat add column if not exists recalled_at timestamptz;
create index if not exists mcms_v7_chat_inbox_idx on public.mcms_v6_chat(recipient,sender,id desc);
create table if not exists public.mcms_v7_chat_reads(user_id uuid not null,room text not null,last_id bigint not null default 0, primary key(user_id,room));
create table if not exists public.mcms_v7_presence(user_id uuid primary key,last_seen timestamptz not null);
create table if not exists public.mcms_v7_links(id int primary key check(id=1),drive_url text not null default '',updated_at timestamptz not null default now());
insert into public.mcms_v7_links(id) values(1) on conflict do nothing;
create table if not exists public.mcms_v7_attendance_codes(token uuid primary key default gen_random_uuid(),member_id text not null,activity_id text not null,issuer uuid not null,expires_at timestamptz not null,used_at timestamptz);
create index if not exists mcms_v7_attendance_exp_idx on public.mcms_v7_attendance_codes(expires_at);
alter table public.mcms_v7_chat_reads enable row level security;
alter table public.mcms_v7_presence enable row level security;
alter table public.mcms_v7_links enable row level security;
alter table public.mcms_v7_attendance_codes enable row level security;
revoke all on public.mcms_v7_chat_reads,public.mcms_v7_presence,public.mcms_v7_links,public.mcms_v7_attendance_codes from public,anon,authenticated;
create table if not exists public.mcms_v7_revoked_sessions(session_id uuid primary key,user_id uuid not null,revoked_at timestamptz not null default now());
alter table public.mcms_v7_revoked_sessions enable row level security;
revoke all on public.mcms_v7_revoked_sessions from public,anon,authenticated;
-- Preserve v6 role, MFA and 18-hour checks; additionally reject specifically revoked MCMS sessions.
create or replace function public.mcms_current_role() returns text language sql stable security definer set search_path='' as $v5$
 select coalesce((select r.role from public.mcms_roles r cross join public.mcms_state s where r.user_id=auth.uid() and s.id=1 and exists(select 1 from auth.sessions ss where ss.id::text=(auth.jwt()->>'session_id') and ss.user_id=r.user_id and ss.created_at > now() - interval '18 hours') and not exists(select 1 from public.mcms_v7_revoked_sessions z where z.session_id::text=(auth.jwt()->>'session_id') and z.user_id=r.user_id) and not r.disabled and (coalesce(auth.jwt()->>'aal','aal1')='aal2' or not exists(select 1 from auth.mfa_factors f where f.user_id=r.user_id and f.status='verified')) and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') d where d->>'id'=r.department_id and d->>'status'='Đang hoạt động')))))), 'guest');
$v5$;
create or replace function public.mcms_v7_sessions() returns jsonb language plpgsql stable security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.created_at desc) from (select s.id,s.created_at,left(coalesce(to_jsonb(s)->>'user_agent','Thiết bị không xác định'),180) user_agent,s.id::text=(auth.jwt()->>'session_id') is_current from auth.sessions s where s.user_id=auth.uid() and s.created_at>now()-interval '18 hours' and not exists(select 1 from public.mcms_v7_revoked_sessions r where r.session_id=s.id and r.user_id=auth.uid())) t),'[]'::jsonb);
end $v7$;
create or replace function public.mcms_v7_revoke_session(p_session uuid) returns void language plpgsql security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_session is null or p_session::text=(auth.jwt()->>'session_id') or not exists(select 1 from auth.sessions s where s.id=p_session and s.user_id=auth.uid() and s.created_at>now()-interval '18 hours') then raise exception 'Chỉ thu hồi phiên khác của chính tài khoản này' using errcode='42501'; end if;
 delete from public.mcms_v7_revoked_sessions where revoked_at<now()-interval '2 days';
 insert into public.mcms_v7_revoked_sessions(session_id,user_id) values(p_session,auth.uid()) on conflict do nothing;
 insert into public.mcms_v5_security_log(actor,action,detail) values(auth.uid(),'revoke_mcms_session',jsonb_build_object('session_id',p_session));
end $v7$;
revoke all on function public.mcms_v7_sessions(),public.mcms_v7_revoke_session(uuid) from public,anon,authenticated;
grant execute on function public.mcms_v7_sessions(),public.mcms_v7_revoke_session(uuid) to authenticated;
-- Reads and replies are always scoped to the same conversation; no arbitrary message lookup.
create or replace function public.mcms_v7_chat_read(p_peer uuid default null,p_before bigint default null) returns jsonb language plpgsql stable security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.id) from (
  select c.id,c.sender,c.sender_name,c.body,c.created_at,c.reply_to,c.recalled_at,
  case when q.id is not null then left(q.body,120) end reply_body,
  case when c.sender=auth.uid() and c.recipient is not null then coalesce((select rr.last_id>=c.id from public.mcms_v7_chat_reads rr where rr.user_id=c.recipient and rr.room=c.sender::text),false) else null end peer_read
  from public.mcms_v6_chat c left join public.mcms_v6_chat q on q.id=c.reply_to and ((c.recipient is null and q.recipient is null) or (c.recipient is not null and ((q.sender=c.sender and q.recipient=c.recipient) or (q.sender=c.recipient and q.recipient=c.sender))))
  where (p_before is null or c.id<p_before) and ((p_peer is null and c.recipient is null) or (p_peer is not null and ((c.sender=auth.uid() and c.recipient=p_peer) or (c.sender=p_peer and c.recipient=auth.uid())))) order by c.id desc limit 100) t),'[]'::jsonb);
end $v7$;
create or replace function public.mcms_v7_chat_send(p_peer uuid,p_body text,p_client_id uuid,p_reply bigint default null) returns bigint language plpgsql security definer set search_path='' as $v7$
declare v_id bigint; old_id bigint;
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_reply is not null and not exists(select 1 from public.mcms_v6_chat c where c.id=p_reply and ((p_peer is null and c.recipient is null) or (p_peer is not null and ((c.sender=auth.uid() and c.recipient=p_peer) or (c.sender=p_peer and c.recipient=auth.uid()))))) then raise exception 'Tin trả lời không thuộc cuộc trò chuyện' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,6));
 select id into old_id from public.mcms_v6_chat where sender=auth.uid() and client_id=p_client_id;
 if found then return old_id; end if;
 v_id:=public.mcms_v6_chat_send(p_peer,p_body,p_client_id);
 update public.mcms_v6_chat set reply_to=p_reply where id=v_id and sender=auth.uid(); return v_id;
end $v7$;
create or replace function public.mcms_v7_chat_recall(p_id bigint) returns void language plpgsql security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 update public.mcms_v6_chat set body='Tin nhắn đã thu hồi',recalled_at=now() where id=p_id and sender=auth.uid() and recalled_at is null;
 if not found then raise exception 'Không thể thu hồi tin nhắn này' using errcode='42501'; end if;
end $v7$;
create or replace function public.mcms_v7_chat_mark(p_peer uuid,p_seen bigint) returns void language plpgsql security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_seen is null or not exists(select 1 from public.mcms_v6_chat c where c.id=p_seen and ((p_peer is null and c.recipient is null) or (p_peer is not null and ((c.sender=auth.uid() and c.recipient=p_peer) or (c.sender=p_peer and c.recipient=auth.uid()))))) then raise exception 'Mốc đọc không hợp lệ'; end if;
 insert into public.mcms_v7_chat_reads(user_id,room,last_id) values(auth.uid(),coalesce(p_peer::text,'group'),p_seen) on conflict(user_id,room) do update set last_id=greatest(public.mcms_v7_chat_reads.last_id,excluded.last_id);
end $v7$;
create or replace function public.mcms_v7_workspace(p_presence boolean default false) returns jsonb language plpgsql security definer set search_path='' as $v7$
declare unread jsonb; directory jsonb; preview jsonb; drive text; self_id uuid:=auth.uid();
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_presence then insert into public.mcms_v7_presence(user_id,last_seen) values(self_id,now()) on conflict(user_id) do update set last_seen=excluded.last_seen where public.mcms_v7_presence.last_seen<now()-interval '20 seconds'; end if;
 select coalesce(jsonb_object_agg(room,n),'{}'::jsonb) into unread from (select case when c.recipient is null then 'group' else c.sender::text end room,count(*) n from public.mcms_v6_chat c left join public.mcms_v7_chat_reads r on r.user_id=self_id and r.room=case when c.recipient is null then 'group' else c.sender::text end where c.sender<>self_id and (c.recipient is null or c.recipient=self_id) and c.recalled_at is null and c.id>coalesce(r.last_id,0) group by 1) u;
 select coalesce(jsonb_agg(x||jsonb_build_object('online',coalesce(p.last_seen>now()-interval '2 minutes',false))),'[]'::jsonb) into directory from jsonb_array_elements(public.mcms_v6_chat_directory()) x left join public.mcms_v7_presence p on p.user_id::text=x->>'id';
 -- Preview only conversations caller belongs to; no admin override for private chat.
 select coalesce(jsonb_agg(to_jsonb(t) order by t.id desc),'[]'::jsonb) into preview from (select c.id,c.sender_name,left(c.body,100) body,c.created_at,case when c.recipient is null then '' when c.sender=self_id then c.recipient::text else c.sender::text end peer from public.mcms_v6_chat c where (c.recipient is null or c.recipient=self_id or c.sender=self_id) and c.recalled_at is null order by c.id desc limit 4) t;
 select drive_url into drive from public.mcms_v7_links where id=1;
 return jsonb_build_object('self',self_id,'unread',unread,'directory',directory,'preview',preview,'drive',coalesce(drive,''));
end $v7$;
create or replace function public.mcms_v7_drive_set(p_url text) returns void language plpgsql security definer set search_path='' as $v7$
begin
 if public.mcms_current_role()<>'admin' then raise exception 'Chỉ Admin cấu hình Drive' using errcode='42501'; end if;
 if p_url is null or length(p_url)>1000 or (p_url<>'' and p_url !~ '^https://drive\.google\.com/drive/(u/[0-9]+/)?folders/[A-Za-z0-9_-]+/?(\?[^[:space:]#]*)?$') then raise exception 'Chỉ chấp nhận link thư mục Google Drive HTTPS'; end if;
 update public.mcms_v7_links set drive_url=p_url,updated_at=now() where id=1;
end $v7$;
-- Multiple assignments are independent per member, with one atomic transaction.
create or replace function public.mcms_v7_assign(p_members text[],p_name text,p_deadline date,p_priority text,p_note text,p_activity text default '') returns jsonb language plpgsql security definer set search_path='' as $v7$
declare d jsonb;r text;m text;allowed_ids text[];n bigint;g text:=gen_random_uuid()::text;x jsonb;
begin
 select data into strict d from public.mcms_state where id=1 for update; r:=public.mcms_current_role();
 if r not in ('admin','leader','manager') then raise exception 'Không có quyền giao việc' using errcode='42501'; end if;
 if coalesce(cardinality(p_members),0) not between 1 and 100 or (select count(distinct a) from unnest(p_members) a)<>cardinality(p_members) or char_length(btrim(coalesce(p_name,''))) not between 1 and 200 or p_deadline is null or p_priority is null or p_priority not in ('Bình thường','Cao','Khẩn') or char_length(coalesce(p_note,''))>2000 then raise exception 'Dữ liệu nhiệm vụ không hợp lệ'; end if;
 if coalesce(p_activity,'')<>'' and not exists(select 1 from jsonb_array_elements(d->'activities') a where a->>'id'=p_activity) then raise exception 'Lịch không tồn tại'; end if;
 if r='manager' then allowed_ids:=public.mcms_v3_scope(d); end if;
 foreach m in array p_members loop
  if m is null or not exists(select 1 from jsonb_array_elements(d->'members') a where a->>'id'=m and a->>'status'='Đang hoạt động') or (r='manager' and not coalesce(m=any(allowed_ids),false)) then raise exception 'Thành viên không thuộc phạm vi giao việc' using errcode='42501'; end if;
  n:=coalesce((d->'seq'->>'tasks')::bigint,0)+1;
  x:=jsonb_build_object('id',gen_random_uuid()::text,'code','NV-'||lpad(n::text,greatest(4,length(n::text)),'0'),'member',m,'name',btrim(p_name),'deadline',p_deadline,'priority',p_priority,'note',coalesce(p_note,''),'activity',coalesce(p_activity,''),'status','Chưa thực hiện','progress',0,'assignmentGroup',g,'createdAt',now());
  d:=jsonb_set(d,'{tasks}',jsonb_build_array(x)||(d->'tasks'));d:=jsonb_set(d,'{seq,tasks}',to_jsonb(n));
 end loop;
 return public.mcms_v3_store(d,'Giao nhiệm vụ cho '||cardinality(p_members)::text||' thành viên');
end $v7$;
-- Member generates an event-specific personal QR. Staff scans successive codes.
create or replace function public.mcms_v7_attendance_issue(p_activity text) returns jsonb language plpgsql security definer set search_path='' as $v7$
declare d jsonb;m text;a jsonb;t public.mcms_v7_attendance_codes%rowtype;localnow timestamp:=now() at time zone 'Asia/Ho_Chi_Minh';
begin
 select data into strict d from public.mcms_state where id=1;
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select member_id into m from public.mcms_roles where user_id=auth.uid();
 select x into a from jsonb_array_elements(d->'activities') x where x->>'id'=p_activity and x->>'status' in ('Sắp diễn ra','Đang thực hiện');
 if m is null or not exists(select 1 from jsonb_array_elements(d->'members') x where x->>'id'=m and x->>'status'='Đang hoạt động') or a is null or localnow not between (a->>'start')::timestamp-interval '30 minutes' and (a->>'end')::timestamp+interval '30 minutes' or not exists(select 1 from jsonb_array_elements(d->'registrations') x where x->>'activity'=p_activity and x->>'member'=m and x->>'status'='Đã xác nhận') then raise exception 'Cần đăng ký đã xác nhận, đúng khung giờ và chưa điểm danh'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,71));
 delete from public.mcms_v7_attendance_codes where expires_at<now()-interval '1 day';
 select * into t from public.mcms_v7_attendance_codes where issuer=auth.uid() and activity_id=p_activity and member_id=m and used_at is null and expires_at>now()+interval '10 seconds' order by expires_at desc limit 1;
 if not found then insert into public.mcms_v7_attendance_codes(member_id,activity_id,issuer,expires_at) values(m,p_activity,auth.uid(),now()+interval '2 minutes') returning * into t; end if;
 return jsonb_build_object('token',t.token,'expires_at',t.expires_at);
end $v7$;
create or replace function public.mcms_v7_attendance_scan(p_token uuid,p_activity text) returns jsonb language plpgsql security definer set search_path='' as $v7$
declare d jsonb;q public.mcms_v7_attendance_codes%rowtype;a jsonb;x jsonb;m jsonb;idx int;localnow timestamp:=now() at time zone 'Asia/Ho_Chi_Minh';
begin
 select data into strict d from public.mcms_state where id=1 for update;
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Chỉ Ban Chủ nhiệm và Admin được quét điểm danh' using errcode='42501'; end if;
 select * into q from public.mcms_v7_attendance_codes where token=p_token for update;
 if not found or q.used_at is not null or q.expires_at<=now() or q.activity_id is distinct from p_activity then raise exception 'Mã hết hạn, đã dùng hoặc sai hoạt động'; end if;
 select y into a from jsonb_array_elements(d->'activities') y where y->>'id'=q.activity_id and y->>'status' in ('Sắp diễn ra','Đang thực hiện');
 select y into m from jsonb_array_elements(d->'members') y where y->>'id'=q.member_id and y->>'status'='Đang hoạt động';
 if a is null or m is null or localnow not between (a->>'start')::timestamp-interval '30 minutes' and (a->>'end')::timestamp+interval '30 minutes' or not exists(select 1 from public.mcms_roles r where r.user_id=q.issuer and r.member_id=q.member_id and not r.disabled) then raise exception 'Mã không còn khả dụng'; end if;
 select value,(ordinality-1)::int into x,idx from jsonb_array_elements(d->'registrations') with ordinality where value->>'activity'=q.activity_id and value->>'member'=q.member_id and value->>'status'='Đã xác nhận';
 if x is null then raise exception 'Chưa được xác nhận hoặc đã điểm danh'; end if;
 d:=jsonb_set(d,array['registrations',idx::text],x||jsonb_build_object('status','Đã điểm danh','attendedAt',now(),'attendanceMethod','QR-staff'));
 update public.mcms_v7_attendance_codes set used_at=now() where token=q.token;
 return public.mcms_v3_store(d,'Điểm danh QR tại bàn: '||(m->>'name'))||jsonb_build_object('attendee',m->>'name');
end $v7$;
-- Explicit grants; never expose tables or service-only helpers to browser callers.
revoke all on function public.mcms_v7_chat_read(uuid,bigint),public.mcms_v7_chat_send(uuid,text,uuid,bigint),public.mcms_v7_chat_recall(bigint),public.mcms_v7_chat_mark(uuid,bigint),public.mcms_v7_workspace(boolean),public.mcms_v7_drive_set(text),public.mcms_v7_assign(text[],text,date,text,text,text),public.mcms_v7_attendance_issue(text),public.mcms_v7_attendance_scan(uuid,text) from public,anon,authenticated;
grant execute on function public.mcms_v7_chat_read(uuid,bigint),public.mcms_v7_chat_send(uuid,text,uuid,bigint),public.mcms_v7_chat_recall(bigint),public.mcms_v7_chat_mark(uuid,bigint),public.mcms_v7_workspace(boolean),public.mcms_v7_drive_set(text),public.mcms_v7_assign(text[],text,date,text,text,text),public.mcms_v7_attendance_issue(text),public.mcms_v7_attendance_scan(uuid,text) to authenticated;
commit;
