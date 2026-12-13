-- Chạy sau 01-SETUP.sql và 02-CAP-QUYEN.sql. Không sửa dữ liệu.
select id,revision,updated_at,octet_length(data::text) as bytes from public.mcms_state;
select u.email,r.role from public.mcms_roles r join auth.users u on u.id=r.user_id;
select tablename,rowsecurity from pg_tables where schemaname='public' and tablename in ('mcms_state','mcms_roles');
select has_table_privilege('anon','public.mcms_state','SELECT') as anon_can_read_raw,
       has_table_privilege('authenticated','public.mcms_state','UPDATE') as auth_can_write_raw,
       has_function_privilege('anon','public.mcms_write(bigint,jsonb,text,text,boolean)','EXECUTE') as anon_can_write_rpc;
-- Kỳ vọng 3 giá trị false.
-- Thử quyền khách: chỉ dữ liệu công khai. Chạy cả khối sau:
begin;
set local role anon;
select public.mcms_read()->>'role' as guest_role,
       jsonb_array_length(public.mcms_read()->'data'->'members') as guest_member_records,
       jsonb_array_length(public.mcms_read()->'data'->'finance') as guest_finance_records;
rollback;
-- Kỳ vọng guest, 0, 0. Sau đó kiểm tra hai tài khoản thật trên website.
