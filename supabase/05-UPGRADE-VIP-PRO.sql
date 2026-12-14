-- MCMS VIP PRO 4.0: run only on an existing working v3 database.
-- No business row deletion in this migration. Historical approvals are preserved.
begin;
select pg_advisory_xact_lock(3002026);
do $check$ begin
 if to_regprocedure('public.mcms_v3_reports()') is null or not exists(select 1 from public.mcms_state where id=1) then raise exception 'Cần hoàn tất MCMS v3.0 trước'; end if;
end $check$;
create table if not exists public.mcms_v4_notice_reads(user_id uuid not null references auth.users(id) on delete cascade, notice_id text not null, fingerprint text not null, read_at timestamptz not null default now(), primary key(user_id,notice_id));
create table if not exists public.mcms_v4_finance_history(id uuid primary key default gen_random_uuid(), actor uuid not null, action text not null check(action in ('create','update','delete')), transaction_id text not null, before_data jsonb, after_data jsonb, reason text, created_at timestamptz not null default now());
alter table public.mcms_v4_notice_reads enable row level security;
alter table public.mcms_v4_finance_history enable row level security;
revoke all on public.mcms_v4_notice_reads,public.mcms_v4_finance_history from public,anon,authenticated;
-- The following helper returns ONLY aggregated data and the caller's unread IDs.
create or replace function public.mcms_v4_summary(d jsonb) returns jsonb language plpgsql stable set search_path='' as $vip$
declare income numeric; expense numeric; opening numeric; unread jsonb; eq jsonb;
begin
 select coalesce(sum((x->>'amount')::numeric) filter (where x->>'type'='Thu'),0),coalesce(sum((x->>'amount')::numeric) filter (where x->>'type'='Chi'),0) into income,expense from jsonb_array_elements(d->'finance') x where x->>'status'='Đã duyệt';
 opening:=coalesce((d->'settings'->>'openingCash')::numeric,0)+coalesce((d->'settings'->>'openingBank')::numeric,0);
 select coalesce(jsonb_agg(x->>'id'),'[]'::jsonb) into unread from jsonb_array_elements(d->'announcements') x where not exists(select 1 from public.mcms_v4_notice_reads n where n.user_id=auth.uid() and n.notice_id=x->>'id' and n.fingerprint=md5(x::text));
 select coalesce(jsonb_agg(jsonb_build_object('id',e->>'id','available',case when e->>'status'='Sẵn sàng' then greatest(0,(e->>'quantity')::numeric-coalesce((select sum((l->>'quantity')::numeric) from jsonb_array_elements(d->'loans') l where l->>'equipment'=e->>'id' and l->>'status'='Đang mượn'),0)) else 0 end)),'[]'::jsonb) into eq from jsonb_array_elements(d->'equipment') e;
 return jsonb_build_object('members',jsonb_array_length(d->'members'),'activeMembers',(select count(*) from jsonb_array_elements(d->'members') m where m->>'status'='Đang hoạt động'),'departments',jsonb_array_length(d->'departments'),'equipment',(select coalesce(sum((e->>'quantity')::numeric),0) from jsonb_array_elements(d->'equipment') e),'equipmentAvailable',eq,'borrowed',(select coalesce(sum((l->>'quantity')::numeric),0) from jsonb_array_elements(d->'loans') l where l->>'status'='Đang mượn'),'equipmentValue',(select coalesce(sum((e->>'quantity')::numeric*(e->>'price')::numeric),0) from jsonb_array_elements(d->'equipment') e),'activities',jsonb_array_length(d->'activities'),'products',jsonb_array_length(d->'products'),'finance',jsonb_build_object('income',income,'expense',expense,'opening',opening,'balance',opening+income-expense),'unread',unread);
