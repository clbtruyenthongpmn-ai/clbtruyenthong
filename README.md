# MCMS VIP PRO v5.0 — CLB Truyền thông Đoàn phường Mỹ Ngãi

Nâng cấp từ v4: quản trị tài khoản trực tiếp, liên kết hồ sơ, khóa quyền, đặt lại/khôi phục sổ kinh phí với xác thực Admin, tự sinh thông báo khi thay đổi lịch, TOTP, nhật ký bảo mật, ảnh Storage riêng, Web Push và AI tùy chọn. Giữ PWA, QR, Realtime và báo cáo định kỳ v3/v4.

- `supabase/07-UPGRADE-PRO-v5.sql`: migration duy nhất dành cho v4 đang hoạt động.
- `supabase/08-KIEM-TRA-v5.sql`: kiểm tra chỉ đọc.
- `supabase/09-TEST-LICH-ROLLBACK.sql`: test thật trên staging, rollback.
- `HUONG-DAN-NANG-CAP.md`: hướng dẫn từng bước.
- `KIEM-THU.md`: kết quả và giới hạn kiểm thử.

Build: `npm run build`. Test: `npm test`. Không cần phụ thuộc npm bên ngoài. Deploy GitHub/Vercel (Other, dist, npm run build). Chỉ nhúng SUPABASE_URL và SUPABASE_PUBLISHABLE_KEY vào HTML. SUPABASE_SECRET_KEY, VAPID_PRIVATE_KEY, CRON_SECRET, OPENAI_API_KEY chỉ ở máy chủ. Không commit .env thật.

Chưa triển khai trên project thật. Sao lưu và nghiệm thu staging trước khi dùng dữ liệu chính thức. Không chạy lại SQL 00–06 trên database v4/v5. Bản JSONB 8 MB vẫn giữ, ảnh mới chuyển Storage riêng.
