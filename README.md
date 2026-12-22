# MCMS VIP PRO v10.0 — SMART SCHEDULE & ATTENDANCE
Bản nâng cấp v9.0 cho CLB Truyền thông Đoàn phường Mỹ Ngãi.
## Điểm mới
- Lịch kết thúc tự chuyển Hoàn thành theo giờ Việt Nam; giữ Đã hủy. Cron Supabase mỗi phút.
- Ngày kết thúc tự theo ngày bắt đầu khi thêm lịch; giữ giờ kết thúc, không ghi đè ngày đã chỉnh riêng hoặc lịch đang sửa.
- Lịch mới/chỉnh sửa và mọi thông báo công khai; nội dung công khai có thể xem khi chưa đăng nhập. Lịch cũ riêng tư chưa chỉnh sửa vẫn giữ riêng tư.
- Thành viên đã liên kết hồ sơ đăng ký trực tiếp, tự Đã xác nhận; chặn đăng ký trùng/quá sức chứa. Khách tiếp tục biểu mẫu xét duyệt để tránh lạm dụng.
- Chỉ role leader (Ban Chủ nhiệm) xác nhận điểm danh; admin/manager/member không duyệt. QR điểm danh bị vô hiệu ở UI và DB; QR thiết bị giữ lại.
- Realtime + fallback ~2–2,5 giây khi socket gián đoạn; kiểm tra 8 giây khi realtime hoạt động, không tải lại toàn bộ nếu không đổi. Giữ chính sách phiên 18h. 
- Báo email đã tồn tại bằng tiếng Việt, hướng dẫn Sửa quyền.
## Nâng cấp
Đọc HUONG-DAN-NANG-CAP.md. Chạy SQL 18, 19, 20 theo thứ tự. Không chạy lại cài đặt đầu tiên. Deploy mã nguồn vào repo hiện tại theo SOP. Giữ khóa Vercel, không commit dữ liệu thật.
`npm ci` → `npm run build` → dist. `npm test` chạy kiểm thử.
