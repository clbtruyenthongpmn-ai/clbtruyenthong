# MCMS VIP PRO v9.0 — FAST SYNC
CLB Truyền thông Đoàn phường Mỹ Ngãi. Bản nâng cấp trực tiếp v8.0 (Supabase/GitHub/Vercel), không thay đổi định dạng dữ liệu/backup.
- Tối ưu đồng bộ dữ liệu có điều kiện (SQL 16); Realtime + kiểm tra dự phòng, retry có backoff.
- Duy trì phiên 18 giờ, chống refresh đồng thời, không đăng xuất vì lỗi mạng tạm thời; không tự gửi lại thao tác ghi.
- Chat kiểm tra nhanh hơn, dashboard cập nhật thông tin trao đổi, chỉ thay giao diện khi dữ liệu thay đổi.
- Giữ quy trình tài chính, phân quyền, MFA, QR, báo cáo Word mẫu và Drive của v8.
## Cập nhật
Đọc HUONG-DAN-NANG-CAP.md trước. Chạy SQL 16 rồi 17 trên dự án v8 đang hoạt động, cập nhật mã nguồn repo và deploy. Giữ biến môi trường cũ.
`npm ci` → `npm run build` (dist). `npm test` (kiểm thử Node). Không commit .env, dữ liệu cá nhân, dist or node_modules.
