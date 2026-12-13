-- MCMS 3.0: migration for existing v2 database; no deletion of business records.
begin;
select pg_advisory_xact_lock(3002026);
alter table public.mcms_roles add column if not exists member_id text;
alter table public.mcms_roles add column if not exists department_id text;
alter table public.mcms_roles drop constraint if exists mcms_roles_role_check;
alter table public.mcms_roles add constraint mcms_roles_role_check check (role in ('admin','leader','manager','member'));
alter table public.mcms_roles drop constraint if exists mcms_roles_scope_check;
alter table public.mcms_roles add constraint mcms_roles_scope_check check ((role in ('admin','leader') and department_id is null) or (role='member' and member_id is not null and department_id is null) or (role='manager' and member_id is not null and department_id is not null));
create unique index if not exists mcms_roles_member_unique on public.mcms_roles(member_id) where member_id is not null;
create table if not exists public.mcms_qr_sessions(token uuid primary key default gen_random_uuid(),kind text not null check(kind in ('attendance','checkout','return')), target_id text not null, expires_at timestamptz not null, issued_by uuid not null, used_at timestamptz);
create table if not exists public.mcms_report_archive(kind text not null check(kind in ('month','quarter','year')), period_start date not null, period_end date not null, generated_at timestamptz not null default now(), source_revision bigint not null, summary jsonb not null, primary key(kind,period_start));
create table if not exists public.mcms_signal(id int primary key check(id=1), revision bigint not null default 0);
insert into public.mcms_signal(id) values(1) on conflict do nothing;
alter table public.mcms_qr_sessions enable row level security;
alter table public.mcms_report_archive enable row level security;
alter table public.mcms_signal enable row level security;
revoke all on public.mcms_qr_sessions,public.mcms_report_archive,public.mcms_signal from public,anon,authenticated;
grant select on public.mcms_signal to authenticated;
drop policy if exists mcms_signal_read on public.mcms_signal;
create policy mcms_signal_read on public.mcms_signal for select to authenticated using (true);
-- Signal contains revision only, never actual personal or financial data.
create or replace function public.mcms_v3_signal() returns trigger language plpgsql security definer set search_path='' as $fn$
begin update public.mcms_signal set revision=revision+1 where id=1; return null; end $fn$;
drop trigger if exists mcms_v3_signal_state on public.mcms_state;
create trigger mcms_v3_signal_state after update on public.mcms_state for each statement execute function public.mcms_v3_signal();
drop trigger if exists mcms_v3_signal_roles on public.mcms_roles;
create trigger mcms_v3_signal_roles after insert or update or delete on public.mcms_roles for each statement execute function public.mcms_v3_signal();
drop trigger if exists mcms_v3_signal_reports on public.mcms_report_archive;
create trigger mcms_v3_signal_reports after insert or update on public.mcms_report_archive for each statement execute function public.mcms_v3_signal();
do $pub$ begin
 if exists(select 1 from pg_catalog.pg_publication where pubname='supabase_realtime') and not exists(select 1 from pg_catalog.pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='mcms_signal') then
   alter publication supabase_realtime add table public.mcms_signal;
 end if;
end $pub$;
-- A scope is valid only if its linked active member (and manager's department) still exists.
create or replace function public.mcms_current_role() returns text language sql stable security definer set search_path='' as $fn$
 select coalesce((select r.role from public.mcms_roles r cross join public.mcms_state s where r.user_id=auth.uid() and s.id=1 and (r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(s.data->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(s.data->'departments') d where d->>'id'=r.department_id and d->>'status'='Đang hoạt động')))))), 'guest');
$fn$;
create or replace function public.mcms_v3_scope(d jsonb) returns text[] language plpgsql stable set search_path='' as $fn$
declare a public.mcms_roles%rowtype; ids text[];
begin
 select * into a from public.mcms_roles where user_id=auth.uid();
 if public.mcms_current_role()='manager' then
  select coalesce(array_agg(m->>'id'),'{}'::text[]) into ids from jsonb_array_elements(d->'members') m where (m->'departments') ? a.department_id;
 elsif public.mcms_current_role()='member' then ids:=array[a.member_id];
 else ids:='{}'::text[]; end if;
 return ids;
