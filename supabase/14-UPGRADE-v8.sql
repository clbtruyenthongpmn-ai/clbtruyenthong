begin;
select pg_advisory_xact_lock(8002026);
do $check$ begin
 if to_regprocedure('public.mcms_v7_chat_send(uuid,text,uuid,bigint)') is null or to_regprocedure('public.mcms_v7_workspace(boolean)') is null or to_regprocedure('public.mcms_v7_attendance_scan(uuid,text)') is null then raise exception 'Cần hoàn tất v7.0 trước'; end if;
end $check$;
-- Document attachments are isolated from the main JSONB and the chat history.
-- No images/video, no arbitrary extensions, no public download URL.
create table if not exists public.mcms_v8_documents (
 message_id bigint primary key references public.mcms_v6_chat(id) on delete cascade,
 filename text not null check(char_length(filename) between 1 and 150),
 mime text not null check(mime in ('application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document','text/plain')),
 payload bytea not null check(octet_length(payload) between 1 and 524288),
 created_at timestamptz not null default now()
);
create table if not exists public.mcms_v8_pins (
 user_id uuid not null, message_id bigint not null references public.mcms_v6_chat(id) on delete cascade,
 pinned_at timestamptz not null default now(), primary key(user_id,message_id)
);
create table if not exists public.mcms_v8_task_reviews (
 id bigint generated always as identity primary key, task_id text not null, reviewer uuid not null,
 accepted boolean not null, quality smallint check(quality between 1 and 5), note text not null check(char_length(note)<=1000), created_at timestamptz not null default now()
);
create index if not exists mcms_v8_review_task_idx on public.mcms_v8_task_reviews(task_id,id desc);
create table if not exists public.mcms_v8_resources (
 id uuid primary key default gen_random_uuid(), category text not null check(category in ('Hoạt động','Nhiệm vụ','Sản phẩm','Văn bản','Khác')),
 title text not null check(char_length(title) between 1 and 160), url text not null check(char_length(url)<=1000),
 reference_id text not null default '', created_at timestamptz not null default now(), creator uuid not null
);
alter table public.mcms_v8_documents enable row level security;
alter table public.mcms_v8_pins enable row level security;
alter table public.mcms_v8_task_reviews enable row level security;
alter table public.mcms_v8_resources enable row level security;
revoke all on public.mcms_v8_documents,public.mcms_v8_pins,public.mcms_v8_task_reviews,public.mcms_v8_resources from public,anon,authenticated;
-- Return only metadata to chat reads. A document is downloaded by a separate guarded RPC.
create or replace function public.mcms_v8_chat_read(p_peer uuid default null,p_before bigint default null) returns jsonb
language plpgsql stable security definer set search_path='' as $v8$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(x||jsonb_build_object('document',case when d.message_id is not null then jsonb_build_object('name',d.filename,'mime',d.mime,'size',octet_length(d.payload)) end,'pinned',p.message_id is not null) order by (x->>'id')::bigint) from jsonb_array_elements(public.mcms_v7_chat_read(p_peer,p_before)) x left join public.mcms_v8_documents d on d.message_id=(x->>'id')::bigint left join public.mcms_v8_pins p on p.user_id=auth.uid() and p.message_id=(x->>'id')::bigint),'[]'::jsonb);
end $v8$;
create or replace function public.mcms_v8_doc_send(p_peer uuid,p_filename text,p_mime text,p_base64 text,p_client_id uuid,p_reply bigint default null,p_caption text default '') returns bigint
language plpgsql security definer set search_path='' as $v8$
declare b bytea; mid bigint; existing public.mcms_v8_documents%rowtype; used bigint; nm text:=btrim(coalesce(p_filename,'')); cap text:=btrim(coalesce(p_caption,''));
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_client_id is null or length(nm) not between 1 and 150 or nm ~ '[[:cntrl:]/\\]' or length(cap)>1000 or p_base64 is null or length(p_base64)>699052 or p_base64 !~ '^[A-Za-z0-9+/]+={0,2}$' then raise exception 'Tên, nội dung hoặc dung lượng văn bản không hợp lệ'; end if;
 b:=decode(p_base64,'base64');
 if octet_length(b) not between 1 and 524288 then raise exception 'Văn bản tối đa 512 KiB'; end if;
 if p_mime='application/pdf' and lower(nm) like '%.pdf' then
  if substring(b from 1 for 5)<>decode('255044462d','hex') or position(decode('2525454f46','hex') in substring(b from greatest(1,octet_length(b)-2048)))=0 then raise exception 'Tệp PDF không hợp lệ'; end if;
 elsif p_mime='application/vnd.openxmlformats-officedocument.wordprocessingml.document' and lower(nm) like '%.docx' then
  if substring(b from 1 for 4)<>decode('504b0304','hex') or position(convert_to('word/document.xml','UTF8') in b)=0 or position(convert_to('[Content_Types].xml','UTF8') in b)=0 or position(convert_to('vbaProject.bin','UTF8') in b)>0 then raise exception 'Chỉ nhận DOCX thường, không nhận macro'; end if;
 elsif p_mime='text/plain' and lower(nm) like '%.txt' then
  perform convert_from(b,'UTF8');
 else raise exception 'Chỉ chấp nhận PDF, DOCX, TXT UTF-8'; end if;
 -- Same lock order as old chat RPC; global quota serializes concurrent document sends.
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,6));
 select id into mid from public.mcms_v6_chat where sender=auth.uid() and client_id=p_client_id;
 if found then
  select * into existing from public.mcms_v8_documents where message_id=mid;
  if existing.message_id is null or existing.filename<>nm or existing.mime<>p_mime or existing.payload<>b or not exists(select 1 from public.mcms_v6_chat where id=mid and recipient is not distinct from p_peer and reply_to is not distinct from p_reply and recalled_at is null and body='Văn bản: '||nm||case when cap='' then '' else E'\n'||cap end) then raise exception 'Mã gửi đã được dùng'; end if;
  return mid;
 end if;
 perform pg_advisory_xact_lock(8002027);
 select coalesce(sum(octet_length(payload)),0) into used from public.mcms_v8_documents;
 if used+octet_length(b)>10485760 then raise exception 'Kho văn bản đã đủ 10 MiB. Hãy gửi liên kết Google Drive.'; end if;
 mid:=public.mcms_v7_chat_send(p_peer,'Văn bản: '||nm||case when cap='' then '' else E'\n'||cap end,p_client_id,p_reply);
 insert into public.mcms_v8_documents(message_id,filename,mime,payload) values(mid,nm,p_mime,b);
 return mid;
