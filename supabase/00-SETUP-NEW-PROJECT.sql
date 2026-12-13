-- MCMS v2.0. Chạy trong SQL Editor bằng chủ project. Chạy lại không xóa dữ liệu.
begin;
create table if not exists public.mcms_roles (
 user_id uuid primary key references auth.users(id) on delete cascade,
 role text not null check(role in ('admin','leader')),
 created_at timestamptz not null default now()
);
create table if not exists public.mcms_state (
 id integer primary key check(id=1), revision bigint not null default 0,
 data jsonb not null, updated_at timestamptz not null default now()
);
alter table public.mcms_roles enable row level security;
alter table public.mcms_state enable row level security;
revoke all on public.mcms_roles,public.mcms_state from public, anon, authenticated;
-- RLS deny by default; chỉ các RPC được cấp quyền có thể truy cập.
insert into public.mcms_state(id,data) values(1, $json${"version":1,"seq":{},"settings":{"title":"CLB Truyền thông Đoàn phường Mỹ Ngãi","intro":"Không gian kết nối, học hỏi và phát triển kỹ năng truyền thông của thanh niên.","contact":"","social":"","openingCash":0,"openingBank":0,"attendancePoints":5,"taskPoints":10,"productPoints":10,"dark":false},"departments":[],"members":[],"applications":[],"equipment":[],"loans":[],"maintenance":[],"activities":[],"registrations":[],"tasks":[],"products":[],"finance":[],"awards":[],"announcements":[],"audit":[]}$json$::jsonb) on conflict(id) do nothing;
create or replace function public.mcms_current_role() returns text language sql stable security definer set search_path='' as $$
 select coalesce((select role from public.mcms_roles where user_id=auth.uid()),'guest');
$$;
-- Lọc trường công khai theo allowlist. Không gửi toàn bộ hồ sơ rồi ẩn trên UI.
create or replace function public.mcms_pick(o jsonb, keys text[]) returns jsonb language sql immutable set search_path='' as $$
 select coalesce(jsonb_object_agg(key,value),'{}'::jsonb) from jsonb_each(o) where key=any(keys);
$$;
create or replace function public.mcms_projection(d jsonb, r text) returns jsonb language plpgsql stable set search_path='' as $$
declare k text; out_data jsonb; fields text[];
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
 return out_data;
end $$;
create or replace function public.mcms_read() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s public.mcms_state%rowtype; r text;
begin
 r:=public.mcms_current_role(); select * into strict s from public.mcms_state where id=1;
 return jsonb_build_object('role',r,'revision',s.revision,'data',public.mcms_projection(s.data,r));
end $$;
-- Các kiểm tra bất biến nghiệp vụ phía DB, áp dụng cả khi gọi API trực tiếp.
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
      select coalesce(sum((x->>'quantity')::numeric),0) into q from jsonb_array_elements(d->'loans') x where x->>'equipment'=t->>'equipment' and x->>'status'='Đang mượn' and x->>'start'<=t->>'start' and x->>'end'>=t->>'start';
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
 if p_revision is distinct from s.revision then raise exception 'MCMS_CONFLICT: dữ liệu đã thay đổi' using errcode='40001'; end if;
 if octet_length(p_data::text)>8000000 then raise exception 'Dữ liệu vượt 8 MB'; end if;
 d:=s.data;
 foreach k in array array['departments','members','applications','equipment','loans','maintenance','activities','registrations','tasks','products','awards','announcements'] loop d:=jsonb_set(d,array[k],p_data->k); end loop;
 d:=jsonb_set(d,'{seq}',case when r='admin' then p_data->'seq' else (p_data->'seq'-'finance'-'audit') || public.mcms_pick(s.data->'seq',array['finance','audit']) end);
 if r='admin' then
   d:=jsonb_set(d,'{settings}',p_data->'settings');d:=jsonb_set(d,'{finance}',p_data->'finance');
   if not coalesce(p_restore,false) then
     for oldtx in select value from jsonb_array_elements(s.data->'finance') where value->>'status'='Đã duyệt' loop
       select x into newtx from jsonb_array_elements(d->'finance') x where x->>'id'=oldtx->>'id';
       if newtx is null or (newtx-'reversedBy') is distinct from (oldtx-'reversedBy') or (oldtx ? 'reversedBy' and newtx->>'reversedBy' is distinct from oldtx->>'reversedBy') then raise exception 'Không sửa/xóa phiếu đã duyệt; dùng đảo giao dịch'; end if;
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
 return jsonb_build_object('role',r,'revision',s.revision,'data',public.mcms_projection(s.data,r));