end $fn$;
create or replace function public.mcms_projection(d jsonb, r text) returns jsonb language plpgsql stable set search_path='' as $$
declare k text; out_data jsonb; fields text[]; ids text[]; a public.mcms_roles%rowtype;
begin
 if r='admin' then return d; end if;
 if r='leader' then
   return jsonb_set(d || '{"finance":[],"audit":[]}'::jsonb,'{settings}',(d->'settings') || '{"openingCash":0,"openingBank":0}'::jsonb);
 end if;
 out_data:=jsonb_build_object('version',1,'seq','{}'::jsonb,'settings',public.mcms_pick(d->'settings',array['title','intro','contact','social','dark']));
 foreach k in array array['members','applications','equipment','loans','maintenance','registrations','tasks','finance','audit','departments','activities','products','awards','announcements'] loop
   out_data:=jsonb_set(out_data,array[k],'[]'::jsonb,true);
 end loop;
 out_data:=jsonb_set(out_data,'{departments}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','name'])) from jsonb_array_elements(d->'departments') x where x->>'status'='Đang hoạt động'),'[]'::jsonb));
 foreach k in array array['activities','products','awards','announcements'] loop
   fields:=case k when 'activities' then array['id','code','name','type','start','end','location','neighborhood','lat','lng','capacity','status','public','note'] when 'products' then array['id','code','name','type','date','photo','youtube','drive','link','status','public','note'] when 'awards' then array['id','code','name','date','type','status','public'] else array['id','code','name','date','public','note'] end;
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
   out_data:=jsonb_set(out_data,'{activities}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','type','start','end','location','neighborhood','lat','lng','capacity','status','public','note','deadline']) || jsonb_build_object('registeredCount',(select count(*) from jsonb_array_elements(d->'registrations') y where y->>'activity'=x->>'id' and y->>'status'<>'Từ chối'))) from jsonb_array_elements(d->'activities') x where x->>'public'='Có' or exists(select 1 from jsonb_array_elements((out_data->'tasks')||(out_data->'registrations')||(out_data->'loans')) y where y->>'activity'=x->>'id')),'[]'::jsonb));
 end if;
 return out_data;
end $$;
create or replace function public.mcms_read() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.mcms_state%rowtype; r text;
begin
 r:=public.mcms_current_role(); select * into strict s from public.mcms_state where id=1;
 return jsonb_build_object('role',r,'revision',s.revision,'data',public.mcms_projection(s.data,r),'member_id',(select member_id from public.mcms_roles where user_id=auth.uid()),'department_id',(select department_id from public.mcms_roles where user_id=auth.uid()));
