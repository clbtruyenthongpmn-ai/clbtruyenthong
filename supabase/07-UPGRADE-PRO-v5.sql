-- MCMS v5: run on working VIP PRO v4 only. Back up first.
begin;
select pg_advisory_xact_lock(3002026);
do $check$ begin
 if to_regprocedure('public.mcms_v4_finance(bigint,text,jsonb,text)') is null or not exists(select 1 from public.mcms_state where id=1) then raise exception 'Cần hoàn tất v4.0 trước'; end if;
end $check$;
alter table public.mcms_roles add column if not exists disabled boolean not null default false;
create table if not exists public.mcms_v5_security_log(id uuid primary key default gen_random_uuid(),actor uuid,target uuid,action text not null,created_at timestamptz not null default now(),detail jsonb not null default '{}'::jsonb);
create table if not exists public.mcms_v5_finance_snapshots(id uuid primary key default gen_random_uuid(),actor uuid not null,created_at timestamptz not null default now(),reason text not null,finance jsonb not null,opening_cash numeric not null,opening_bank numeric not null,revision bigint not null);
create table if not exists public.mcms_v5_push_subscriptions(id uuid primary key default gen_random_uuid(),user_id uuid not null references auth.users(id) on delete cascade,endpoint text unique not null,p256dh text not null,auth_key text not null,created_at timestamptz not null default now(),last_fingerprint text not null default '');
alter table public.mcms_v5_push_subscriptions add column if not exists last_attempt_at timestamptz;
alter table public.mcms_v5_security_log enable row level security;
alter table public.mcms_v5_finance_snapshots enable row level security;
alter table public.mcms_v5_push_subscriptions enable row level security;
revoke all on public.mcms_v5_security_log,public.mcms_v5_finance_snapshots,public.mcms_v5_push_subscriptions from public,anon,authenticated;
-- Keep the existing four-role scope, invalidate disabled roles and require AAL2 if verified MFA exists.
create or replace function public.mcms_current_role() returns text language sql stable security definer set search_path='' as $v5$
 select coalesce((select r.role from public.mcms_roles r cross join public.mcms_state s where r.user_id=auth.uid() and s.id=1 and not r.disabled and (coalesce(auth.jwt()->>'aal','aal1')='aal2' or not exists(select 1 from auth.mfa_factors f where f.user_id=r.user_id and f.status='verified')) and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') d where d->>'id'=r.department_id and d->>'status'='Đang hoạt động')))))), 'guest');
$v5$;
create or replace function public.mcms_v5_is_admin() returns boolean language sql stable security definer set search_path='' as $v5$ select public.mcms_current_role()='admin' $v5$;
-- Read-only, minimal account directory, never exposes password hashes or tokens.
create or replace function public.mcms_v5_accounts() returns jsonb language plpgsql stable security definer set search_path='' as $v5$
begin
 if public.mcms_current_role()<>'admin' then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 return (select coalesce(jsonb_agg(jsonb_build_object('id',u.id,'email',u.email,'role',r.role,'member_id',r.member_id,'department_id',r.department_id,'disabled',coalesce(r.disabled,false),'last_sign_in_at',u.last_sign_in_at,'mfa',exists(select 1 from auth.mfa_factors f where f.user_id=u.id and f.status='verified')) order by u.email),'[]'::jsonb) from auth.users u left join public.mcms_roles r on r.user_id=u.id);
end $v5$;
-- Server-only validation and assignment. Calls serialized to prevent duplicate member link.
create or replace function public.mcms_v5_account_role(p_actor uuid,p_target uuid,p_role text,p_member text,p_department text,p_disabled boolean,p_dry_run boolean default false) returns jsonb language plpgsql security definer set search_path='' as $v5$
declare d jsonb; existing public.mcms_roles%rowtype;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Server only' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(5002026);
 if not exists(select 1 from public.mcms_roles where user_id=p_actor and role='admin' and not disabled) then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 if p_actor=p_target then raise exception 'Không tự thay đổi quyền hoặc khóa chính mình'; end if;
 if p_role is null or p_role not in ('admin','leader','manager','member') or p_disabled is null then raise exception 'Vai trò không hợp lệ'; end if;
 select data into strict d from public.mcms_state where id=1 for update;
 select * into existing from public.mcms_roles where user_id=p_target;
 -- Lock must work even when the old linked member/department is invalid. Preserve exact role and scope.
 if p_disabled and existing.user_id is not null and p_role=existing.role and p_member is not distinct from existing.member_id and p_department is not distinct from existing.department_id then
   if not p_dry_run then update public.mcms_roles set disabled=true where user_id=p_target; insert into public.mcms_v5_security_log(actor,target,action,detail) values(p_actor,p_target,'account_lock',jsonb_build_object('role',p_role)); end if;
   return jsonb_build_object('ok',true);
 end if;
 p_member:=nullif(btrim(p_member),'');p_department:=nullif(btrim(p_department),'');
 if p_role in ('manager','member') and p_member is null then raise exception 'Chọn hồ sơ thành viên trước'; end if;
 if p_member is not null and not exists(select 1 from jsonb_array_elements(d->'members') m where m->>'id'=p_member and m->>'status'='Đang hoạt động') then raise exception 'Hồ sơ không tồn tại hoặc ngừng hoạt động'; end if;
 if p_role='manager' then
  if p_department is null or not exists(select 1 from jsonb_array_elements(d->'departments') z where z->>'id'=p_department and z->>'status'='Đang hoạt động') or not exists(select 1 from jsonb_array_elements(d->'members') m where m->>'id'=p_member and (m->'departments') ? p_department) then raise exception 'Ban phụ trách không hợp lệ'; end if;
 else p_department:=null; end if;
 if p_member is not null and exists(select 1 from public.mcms_roles where member_id=p_member and user_id is distinct from p_target) then raise exception 'Hồ sơ đã liên kết tài khoản khác'; end if;
 if p_dry_run then return jsonb_build_object('ok',true); end if;
 if not exists(select 1 from auth.users where id=p_target) then raise exception 'Tài khoản Auth không tồn tại'; end if;
 select * into existing from public.mcms_roles where user_id=p_target;
 insert into public.mcms_roles(user_id,role,member_id,department_id,disabled) values(p_target,p_role,p_member,p_department,p_disabled) on conflict(user_id) do update set role=excluded.role,member_id=excluded.member_id,department_id=excluded.department_id,disabled=excluded.disabled;
 insert into public.mcms_v5_security_log(actor,target,action,detail) values(p_actor,p_target,'account_role',jsonb_build_object('role',p_role,'disabled',p_disabled,'previous_role',existing.role));
 return jsonb_build_object('ok',true);
end $v5$;
create or replace function public.mcms_v5_log(p_actor uuid,p_target uuid,p_action text) returns void language plpgsql security definer set search_path='' as $v5$
begin if auth.role() is distinct from 'service_role' or not exists(select 1 from public.mcms_roles where user_id=p_actor and role='admin' and not disabled) then raise exception 'Server only' using errcode='42501'; end if;
 if p_action not in ('password_reset') then raise exception 'Invalid action'; end if;
 insert into public.mcms_v5_security_log(actor,target,action) values(p_actor,p_target,p_action); end $v5$;
create or replace function public.mcms_v5_security_history() returns jsonb language plpgsql stable security definer set search_path='' as $v5$
begin if public.mcms_current_role()<>'admin' then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) from (select l.action,l.created_at,l.detail,a.email actor_email,t.email target_email from public.mcms_v5_security_log l left join auth.users a on a.id=l.actor left join auth.users t on t.id=l.target order by l.created_at desc limit 100) q); end $v5$;
-- Add a notice in the SAME transaction as any schedule change. No private notes or personal data copied.
create or replace function public.mcms_v5_schedule_notice() returns trigger language plpgsql set search_path='' as $v5$
declare a jsonb; b jsonb; n jsonb; extra jsonb:='[]'::jsonb; seq bigint; title text; body text; aid text; stamp text:=to_char(now() at time zone 'Asia/Ho_Chi_Minh','YYYY-MM-DD HH24:MI');
begin
 if new.data->'activities' is not distinct from old.data->'activities' then return new; end if;
 seq:=greatest(coalesce((new.data->'seq'->>'announcements')::bigint,0),coalesce((old.data->'seq'->>'announcements')::bigint,0));
 for aid in select distinct z->>'id' from jsonb_array_elements((old.data->'activities')||(new.data->'activities')) z loop
  select x into a from jsonb_array_elements(old.data->'activities') x where x->>'id'=aid;
  select x into b from jsonb_array_elements(new.data->'activities') x where x->>'id'=aid;
  if a is not null and b is not null and public.mcms_pick(a,array['name','start','end','location','status','public','capacity','deadline','note','type','neighborhood','lat','lng','leader','budget']) is not distinct from public.mcms_pick(b,array['name','start','end','location','status','public','capacity','deadline','note','type','neighborhood','lat','lng','leader','budget']) then continue; end if;
  title:=case when b is null or b->>'status'='Đã hủy' then 'Hủy lịch: ' when a is null then 'Lịch mới: ' else 'Cập nhật lịch: ' end || coalesce(b->>'name',a->>'name','Hoạt động');
  body:='Cập nhật lúc '||stamp||' (giờ Việt Nam). Mở lịch để xem nội dung và phân công hiện tại.';
  if a is not null then body:=body||E'\nTrước: '||coalesce(a->>'start','')||' – '||coalesce(a->>'end','')||' | '||coalesce(a->>'location','')||' | '||coalesce(a->>'status',''); end if;
  if b is not null then body:=body||E'\nHiện tại: '||coalesce(b->>'start','')||' – '||coalesce(b->>'end','')||' | '||coalesce(b->>'location','')||' | '||coalesce(b->>'status',''); end if;
  seq:=seq+1;
  n:=jsonb_build_object('id',gen_random_uuid()::text,'code','TBao-'||lpad(seq::text,greatest(4,length(seq::text)),'0'),'name',left(title,300),'date',(now() at time zone 'Asia/Ho_Chi_Minh')::date,'note',left(body,2000),'public','Không','activity',aid,'createdAt',now());
  extra:=jsonb_build_array(n)||extra;
 end loop;
 if jsonb_array_length(extra)>0 then
  new.data:=jsonb_set(new.data,'{announcements}',extra||(new.data->'announcements'));
  new.data:=jsonb_set(new.data,'{seq,announcements}',to_jsonb(seq));
  perform public.mcms_validate(new.data);
 end if;
 return new;
