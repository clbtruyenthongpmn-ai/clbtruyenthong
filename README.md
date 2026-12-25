# MCMS VIP PRO v11.0 — Public Showcase & Smart Collaboration

Bản nâng cấp từ v10, triển khai trên dự án Supabase / Vercel đang dùng. Không tạo lại cơ sở dữ liệu. Xem **HUONG-DAN-NANG-CAP.md** và **RA-SOAT-v11.md**.

- Trang khách: lịch công khai sắp tới, sản phẩm đã duyệt, thông báo, giới thiệu và đăng ký thành viên.
- Lịch ngày/tuần: chỉ lịch chưa kết thúc; sắp theo thời gian; danh sách có lịch sử riêng.
- Đăng ký bằng một nút; Chủ nhiệm được Admin chỉ định duy nhất mới có quyền điểm danh.
- Chat: định dạng toàn tin, ghi chú, liên kết HTTPS, tệp ảnh/âm thanh/văn bản nhỏ có thời hạn 30 ngày; không video, tệp lớn qua Drive.
- SQL 21 → 22 → 23; giữ nguyên dữ liệu hiện có và các biến môi trường Vercel.
- npm ci; npm run build; npm test. Node >=20.

Chưa chạy SQL trên cơ sở dữ liệu thật. Kiểm thử tự động và build cục bộ đã chạy; cần kiểm thử UAT sau khi cập nhật.
