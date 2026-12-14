# MCMS VIP PRO v8.0 — SMART OPERATIONS

Bản nâng cấp trên v7.0, giữ Supabase, Vercel, tài khoản và dữ liệu cũ. Bổ sung gửi PDF/DOCX/TXT nhỏ trong chat, tìm kiếm và ghim cá nhân, thông báo Web Push cho chat, nghiệm thu nhiệm vụ, thống kê chất lượng, cảnh báo trùng lịch, lịch cá nhân, danh mục liên kết Drive, tùy chỉnh Dashboard và giao diện sáng/tối theo thiết bị, xuất báo cáo DOCX theo mẫu CLB (không dùng AI).

Thực hiện `HUONG-DAN-NANG-CAP.md` theo thứ tự: sao lưu → SQL 14 → SQL 15 → cập nhật mã nguồn → deploy → nghiệm thu. Không thêm API key, không đổi VAPID. Không đưa `.env`, secret, dữ liệu sao lưu hay `dist/` lên GitHub.

Kiểm thử: `npm test`; build `npm install && npm run build`. `tests/v8_mock.py` dùng Chromium/Playwright với API giả lập và module báo cáo nạp từ mã nguồn đã build. Xem `KIEM-THU.md` về phạm vi, giới hạn và những việc chưa nghiệm thu.
