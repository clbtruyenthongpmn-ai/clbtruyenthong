# MCMS VIP PRO v7.0 — DIGITAL WORKSPACE

Nâng cấp từ MCMS v6.0: Dashboard ưu tiên nhiệm vụ/lịch/chat, kinh phí cuối; lịch 24 giờ Ngày/Tuần/Tháng; giao việc nhiều người không bắt buộc lịch; chat văn bản trả lời/thu hồi, đọc và presence; liên kết Google Drive (không lưu tệp); quét QR cá nhân tại bàn; quản lý phiên MCMS 18 giờ. Giữ báo cáo thường, không có báo cáo AI.

Triển khai theo `HUONG-DAN-NANG-CAP.md`. Supabase chạy SQL 12 rồi SQL 13; Vercel `npm install` → `npm run build`, output `dist`. Không có biến môi trường mới. Không commit secret. `npm test` chạy kiểm thử tự động; `tests/v7_mock.py` là kiểm thử trình duyệt hiện hành với API mô phỏng. Các script mock v5/v6 được lưu để tham chiếu lịch sử, không phải test v7.

Không chạy migration trên Production trước khi sao lưu và nghiệm thu. Xem `KIEM-THU.md` về giới hạn.