end $$;
-- Public form: nhận trường cho phép, không chấp nhận trạng thái/quyền tự khai báo.
create or replace function public.mcms_public_submit(p_kind text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare s public.mcms_state%rowtype; d jsonb; x jsonb; a jsonb; phone text; nm text; n bigint; prefix text; new_id text; chosen jsonb;
begin
 if p_kind not in ('applications','registrations') or jsonb_typeof(p_payload) is distinct from 'object' or octet_length(p_payload::text)>500000 then raise exception 'Hồ sơ không hợp lệ hoặc quá lớn'; end if;
 phone:=regexp_replace(coalesce(p_payload->>'phone',''),'[^0-9+]','','g');nm:=btrim(coalesce(p_payload->>(case when p_kind='applications' then 'name' else 'guestName' end),''));
 if length(nm) not between 2 and 120 or phone !~ '^\+?[0-9]{8,15}$' then raise exception 'Nhập họ tên và số điện thoại hợp lệ'; end if;
 select * into strict s from public.mcms_state where id=1 for update;d:=s.data;
 -- Throttle theo tổng hồ sơ công khai 10 phút và số điện thoại. Không thay thế CAPTCHA/WAF.
 if (select count(*) from jsonb_array_elements((d->'applications')||(d->'registrations')) x where x->>'source'='public' and (x->>'createdAt')::timestamptz > now()-interval '10 minutes')>=60 then raise exception 'Quá nhiều yêu cầu; thử lại sau'; end if;
 if p_kind='applications' then
   if exists(select 1 from jsonb_array_elements(d->'applications') x where x->>'phone'=phone and x->>'status'<>'Từ chối') then raise exception 'Không thể gửi hồ sơ trùng; liên hệ Ban Chủ nhiệm'; end if;
   x:=jsonb_build_object('name',nm,'photo',coalesce(p_payload->>'photo',''),'birth',left(coalesce(p_payload->>'birth',''),10),'email',left(coalesce(p_payload->>'email',''),254),'unit',left(coalesce(p_payload->>'unit',''),200),'skills',left(coalesce(p_payload->>'skills',''),500),'departments',coalesce(p_payload->'departments','[]'::jsonb));
   if x ? 'photo' and (x->>'photo')<>'' and x->>'photo' !~ '^data:image/(png|jpeg|webp);base64,[A-Za-z0-9+/=]+$' then raise exception 'Ảnh không hợp lệ'; end if;
   if jsonb_typeof(x->'departments') is distinct from 'array' then x:=jsonb_set(x,'{departments}','[]'::jsonb,true); end if;
   select coalesce(jsonb_agg(v),'[]'::jsonb) into chosen from jsonb_array_elements_text(x->'departments') v where exists(select 1 from jsonb_array_elements(d->'departments') y where y->>'id'=v and y->>'status'='Đang hoạt động');x:=jsonb_set(x,'{departments}',chosen,true);prefix:='DK';
 else
   select y into a from jsonb_array_elements(d->'activities') y where y->>'id'=p_payload->>'activity' and y->>'public'='Có' and y->>'status' in ('Sắp diễn ra','Đang thực hiện');
   if a is null then raise exception 'Hoạt động không mở đăng ký'; end if;
   if (a->>'end')::timestamp < (now() at time zone 'Asia/Ho_Chi_Minh') then raise exception 'Hoạt động đã kết thúc'; end if;
   if (select count(*) from jsonb_array_elements(d->'registrations') y where y->>'activity'=a->>'id' and y->>'status'<>'Từ chối') >= (a->>'capacity')::numeric then raise exception 'Hoạt động đã đủ số lượng'; end if;
   if exists(select 1 from jsonb_array_elements(d->'registrations') y where y->>'activity'=a->>'id' and y->>'phone'=phone and y->>'status'<>'Từ chối') then raise exception 'Không thể gửi đăng ký trùng'; end if;
   x:=jsonb_build_object('activity',a->>'id','guestName',nm,'note',left(coalesce(p_payload->>'note',''),500));prefix:='TG';
 end if;
 n:=coalesce((d->'seq'->>p_kind)::bigint,0)+1;new_id:=gen_random_uuid()::text;
 x:=x||jsonb_build_object('id',new_id,'code',prefix||'-'||lpad(n::text,greatest(4,length(n::text)),'0'),'status','Chờ duyệt','phone',phone,'createdAt',now(),'source','public');
 d:=jsonb_set(d,array[p_kind],jsonb_build_array(x)||(d->p_kind));d:=jsonb_set(d,array['seq',p_kind],to_jsonb(n),true);
 perform public.mcms_validate(d);
 update public.mcms_state set data=d,revision=revision+1,updated_at=now() where id=1;
 return jsonb_build_object('ok',true);
end $$;
-- Explicit grants, including removal of default PUBLIC execute.
revoke all on function public.mcms_current_role(),public.mcms_pick(jsonb,text[]),public.mcms_projection(jsonb,text),public.mcms_validate(jsonb),public.mcms_read(),public.mcms_write(bigint,jsonb,text,text,boolean),public.mcms_public_submit(text,jsonb) from public,anon,authenticated;
grant execute on function public.mcms_read(),public.mcms_public_submit(text,jsonb) to anon,authenticated;
grant execute on function public.mcms_write(bigint,jsonb,text,text,boolean) to authenticated;
commit;