end $v5$;
drop trigger if exists mcms_v5_schedule_notice on public.mcms_state;
create trigger mcms_v5_schedule_notice before update of data on public.mcms_state for each row execute function public.mcms_v5_schedule_notice();
-- Finance snapshot: whole ledger and opening balance only, no other module. Restore is explicit replacement.
create or replace function public.mcms_v5_finance_reset(p_actor uuid,p_revision bigint,p_reason text,p_snapshot uuid default null) returns jsonb language plpgsql security definer set search_path='' as $v5$
declare s public.mcms_state%rowtype; d jsonb; snap public.mcms_v5_finance_snapshots%rowtype; backup_id uuid; logrow jsonb; maxseq bigint;
begin
 if auth.role() is distinct from 'service_role' or not exists(select 1 from public.mcms_roles where user_id=p_actor and role='admin' and not disabled) then raise exception 'Chỉ Admin qua máy chủ' using errcode='42501'; end if;
 if coalesce(btrim(p_reason),'')='' or length(p_reason)>300 then raise exception 'Cần lý do'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 if s.revision is distinct from p_revision then raise exception 'MCMS_CONFLICT' using errcode='40001'; end if;
 if p_snapshot is not null then select * into strict snap from public.mcms_v5_finance_snapshots where id=p_snapshot; end if;
 insert into public.mcms_v5_finance_snapshots(actor,reason,finance,opening_cash,opening_bank,revision) values(p_actor,p_reason,s.data->'finance',(s.data->'settings'->>'openingCash')::numeric,(s.data->'settings'->>'openingBank')::numeric,s.revision) returning id into backup_id;
 d:=jsonb_set(s.data,'{finance}',coalesce(snap.finance,'[]'::jsonb));
 d:=jsonb_set(d,'{settings,openingCash}',to_jsonb(coalesce(snap.opening_cash,0)));
 d:=jsonb_set(d,'{settings,openingBank}',to_jsonb(coalesce(snap.opening_bank,0)));
 select greatest(coalesce((d->'seq'->>'finance')::bigint,0),coalesce(max(substring(x->>'code' from '^TC-([0-9]+)$')::bigint),0)) into maxseq from jsonb_array_elements(d->'finance') x;
 d:=jsonb_set(d,'{seq,finance}',to_jsonb(maxseq));
 logrow:=jsonb_build_object('id',gen_random_uuid()::text,'date',now(),'name',case when p_snapshot is null then 'Đặt lại sổ kinh phí' else 'Phục hồi sổ kinh phí' end,'note',p_actor::text||' · '||p_reason||' · backup '||backup_id::text);
 d:=jsonb_set(d,'{audit}',jsonb_build_array(logrow)||coalesce((select jsonb_agg(x) from (select value x from jsonb_array_elements(d->'audit') limit 999) q),'[]'::jsonb));
 perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 insert into public.mcms_v5_security_log(actor,action,detail) values(p_actor,case when p_snapshot is null then 'finance_reset' else 'finance_restore' end,jsonb_build_object('backup',backup_id,'restored',p_snapshot,'reason',p_reason));
 return jsonb_build_object('ok',true,'backup_id',backup_id);
