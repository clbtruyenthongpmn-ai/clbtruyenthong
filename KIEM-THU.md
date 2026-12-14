# Kết quả kiểm thử MCMS v7.0

Môi trường cục bộ: Node.js 22.16.0, Chromium headless, Playwright; Supabase/Auth/REST mô phỏng, không dùng tài khoản hay dữ liệu CLB thật.

## Tự động

- `npm test`: 28/28 PASS (gồm 24 kiểm thử kế thừa, 4 kiểm thử mới về lịch 24h, xác thực URL Drive, cấu trúc/guard SQL v7 và ưu tiên Dashboard/chat văn bản).
- `node --check src/v7.js`: PASS.
- Build với URL và publishable key thử nghiệm: PASS (chế độ online configured, không có secret nhúng HTML). Build không có cấu hình: PASS trong bộ test.
- SQL: đã kiểm tra tĩnh transaction, preflight, quyền, điều kiện scope; chưa chạy trên PostgreSQL thực tế.

## Chromium với API mô phỏng — 14/14 nhóm luồng đạt

1. Login và tải workspace.
2. Dashboard ưu tiên công việc, lịch, chat; kinh phí ở cuối.
3. Khôi phục phiên đã lưu mà không gửi yêu cầu đăng nhập mật khẩu mới.
4. Lịch ngày/tuần/tháng.
5. Nhập giờ 24h và xác định buổi.
6. Giao nhiệm vụ độc lập cho hai người, không cần lịch.
7. Chat văn bản, trả lời, thu hồi, escape HTML, không có file input.
8. Định tuyến chat riêng đúng người nhận trong request mô phỏng.
9. Lưu và mở link thư mục Drive, không gửi file.
10. Gửi mã QR cá nhân vào API điểm danh tại bàn mô phỏng.
11. Camera và decoder mô phỏng quét liên tục, dừng stream.
12. Danh sách phiên và yêu cầu thu hồi phiên qua UI mô phỏng.
13. Dashboard ở viewport 390px không tràn chiều ngang.
14. Hết 18 giờ đăng xuất, xóa workspace/chat cache.

## Chưa nghiệm thu / không tuyên bố đã kiểm thử

- SQL migration, RLS/RPC và chống truy cập chat riêng giữa ba tài khoản trên PostgreSQL/Supabase thật.
- Quyền giao việc của từng vai trò, điểm danh QR hết hạn/dùng một lần, xuất Excel và thu hồi phiên ở Supabase thật.
- Camera thật trên webcam, Android/iPhone, nhánh jsQR fallback: môi trường cục bộ không cài sẵn dependency; Vercel cần cài `jsqr` theo package.json/lockfile trước khi build.
- Web Push, MFA, Google Drive quyền thực tế (chưa nhận link Drive). Web Push riêng cho chat, đồng bộ Google Calendar hai chiều và kho tệp nội bộ không được triển khai.
- Lịch sử chat/Drive/phiên lưu trong bảng riêng chưa có trong JSON backup. Dữ liệu chat dạng văn bản vẫn tiêu thụ quota database; cần theo dõi dung lượng, không tự động xóa.

Ảnh preview là dữ liệu mô phỏng, không phải dữ liệu CLB thật. Kiểm thử mô phỏng không thay thế nghiệm thu production.
