-- MCMS v11: additive migration, after v10. Does not create/modify pg_cron extension grants.
begin;
select pg_advisory_xact_lock(11002026);
do $$ begin
 if to_regprocedure('public.mcms_v10_attendance(text)') is null or to_regprocedure('public.mcms_v8_chat_read(uuid,bigint)') is null then raise exception 'Cần hoàn tất v10 trước'; end if;
end $$;
create table if not exists public.mcms_v11_chief (
 singleton boolean primary key default true check(singleton),
 user_id uuid not null references auth.users(id) on delete cascade,
 changed_at timestamptz not null default now(),
 changed_by uuid not null
);
alter table public.mcms_v11_chief enable row level security;
revoke all on public.mcms_v11_chief from public,anon,authenticated;
create or replace function public.mcms_v11_is_chief() returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(auth.uid() is not null and public.mcms_current_role() in ('admin','leader') and exists(select 1 from public.mcms_v11_chief where user_id=auth.uid()),false)
$$;
create or replace function public.mcms_v11_chief_status() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('can_attend',public.mcms_v11_is_chief(),'owner',case when public.mcms_current_role()='admin' then (select user_id from public.mcms_v11_chief) else null end)
$$;
create or replace function public.mcms_v11_set_chief(p_user uuid) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if public.mcms_current_role()<>'admin' or auth.uid() is null then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 if not exists(select 1 from public.mcms_roles where user_id=p_user and role in ('leader','admin') and not disabled) then raise exception 'Chọn tài khoản Chủ nhiệm đang hoạt động (Admin hoặc Ban Chủ nhiệm)'; end if;
 insert into public.mcms_v11_chief(singleton,user_id,changed_by) values(true,p_user,auth.uid()) on conflict(singleton) do update set user_id=excluded.user_id,changed_at=now(),changed_by=excluded.changed_by;
 return public.mcms_v11_chief_status();
end $$;
create or replace function public.mcms_v10_guard() returns trigger language plpgsql set search_path='' as $v10$
begin
 if new.data->'registrations' is distinct from old.data->'registrations' then
  if not public.mcms_v11_is_chief() and exists(
   select 1 from jsonb_array_elements(old.data->'registrations') o full join jsonb_array_elements(new.data->'registrations') n on o->>'id'=n->>'id'
   where (o->>'status'='Đã điểm danh' or n->>'status'='Đã điểm danh')
    and jsonb_build_array(o->'id',o->'activity',o->'member',o->'guestName',o->'phone',o->'status',o->'attendedAt',o->'attendanceMethod',o->'attendedBy')
        is distinct from jsonb_build_array(n->'id',n->'activity',n->'member',n->'guestName',n->'phone',n->'status',n->'attendedAt',n->'attendanceMethod',n->'attendedBy')
  ) then raise exception 'Chỉ tài khoản Chủ nhiệm được chỉ định được xác nhận hoặc thay đổi điểm danh' using errcode='42501'; end if;
 end if;
 return new;
end $v10$;
create or replace function public.mcms_v10_attendance(p_id text) returns jsonb language plpgsql security definer set search_path='' as $v10$
declare d jsonb; x jsonb; a jsonb; idx int;
begin
 if auth.uid() is null then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1 for update;
 if not public.mcms_v11_is_chief() then raise exception 'Chỉ Chủ nhiệm được duyệt điểm danh' using errcode='42501'; end if;
 select r,(ord-1)::int into x,idx from jsonb_array_elements(d->'registrations') with ordinality t(r,ord) where r->>'id'=p_id;
 if x is null then raise exception 'Không tìm thấy đăng ký'; end if;
 if x->>'status'='Đã điểm danh' then return public.mcms_read(); end if;
 if x->>'status' not in ('Chờ duyệt','Đã xác nhận') then raise exception 'Đăng ký không hợp lệ'; end if;
 select r into a from jsonb_array_elements(d->'activities') r where r->>'id'=x->>'activity';
 if a is null or a->>'status'='Đã hủy' or public.mcms_v10_end(a->>'start') is null or (now() at time zone 'Asia/Ho_Chi_Minh') < (a->>'start')::timestamp then raise exception 'Chưa đến giờ hoặc hoạt động đã hủy'; end if;
 d:=jsonb_set(d,array['registrations',idx::text],x||jsonb_build_object('status','Đã điểm danh','attendedAt',now(),'attendanceMethod','manual','attendedBy',auth.uid()));
 return public.mcms_v3_store(d,'Chủ nhiệm duyệt điểm danh');
end $v10$;