end $v5$;
create or replace function public.mcms_v5_snapshots() returns jsonb language plpgsql stable security definer set search_path='' as $v5$
begin if public.mcms_current_role()<>'admin' then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) from (select id,created_at,reason,revision,jsonb_array_length(finance) AS count,opening_cash+opening_bank AS opening from public.mcms_v5_finance_snapshots order by created_at desc limit 100) q); end $v5$;
-- Restore a single previously deleted, ordinary transaction (not legacy reversal). Keep the history intact.
create or replace function public.mcms_v5_restore_tx(p_actor uuid,p_revision bigint,p_id uuid,p_reason text) returns jsonb language plpgsql security definer set search_path='' as $v5$
declare s public.mcms_state%rowtype; x jsonb; d jsonb;
begin
 if auth.role() is distinct from 'service_role' or not exists(select 1 from public.mcms_roles where user_id=p_actor and role='admin' and not disabled) then raise exception 'Chỉ Admin qua máy chủ' using errcode='42501'; end if;
 if coalesce(btrim(p_reason),'')='' or length(p_reason)>300 then raise exception 'Cần lý do'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 if s.revision is distinct from p_revision then raise exception 'MCMS_CONFLICT' using errcode='40001'; end if;
 select before_data into strict x from public.mcms_v4_finance_history where id=p_id and action='delete';
 if x is null or x ? 'reversedBy' or x ? 'reversalOf' or exists(select 1 from jsonb_array_elements(s.data->'finance') z where z->>'id'=x->>'id' or z->>'code'=x->>'code') then raise exception 'Không thể phục hồi: trùng phiếu hoặc giao dịch đảo'; end if;
 d:=jsonb_set(s.data,'{finance}',jsonb_build_array(x)||(s.data->'finance')); perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 insert into public.mcms_v4_finance_history(actor,action,transaction_id,after_data,reason) values(p_actor,'create',x->>'id',x,'Phục hồi: '||p_reason);
 insert into public.mcms_v5_security_log(actor,action,detail) values(p_actor,'finance_restore_tx',jsonb_build_object('history_id',p_id,'reason',p_reason));
 return jsonb_build_object('ok',true);