end $v8$;
create or replace function public.mcms_v8_doc_get(p_id bigint) returns jsonb language plpgsql stable security definer set search_path='' as $v8$
declare result jsonb;
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select jsonb_build_object('name',d.filename,'mime',d.mime,'base64',replace(encode(d.payload,'base64'),E'\n','')) into result
 from public.mcms_v8_documents d join public.mcms_v6_chat c on c.id=d.message_id
 where c.id=p_id and c.recalled_at is null and (c.recipient is null or c.sender=auth.uid() or c.recipient=auth.uid());
 if result is null then raise exception 'Không có quyền hoặc văn bản đã thu hồi' using errcode='42501'; end if;
 return result;
end $v8$;
create or replace function public.mcms_v8_doc_quota() returns jsonb language plpgsql stable security definer set search_path='' as $v8$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return (select jsonb_build_object('used',coalesce(sum(octet_length(payload)),0),'limit',10485760,'file_limit',524288) from public.mcms_v8_documents);
end $v8$;
-- A recall immediately removes the payload from active storage and personal pins.
create or replace function public.mcms_v8_recall_cleanup() returns trigger language plpgsql security definer set search_path='' as $v8$
begin
 if old.recalled_at is null and new.recalled_at is not null then
  delete from public.mcms_v8_documents where message_id=new.id;
  delete from public.mcms_v8_pins where message_id=new.id;
 end if;
 return new;
