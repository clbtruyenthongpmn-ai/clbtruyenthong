# Rà soát MCMS VIP PRO v10 và phương hướng nâng cấp v11

Phạm vi: rà soát mã nguồn v10 cục bộ (frontend, module lịch, chat, Auth, SQL RPC, cron, build và service worker); không truy cập dữ liệu thật, log Vercel hoặc Supabase production. Không phải kiểm toán bảo mật hoàn chỉnh.

| Hạng mục | Phát hiện | v11 / việc tiếp theo |
|---|---|---|
| Trang khách | Giới thiệu đơn giản, thiếu nội dung nổi bật | Hero nhận diện CLB, số liệu công khai thật, lịch gần nhất, sản phẩm duyệt, thông báo, CTA đăng ký |
| Lịch | Tuần chia 3 buổi cố định dẫn đến nhiều ô trống, lịch cũ vẫn xuất hiện | Timeline theo ngày/giờ, chỉ sự kiện chưa qua, danh sách lịch sử gấp gọn |
| Điểm danh | Quyền leader cấp toàn bộ Ban Chủ nhiệm | Một tài khoản Chủ nhiệm duy nhất do Admin chọn; kiểm tra tại DB và trigger |
| Đăng ký | Nhiều thao tác, nhầm đăng ký với điểm danh | Một nút từ lịch, trạng thái rõ, danh sách theo từng hoạt động |
| Trao đổi | Chỉ tài liệu nhỏ, thiếu định dạng | Tệp nhỏ, ghi chú, màu, đậm/nghiêng/gạch chân, https link; quota và thời hạn |
| Dung lượng | Kho cũ không có thời hạn | Job xóa tệp sau 30 ngày, hạn tải ở RPC, không nhúng tệp vào JSONB trạng thái CLB |
| Cron | SQL 19 có CREATE EXTENSION, từng gây 2BP01 | SQL 22 dùng cron.schedule, không đổi grant/extension |
| Đồng bộ | v9 đã có polling/realtime, retry và revision; bản nháp chat có thể mất khi refresh | Giữ cơ chế v9, hạn chế render khi có bản nháp, tách metadata tệp, chỉ tải payload theo yêu cầu; chưa có số đo tốc độ production |
| Auth | Liên kết tài khoản trùng email và hồ sơ có thể lỗi | Giữ xử lý v9/v10; kiểm tra Auth/RLS thực tế và luồng tài khoản bị thiếu liên kết, không tự xóa tài khoản |
| Báo cáo, tài chính, thiết bị | Đã có nghiệp vụ, cần kiểm thử quyền và tính toàn vẹn bằng dữ liệu thật | Không thay đổi logic kế toán, giữ mẫu báo cáo, QR thiết bị, Drive; UAT đầy đủ |

## Lộ trình đề xuất (chưa triển khai)
1. Tối ưu database lớn: chuẩn hóa dần dữ liệu JSONB thành bảng quan hệ, phân trang/server-side filter, đo p50/p95 trước và sau, không ghi đè toàn bộ state.
2. Lịch cá nhân: tùy chọn hủy đăng ký trước giờ bắt đầu, danh sách dự bị khi đủ người, nhắc lịch trước giờ, xuất iCalendar.
3. Điểm danh: đánh dấu vắng/có phép và nhật ký sửa sai có lý do; xuất báo cáo tham dự; xem xét xác thực lại khi đổi người có quyền đặc biệt.
4. Quản trị: cảnh báo dung lượng, theo dõi job cron, log lỗi Auth/Realtime, giám sát uptime; phân quyền rõ nhạy cảm trong thông báo công khai.
5. Sản phẩm truyền thông: ảnh đại diện dùng link được cấp quyền, theo dõi chất lượng/số liệu, chọn bài nổi bật thủ công; tránh tự tạo số liệu.
6. Chat: phân trang lịch sử sâu hơn, thông báo tiến độ upload, trạng thái gửi lại ổn định; vùng lưu trữ đối tượng riêng nếu thực sự cần media lớn, URL ký hạn ngắn, kiểm tra mã độc. Bản hiện tại chỉ kiểm tra định dạng cơ bản, không quét malware.
7. Đảm bảo an toàn: kiểm thử RLS/ACL thực tế, MFA Admin, nhật ký cấu hình quyền; chuẩn hóa sao lưu và phục hồi trên môi trường thử nghiệm.

## Quyết định
- Thành viên đăng ký trong lịch; khách chỉ xem lịch ở giao diện mới. Một tài khoản Chủ nhiệm được chỉ định, không dự đoán email.
- Chỉ xóa tệp ảnh/âm thanh/văn bản đính kèm quá 30 ngày; tin nhắn thường, ghi chú, lịch sử nghiệp vụ giữ nguyên.
- Dung lượng kho v11 30 MiB, kho legacy v8 10 MiB; không lưu video. Tệp lớn dùng Drive.
- Không tự thay đổi production. Cần chỉ định Chủ nhiệm và chạy SQL 22 để tính năng hoạt động.