end $v5$;
create or replace function public.mcms_v5_deleted_tx() returns jsonb language plpgsql stable security definer set search_path='' as $v5$
begin if public.mcms_current_role()<>'admin' then raise exception 'Chỉ Admin' using errcode='42501'; end if;
 return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc),'[]'::jsonb) from (select id,created_at,reason,public.mcms_pick(before_data,array['code','name','amount','type']) entry from public.mcms_v4_finance_history h where action='delete' and not exists(select 1 from public.mcms_state s, jsonb_array_elements(s.data->'finance') z where s.id=1 and z->>'id'=h.transaction_id) order by created_at desc limit 100) q); end $v5$;
-- Optional Web Push: subscriptions are private; a generic notification contains no business details.
create or replace function public.mcms_v5_push_subscribe(p_endpoint text,p256dh text,p_auth text,p_remove boolean default false) returns void language plpgsql security definer set search_path='' as $v5$
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if p_remove then delete from public.mcms_v5_push_subscriptions where user_id=auth.uid() and endpoint=p_endpoint; return; end if;
 if length(p_endpoint)>2000 or p_endpoint !~ '^https://' or p256dh !~ '^[A-Za-z0-9_-]{87}$' or p_auth !~ '^[A-Za-z0-9_-]{22}$' then raise exception 'Subscription không hợp lệ'; end if;
 -- Browser endpoint may have been used by another account on the same device. Transfer only on explicit subscription.
 insert into public.mcms_v5_push_subscriptions(user_id,endpoint,p256dh,auth_key) values(auth.uid(),p_endpoint,p256dh,p_auth) on conflict(endpoint) do update set user_id=excluded.user_id,p256dh=excluded.p256dh,auth_key=excluded.auth_key,last_fingerprint='';