end $v8$;
drop trigger if exists mcms_v8_recall_cleanup on public.mcms_v6_chat;
create trigger mcms_v8_recall_cleanup after update of recalled_at on public.mcms_v6_chat for each row execute function public.mcms_v8_recall_cleanup();
create or replace function public.mcms_v8_chat_pin(p_id bigint,p_pin boolean) returns void language plpgsql security definer set search_path='' as $v8$
begin
 if public.mcms_current_role()='guest' or not exists(select 1 from public.mcms_v6_chat c where c.id=p_id and c.recalled_at is null and (c.recipient is null or c.sender=auth.uid() or c.recipient=auth.uid())) then raise exception 'Không có quyền ghim' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,8));
 if p_pin then
  if (select count(*) from public.mcms_v8_pins where user_id=auth.uid())>=100 and not exists(select 1 from public.mcms_v8_pins where user_id=auth.uid() and message_id=p_id) then raise exception 'Tối đa 100 tin ghim cá nhân'; end if;
  insert into public.mcms_v8_pins(user_id,message_id) values(auth.uid(),p_id) on conflict do nothing;
 else delete from public.mcms_v8_pins where user_id=auth.uid() and message_id=p_id; end if;
end $v8$;
create or replace function public.mcms_v8_chat_search(p_peer uuid,p_query text default '',p_pinned boolean default false) returns jsonb language plpgsql stable security definer set search_path='' as $v8$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if length(coalesce(p_query,''))>200 or (not p_pinned and length(btrim(coalesce(p_query,'')))<2) then raise exception 'Nhập từ 2 đến 200 ký tự'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.id desc) from (select c.id,c.sender,c.sender_name,c.body,c.created_at,p.message_id is not null pinned,case when d.message_id is not null then jsonb_build_object('name',d.filename,'mime',d.mime,'size',octet_length(d.payload)) end document
 from public.mcms_v6_chat c left join public.mcms_v8_pins p on p.user_id=auth.uid() and p.message_id=c.id left join public.mcms_v8_documents d on d.message_id=c.id
 where c.recalled_at is null and ((p_peer is null and c.recipient is null) or (p_peer is not null and ((c.sender=auth.uid() and c.recipient=p_peer) or (c.sender=p_peer and c.recipient=auth.uid())))) and (not p_pinned or p.message_id is not null) and (coalesce(btrim(p_query),'')='' or strpos(lower(c.body),lower(btrim(p_query)))>0 or strpos(lower(c.sender_name),lower(btrim(p_query)))>0)
 order by c.id desc limit 50) t),'[]'::jsonb);
end $v8$;
-- Scoped task acceptance/revision request; no rewriting the original assignment note.
create or replace function public.mcms_v8_task_review(p_id text,p_accept boolean,p_note text,p_quality integer default null) returns jsonb language plpgsql security definer set search_path='' as $v8$
declare d jsonb; x jsonb; idx int; r text:=public.mcms_current_role(); n text:=btrim(coalesce(p_note,''));
begin
 if r not in ('admin','leader','manager') or p_accept is null or length(n)>1000 or (not p_accept and n='') or (p_accept and (p_quality is null or p_quality not between 1 and 5)) or (not p_accept and p_quality is not null) then raise exception 'Không có quyền hoặc thiếu nội dung nhận xét' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1 for update;
 select value,(ordinality-1)::int into x,idx from jsonb_array_elements(d->'tasks') with ordinality where value->>'id'=p_id;
 if x is null or x->>'status'<>'Chờ duyệt' or (r='manager' and not coalesce((x->>'member')=any(public.mcms_v3_scope(d)),false)) then raise exception 'Nhiệm vụ không chờ duyệt hoặc ngoài phạm vi' using errcode='42501'; end if;
 if p_accept and coalesce(x->>'link','')='' then raise exception 'Cần có đường dẫn kết quả trước khi nghiệm thu'; end if;
 x:=x||jsonb_build_object('status',case when p_accept then 'Hoàn thành' else 'Đang thực hiện' end,'progress',case when p_accept then 100 else least(99,coalesce((x->>'progress')::int,0)) end);
 d:=jsonb_set(d,array['tasks',idx::text],x);
 insert into public.mcms_v8_task_reviews(task_id,reviewer,accepted,note,quality) values(p_id,auth.uid(),p_accept,n,p_quality);
 return public.mcms_v3_store(d,case when p_accept then 'Nghiệm thu nhiệm vụ' else 'Yêu cầu chỉnh sửa nhiệm vụ' end);
