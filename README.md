# MCMS VIP PRO v6.0
Bản nâng cấp từ v5.0: chat nhóm CLB và riêng 1:1, phiên 18 giờ, nhiệm vụ độc lập, quét QR qua camera, loại bỏ báo cáo AI.

Đọc HUONG-DAN-NANG-CAP.md. Chạy SQL 10 và 11 sau khi sao lưu, sau đó cập nhật GitHub/Vercel. Không tạo lại database.

Build: `npm install` rồi `npm run build`. Trên Vercel cần 3 biến Supabase cũ và các biến VAPID nếu sử dụng Web Push. Không cần khóa AI. `npm test` chạy kiểm thử Node. `tests/v6_mock.py` dùng Playwright/Chromium và API mô phỏng. Kết quả và giới hạn tại KIEM-THU.md.
