# MCMS Online v2.0
App web quản lý CLB Truyền thông Đoàn phường Mỹ Ngãi. Dùng logo gốc. Deploy Vercel + Supabase Auth/PostgreSQL RPC.

**Bắt đầu tại [HUONG-DAN-TRIEN-KHAI.md](HUONG-DAN-TRIEN-KHAI.md)**. SQL: `supabase/01-SETUP.sql`, `02-CAP-QUYEN.sql`, `03-KIEM-TRA.sql`. Không có tài khoản mặc định. Bản online khởi tạo dữ liệu trống; bản demo độc lập `DEMO-OFFLINE.html`.

Build: `npm run build`; Vercel preset Other, output `dist`; biến môi trường `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`. Không dùng secret/service role. `dist/` sinh ra khi build, không commit. Không dùng thư mục `src/` trực tiếp để deploy.

Đọc [KIEM-THU.md](KIEM-THU.md) và giới hạn kỹ thuật trong hướng dẫn trước khi nhập dữ liệu thật.