end $$;
create or replace function public.mcms_validate(d jsonb) returns void language plpgsql set search_path='' as $$
declare k text; t jsonb; f text; b numeric; a jsonb; e jsonb; q numeric;
begin
 if jsonb_typeof(d) is distinct from 'object' or d->>'version' is distinct from '1' or jsonb_typeof(d->'settings') is distinct from 'object' or jsonb_typeof(d->'seq') is distinct from 'object' or octet_length(d::text)>8000000 then raise exception 'Dữ liệu sai cấu trúc hoặc vượt 8 MB'; end if;
 foreach k in array array['departments','members','applications','equipment','loans','maintenance','activities','registrations','tasks','products','finance','awards','announcements','audit'] loop
   if jsonb_typeof(d->k) is distinct from 'array' then raise exception 'Thiếu phân hệ %',k; end if;
   if jsonb_array_length(d->k)>10000 then raise exception 'Quá giới hạn bản ghi %',k; end if;
   if exists(select 1 from jsonb_array_elements(d->k) x where jsonb_typeof(x) is distinct from 'object' or jsonb_typeof(x->'id') is distinct from 'string' or length(x->>'id') not between 1 and 100) then raise exception 'ID không hợp lệ: %',k; end if;
   if exists(select 1 from jsonb_array_elements(d->k) x group by x->>'id' having count(*)>1) then raise exception 'Trùng ID: %',k; end if;
   if exists(select 1 from jsonb_array_elements(d->k) x, lateral jsonb_each(x) v where (v.key in ('name','code','status','type','start','end','date','joined','deadline','phone','photo','public','note','location','guestName','member','activity','equipment','leader','deputy','youtube','drive','link') and jsonb_typeof(v.value) not in ('string','null')) or (v.key in ('departments','contributors') and jsonb_typeof(v.value) not in ('array','null'))) then raise exception 'Kiểu trường không hợp lệ: %',k; end if;
 end loop;
 if exists(select 1 from jsonb_each(d->'seq') v where v.key not in ('departments','members','applications','equipment','loans','maintenance','activities','registrations','tasks','products','finance','awards','announcements','audit') or case when jsonb_typeof(v.value)='number' then (v.value::text)::numeric<0 or (v.value::text)::numeric>1000000000 or mod((v.value::text)::numeric,1)<>0 else true end) then raise exception 'Bộ đếm không hợp lệ'; end if;
 foreach f in array array['openingCash','openingBank','attendancePoints','taskPoints','productPoints'] loop
   if jsonb_typeof(d->'settings'->f) is distinct from 'number' or (d->'settings'->>f)::numeric<0 or (d->'settings'->>f)::numeric>100000000000000 or mod((d->'settings'->>f)::numeric,1)<>0 then raise exception 'Cấu hình số không hợp lệ: %',f; end if;
 end loop;
 for t in select value from jsonb_array_elements(d->'finance') loop
   if coalesce(t->>'type','') not in ('Thu','Chi') or coalesce(t->>'fund','') not in ('Tiền mặt','Tài khoản') or coalesce(t->>'status','') not in ('Chờ duyệt','Đã duyệt','Từ chối') or jsonb_typeof(t->'amount') is distinct from 'number' or (t->>'amount')::numeric<=0 or (t->>'amount')::numeric>100000000000000 or mod((t->>'amount')::numeric,1)<>0 or coalesce(t->>'date','') !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'Phiếu thu chi không hợp lệ'; end if;
   perform (t->>'date')::date;
   if coalesce(t->>'activity','')<>'' and not exists(select 1 from jsonb_array_elements(d->'activities') x where x->>'id'=t->>'activity') then raise exception 'Hoạt động đang liên kết với tài chính'; end if;
 end loop;
 foreach f in array array['Tiền mặt','Tài khoản'] loop
   b:=(d->'settings'->>(case when f='Tiền mặt' then 'openingCash' else 'openingBank' end))::numeric;
   for t in select jsonb_build_object('delta',sum(case when x->>'type'='Thu' then (x->>'amount')::numeric else -(x->>'amount')::numeric end)) from jsonb_array_elements(d->'finance') x where x->>'fund'=f and x->>'status'='Đã duyệt' group by x->>'date' order by x->>'date' loop
     b:=b+(t->>'delta')::numeric; if b<0 or b>9007199254740991 then raise exception 'Số dư quỹ không hợp lệ: %',f; end if;
   end loop;
 end loop;
 for a in select value from jsonb_array_elements(d->'activities') loop
   if jsonb_typeof(a->'capacity') is distinct from 'number' or (a->>'capacity')::numeric<1 or mod((a->>'capacity')::numeric,1)<>0 or coalesce(a->>'start','')='' or coalesce(a->>'end','')='' or (a->>'end')::timestamp < (a->>'start')::timestamp then raise exception 'Lịch hoạt động không hợp lệ'; end if;
   if (select count(*) from jsonb_array_elements(d->'registrations') x where x->>'activity'=a->>'id' and x->>'status'<>'Từ chối')>(a->>'capacity')::numeric then raise exception 'Hoạt động vượt số lượng đăng ký'; end if;
 end loop;
 for t in select value from jsonb_array_elements(d->'registrations') loop
   if not exists(select 1 from jsonb_array_elements(d->'activities') x where x->>'id'=t->>'activity') or coalesce(t->>'status','') not in ('Chờ duyệt','Đã xác nhận','Đã điểm danh','Từ chối') then raise exception 'Đăng ký không hợp lệ'; end if;
 end loop;
 if exists(select 1 from jsonb_array_elements(d->'registrations') x where x->>'status'<>'Từ chối' group by x->>'activity',coalesce(nullif(x->>'member',''),nullif(x->>'phone',''),x->>'id') having count(*)>1) then raise exception 'Đăng ký trùng'; end if;
 for e in select value from jsonb_array_elements(d->'equipment') loop
   if jsonb_typeof(e->'quantity') is distinct from 'number' or (e->>'quantity')::numeric<1 or mod((e->>'quantity')::numeric,1)<>0 or jsonb_typeof(e->'price') is distinct from 'number' or (e->>'price')::numeric<0 then raise exception 'Thiết bị không hợp lệ'; end if;
 end loop;
 for t in select value from jsonb_array_elements(d->'loans') loop
   if jsonb_typeof(t->'quantity') is distinct from 'number' or (t->>'quantity')::numeric<1 or mod((t->>'quantity')::numeric,1)<>0 or coalesce(t->>'end','')='' or coalesce(t->>'start','')='' or (t->>'end')::date<(t->>'start')::date then raise exception 'Phiếu mượn không hợp lệ'; end if;
   select x into e from jsonb_array_elements(d->'equipment') x where x->>'id'=t->>'equipment';
   if e is null or not exists(select 1 from jsonb_array_elements(d->'members') x where x->>'id'=t->>'member') then raise exception 'Thiết bị hoặc thành viên không tồn tại'; end if;
   if t->>'status'='Đang mượn' then
      select coalesce(sum((x->>'quantity')::numeric),0) into q from jsonb_array_elements(d->'loans') x where x->>'equipment'=t->>'equipment' and x->>'status'='Đang mượn';
      if q>(e->>'quantity')::numeric then raise exception 'Vượt số lượng thiết bị'; end if;
   end if;
 end loop;