end $v5$;
create or replace function public.mcms_v5_push_pending() returns jsonb language plpgsql security definer set search_path='' as $v5$
declare result jsonb;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Server only' using errcode='42501'; end if;
 with candidates as (
  select p.id,p.endpoint,f.fingerprint from public.mcms_v5_push_subscriptions p
  join public.mcms_roles r on r.user_id=p.user_id and not r.disabled
  cross join public.mcms_state s
  cross join lateral (select md5(coalesce(string_agg(x->>'id'||':'||md5(x::text),',' order by x->>'id'),'')) fingerprint,count(*) unread from jsonb_array_elements(s.data->'announcements') x where not exists(select 1 from public.mcms_v4_notice_reads n where n.user_id=p.user_id and n.notice_id=x->>'id' and n.fingerprint=md5(x::text))) f
  where s.id=1 and f.unread>0 and p.last_fingerprint<>f.fingerprint and (p.last_attempt_at is null or p.last_attempt_at<now()-interval '1 minute')
   and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') dep where dep->>'id'=r.department_id and dep->>'status'='Đang hoạt động')))))
  order by p.last_attempt_at nulls first,p.created_at limit 25 for update of p skip locked
 ), claimed as (
  update public.mcms_v5_push_subscriptions p set last_attempt_at=now() from candidates c where p.id=c.id returning p.id,p.endpoint,c.fingerprint
 ) select coalesce(jsonb_agg(to_jsonb(q)),'[]'::jsonb) into result from claimed q;
 return result;
end $v5$;
create or replace function public.mcms_v5_push_result(p_id uuid,p_fingerprint text,p_remove boolean) returns void language plpgsql security definer set search_path='' as $v5$
begin if auth.role() is distinct from 'service_role' then raise exception 'Server only' using errcode='42501'; end if;
 if p_remove then delete from public.mcms_v5_push_subscriptions where id=p_id; else update public.mcms_v5_push_subscriptions set last_fingerprint=p_fingerprint where id=p_id; end if; end $v5$;