end $v8$;
create or replace function public.mcms_v8_task_reviews(p_id text) returns jsonb language plpgsql stable security definer set search_path='' as $v8$
declare d jsonb; x jsonb; r text:=public.mcms_current_role();
begin
 if r='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 select value into x from jsonb_array_elements(d->'tasks') where value->>'id'=p_id;
 if x is null or (r in ('member','manager') and not coalesce((x->>'member')=any(public.mcms_v3_scope(d)),false)) then raise exception 'Nhiệm vụ ngoài phạm vi' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.id desc) from (select id,accepted,note,quality,created_at from public.mcms_v8_task_reviews where task_id=p_id order by id desc limit 50) t),'[]'::jsonb);
end $v8$;
create or replace function public.mcms_v8_quality_summary() returns jsonb language plpgsql stable security definer set search_path='' as $v8$
declare d jsonb; v jsonb; r text:=public.mcms_current_role();
begin
 if r='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 v:=public.mcms_projection(d,r);
 return coalesce((select jsonb_agg(to_jsonb(q)) from (select x->>'member' member_id,count(*) rated,sum(t.quality) points,round(avg(t.quality),2) average from jsonb_array_elements(v->'tasks') x cross join lateral (select accepted,quality from public.mcms_v8_task_reviews where task_id=x->>'id' order by id desc limit 1) t where x->>'status'='Hoàn thành' and t.accepted and t.quality is not null group by 1) q),'[]'::jsonb);
end $v8$;
-- Resource catalog stores URLs only. All internal members can see general catalog; linked resources follow caller projection.
create or replace function public.mcms_v8_resources_read() returns jsonb language plpgsql stable security definer set search_path='' as $v8$
declare r text:=public.mcms_current_role(); d jsonb; v jsonb;
begin
 if r='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 v:=public.mcms_projection(d,r);
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.created_at desc) from (select id,category,title,url,reference_id,created_at from public.mcms_v8_resources z where z.reference_id='' or exists(select 1 from jsonb_array_elements(coalesce(v->(case z.category when 'Hoạt động' then 'activities' when 'Nhiệm vụ' then 'tasks' when 'Sản phẩm' then 'products' else '__none__' end),'[]'::jsonb)) x where x->>'id'=z.reference_id) order by created_at desc limit 500) t),'[]'::jsonb);
end $v8$;
create or replace function public.mcms_v8_resource_save(p_category text,p_title text,p_url text,p_reference text default '',p_delete uuid default null) returns void language plpgsql security definer set search_path='' as $v8$
declare d jsonb; k text; ref text:=coalesce(p_reference,''); n text:=btrim(coalesce(p_title,'')); u text:=btrim(coalesce(p_url,''));
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Chỉ Ban Chủ nhiệm được quản lý liên kết' using errcode='42501'; end if;
 if p_delete is not null then delete from public.mcms_v8_resources where id=p_delete; return; end if;
 if p_category is null or p_category not in ('Hoạt động','Nhiệm vụ','Sản phẩm','Văn bản','Khác') or length(n) not between 1 and 160 or length(u)>1000 or u !~ '^https://(drive\.google\.com/(drive/(u/[0-9]+/)?folders/|file/d/)[A-Za-z0-9_-]+|docs\.google\.com/(document|spreadsheets|presentation)/d/[A-Za-z0-9_-]+)(/[^?#[:space:]]*)?(\?[^#[:space:]]*)?$' then raise exception 'Chỉ nhận đường dẫn thư mục/tệp Google Drive hoặc Google Docs hợp lệ'; end if;
 if ref<>'' then
  k:=case p_category when 'Hoạt động' then 'activities' when 'Nhiệm vụ' then 'tasks' when 'Sản phẩm' then 'products' else null end;
  select data into strict d from public.mcms_state where id=1;
  if k is null or not exists(select 1 from jsonb_array_elements(d->k) x where x->>'id'=ref) then raise exception 'Không tìm thấy nội dung liên quan'; end if;
 end if;
 perform pg_advisory_xact_lock(8002028);
 if (select count(*) from public.mcms_v8_resources)>=500 then raise exception 'Tối đa 500 liên kết'; end if;
 insert into public.mcms_v8_resources(category,title,url,reference_id,creator) values(p_category,n,u,ref,auth.uid());
