# KẾT QUẢ KIỂM THỬ MCMS VIP PRO v8.0

## Kiểm thử cục bộ đã thực hiện

- Node.js `npm test`: 33/33 PASS, gồm 28 kiểm thử kế thừa và 5 kiểm thử mới về số liệu báo cáo, template OOXML, giới hạn kỳ báo cáo, cấu trúc SQL và tích hợp mã nguồn.
- Build với cấu hình Supabase giả lập: PASS. Kiểm tra cú pháp JavaScript toàn bộ inline script: PASS.
- Chromium headless/Playwright với API giả lập: 9 luồng PASS: đăng nhập/dashboard; gửi chat/ghim; gửi và tải đúng nội dung TXT; chặn tệp quá 512 KiB ở client; tìm kiếm; danh mục Drive; nghiệm thu nhiệm vụ; xuất DOCX qua trình duyệt và kiểm tra XML nội dung; giao diện sáng/tối.
- Do môi trường chặn điều hướng localhost/domain thử, kiểm thử trình duyệt dùng set_content và nạp module báo cáo đã build qua data URL. Chưa kiểm thử điều hướng/nạp module qua Vercel thật. Không dùng dữ liệu, tài khoản hoặc API production.
- Mẫu Word được tạo từ OOXML gốc, dữ liệu kiểm thử theo mẫu, có kiểm tra placeholder đã thay và render thử. Các số liệu của mẫu không phải kết quả lấy trực tiếp từ Supabase.

## Chưa nghiệm thu

- SQL migration 14/15 trên PostgreSQL/Supabase thật, RLS/RPC giữa nhiều tài khoản, kiểm tra dung lượng server/concurrency, gửi/tải PDF/DOCX thật qua database, xử lý thu hồi.
- Web Push chat/nhắc việc trên thiết bị thật, VAPID, Cron, session/MFA, QR webcam và camera di động, quyền Google Drive thật.
- Kiểm thử tích hợp Vercel production, hiệu năng, mức sử dụng quota database, giới hạn dịch vụ miễn phí. Nhánh jsQR fallback cần npm install.
- Chưa kiểm thử riêng từng luồng mới về cảnh báo trùng lịch, lịch cá nhân, chỉnh tùy chọn Dashboard và viewport mobile trong v8. Các nút và mã triển khai có trong sản phẩm, cần nghiệm thu thực tế. Không cam kết mọi chức năng cũ đã được kiểm thử lại end-to-end trên v8.

## Chạy lại

`npm test`

`SUPABASE_URL=https://mcms-test.supabase.co SUPABASE_PUBLISHABLE_KEY=sb_publishable_test npm run build` (Linux/macOS hoặc thiết lập biến môi trường tương đương trên Windows)

`python tests/v8_mock.py` (cần Playwright Python và Chromium; CHROMIUM_PATH tùy hệ thống)

Ảnh preview lấy từ dữ liệu giả lập. Xem HUONG-DAN-NANG-CAP.md để nghiệm thu và rollback.