create or replace function public.mcms_projection(d jsonb, r text) returns jsonb language plpgsql stable set search_path='' as $$
declare k text; out_data jsonb; fields text[]; ids text[]; a public.mcms_roles%rowtype;
begin
 if r='admin' then return d || jsonb_build_object('_vip',public.mcms_v4_summary(d)); end if;
 if r='leader' then
   return (d || '{"audit":[]}'::jsonb) || jsonb_build_object('_vip',public.mcms_v4_summary(d));
 end if;
 out_data:=jsonb_build_object('version',1,'seq','{}'::jsonb,'settings',public.mcms_pick(d->'settings',array['title','intro','contact','social','dark']));
 foreach k in array array['members','applications','equipment','loans','maintenance','registrations','tasks','finance','audit','departments','activities','products','awards','announcements'] loop
   out_data:=jsonb_set(out_data,array[k],'[]'::jsonb,true);
 end loop;
 out_data:=jsonb_set(out_data,'{departments}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','name'])) from jsonb_array_elements(d->'departments') x where x->>'status'='Đang hoạt động'),'[]'::jsonb));
 foreach k in array array['activities','products','awards','announcements'] loop
   fields:=case k when 'activities' then array['id','code','name','type','start','end','location','neighborhood','lat','lng','capacity','status','public','note'] when 'products' then array['id','code','name','type','date','photo','youtube','drive','link','status','public','note'] when 'awards' then array['id','code','name','date','type','status','public'] else array['id','code','name','date','public','note','activity'] end;
   out_data:=jsonb_set(out_data,array[k],coalesce((select jsonb_agg(public.mcms_pick(x,fields) || case when k='activities' then jsonb_build_object('registeredCount',(select count(*) from jsonb_array_elements(d->'registrations') t where t->>'activity'=x->>'id' and t->>'status'<>'Từ chối')) else '{}'::jsonb end) from jsonb_array_elements(d->k) x where x->>'public'='Có' and (k<>'products' or x->>'status' in ('Đã duyệt','Đã công bố')) and (k<>'awards' or x->>'status'='Đã duyệt')),'[]'::jsonb));
 end loop;
 if r in ('manager','member') then
   ids:=public.mcms_v3_scope(d); select * into a from public.mcms_roles where user_id=auth.uid();
   out_data:=jsonb_set(out_data,'{settings}',(out_data->'settings') || public.mcms_pick(d->'settings',array['attendancePoints','taskPoints','productPoints']) || '{"openingCash":0,"openingBank":0}'::jsonb);
   out_data:=jsonb_set(out_data,'{members}',coalesce((select jsonb_agg(case when x->>'id'=a.member_id then x - 'note'::text else public.mcms_pick(x,array['id','code','name','position','departments','status','skills']) end) from jsonb_array_elements(d->'members') x where x->>'id'=any(ids)),'[]'::jsonb));
   foreach k in array array['tasks','registrations','loans','awards'] loop
     out_data:=jsonb_set(out_data,array[k],coalesce((select jsonb_agg(case when k='registrations' then x - ARRAY['phone','guestName']::text[] else x end) from jsonb_array_elements(d->k) x where x->>'member'=any(ids)),'[]'::jsonb));
   end loop;
   out_data:=jsonb_set(out_data,'{equipment}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','category','brand','model','year','quantity','status','photo'])) from jsonb_array_elements(d->'equipment') x),'[]'::jsonb));
   out_data:=jsonb_set(out_data,'{products}',coalesce((select jsonb_agg(case when (x->'contributors') ?| ids then x || jsonb_build_object('contributors',coalesce((select jsonb_agg(v) from jsonb_array_elements_text(coalesce(x->'contributors','[]'::jsonb)) v where v=any(ids)),'[]'::jsonb)) else public.mcms_pick(x,array['id','code','name','type','date','photo','youtube','drive','link','status','public','note']) end) from jsonb_array_elements(d->'products') x where (x->'contributors') ?| ids or (x->>'public'='Có' and x->>'status' in ('Đã duyệt','Đã công bố'))),'[]'::jsonb));
   -- All authenticated members may see the internal schedule's essential fields. Unrelated nonpublic notes stay private.
   out_data:=jsonb_set(out_data,'{activities}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','type','start','end','location','neighborhood','lat','lng','capacity','status','public','deadline']) || case when x->>'public'='Có' or exists(select 1 from jsonb_array_elements((out_data->'tasks')||(out_data->'registrations')||(out_data->'loans')) y where y->>'activity'=x->>'id') then public.mcms_pick(x,array['note']) else '{}'::jsonb end || jsonb_build_object('registeredCount',(select count(*) from jsonb_array_elements(d->'registrations') y where y->>'activity'=x->>'id' and y->>'status'<>'Từ chối'))) from jsonb_array_elements(d->'activities') x),'[]'::jsonb));
   out_data:=jsonb_set(out_data,'{announcements}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','date','public','note','activity'])) from jsonb_array_elements(d->'announcements') x),'[]'::jsonb));
   out_data:=out_data || jsonb_build_object('_vip',public.mcms_v4_summary(d));
 end if;
 return out_data;
end $$;

create or replace function public.mcms_v4_finance_delete(p_actor uuid,p_revision bigint,p_id text,p_reason text) returns jsonb language plpgsql security definer set search_path='' as $vip$
declare s public.mcms_state%rowtype; d jsonb; oldrow jsonb; logrow jsonb; r text;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Yêu cầu xác thực mật khẩu qua máy chủ' using errcode='42501'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 select role into r from public.mcms_roles where user_id=p_actor and role in ('admin','leader') and not disabled;
 if r is null then raise exception 'Không có quyền xóa kinh phí' using errcode='42501'; end if;
 if s.revision is distinct from p_revision then raise exception 'MCMS_CONFLICT: dữ liệu đã thay đổi' using errcode='40001'; end if;
 if coalesce(btrim(p_reason),'')='' or length(p_reason)>300 then raise exception 'Cần lý do xóa (tối đa 300 ký tự)'; end if;
 select x into oldrow from jsonb_array_elements(s.data->'finance') x where x->>'id'=p_id;
 if oldrow is null then raise exception 'Giao dịch không tồn tại'; end if;
 if oldrow ? 'reversedBy' or oldrow ? 'reversalOf' then raise exception 'Phiếu đảo cũ được lưu lịch sử; không xóa trực tiếp'; end if;
 d:=jsonb_set(s.data,'{finance}',coalesce((select jsonb_agg(value order by ordinality) from jsonb_array_elements(s.data->'finance') with ordinality where value->>'id'<>p_id),'[]'::jsonb));
 logrow:=jsonb_build_object('id',gen_random_uuid()::text,'date',now(),'name','Xóa kinh phí '||(oldrow->>'code'),'note',r||' · '||p_actor::text||' · '||p_reason);
 d:=jsonb_set(d,'{audit}',jsonb_build_array(logrow)||coalesce((select jsonb_agg(x) from (select value x from jsonb_array_elements(d->'audit') limit 999) q),'[]'::jsonb));
 perform public.mcms_validate(d);
 insert into public.mcms_v4_finance_history(actor,action,transaction_id,before_data,reason) values(p_actor,'delete',p_id,oldrow,p_reason);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 return jsonb_build_object('ok',true);
