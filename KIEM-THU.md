# KIỂM THỬ MCMS VIP PRO v10.0
- 59/59 bài kiểm thử Node đạt gồm 45 bài hồi quy và 14 bài mới.
- Kiểm thử logic ngày kết thúc, giữ ngày chỉnh riêng, giới hạn thời gian và trạng thái đăng ký; quyền duyệt leader, ngăn duyệt lịch tương lai/hủy/trùng; tích hợp mã JS toàn bộ adapter qua VM giả lập DOM; rà soát SQL khóa trạng thái, QR, phân quyền, cron, read fingerprint và email trùng.
- Build với URL/key giả lập thành công; kiểm tra cú pháp JS build thành công.
- SQL 18/19/20 được rà soát tĩnh; chưa thực thi trên PostgreSQL/Supabase thực tế. SQL 20 là kiểm tra chỉ đọc sau triển khai. Cron cần xác minh lịch sử job thực tế.
- Chưa chạy trình duyệt thật do môi trường thiếu executable Chromium; chưa deploy lên production, chưa đo latency thật. Mục tiêu chu kỳ thăm dò không phải cam kết tốc độ mạng.
