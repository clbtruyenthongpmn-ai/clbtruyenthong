# MCMS VIP PRO v5.0 – kết quả kiểm thử cục bộ

## Đã thực hiện
- `npm test`: 20/20 bài đạt. 13 bài kế thừa kiểm tra build, bảo mật xóa kinh phí và migration v4; 7 bài v5 kiểm tra từ chối member, mật khẩu sai, chuyển actor/revision đúng qua RPC server-only, tạo Auth sau kiểm tra liên kết, xác minh chữ ký VAPID ES256 + allowlist endpoint, từ chối ký ảnh ngoài projection và cấu trúc migration.
- `node --check`: src/v5.js, các Vercel Function mới và script JavaScript nhúng trong HTML đã build.
- `tests/v5_mock.py` trên Chromium: PASS dashboard Admin, điều kiện bắt buộc hồ sơ/ban trong form, danh sách bản sao kinh phí, liên kết từ thông báo cập nhật lịch (dữ liệu SQL mô phỏng), ghi/sửa kinh phí leader, xóa đúng/sai mật khẩu, ai chưa đọc, dashboard member chỉ số liệu tổng hợp, đánh dấu đã đọc, QR/mượn trả cũ, mobile 390px, chẩn đoán lỗi login và không lỗi JavaScript. Không chạy DB thực. Ảnh chụp nếu có là dữ liệu giả.
- SQL: kiểm tra tĩnh cặp dollar quote, ngoặc, transaction, quyền grant/revoke, không DROP TABLE/TRUNCATE; cung cấp script staging rollback để chạy trigger trên PostgreSQL.

## Chưa thực hiện và giới hạn
- Không có PostgreSQL server hoặc thông tin truy cập project thật. Chưa chạy SQL migration, RPC RLS thực tế; chưa kiểm tra Auth Admin và TOTP live, Supabase Storage ký ảnh thật, Vercel Functions trên production, Web Push đến thiết bị thật, OpenAI API, Realtime thật, Cron thật, iOS/iPad thật. Cần nghiệm thu staging.
- Web Push dùng thông báo chung không payload, gửi từ Vercel khi người quản lý lưu và lịch Cron dự phòng. Bị giới hạn bởi OS, browser, gói dịch vụ và đợt tối đa 25 thiết bị. Không cam kết gửi tức thời/tất cả thiết bị. AI tùy chọn có phí; chỉ gửi thống kê tổng hợp, không tự quyết định khen thưởng.
- Khóa quyền MCMS có tác dụng tại RPC, không xóa tài khoản Auth; token cũ/URL ảnh đã ký có thời hạn. Nhật ký đăng nhập chỉ những lần ứng dụng ghi nhận, không thay thế Auth logs. Chưa hỗ trợ TOTP recovery tự phục vụ, factor điện thoại hoặc WebAuthn.
- Ảnh upload mới của staff lưu Storage; ảnh cũ và hồ sơ public submit vẫn inline; không tự di chuyển dữ liệu cũ. JSONB 8 MB chưa đổi. Snapshot kinh phí và lịch sử có thể chứa thông tin riêng; cần backup DB/Storage riêng.
- npm registry không truy cập được trong môi trường lập trình. Bản dùng Node crypto cho VAPID không payload và không thêm dependency bên ngoài; chữ ký đã kiểm thử nhưng chưa xác nhận nhà cung cấp push thật.
