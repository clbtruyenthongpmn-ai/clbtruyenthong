# MCMS Online 3.0
Bản nâng cấp từ MCMS Online 2.0, giữ giao diện, logo, schema nghiệp vụ JSONB. Xem HUONG-DAN-NANG-CAP.md.

Build: `npm run build` (Node >=20), biến `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY`. Deploy Vercel preset Other, output dist. Không commit khóa bí mật, bản sao dữ liệu hoặc dist. Migration `supabase/01-UPGRADE-v3.sql` chạy trước frontend mới. Cron là bước riêng `02-CRON.sql`.

`npm test` kiểm tra build. `tests/legacy_mock.py` và `tests/v3_mock.py` kiểm tra UI bằng Python Playwright và Chromium với API mô phỏng; chạy build trước với URL/key mẫu `https://mcms-test.supabase.co` và `sb_publishable_test`. Không thay thế kiểm thử SQL thật.
