# KIỂM THỬ MCMS v9.0
- Node: 45/45 đạt (33 kiểm thử cũ + 12 mới), bao gồm build, bảo mật API, báo cáo, kiểm tra SQL tĩnh, mô phỏng refresh đồng thời, mạng lỗi, refresh tab khác, phản hồi cũ sau logout, fallback RPC, 403 tạm thời, thu hồi phiên, xung đột đọc–ghi, giữ form và tín hiệu đồng bộ mới.
- Build local với cấu hình public giả lập: thành công.
- Kiểm tra cú pháp JS: thực hiện với node --check; SQL được rà soát tĩnh.
- Browser: không chạy được Playwright do môi trường không có executable Chromium thực sự (/usr/lib/chromium/chromium thiếu). Không tuyên bố kiểm thử browser v9 thành công.
- Chưa kết nối Supabase/Vercel production của CLB, chưa chạy migration thực tế hoặc đo tốc độ với dữ liệu thật. Cần kiểm tra theo hướng dẫn sau triển khai.