end $$;
create or replace function public.mcms_write(p_revision bigint,p_data jsonb,p_action text,p_note text,p_restore boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare s public.mcms_state%rowtype; r text; k text; d jsonb; oldtx jsonb; newtx jsonb; revtx jsonb; logrow jsonb;
begin
 r:=public.mcms_current_role(); if r not in ('admin','leader') then raise exception 'Không có quyền ghi' using errcode='42501'; end if;
 if p_restore and r<>'admin' then raise exception 'Không có quyền phục hồi' using errcode='42501'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 r:=public.mcms_current_role(); if r not in ('admin','leader') or (p_restore and r<>'admin') then raise exception 'Không có quyền ghi' using errcode='42501'; end if;
 if p_revision is distinct from s.revision then raise exception 'MCMS_CONFLICT: dữ liệu đã thay đổi' using errcode='40001'; end if;
 if octet_length(p_data::text)>8000000 then raise exception 'Dữ liệu vượt 8 MB'; end if;
 d:=s.data;
 foreach k in array array['departments','members','applications','equipment','loans','maintenance','activities','registrations','tasks','products','awards','announcements'] loop d:=jsonb_set(d,array[k],p_data->k); end loop;
 d:=jsonb_set(d,'{seq}',case when r='admin' then p_data->'seq' else ((p_data->'seq') - ARRAY['finance','audit']::text[]) || public.mcms_pick(s.data->'seq',array['finance','audit']) end);
 if r='admin' then
   d:=jsonb_set(d,'{settings}',p_data->'settings');d:=jsonb_set(d,'{finance}',p_data->'finance');
   if not coalesce(p_restore,false) then
     for oldtx in select value from jsonb_array_elements(s.data->'finance') where value->>'status'='Đã duyệt' loop
       select x into newtx from jsonb_array_elements(d->'finance') x where x->>'id'=oldtx->>'id';
       if newtx is null or (newtx - 'reversedBy'::text) is distinct from (oldtx - 'reversedBy'::text) or (oldtx ? 'reversedBy' and newtx->>'reversedBy' is distinct from oldtx->>'reversedBy') then raise exception 'Không sửa/xóa phiếu đã duyệt; dùng đảo giao dịch'; end if;
       if not (oldtx ? 'reversedBy') and newtx ? 'reversedBy' then
         select x into revtx from jsonb_array_elements(d->'finance') x where x->>'id'=newtx->>'reversedBy';
         if revtx is null or revtx->>'reversalOf' is distinct from oldtx->>'id' or revtx->>'amount' is distinct from oldtx->>'amount' or revtx->>'fund' is distinct from oldtx->>'fund' or revtx->>'type' is not distinct from oldtx->>'type' or revtx->>'status' is distinct from 'Đã duyệt' then raise exception 'Phiếu đảo không hợp lệ'; end if;
       end if;
     end loop;
   end if;
 end if;
 if d is null then raise exception 'Thiếu dữ liệu'; end if;
 logrow:=jsonb_build_object('id',gen_random_uuid()::text,'date',now(),'name',left(coalesce(p_action,'Cập nhật'),180),'note',r||' · '||auth.uid()::text||' · '||left(coalesce(p_note,''),300));
 d:=jsonb_set(d,'{audit}',jsonb_build_array(logrow)||coalesce((select jsonb_agg(x) from (select value x from jsonb_array_elements(s.data->'audit') limit 999) q),'[]'::jsonb));
 perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1 returning * into s;
 return jsonb_build_object('role',r,'revision',s.revision,'data',public.mcms_projection(s.data,r),'member_id',(select member_id from public.mcms_roles where user_id=auth.uid()),'department_id',(select department_id from public.mcms_roles where user_id=auth.uid()));
end $$;
-- Internal helper: append a server-generated audit event; run all validation before writing.
create or replace function public.mcms_v3_store(d jsonb,p_action text) returns jsonb language plpgsql set search_path='' as $fn$
declare logrow jsonb; s public.mcms_state%rowtype;
begin
 logrow:=jsonb_build_object('id',gen_random_uuid()::text,'date',now(),'name',p_action,'note',public.mcms_current_role()||' · '||auth.uid()::text);
 d:=jsonb_set(d,'{audit}',jsonb_build_array(logrow)||coalesce((select jsonb_agg(x) from (select value x from jsonb_array_elements(d->'audit') limit 999) q),'[]'::jsonb));
 perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1 returning * into s;
 return jsonb_build_object('role',public.mcms_current_role(),'revision',s.revision,'data',public.mcms_projection(s.data,public.mcms_current_role()),'member_id',(select member_id from public.mcms_roles where user_id=auth.uid()),'department_id',(select department_id from public.mcms_roles where user_id=auth.uid()));
end $fn$;
-- Only caller's own authenticated registration/loan request; never trust member id from client.
create or replace function public.mcms_v3_self(p_kind text,p_target text,p_start date default null,p_end date default null,p_quantity integer default 1) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare d jsonb; m text; a jsonb; x jsonb; k text; n bigint; dt date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date;
begin
 select data into strict d from public.mcms_state where id=1 for update;
 if public.mcms_current_role() not in ('member','manager') then raise exception 'Không có quyền' using errcode='42501'; end if;
 select member_id into m from public.mcms_roles where user_id=auth.uid();
 if p_kind='registration' then
   select y into a from jsonb_array_elements(d->'activities') y where y->>'id'=p_target and y->>'public'='Có' and y->>'status' in ('Sắp diễn ra','Đang thực hiện');
   if a is null or (a->>'end')::timestamp < (now() at time zone 'Asia/Ho_Chi_Minh') then raise exception 'Hoạt động không mở đăng ký'; end if;
   k:='registrations'; x:=jsonb_build_object('activity',p_target,'member',m,'status','Chờ duyệt','source','account');
 elsif p_kind='loan' then
   select y into a from jsonb_array_elements(d->'equipment') y where y->>'id'=p_target and y->>'status'='Sẵn sàng';
   if a is null or p_start is null or p_end is null or p_start<dt or p_end<p_start or p_quantity is null or p_quantity<1 or p_quantity>(a->>'quantity')::int then raise exception 'Yêu cầu mượn không hợp lệ'; end if;
   if exists(select 1 from jsonb_array_elements(d->'loans') y where y->>'member'=m and y->>'equipment'=p_target and y->>'status'='Chờ duyệt' and (y->>'start')::date<=p_end and (y->>'end')::date>=p_start) then raise exception 'Đã có yêu cầu trùng'; end if;
   k:='loans'; x:=jsonb_build_object('equipment',p_target,'member',m,'quantity',p_quantity,'start',p_start,'end',p_end,'status','Chờ duyệt');
 else raise exception 'Loại yêu cầu không hợp lệ'; end if;
 n:=coalesce((d->'seq'->>k)::bigint,0)+1;
 x:=x||jsonb_build_object('id',gen_random_uuid()::text,'code',(case when k='loans' then 'MT-' else 'TG-' end)||lpad(n::text,greatest(4,length(n::text)),'0'),'createdAt',now());
 d:=jsonb_set(d,array[k],jsonb_build_array(x)||(d->k)); d:=jsonb_set(d,array['seq',k],to_jsonb(n));
 return public.mcms_v3_store(d,'Đăng ký '||p_kind);
end $fn$;
-- Manager may create tasks for own department; members may only update their own progress.
create or replace function public.mcms_v3_task(p_id text,p_member text,p_name text,p_deadline date,p_status text,p_progress integer,p_link text default '') returns jsonb language plpgsql security definer set search_path='' as $fn$
declare d jsonb; r text; x jsonb; idx integer; n bigint; ids text[];
begin
 select data into strict d from public.mcms_state where id=1 for update; r:=public.mcms_current_role(); ids:=public.mcms_v3_scope(d);
 if r not in ('manager','member') or p_progress is null or p_progress not between 0 and 100 or p_status is null or p_status not in ('Chưa thực hiện','Đang thực hiện','Chờ duyệt','Hoàn thành') or (r='member' and p_status not in ('Đang thực hiện','Chờ duyệt')) or length(coalesce(p_link,''))>1000 or (coalesce(p_link,'')<>'' and p_link !~ '^https?://') then raise exception 'Không có quyền hoặc dữ liệu sai' using errcode='42501'; end if;
 if coalesce(p_id,'')='' then
   if r<>'manager' or not coalesce(p_member=any(ids),false) or p_deadline is null or length(btrim(coalesce(p_name,''))) not between 1 and 200 then raise exception 'Không có quyền tạo nhiệm vụ' using errcode='42501'; end if;
   n:=coalesce((d->'seq'->>'tasks')::bigint,0)+1;
   x:=jsonb_build_object('id',gen_random_uuid()::text,'code','NV-'||lpad(n::text,greatest(4,length(n::text)),'0'),'member',p_member,'name',btrim(p_name),'deadline',p_deadline,'priority','Bình thường','status','Chưa thực hiện','progress',0,'createdAt',now());
   d:=jsonb_set(d,'{tasks}',jsonb_build_array(x)||(d->'tasks'));d:=jsonb_set(d,'{seq,tasks}',to_jsonb(n));
 else
   select value,(ordinality-1)::int into x,idx from jsonb_array_elements(d->'tasks') with ordinality where value->>'id'=p_id;
   if x is null or not coalesce((x->>'member')=any(ids),false) or (r='member' and x->>'status'='Hoàn thành') then raise exception 'Nhiệm vụ không thuộc phạm vi' using errcode='42501'; end if;
   d:=jsonb_set(d,array['tasks',idx::text],x||jsonb_build_object('status',p_status,'progress',case when p_status='Hoàn thành' then 100 else p_progress end,'link',coalesce(p_link,'')));
 end if;
 return public.mcms_v3_store(d,'Cập nhật nhiệm vụ theo phạm vi');
end $fn$;
-- QR sessions are issued only by staff. Short-lived random tokens; no PII encoded.
create or replace function public.mcms_v3_issue_qr(p_kind text,p_target text) returns jsonb language plpgsql security definer set search_path='' as $fn$
declare d jsonb; a jsonb; q public.mcms_qr_sessions%rowtype; localnow timestamp:=now() at time zone 'Asia/Ho_Chi_Minh';
begin
 select data into strict d from public.mcms_state where id=1 for update;
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền cấp QR' using errcode='42501'; end if;
 if p_kind='attendance' then
   select x into a from jsonb_array_elements(d->'activities') x where x->>'id'=p_target and x->>'status' in ('Sắp diễn ra','Đang thực hiện');
   if a is null or localnow<(a->>'start')::timestamp-interval '30 minutes' or localnow>(a->>'end')::timestamp+interval '30 minutes' then raise exception 'Chỉ mở QR trong thời gian hoạt động (±30 phút)'; end if;
 elsif p_kind in ('checkout','return') then
   select x into a from jsonb_array_elements(d->'loans') x where x->>'id'=p_target and x->>'status'=case when p_kind='checkout' then 'Chờ duyệt' else 'Đang mượn' end;
   if a is null then raise exception 'Trạng thái phiếu không phù hợp'; end if;
 else raise exception 'Loại QR không hợp lệ'; end if;
 delete from public.mcms_qr_sessions where expires_at<now()-interval '1 day' or (kind=p_kind and target_id=p_target);
 insert into public.mcms_qr_sessions(kind,target_id,expires_at,issued_by) values(p_kind,p_target,now()+interval '10 minutes',auth.uid()) returning * into q;
 return jsonb_build_object('token',q.token,'expires_at',q.expires_at);
end $fn$;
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
 if not exists(select 1 from public.mcms_roles where user_id=q.issued_by and role in ('admin','leader')) then raise exception 'QR đã bị thu hồi'; end if;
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
-- Periodic reports: date window in Vietnam, financial amounts from approved entries only.
create or replace function public.mcms_v3_archive_period(p_kind text,p_start date) returns void language plpgsql security definer set search_path='' as $fn$
declare s public.mcms_state%rowtype; d jsonb; finish date; first_day date; base numeric; income numeric; expense numeric; opening numeric; summary jsonb;
begin
 if p_kind is null or p_kind not in ('month','quarter','year') or p_start is null then raise exception 'Kỳ báo cáo sai'; end if;
 first_day:=date_trunc(p_kind,p_start::timestamp)::date;
 finish:=(first_day+case p_kind when 'month' then interval '1 month' when 'quarter' then interval '3 months' else interval '1 year' end)::date-1;
 if finish >= (now() at time zone 'Asia/Ho_Chi_Minh')::date then raise exception 'Kỳ chưa kết thúc'; end if;
 select * into strict s from public.mcms_state where id=1; d:=s.data;
 base:=(d->'settings'->>'openingCash')::numeric+(d->'settings'->>'openingBank')::numeric;
 select base+coalesce(sum(case when x->>'type'='Thu' then (x->>'amount')::numeric else -(x->>'amount')::numeric end),0) into opening from jsonb_array_elements(d->'finance') x where x->>'status'='Đã duyệt' and x->>'date'<first_day::text;
 select coalesce(sum((x->>'amount')::numeric) filter(where x->>'type'='Thu'),0),coalesce(sum((x->>'amount')::numeric) filter(where x->>'type'='Chi'),0) into income,expense from jsonb_array_elements(d->'finance') x where x->>'status'='Đã duyệt' and x->>'date' between first_day::text and finish::text;
 summary:=jsonb_build_object(
 'Thành viên tại thời điểm lập',jsonb_array_length(d->'members'),
 'Thành viên mới trong kỳ',(select count(*) from jsonb_array_elements(d->'members') x where x->>'joined' between first_day::text and finish::text),
 'Ban chuyên môn tại thời điểm lập',jsonb_array_length(d->'departments'),
 'Hoạt động trong kỳ',(select count(*) from jsonb_array_elements(d->'activities') x where left(x->>'start',10) between first_day::text and finish::text),
 'Hoạt động hoàn thành',(select count(*) from jsonb_array_elements(d->'activities') x where left(x->>'start',10) between first_day::text and finish::text and x->>'status'='Hoàn thành'),
 'Sản phẩm trong kỳ',(select count(*) from jsonb_array_elements(d->'products') x where x->>'date' between first_day::text and finish::text),
 'Nhiệm vụ hoàn thành (theo hạn)',(select count(*) from jsonb_array_elements(d->'tasks') x where x->>'deadline' between first_day::text and finish::text and x->>'status'='Hoàn thành'),
 'Lượt điểm danh (theo ngày hoạt động)',(select count(*) from jsonb_array_elements(d->'registrations') x join lateral jsonb_array_elements(d->'activities') a on a->>'id'=x->>'activity' where x->>'status'='Đã điểm danh' and left(a->>'start',10) between first_day::text and finish::text),
 'Lượt mượn (theo ngày nhận dự kiến)',(select count(*) from jsonb_array_elements(d->'loans') x where x->>'status' in ('Đang mượn','Đã trả') and x->>'start' between first_day::text and finish::text),
 'Thiết bị tại thời điểm lập', (select coalesce(sum((x->>'quantity')::numeric),0) from jsonb_array_elements(d->'equipment') x),
 'Khen thưởng đã duyệt',(select count(*) from jsonb_array_elements(d->'awards') x where x->>'status'='Đã duyệt' and x->>'date' between first_day::text and finish::text),
 'Tồn đầu kỳ (VNĐ)',opening,'Tổng thu (VNĐ)',income,'Tổng chi (VNĐ)',expense,'Tồn cuối kỳ (VNĐ)',opening+income-expense);
 insert into public.mcms_report_archive(kind,period_start,period_end,source_revision,summary) values(p_kind,first_day,finish,s.revision,summary) on conflict(kind,period_start) do nothing;
end $fn$;
create or replace function public.mcms_v3_run_reports() returns void language plpgsql security definer set search_path='' as $fn$
declare dt date:=(now() at time zone 'Asia/Ho_Chi_Minh')::date;
begin
 perform public.mcms_v3_archive_period('month',(date_trunc('month',dt::timestamp)-interval '1 month')::date);
 perform public.mcms_v3_archive_period('quarter',(date_trunc('quarter',dt::timestamp)-interval '3 months')::date);
 perform public.mcms_v3_archive_period('year',(date_trunc('year',dt::timestamp)-interval '1 year')::date);
end $fn$;
create or replace function public.mcms_v3_reports() returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare r text:=public.mcms_current_role(); result jsonb;
begin
 if r not in ('admin','leader') then raise exception 'Không có quyền báo cáo' using errcode='42501'; end if;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.period_start desc,q.kind),'[]'::jsonb) into result from (select kind,period_start,period_end,generated_at,source_revision,case when r='admin' then summary else summary - ARRAY['Tồn đầu kỳ (VNĐ)','Tổng thu (VNĐ)','Tổng chi (VNĐ)','Tồn cuối kỳ (VNĐ)']::text[] end as summary from public.mcms_report_archive order by period_start desc limit 120) q;
 return result;
