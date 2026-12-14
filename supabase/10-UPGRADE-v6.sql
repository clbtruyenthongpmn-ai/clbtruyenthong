begin;
-- Chat is isolated from the JSONB ledger. No direct table access.
create table if not exists public.mcms_v6_chat (
 id bigint generated always as identity primary key,
 sender uuid not null, recipient uuid, sender_name text not null,
 body text not null check (char_length(body) between 1 and 2000),
 created_at timestamptz not null default now(),
 client_id uuid not null, unique(sender,client_id)
);
create index if not exists mcms_v6_chat_room_idx on public.mcms_v6_chat(recipient,id desc);
create index if not exists mcms_v6_chat_sender_idx on public.mcms_v6_chat(sender,id desc);
create index if not exists mcms_v6_chat_rate_idx on public.mcms_v6_chat(sender,created_at desc);
alter table public.mcms_v6_chat enable row level security;
revoke all on public.mcms_v6_chat from public,anon,authenticated;
-- Enforce absolute session age at the existing authorization boundary, retaining all v5 checks.
create or replace function public.mcms_current_role() returns text language sql stable security definer set search_path='' as $v5$
 select coalesce((select r.role from public.mcms_roles r cross join public.mcms_state s where r.user_id=auth.uid() and s.id=1 and exists(select 1 from auth.sessions ss where ss.id::text=(auth.jwt()->>'session_id') and ss.user_id=r.user_id and ss.created_at > now() - interval '18 hours') and not r.disabled and (coalesce(auth.jwt()->>'aal','aal1')='aal2' or not exists(select 1 from auth.mfa_factors f where f.user_id=r.user_id and f.status='verified')) and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') d where d->>'id'=r.department_id and d->>'status'='Đang hoạt động')))))), 'guest');
$v5$;
create or replace function public.mcms_v6_chat_directory() returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',r.user_id,'name',coalesce(nullif(m->>'name',''),split_part(u.email,'@',1))) order by coalesce(m->>'name',u.email)) from public.mcms_roles r join auth.users u on u.id=r.user_id cross join public.mcms_state s left join lateral (select x m from jsonb_array_elements(s.data->'members') x where x->>'id'=r.member_id and x->>'status'='Đang hoạt động' limit 1) z on true where s.id=1 and not r.disabled and r.user_id<>auth.uid() and (r.role in ('admin','leader') or m is not null)), '[]'::jsonb);
end $fn$;
create or replace function public.mcms_v6_chat_read(p_peer uuid default null,p_before bigint default null) returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 return coalesce((select jsonb_agg(to_jsonb(t) order by t.id) from (select id,sender,sender_name,body,created_at from public.mcms_v6_chat where (p_before is null or id<p_before) and ((p_peer is null and recipient is null) or (p_peer is not null and ((sender=auth.uid() and recipient=p_peer) or (sender=p_peer and recipient=auth.uid())))) order by id desc limit 100) t),'[]'::jsonb);
end $fn$;
create or replace function public.mcms_v6_chat_send(p_peer uuid,p_body text,p_client_id uuid) returns bigint language plpgsql security definer set search_path='' as $fn$
declare v_id bigint; v_name text;
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_client_id is null or p_body is null or char_length(btrim(p_body)) not between 1 and 2000 then raise exception 'Tin nhắn không hợp lệ'; end if;
 if p_peer is not null and not exists(select 1 from jsonb_array_elements(public.mcms_v6_chat_directory()) x where x->>'id'=p_peer::text) then raise exception 'Người nhận không khả dụng' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,6));
 select id into v_id from public.mcms_v6_chat where sender=auth.uid() and client_id=p_client_id;
 if found then return v_id; end if;
 if (select count(*) from public.mcms_v6_chat where sender=auth.uid() and created_at>now()-interval '1 minute')>=30 then raise exception 'Gửi quá nhanh, thử lại sau'; end if;
 select coalesce(nullif(m->>'name',''),split_part(u.email,'@',1)) into v_name from auth.users u join public.mcms_roles r on r.user_id=u.id cross join public.mcms_state s left join lateral (select x m from jsonb_array_elements(s.data->'members') x where x->>'id'=r.member_id limit 1) z on true where u.id=auth.uid() and s.id=1;
 insert into public.mcms_v6_chat(sender,recipient,sender_name,body,client_id) values(auth.uid(),p_peer,coalesce(v_name,'Thành viên'),btrim(p_body),p_client_id) returning id into v_id;
 return v_id;
end $fn$;
revoke all on function public.mcms_v6_chat_directory(),public.mcms_v6_chat_read(uuid,bigint),public.mcms_v6_chat_send(uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.mcms_v6_chat_directory(),public.mcms_v6_chat_read(uuid,bigint),public.mcms_v6_chat_send(uuid,text,uuid) to authenticated;
commit;