end $vip$;

create or replace function public.mcms_v4_finance(p_revision bigint,p_id text,p_entry jsonb,p_reason text default '') returns jsonb language plpgsql security definer set search_path='' as $vip$
declare s public.mcms_state%rowtype; d jsonb; oldrow jsonb; newrow jsonb; idx int; n bigint; reason text:=left(coalesce(p_reason,''),300); actor uuid:=auth.uid();
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền cập nhật kinh phí' using errcode='42501'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Quyền đã bị thu hồi' using errcode='42501'; end if;
 if s.revision is distinct from p_revision then raise exception 'MCMS_CONFLICT: dữ liệu đã thay đổi' using errcode='40001'; end if;
 if jsonb_typeof(p_entry) is distinct from 'object' or octet_length(p_entry::text)>1000000 or coalesce(btrim(p_entry->>'name'),'')='' or length(p_entry->>'name')>300 or coalesce(p_entry->>'type','') not in ('Thu','Chi') or jsonb_typeof(p_entry->'amount') is distinct from 'number' or coalesce(p_entry->>'date','') !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'Thông tin thu chi không hợp lệ'; end if;
 if exists(select 1 from jsonb_each(p_entry) v where v.key in ('name','date','type','category','counterparty','activity','photo','note') and jsonb_typeof(v.value) not in ('string','null')) then raise exception 'Kiểu dữ liệu giao dịch không hợp lệ'; end if;
 if coalesce(p_entry->>'photo','')<>'' and (p_entry->>'photo') !~ '^(data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+|storage:[a-f0-9]{64}\.(webp|png|jpeg))$' then raise exception 'Ảnh chứng từ không hợp lệ'; end if;
 d:=s.data;
 newrow:=public.mcms_pick(p_entry,array['name','date','type','category','amount','counterparty','activity','photo','note']) || jsonb_build_object('fund','Tài khoản','status','Đã duyệt','updatedAt',now());
 if coalesce(p_id,'')='' then
  n:=coalesce((d->'seq'->>'finance')::bigint,0)+1;
  newrow:=newrow||jsonb_build_object('id',gen_random_uuid()::text,'code','TC-'||lpad(n::text,greatest(4,length(n::text)),'0'),'createdAt',now());
  d:=jsonb_set(d,'{finance}',jsonb_build_array(newrow)||(d->'finance')); d:=jsonb_set(d,'{seq,finance}',to_jsonb(n));
 else
  select value,(ordinality-1)::int into oldrow,idx from jsonb_array_elements(d->'finance') with ordinality where value->>'id'=p_id;
  if oldrow is null then raise exception 'Giao dịch không tồn tại'; end if;
  if btrim(reason)='' then raise exception 'Nhập lý do chỉnh sửa'; end if;
  if oldrow ? 'reversedBy' or oldrow ? 'reversalOf' then raise exception 'Phiếu đảo cũ được lưu lịch sử; không sửa trực tiếp'; end if;
  newrow:=oldrow||newrow; d:=jsonb_set(d,array['finance',idx::text],newrow);
 end if;
 if octet_length(d::text)>8000000 then raise exception 'Dữ liệu vượt 8 MB'; end if;
 insert into public.mcms_v4_finance_history(actor,action,transaction_id,before_data,after_data,reason) values(actor,case when oldrow is null then 'create' else 'update' end,newrow->>'id',oldrow,newrow,reason);
 return public.mcms_v3_store(d,case when oldrow is null then 'Ghi sổ kinh phí ' else 'Sửa kinh phí ' end||(newrow->>'code'));
