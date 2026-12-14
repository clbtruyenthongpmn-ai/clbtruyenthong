# Kết quả kiểm thử MCMS VIP PRO v6.0

- Node.js 22: 24/24 bài test tự động đạt, gồm 20 test kế thừa và 4 test mới (kiểm tra thời hạn phiên, cấu trúc/điều kiện SQL chat, nhiệm vụ/camera/AI, API AI trả 410).
- Build cục bộ có cấu hình công khai mô phỏng: đạt. Kiểm tra cú pháp JS nội tuyến: đạt.
- Chromium với API mô phỏng: 7 luồng đạt: đăng nhập; mô phỏng khởi động lại và khôi phục phiên (bộ nhớ localStorage mô phỏng); gửi chat nhóm và escape HTML; gửi chat riêng đúng người nhận; nhiệm vụ độc lập và bỏ AI; nhận mã bằng detector/camera mô phỏng và dừng luồng camera; hết 18 giờ tự đăng xuất và xóa phiên. Không có lỗi JS trong test này.

## Chưa nghiệm thu
- Chưa chạy SQL 10/11 trên PostgreSQL/Supabase thật. Kiểm thử SQL chỉ là kiểm tra tĩnh; cần kiểm thử quyền riêng tư A/B/C, tài khoản bị khóa/MFA và thời hạn phiên bằng cơ sở dữ liệu thật.
- Môi trường chặn URL thử nghiệm, nên Chromium dùng set_content và localStorage giả lập; chưa kiểm thử đóng/mở PWA hoặc lưu phiên thật trên nhiều thiết bị.
- DNS môi trường không tải được jsQR từ npm. Dependency được khai báo, Vercel phải cài đặt thành công. Chưa kiểm thử giải mã QR thật bằng camera, Safari/iOS, Android; kiểm thử camera dùng luồng canvas và detector giả. Có phương án quét bằng camera mặc định hoặc dán mã.
- Chưa deploy trên Vercel thật, chưa kiểm tra Web Push, Auth Admin, Storage hay Realtime thật. Chat tự tải khoảng 5 giây khi đang mở, không phải WebSocket; chưa có push chat, tệp đính kèm, read receipts hoặc mã hóa đầu cuối.
- Dữ liệu chat nằm riêng ngoài sao lưu JSON nghiệp vụ; phải sao lưu database nếu muốn giữ lịch sử chat.
- Phiên lưu token trong localStorage để duy trì đăng nhập, không lưu mật khẩu; giới hạn truy cập RPC 18 giờ được thiết kế ở DB. Không dùng trên máy công cộng. Không thể đảm bảo token bị xóa khỏi máy đang đóng nếu không mở lại.

Xem hướng dẫn nghiệm thu tại HUONG-DAN-NANG-CAP.md.
