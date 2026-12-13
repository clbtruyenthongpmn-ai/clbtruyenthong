-- Trước tiên tạo tài khoản trong Authentication > Users > Add user.
-- Thay email trong dấu nháy bằng email thật; chạy riêng từng lệnh cần thiết.
select id,email,created_at from auth.users order by created_at desc;
-- Quản trị viên: toàn quyền (gồm tài chính và sao lưu).
insert into public.mcms_roles(user_id,role)
select id,'admin' from auth.users where lower(email)=lower('THAY_EMAIL_ADMIN@example.com')
on conflict(user_id) do update set role=excluded.role;
-- Lãnh đạo: nghiệp vụ; không tài chính, sao lưu, cấu hình hoặc nhật ký.
insert into public.mcms_roles(user_id,role)
select id,'leader' from auth.users where lower(email)=lower('THAY_EMAIL_LANH_DAO@example.com')
on conflict(user_id) do update set role=excluded.role;
-- Kiểm tra: email thật phải xuất hiện ở đây.
select u.email,r.role,r.created_at from public.mcms_roles r join auth.users u on u.id=r.user_id order by r.created_at;
-- Thu hồi quyền (bỏ dấu -- và thay email nếu muốn sử dụng):
-- delete from public.mcms_roles where user_id=(select id from auth.users where email='email_can_thu_hoi@example.com');