-- Formatting and attachment metadata remain separately isolated from business state.
create table if not exists public.mcms_v11_chat_meta (
 message_id bigint primary key references public.mcms_v6_chat(id) on delete cascade,
 note text not null default '' check(length(note)<=500),
 bold boolean not null default false, italic boolean not null default false, underline boolean not null default false,
 color text not null default 'default' check(color in ('default','blue','green','red','purple')),
 filename text, mime text, size_bytes integer, expires_at timestamptz, payload bytea,
 check(payload is null or octet_length(payload)=size_bytes),
 check(size_bytes is null or size_bytes between 1 and 2097152)
);
alter table public.mcms_v11_chat_meta enable row level security;
revoke all on public.mcms_v11_chat_meta from public,anon,authenticated;
create index if not exists mcms_v11_expiry on public.mcms_v11_chat_meta(expires_at) where payload is not null;
create index if not exists mcms_v11_legacy_expiry on public.mcms_v8_documents(created_at);
create or replace function public.mcms_v11_chat_send(p_peer uuid,p_body text,p_client_id uuid,p_reply bigint,p_note text,p_bold boolean,p_italic boolean,p_underline boolean,p_color text,p_filename text,p_mime text,p_base64 text) returns bigint
language plpgsql security definer set search_path='' as $$
declare b bytea; mid bigint; old public.mcms_v11_chat_meta%rowtype; nm text:=nullif(btrim(coalesce(p_filename,'')),''); msg_body text:=btrim(coalesce(p_body,'')); n text:=btrim(coalesce(p_note,'')); used bigint; lim integer;
begin
 if auth.uid() is null or public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_client_id is null or length(msg_body)>2000 or length(n)>500 or p_color is null or p_color not in ('default','blue','green','red','purple') or p_bold is null or p_italic is null or p_underline is null then raise exception 'Nội dung hoặc định dạng không hợp lệ'; end if;
 if nm is not null then
  if length(nm)>150 or nm ~ '[[:cntrl:]/\\]' or p_base64 is null or length(p_base64)>2796204 or p_base64 !~ '^[A-Za-z0-9+/]+={0,2}$' then raise exception 'Tên hoặc dữ liệu tệp không hợp lệ'; end if;
  b:=decode(p_base64,'base64');
  lim:=case when p_mime in ('image/jpeg','image/png','image/webp') then 1048576 when p_mime in ('audio/mpeg','audio/wav','audio/ogg','audio/mp4') then 2097152 when p_mime in ('application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document','text/plain') then 524288 else 0 end;
  if octet_length(b) not between 1 and lim then raise exception 'Loại hoặc dung lượng tệp không được hỗ trợ'; end if;
  if not coalesce(case p_mime
    when 'image/jpeg' then lower(nm) ~ '\.(jpg|jpeg)$' and substring(b from 1 for 3)=decode('ffd8ff','hex')
    when 'image/png' then lower(nm) like '%.png' and substring(b from 1 for 8)=decode('89504e470d0a1a0a','hex')
    when 'image/webp' then lower(nm) like '%.webp' and substring(b from 1 for 4)=convert_to('RIFF','UTF8') and substring(b from 9 for 4)=convert_to('WEBP','UTF8')
    when 'audio/mpeg' then lower(nm) like '%.mp3' and (substring(b from 1 for 3)=convert_to('ID3','UTF8') or (get_byte(b,0)=255 and get_byte(b,1)&224=224))
    when 'audio/wav' then lower(nm) like '%.wav' and substring(b from 1 for 4)=convert_to('RIFF','UTF8') and substring(b from 9 for 4)=convert_to('WAVE','UTF8')
    when 'audio/ogg' then lower(nm) ~ '\.(ogg|oga)$' and substring(b from 1 for 4)=convert_to('OggS','UTF8')
    when 'audio/mp4' then lower(nm) like '%.m4a' and substring(b from 5 for 4)=convert_to('ftyp','UTF8')
    when 'application/pdf' then lower(nm) like '%.pdf' and substring(b from 1 for 5)=convert_to('%PDF-','UTF8')
    when 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' then lower(nm) like '%.docx' and substring(b from 1 for 4)=decode('504b0304','hex') and position(convert_to('word/document.xml','UTF8') in b)>0 and position(convert_to('vbaProject.bin','UTF8') in b)=0
    when 'text/plain' then lower(nm) like '%.txt' and convert_from(b,'UTF8') is not null
    else false end,false) then raise exception 'Định dạng tệp không hợp lệ'; end if;
  if msg_body='' then msg_body:='Tệp: '||nm; end if;
 elsif p_base64 is not null or p_mime is not null then raise exception 'Thiếu tên tệp';
 end if;
 if msg_body='' then if n='' then raise exception 'Nhập nội dung'; else msg_body:='Ghi chú'; end if; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,6));
 select id into mid from public.mcms_v6_chat where sender=auth.uid() and client_id=p_client_id;
 if found then
  select * into old from public.mcms_v11_chat_meta where message_id=mid;
  if old.message_id is null or old.note<>n or old.bold<>p_bold or old.italic<>p_italic or old.underline<>p_underline or old.color<>p_color or old.filename is distinct from nm or old.mime is distinct from p_mime or old.payload is distinct from b or not exists(select 1 from public.mcms_v6_chat where id=mid and body=msg_body and recipient is not distinct from p_peer and reply_to is not distinct from p_reply and recalled_at is null) then raise exception 'Mã gửi đã được dùng'; end if;
  return mid;
 end if;
 if b is not null then
  perform pg_advisory_xact_lock(8002027);
  select coalesce(sum(octet_length(payload)),0) into used from public.mcms_v11_chat_meta where payload is not null;
  if used+octet_length(b)>31457280 then raise exception 'Kho tệp chat đã đạt 30 MiB. Dùng liên kết Drive hoặc đợi tệp hết hạn.'; end if;
 end if;
 mid:=public.mcms_v7_chat_send(p_peer,msg_body,p_client_id,p_reply);
 insert into public.mcms_v11_chat_meta(message_id,note,bold,italic,underline,color,filename,mime,size_bytes,expires_at,payload)
 values(mid,n,p_bold,p_italic,p_underline,p_color,nm,p_mime,octet_length(b),case when b is not null then now()+interval '30 days' end,b);
 return mid;