end $vip$;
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
   -- All authenticated members may see the internal schedule's essential fields. Unrelated nonpublic notes stay private.
   out_data:=jsonb_set(out_data,'{activities}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','type','start','end','location','neighborhood','lat','lng','capacity','status','public','deadline']) || case when x->>'public'='Có' or exists(select 1 from jsonb_array_elements((out_data->'tasks')||(out_data->'registrations')||(out_data->'loans')) y where y->>'activity'=x->>'id') then public.mcms_pick(x,array['note']) else '{}'::jsonb end || jsonb_build_object('registeredCount',(select count(*) from jsonb_array_elements(d->'registrations') y where y->>'activity'=x->>'id' and y->>'status'<>'Từ chối'))) from jsonb_array_elements(d->'activities') x),'[]'::jsonb));
   out_data:=jsonb_set(out_data,'{announcements}',coalesce((select jsonb_agg(public.mcms_pick(x,array['id','code','name','date','public','note'])) from jsonb_array_elements(d->'announcements') x),'[]'::jsonb));
   out_data:=out_data || jsonb_build_object('_vip',public.mcms_v4_summary(d));
 end if;
 return out_data;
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
 b:= (d->'settings'->>'openingCash')::numeric+(d->'settings'->>'openingBank')::numeric;
 for t in select jsonb_build_object('delta',sum(case when x->>'type'='Thu' then (x->>'amount')::numeric else -(x->>'amount')::numeric end)) from jsonb_array_elements(d->'finance') x where x->>'status'='Đã duyệt' group by x->>'date' order by x->>'date' loop
   b:=b+(t->>'delta')::numeric; if b<0 or b>9007199254740991 then raise exception 'Số dư quỹ CLB không hợp lệ tại một ngày ghi sổ'; end if;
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
 -- No bulk write or restore may change ledger rows; only dedicated finance RPCs.
 if (p_data->'finance') is distinct from (s.data->'finance') then raise exception 'Kinh phí phải cập nhật qua chức năng riêng VIP PRO; không thay qua khôi phục tổng thể' using errcode='42501'; end if;
 d:=jsonb_set(d,'{seq}',((p_data->'seq') - ARRAY['finance','audit']::text[]) || public.mcms_pick(s.data->'seq',array['finance','audit']));
 if r='admin' then d:=jsonb_set(d,'{settings}',p_data->'settings'); end if;
 if d is null then raise exception 'Thiếu dữ liệu'; end if;
 logrow:=jsonb_build_object('id',gen_random_uuid()::text,'date',now(),'name',left(coalesce(p_action,'Cập nhật'),180),'note',r||' · '||auth.uid()::text||' · '||left(coalesce(p_note,''),300));
 d:=jsonb_set(d,'{audit}',jsonb_build_array(logrow)||coalesce((select jsonb_agg(x) from (select value x from jsonb_array_elements(s.data->'audit') limit 999) q),'[]'::jsonb));
 perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1 returning * into s;
 return jsonb_build_object('role',r,'revision',s.revision,'data',public.mcms_projection(s.data,r),'member_id',(select member_id from public.mcms_roles where user_id=auth.uid()),'department_id',(select department_id from public.mcms_roles where user_id=auth.uid()));
end $$;
create or replace function public.mcms_v3_reports() returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare r text:=public.mcms_current_role(); result jsonb;
begin
 if r not in ('admin','leader') then raise exception 'Không có quyền báo cáo' using errcode='42501'; end if;
 select coalesce(jsonb_agg(to_jsonb(q) order by q.period_start desc,q.kind),'[]'::jsonb) into result from (select kind,period_start,period_end,generated_at,source_revision,summary from public.mcms_report_archive order by period_start desc limit 120) q;
 return result;
end $fn$;
-- Mark as read only the current version visible to the caller.
create or replace function public.mcms_v4_mark_read(p_id text default null) returns jsonb language plpgsql security definer set search_path='' as $vip$
declare d jsonb;
begin
 if public.mcms_current_role()='guest' then raise exception 'Cần đăng nhập' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 insert into public.mcms_v4_notice_reads(user_id,notice_id,fingerprint)
 select auth.uid(),x->>'id',md5(x::text) from jsonb_array_elements(d->'announcements') x where p_id is null or x->>'id'=p_id
 on conflict(user_id,notice_id) do update set fingerprint=excluded.fingerprint,read_at=now();
 return public.mcms_read();
end $vip$;
create or replace function public.mcms_v4_notice_status(p_id text) returns jsonb language plpgsql stable security definer set search_path='' as $vip$
declare d jsonb; x jsonb; result jsonb;
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền' using errcode='42501'; end if;
 select data into strict d from public.mcms_state where id=1;
 select v into x from jsonb_array_elements(d->'announcements') v where v->>'id'=p_id;
 if x is null then raise exception 'Thông báo không tồn tại'; end if;
 select coalesce(jsonb_agg(jsonb_build_object('name',coalesce((select m->>'name' from jsonb_array_elements(d->'members') m where m->>'id'=r.member_id),u.email),'read',n.user_id is not null,'read_at',n.read_at) order by (n.user_id is not null),u.email),'[]'::jsonb) into result
 from public.mcms_roles r join auth.users u on u.id=r.user_id left join public.mcms_v4_notice_reads n on n.user_id=r.user_id and n.notice_id=p_id and n.fingerprint=md5(x::text)
 where r.role in ('admin','leader') or exists(select 1 from jsonb_array_elements(d->'members') m where m->>'id'=r.member_id and m->>'status'='Đang hoạt động' and (r.role='member' or ((m->'departments') ? r.department_id and exists(select 1 from jsonb_array_elements(d->'departments') dep where dep->>'id'=r.department_id and dep->>'status'='Đang hoạt động'))));
 return result;