end $v8$;
-- Verify chat dispatch ownership and freshness before the server contacts push endpoints.
create or replace function public.mcms_v8_chat_push_allowed(p_id bigint) returns boolean language sql stable security definer set search_path='' as $v8$
 select public.mcms_current_role()<>'guest' and exists(select 1 from public.mcms_v6_chat c where c.id=p_id and c.sender=auth.uid() and c.recalled_at is null and c.created_at>now()-interval '2 minutes');
$v8$;
-- Independent push high-water marks avoid resending the same chat after a notice is read.
alter table public.mcms_v5_push_subscriptions add column if not exists v8_last_chat bigint not null default 0;
alter table public.mcms_v5_push_subscriptions add column if not exists v8_last_reminder text not null default '';
create or replace function public.mcms_v8_push_pending(p_chat_id bigint default null) returns jsonb language plpgsql security definer set search_path='' as $v8$
declare result jsonb; local_now timestamp:=now() at time zone 'Asia/Ho_Chi_Minh';
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Server only' using errcode='42501'; end if;
 with candidates as (
 select p.id,p.endpoint,n.fingerprint,ch.latest,rm.fingerprint reminder
 from public.mcms_v5_push_subscriptions p join public.mcms_roles r on r.user_id=p.user_id and not r.disabled cross join public.mcms_state s
 cross join lateral (select md5(coalesce(string_agg((x->>'id')||':'||md5(x::text),',' order by x->>'id'),'')) fingerprint,count(*) unread from jsonb_array_elements(s.data->'announcements') x where not exists(select 1 from public.mcms_v4_notice_reads nr where nr.user_id=p.user_id and nr.notice_id=x->>'id' and nr.fingerprint=md5(x::text))) n
 cross join lateral (select coalesce(max(c.id),0) latest from public.mcms_v6_chat c left join public.mcms_v7_chat_reads cr on cr.user_id=p.user_id and cr.room=case when c.recipient is null then 'group' else c.sender::text end where c.sender<>p.user_id and (c.recipient is null or c.recipient=p.user_id) and c.recalled_at is null and c.created_at>now()-interval '24 hours' and c.id>coalesce(cr.last_id,0)) ch
 cross join lateral (select case when count(*)=0 then '' else md5(local_now::date::text||':'||string_agg(z.v,',' order by z.v)) end fingerprint from (
 select 't:'||(x->>'id')||':'||(x->>'deadline') v from jsonb_array_elements(s.data->'tasks') x where x->>'member'=r.member_id and x->>'status' not in ('Hoàn thành','Đã hủy') and coalesce(x->>'deadline','')<>'' and x->>'deadline'<=(local_now::date+1)::text
 union all select 'a:'||(x->>'id')||':'||(x->>'start') v from jsonb_array_elements(s.data->'activities') x where x->>'status' in ('Sắp diễn ra','Đang thực hiện') and x->>'start'>=to_char(local_now,'YYYY-MM-DD"T"HH24:MI') and x->>'start'<=to_char(local_now+interval '24 hours','YYYY-MM-DD"T"HH24:MI') and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'registrations') a where a->>'activity'=x->>'id' and a->>'member'=r.member_id and a->>'status' in ('Đã xác nhận','Đã điểm danh')))
 ) z) rm
 where s.id=1 and (p.last_attempt_at is null or p.last_attempt_at<now()-interval '1 minute')
 and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') dep where dep->>'id'=r.department_id and dep->>'status'='Đang hoạt động')))))
 and (p_chat_id is null or exists(select 1 from public.mcms_v6_chat c where c.id=p_chat_id and c.recalled_at is null and c.created_at>now()-interval '2 minutes' and c.sender<>p.user_id and (c.recipient is null or c.recipient=p.user_id)))
 and ((n.unread>0 and p.last_fingerprint<>n.fingerprint) or ch.latest>p.v8_last_chat or (rm.fingerprint<>'' and rm.fingerprint<>p.v8_last_reminder))
 order by p.last_attempt_at nulls first,p.created_at limit 25 for update of p skip locked
 ), claimed as (
 update public.mcms_v5_push_subscriptions p set last_attempt_at=now() from candidates c where p.id=c.id returning p.id,p.endpoint,c.fingerprint,c.latest,c.reminder
 ) select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) into result from claimed q;
 return result;