end $$;
create or replace function public.mcms_v11_chat_read(p_peer uuid default null,p_before bigint default null) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(x||jsonb_build_object('document',case when d.created_at>now()-interval '30 days' then x->'document' else null end,'format',case when m.message_id is not null then jsonb_build_object('note',m.note,'bold',m.bold,'italic',m.italic,'underline',m.underline,'color',m.color) end,'attachment',case when m.filename is not null then jsonb_build_object('name',m.filename,'mime',m.mime,'size',m.size_bytes,'expires',m.expires_at,'expired',m.payload is null or m.expires_at<=now()) end) order by (x->>'id')::bigint),'[]'::jsonb)
 from jsonb_array_elements(public.mcms_v8_chat_read(p_peer,p_before)) x left join public.mcms_v11_chat_meta m on m.message_id=(x->>'id')::bigint left join public.mcms_v8_documents d on d.message_id=(x->>'id')::bigint
$$;
create or replace function public.mcms_v11_attachment_get(p_id bigint) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if auth.uid() is null or public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select jsonb_build_object('name',m.filename,'mime',m.mime,'base64',replace(encode(m.payload,'base64'),E'\n','')) into result from public.mcms_v11_chat_meta m join public.mcms_v6_chat c on c.id=m.message_id where c.id=p_id and c.recalled_at is null and (c.recipient is null or c.sender=auth.uid() or c.recipient=auth.uid()) and m.expires_at>now() and m.payload is not null;
 if result is null then raise exception 'Tệp hết hạn hoặc không có quyền' using errcode='42501'; end if;
 return result;
end $$;
create or replace function public.mcms_v8_doc_get(p_id bigint) returns jsonb language plpgsql stable security definer set search_path='' as $v8$
declare result jsonb;
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select jsonb_build_object('name',d.filename,'mime',d.mime,'base64',replace(encode(d.payload,'base64'),E'\n','')) into result
 from public.mcms_v8_documents d join public.mcms_v6_chat c on c.id=d.message_id
 where d.created_at>now()-interval '30 days' and c.id=p_id and c.recalled_at is null and (c.recipient is null or c.sender=auth.uid() or c.recipient=auth.uid());
 if result is null then raise exception 'Không có quyền hoặc văn bản đã thu hồi/hết hạn' using errcode='42501'; end if;
 return result;
end $v8$;

create or replace function public.mcms_v11_purge() returns void language plpgsql security definer set search_path='' as $$
begin
 update public.mcms_v11_chat_meta set payload=null where expires_at<=now() and payload is not null;
 delete from public.mcms_v8_documents where created_at<=now()-interval '30 days';
end $$;
create or replace function public.mcms_v11_recall_cleanup() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.recalled_at is null and new.recalled_at is not null then delete from public.mcms_v11_chat_meta where message_id=new.id; end if;
 return new;
end $$;
drop trigger if exists mcms_v11_recall_cleanup on public.mcms_v6_chat;
create trigger mcms_v11_recall_cleanup after update of recalled_at on public.mcms_v6_chat for each row execute function public.mcms_v11_recall_cleanup();
revoke all on function public.mcms_v11_is_chief(),public.mcms_v11_chief_status(),public.mcms_v11_set_chief(uuid),public.mcms_v11_chat_send(uuid,text,uuid,bigint,text,boolean,boolean,boolean,text,text,text,text),public.mcms_v11_chat_read(uuid,bigint),public.mcms_v11_attachment_get(bigint),public.mcms_v11_purge(),public.mcms_v11_recall_cleanup() from public,anon,authenticated;
grant execute on function public.mcms_v11_is_chief(),public.mcms_v11_chief_status(),public.mcms_v11_set_chief(uuid),public.mcms_v11_chat_send(uuid,text,uuid,bigint,text,boolean,boolean,boolean,text,text,text,text),public.mcms_v11_chat_read(uuid,bigint),public.mcms_v11_attachment_get(bigint) to authenticated;
notify pgrst,'reload schema';
commit;
