# MCMS VIP PRO v4.0
Ứng dụng quản lý CLB Truyền thông Đoàn phường Mỹ Ngãi. Nâng cấp từ v3.0, giữ nguyên kiến trúc JSONB, Auth, QR, Realtime, Cron và PWA hiện có.

**Đọc `HUONG-DAN-NANG-CAP.md` trước.** Với project v3 đang chạy, chỉ chạy migration `supabase/05-UPGRADE-VIP-PRO.sql`, rồi `06-KIEM-TRA-VIP-PRO.sql`. Không chạy lại SQL setup/v3 trên database đang sử dụng.

Build: `npm run build` (Node >=20). Vercel Framework Other, Root `./`, Output `dist`. Giữ hai biến `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`. Bổ sung biến **server-only** `SUPABASE_SECRET_KEY` để bật xác thực lại mật khẩu khi xóa kinh phí. Không commit khóa bí mật, dữ liệu thật, `dist/` hay bản sao lưu. Không đưa khóa bí mật vào frontend.

`npm test`: build, kiểm thử Vercel Function mô phỏng, kiểm tra tĩnh SQL. `tests/v4_mock.py`: kiểm thử Chromium với API giả lập. Đây không phải kết quả kiểm thử Supabase hoặc Vercel thật. Xem `KIEM-THU.md`.
