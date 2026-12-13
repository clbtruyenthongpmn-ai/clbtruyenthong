# Kiểm thử MCMS 3.0
## Đã thực hiện
- Node build: thiếu cấu hình local, build cấu hình công khai, từ chối secret/URL sai (3 tests pass).
- JavaScript syntax: bundle ứng dụng, QR library, service worker.
- Chromium với API mô phỏng: đăng ký công khai, Admin đăng nhập, thêm thành viên, xung đột rollback, render các module, xuất Excel, viewport 390px, leader view, không JS exception.
- Chromium với API mô phỏng v3: cấp QR và tạo SVG, xem kho báo cáo/xuất Excel, chọn quý, công cụ SQL scope, manager giao nhiệm vụ, member đăng ký mượn, xác nhận QR, viewport 390px, không JS exception.
- OpenCV giải mã SVG QR sau khi render PNG: đọc được token thử nghiệm chính xác.
- Hạn chế môi trường: Chromium chặn truy cập localhost, nên test bằng set_content với JS fetch/sessionStorage mô phỏng. Không xác nhận PWA install, service worker hoặc Realtime kết nối thật.
## Chưa thực hiện (bắt buộc trước vận hành)
- Chạy migration trên PostgreSQL/Supabase thật, RLS/RPC chống truy cập ngoài phạm vi, QR token hết hạn/sai tài khoản/trùng/quá số lượng, concurrent writes, Cron, Realtime, cài PWA thực tế.
- Kiểm thử iPhone/iPad thật, Web Notification với permission thật, kiểm thử xâm nhập và dung lượng tải lớn.
- Chưa triển khai trên Vercel của người dùng. Không có truy cập vào tài khoản Supabase/Vercel.