end $vip$;
-- All finance writes use the same row lock and optimistic revision. No direct client deletion.
create or replace function public.mcms_v4_finance(p_revision bigint,p_id text,p_entry jsonb,p_reason text default '') returns jsonb language plpgsql security definer set search_path='' as $vip$
declare s public.mcms_state%rowtype; d jsonb; oldrow jsonb; newrow jsonb; idx int; n bigint; reason text:=left(coalesce(p_reason,''),300); actor uuid:=auth.uid();
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền cập nhật kinh phí' using errcode='42501'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Quyền đã bị thu hồi' using errcode='42501'; end if;
 if s.revision is distinct from p_revision then raise exception 'MCMS_CONFLICT: dữ liệu đã thay đổi' using errcode='40001'; end if;
 if jsonb_typeof(p_entry) is distinct from 'object' or octet_length(p_entry::text)>1000000 or coalesce(btrim(p_entry->>'name'),'')='' or length(p_entry->>'name')>300 or coalesce(p_entry->>'type','') not in ('Thu','Chi') or jsonb_typeof(p_entry->'amount') is distinct from 'number' or coalesce(p_entry->>'date','') !~ '^\d{4}-\d{2}-\d{2}$' then raise exception 'Thông tin thu chi không hợp lệ'; end if;
 if exists(select 1 from jsonb_each(p_entry) v where v.key in ('name','date','type','category','counterparty','activity','photo','note') and jsonb_typeof(v.value) not in ('string','null')) then raise exception 'Kiểu dữ liệu giao dịch không hợp lệ'; end if;
 if coalesce(p_entry->>'photo','')<>'' and (p_entry->>'photo') !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$' then raise exception 'Ảnh chứng từ không hợp lệ'; end if;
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
-- Only the Vercel server can invoke this function, after reauthenticating the SAME user via Auth.
create or replace function public.mcms_v4_finance_delete(p_actor uuid,p_revision bigint,p_id text,p_reason text) returns jsonb language plpgsql security definer set search_path='' as $vip$
declare s public.mcms_state%rowtype; d jsonb; oldrow jsonb; logrow jsonb; r text;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Yêu cầu xác thực mật khẩu qua máy chủ' using errcode='42501'; end if;
 select * into strict s from public.mcms_state where id=1 for update;
 select role into r from public.mcms_roles where user_id=p_actor and role in ('admin','leader');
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
create or replace function public.mcms_v4_history() returns jsonb language plpgsql stable security definer set search_path='' as $vip$
declare result jsonb;
begin
 if public.mcms_current_role() not in ('admin','leader') then raise exception 'Không có quyền' using errcode='42501'; end if;
 select coalesce(jsonb_agg(to_jsonb(h) order by h.created_at desc),'[]'::jsonb) into result from (select created_at,actor,coalesce((select u.email from auth.users u where u.id=actor),actor::text) as actor_label,action,transaction_id,reason,public.mcms_pick(before_data,array['code','name','amount','date','type','status']) as before_data,public.mcms_pick(after_data,array['code','name','amount','date','type','status']) as after_data from public.mcms_v4_finance_history order by created_at desc limit 100) h;
 return result;
end $vip$;
create or replace function public.mcms_v4_can_manage() returns boolean language sql stable security definer set search_path='' as $vip$
 select public.mcms_current_role() in ('admin','leader');
$vip$;
revoke all on function public.mcms_v4_can_manage() from public,anon,authenticated;
grant execute on function public.mcms_v4_can_manage() to authenticated;
revoke all on function public.mcms_v4_summary(jsonb), public.mcms_v4_mark_read(text),public.mcms_v4_notice_status(text),public.mcms_v4_finance(bigint,text,jsonb,text),public.mcms_v4_finance_delete(uuid,bigint,text,text),public.mcms_v4_history() from public,anon,authenticated;
grant execute on function public.mcms_v4_mark_read(text),public.mcms_v4_notice_status(text),public.mcms_v4_finance(bigint,text,jsonb,text),public.mcms_v4_history() to authenticated;
grant execute on function public.mcms_v4_finance_delete(uuid,bigint,text,text) to service_role;
revoke all on function public.mcms_projection(jsonb,text),public.mcms_validate(jsonb),public.mcms_v3_store(jsonb,text) from public,anon,authenticated;
notify pgrst, 'reload schema';
commit;