end $fn$;
-- Functions are denied by default, and only narrow authenticated entry points are granted.
revoke all on function public.mcms_v3_signal(),public.mcms_v3_scope(jsonb),public.mcms_v3_store(jsonb,text),public.mcms_v3_archive_period(text,date),public.mcms_v3_run_reports(),public.mcms_v3_self(text,text,date,date,integer),public.mcms_v3_task(text,text,text,date,text,integer,text),public.mcms_v3_issue_qr(text,text),public.mcms_v3_redeem_qr(uuid,text),public.mcms_v3_reports() from public,anon,authenticated;
revoke all on function public.mcms_current_role(),public.mcms_pick(jsonb,text[]),public.mcms_projection(jsonb,text),public.mcms_validate(jsonb),public.mcms_read(),public.mcms_write(bigint,jsonb,text,text,boolean),public.mcms_public_submit(text,jsonb) from public,anon,authenticated;
grant execute on function public.mcms_read(),public.mcms_public_submit(text,jsonb) to anon,authenticated;
grant execute on function public.mcms_write(bigint,jsonb,text,text,boolean),public.mcms_v3_self(text,text,date,date,integer),public.mcms_v3_task(text,text,text,date,text,integer,text),public.mcms_v3_issue_qr(text,text),public.mcms_v3_redeem_qr(uuid,text),public.mcms_v3_reports() to authenticated;
notify pgrst, 'reload schema';
commit;