end $v8$;
create or replace function public.mcms_v8_push_result(p_id uuid,p_fingerprint text,p_latest bigint,p_reminder text,p_remove boolean) returns void language plpgsql security definer set search_path='' as $v8$
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Server only' using errcode='42501'; end if;
 if p_remove then delete from public.mcms_v5_push_subscriptions where id=p_id;
 else update public.mcms_v5_push_subscriptions set last_fingerprint=p_fingerprint,v8_last_chat=greatest(v8_last_chat,p_latest),v8_last_reminder=p_reminder where id=p_id; end if;
end $v8$;
-- On explicit subscription, clear previous account's markers to avoid missed notifications.
create or replace function public.mcms_v8_push_reset() returns trigger language plpgsql security definer set search_path='' as $v8$
begin
 if old.user_id is distinct from new.user_id then new.v8_last_chat:=0;new.v8_last_reminder:='';new.last_attempt_at:=null; end if;
 return new;
end $v8$;
drop trigger if exists mcms_v8_push_reset on public.mcms_v5_push_subscriptions;
create trigger mcms_v8_push_reset before update of user_id on public.mcms_v5_push_subscriptions for each row execute function public.mcms_v8_push_reset();
-- All privileged functions are denied to public/anon. Trigger and server functions are never browser callable.
revoke all on function public.mcms_v8_chat_read(uuid,bigint),public.mcms_v8_doc_send(uuid,text,text,text,uuid,bigint,text),public.mcms_v8_doc_get(bigint),public.mcms_v8_doc_quota(),public.mcms_v8_chat_pin(bigint,boolean),public.mcms_v8_chat_search(uuid,text,boolean),public.mcms_v8_task_review(text,boolean,text,integer),public.mcms_v8_task_reviews(text),public.mcms_v8_quality_summary(),public.mcms_v8_resources_read(),public.mcms_v8_resource_save(text,text,text,text,uuid),public.mcms_v8_chat_push_allowed(bigint),public.mcms_v8_recall_cleanup(),public.mcms_v8_push_reset(),public.mcms_v8_push_pending(bigint),public.mcms_v8_push_result(uuid,text,bigint,text,boolean) from public,anon,authenticated;
grant execute on function public.mcms_v8_chat_read(uuid,bigint),public.mcms_v8_doc_send(uuid,text,text,text,uuid,bigint,text),public.mcms_v8_doc_get(bigint),public.mcms_v8_doc_quota(),public.mcms_v8_chat_pin(bigint,boolean),public.mcms_v8_chat_search(uuid,text,boolean),public.mcms_v8_task_review(text,boolean,text,integer),public.mcms_v8_task_reviews(text),public.mcms_v8_quality_summary(),public.mcms_v8_resources_read(),public.mcms_v8_resource_save(text,text,text,text,uuid),public.mcms_v8_chat_push_allowed(bigint) to authenticated;
grant execute on function public.mcms_v8_push_pending(bigint),public.mcms_v8_push_result(uuid,text,bigint,text,boolean) to service_role;
commit;