end $vip$;

-- Private bucket; no browser access policy is created. Only service signs scoped photo references.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('mcms-v5-private','mcms-v5-private',false,700000,array['image/webp','image/png','image/jpeg']) on conflict(id) do nothing;
create or replace function public.mcms_v4_notice_status(p_id text) returns jsonb language plpgsql stable security definer set search_path='' as $vip$
declare d jsonb; x jsonb; result jsonb;
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 select v into x from jsonb_array_elements(d->'announcements') v where v->>'id'=p_id;
 if x is null then raise exception 'Thông báo không tồn tại'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('name',coalesce((select m->>'name' from jsonb_array_elements(d->'members') m where m->>'id'=r.member_id),u.email),'read',n.user_id is not null,'read_at',n.read_at) order by (n.user_id is not null),u.email),'[]'::jsonb) into result
 from public.mcms_roles r join auth.users u on u.id=r.user_id left join public.mcms_v4_notice_reads n on n.user_id=r.user_id and n.notice_id=p_id and n.fingerprint=md5(x::text)
 where not r.disabled and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(d->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(d->'departments') dep where dep->>'id'=r.department_id and dep->>'status'='Đang hoạt động')))));
 return result;
end $vip$;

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
 if q.kind='attendance' then
   select y into a from jsonb_array_elements(d->'activities') y where y->>'id'=q.target_id and y->>'status' in ('Sắp diễn ra','Đang thực hiện');
   if a is null or (now() at time zone 'Asia/Ho_Chi_Minh') not between (a->>'start')::timestamp-interval '30 minutes' and (a->>'end')::timestamp+interval '30 minutes' then raise exception 'Ngoài thời gian điểm danh'; end if;
   select value,(ordinality-1)::int into x,idx from jsonb_array_elements(d->'registrations') with ordinality where value->>'activity'=q.target_id and value->>'member'=m and value->>'status'='Đã xác nhận';
   if x is null then raise exception 'Cần đăng ký đã xác nhận, hoặc bạn đã điểm danh'; end if;
   d:=jsonb_set(d,array['registrations',idx::text],x||jsonb_build_object('status','Đã điểm danh','attendedAt',now(),'attendanceMethod','QR'));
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
-- All new helpers are closed by default.
revoke all on function public.mcms_v5_is_admin(),public.mcms_v5_accounts(),public.mcms_v5_account_role(uuid,uuid,text,text,text,boolean,boolean),public.mcms_v5_log(uuid,uuid,text),public.mcms_v5_security_history(),public.mcms_v5_schedule_notice(),public.mcms_v5_finance_reset(uuid,bigint,text,uuid),public.mcms_v5_snapshots(),public.mcms_v5_restore_tx(uuid,bigint,uuid,text),public.mcms_v5_deleted_tx(),public.mcms_v5_push_subscribe(text,text,text,boolean),public.mcms_v5_push_pending(),public.mcms_v5_push_result(uuid,text,boolean) from public,anon,authenticated;
grant execute on function public.mcms_v5_is_admin(),public.mcms_v5_accounts(),public.mcms_v5_security_history(),public.mcms_v5_snapshots(),public.mcms_v5_deleted_tx(),public.mcms_v5_push_subscribe(text,text,text,boolean) to authenticated;
grant execute on function public.mcms_v5_account_role(uuid,uuid,text,text,text,boolean,boolean),public.mcms_v5_log(uuid,uuid,text),public.mcms_v5_finance_reset(uuid,bigint,text,uuid),public.mcms_v5_restore_tx(uuid,bigint,uuid,text),public.mcms_v5_push_pending(),public.mcms_v5_push_result(uuid,text,boolean) to service_role;
create or replace function public.mcms_v5_login_log() returns void language plpgsql security definer set search_path='' as $v5$
begin if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 if not exists(select 1 from public.mcms_v5_security_log where actor=auth.uid() and action='login' and created_at>now()-interval '1 minute') then insert into public.mcms_v5_security_log(actor,action) values(auth.uid(),'login'); end if; end $v5$;
revoke all on function public.mcms_v5_login_log() from public,anon,authenticated;
grant execute on function public.mcms_v5_login_log() to authenticated;
notify pgrst,'reload schema';
commit;
