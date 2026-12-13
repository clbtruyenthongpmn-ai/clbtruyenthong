# MCMS ONLINE v2.0 — Hướng dẫn triển khai chi tiết
CLB Truyền thông Đoàn phường Mỹ Ngãi | Phiên bản 2.0

## 0. Kiến trúc và phạm vi
Ứng dụng HTML/CSS/JavaScript được nâng cấp từ MCMS Demo v1.0; Node.js chỉ dùng để đóng gói cấu hình công khai và logo khi build. Vercel phục vụ tệp tĩnh trong `dist/`; trình duyệt dùng HTTPS gọi Supabase Auth và các RPC PostgreSQL. Supabase là nguồn dữ liệu chung. Không có khóa bí mật hoặc mật khẩu mẫu trong bản online. `DEMO-OFFLINE.html` chỉ chạy thử riêng, không đồng bộ.

Hai vai trò có đăng nhập: `admin` (toàn quyền nghiệp vụ, tài chính, sao lưu, cấu hình) và `leader` (nhân sự, thiết bị, hoạt động, sản phẩm, khen thưởng, thông báo, không tài chính/sao lưu/cấu hình/báo cáo). Khách không cần tài khoản; xem nội dung công khai, đăng ký thành viên và hoạt động. Không có quyền tự cấp vai trò. Tạo và thu hồi tài khoản bằng Supabase Dashboard/SQL Editor.

Đây là bản triển khai ban đầu cho CLB quy mô nhỏ, chưa phải hệ thống đã được kiểm toán bảo mật. Lưu JSONB tập trung và ảnh WebP/base64 trong database (không phải 44 bảng chuẩn hóa/Storage như đặc tả mở rộng); giới hạn trạng thái 8 MB theo kiểm tra SQL. Đọc/ghi toàn trạng thái nghiệp vụ, khóa hàng và kiểm tra revision nhằm tránh mất cập nhật; nhấn Làm mới để nhận dữ liệu mới, không Realtime push. Khi quy mô tăng cần chuyển sang bảng quan hệ, Storage riêng tư, phân quyền chi tiết, audit độc lập và phân trang. Chưa có tự động sao lưu, PWA, CAPTCHA, MFA trong app, QR điểm danh, khóa sổ hoặc quản lý tài khoản trong UI. Giới hạn gửi công khai theo số hồ sơ không thay thế CAPTCHA/WAF. Dữ liệu cá nhân thật chỉ đưa vào sau kiểm thử và quyết định bảo vệ dữ liệu của đơn vị. Link sản phẩm công khai/ghi chú công khai phải được rà soát thủ công.

## 1. Tải và giải nén
1. Tải ZIP, nhấn chuột phải > Extract All (Giải nén tất cả).
2. Mở thư mục chứa `package.json`, `vercel.json`, `build.mjs`, `src`, `branding`, `supabase`.
3. Mở `DEMO-OFFLINE.html` bằng Chrome hoặc Edge nếu muốn trải nghiệm trước. Không tải dữ liệu thật vào bản demo.
4. Đăng ký hoặc đăng nhập tại https://supabase.com/dashboard, https://github.com và https://vercel.com.

## 2. Tạo project Supabase
1. Vào Dashboard Supabase > New project. Tạo/chọn Organization nếu được yêu cầu.
2. Tên project ví dụ `mcms-my-ngai`. Đặt database password mạnh, lưu ở trình quản lý mật khẩu; không dùng nó để đăng nhập app.
3. Chọn khu vực gần người dùng (ví dụ Singapore nếu có). Chọn gói phù hợp dung lượng và quy định của đơn vị. Nhấn Create new project.
4. Vào project vừa tạo. Mở **Connect** ở thanh trên; xem Project URL và Publishable key. Cũng có thể vào Project Settings > API Keys để lấy publishable key; URL có thể nằm ở Settings > Data API. Tên menu có thể thay đổi.
5. Project URL có dạng `https://<project-ref>.supabase.co`. Không lấy URL dashboard, database connection string hoặc đường dẫn chứa `/rest/v1`.
6. Publishable key thường bắt đầu `sb_publishable_`; nếu dùng legacy key thì chọn `anon public` (JWT thường bắt đầu `eyJ`). Không dùng `service_role`, `sb_secret_`, password database hoặc personal access token.
7. Vào Data API / API settings bảo đảm Data API được bật và schema `public` được expose. Bản app chỉ cấp quyền truy cập các RPC cần thiết, không cấp quyền trực tiếp vào hai bảng dữ liệu.

## 3. Khởi tạo database
1. Vào SQL Editor > New query.
2. Mở `supabase/01-SETUP.sql` bằng Notepad, VS Code hoặc trình sửa văn bản (UTF-8). Ctrl+A, Ctrl+C; dán toàn bộ vào SQL Editor.
3. Nhấn Run. Nếu báo lỗi, dừng và đọc nguyên văn lỗi; không tự dùng DROP TABLE. Tệp chạy trong transaction, lỗi sẽ rollback. Có thể chạy lại đúng phiên bản: CREATE IF NOT EXISTS và INSERT ON CONFLICT DO NOTHING giữ dữ liệu hiện có.
4. Vào Table Editor: hai bảng `mcms_state`, `mcms_roles`. `mcms_state` có hàng id=1, revision=0, dữ liệu nghiệp vụ trống, số dư 0. Không nhập trực tiếp vào cột JSON.
5. RLS bật trên hai bảng; anon/authenticated không có quyền truy cập thô. `mcms_read` trả dữ liệu theo role; `mcms_write` kiểm tra role và revision; `mcms_public_submit` chỉ tiếp nhận đăng ký được phép.
6. Nếu Supabase yêu cầu refresh schema cache vì RPC mới, chạy `NOTIFY pgrst, 'reload schema';` trong SQL Editor rồi thử lại.

## 4. Tạo tài khoản thật
1. Authentication > Providers / Sign In: bật Email; tắt Allow new users to sign up nếu chỉ muốn lãnh đạo có tài khoản. Biểu mẫu đăng ký thành viên MCMS không dùng Auth signup nên vẫn hoạt động.
2. Authentication > Users > Add user / Create new user (không phải Invite nếu chưa cấu hình gửi mail). Nhập email thật của quản trị viên và mật khẩu riêng mạnh (khuyến nghị ít nhất 12 ký tự). Auto Confirm User nếu đây là tài khoản được quản trị viên xác minh và tạo trực tiếp. Nhấn Create user.
3. Tạo thêm tài khoản lãnh đạo tương tự, mỗi người một email/mật khẩu. Không dùng chung mật khẩu.
4. Mở `supabase/02-CAP-QUYEN.sql`. Trong câu lệnh cấp admin, thay `THAY_EMAIL_ADMIN@example.com` bằng đúng email đã tạo. Trong câu cấp leader, thay `THAY_EMAIL_LANH_DAO@example.com` bằng email lãnh đạo. Có thể chạy riêng mỗi lệnh.
5. Ví dụ:
```sql
insert into public.mcms_roles(user_id,role)
select id,'admin' from auth.users where lower(email)=lower('email-admin-cua-ban@example.com')
on conflict(user_id) do update set role=excluded.role;
```
6. Chạy câu SELECT cuối của tệp. Xác minh email xuất hiện cùng vai trò `admin` hoặc `leader`. Nếu INSERT 0 rows thì email chưa tồn tại/không trùng.
7. Chạy `supabase/03-KIEM-TRA.sql` để kiểm tra dữ liệu khởi tạo, RLS và quyền khách. Ba cột quyền thô phải false, role guest phải có 0 hồ sơ thành viên và tài chính.
8. Thu hồi quyền: xóa đúng dòng trong `mcms_roles` bằng câu lệnh cuối của 02-CAP-QUYEN.sql (bỏ dấu --, đổi email); có thể khóa/xóa user trong Auth Dashboard theo quy trình đơn vị. Sau khi thu hồi, các RPC mới không trả dữ liệu nội bộ.

## 5. Đưa mã nguồn lên GitHub (không cần Git CLI)
1. Truy cập https://github.com/new. Repository name `mcms-my-ngai`; chọn Private để hạn chế truy cập mã nguồn. Create repository.
2. Nếu repo trống, chọn uploading an existing file. Nếu repo có README, Add file > Upload files.
3. Trong thư mục giải nén, chọn toàn bộ tệp và thư mục dự án (không kéo cả thư mục cha bọc ngoài). Kéo vào trang upload. GitHub phải hiển thị `package.json`, `vercel.json`, `build.mjs`, `src/`, `branding/` ở cấp gốc. Không bắt buộc upload `DEMO-OFFLINE.html`, tài liệu, `tests/` nhưng có thể giữ để tham chiếu. Không upload `dist`, `.env`, file backup hoặc dữ liệu cá nhân.
4. Commit changes. Không sửa Project URL hoặc key trực tiếp vào mã nguồn.

Phương án Git CLI (tùy chọn; cài Git for Windows):
```powershell
cd "DUONG_DAN_THU_MUC_GIAI_NEN"
git init
git add .
git commit -m "MCMS Online v2.0"
git branch -M main
git remote add origin https://github.com/TEN_TAI_KHOAN/mcms-my-ngai.git
git push -u origin main
```
Tạo repository trống trước khi push. Nếu Git yêu cầu tên/email, cấu hình `git config user.name "Tên"` và `git config user.email "email"` trong repo.

## 6. Deploy lên Vercel
1. Đăng nhập https://vercel.com bằng GitHub hoặc liên kết GitHub trong Vercel. Add New > Project.
2. Import repository `mcms-my-ngai`. Cho phép Vercel truy cập repo private nếu chưa thấy.
3. Framework Preset: Other (không chọn Next.js). Root Directory: thư mục chứa `package.json` và `vercel.json`, thường `./`.
4. Build Command: `npm run build`; Output Directory: `dist`. `vercel.json` đã khai báo các giá trị này, không cần ghi đè nếu Vercel tự nhận. Install Command để mặc định. Node.js: phiên bản LTS được Vercel hỗ trợ (mã nguồn yêu cầu >=20).
5. Mở Environment Variables (trang import hoặc Settings > Environment Variables sau này). Thêm đúng hai dòng, không có dấu nháy:
```
SUPABASE_URL                https://PROJECT_REF.supabase.co
SUPABASE_PUBLISHABLE_KEY    sb_publishable_...
```
Chọn Production; nếu cần Preview/Development thì nên kết nối project Supabase thử nghiệm riêng, tránh ghi nhầm dữ liệu thật. Chỉ có hai biến công khai. Không tạo SERVICE_ROLE_KEY.
6. Nhấn Deploy. Mở Build Logs; kỳ vọng `Built dist/index.html; mode: online configured`.
7. Mở Visit hoặc tên miền Vercel được cấp, ví dụ `https://mcms-my-ngai-xxxx.vercel.app` (đây chỉ là ví dụ). Mặc định vào trang giới thiệu công khai.
8. Nếu thêm hoặc sửa biến sau deploy: Settings > Environment Variables > Save > Deployments > Redeploy. Biến được nhúng lúc build, deploy cũ không đổi.
9. Trong Supabase Authentication > URL Configuration, đặt Site URL là URL Vercel chính thức. Thêm Redirect URLs phù hợp nếu triển khai email reset/invite sau này. App hiện dùng đăng nhập email/password trực tiếp, không có luồng email reset riêng; quản trị viên có thể xử lý reset trong Supabase.

## 7. Chạy thử trên Windows trước khi deploy (không bắt buộc)
Cài Node.js LTS từ https://nodejs.org nếu chưa có. Mở PowerShell trong thư mục dự án:
```powershell
$env:SUPABASE_URL="https://PROJECT_REF.supabase.co"
$env:SUPABASE_PUBLISHABLE_KEY="sb_publishable_..."
npm run build
python -m http.server 8000 --directory dist
```
Mở http://localhost:8000. Nếu chưa có Python, có thể dùng web server tĩnh khác hoặc bỏ qua bước này. Dùng project thử nghiệm riêng. Ctrl+C để dừng server. Chạy `npm test` để kiểm tra build; chú ý test build lại dist với cấu hình giả, phải chạy `npm run build` lại bằng biến đúng trước khi phục vụ.

## 8. Nghiệm thu và nhập dữ liệu
1. Mở website bằng cửa sổ ẩn danh: phải chỉ thấy Giới thiệu, Hoạt động công khai, Sản phẩm đã duyệt, Khen thưởng công khai, Thông báo, Bản đồ. Không thấy nhân sự, tài chính hoặc thông tin riêng tư.
2. Đăng nhập admin bằng email/mật khẩu tạo ở bước 4. Không có tài khoản mặc định. Tạo các ban chuyên môn trong Ban chuyên môn; nhập 1 thành viên giả, 1 thiết bị giả, 1 hoạt động tương lai, 1 sản phẩm, 1 khoản thu thử (duyệt) và 1 khoản chi thử. Kiểm tra số dư. Tránh sử dụng số liệu thật khi thử.
3. Tạo sự kiện công khai, mở ẩn danh đăng ký bằng thông tin giả. Trong admin nhấn Làm mới > Đăng ký / điểm danh > xét duyệt; kiểm tra giới hạn số lượng.
4. Đăng nhập tài khoản leader ở trình duyệt khác. Không thấy Kinh phí, Báo cáo, Sao lưu, Nhật ký, Cài đặt. Tạo/sửa nghiệp vụ; admin nhấn Làm mới sẽ thấy. Hai tab cùng tải dữ liệu rồi cùng sửa: một thay đổi thành công; tab cũ bị cảnh báo xung đột, cần tải lại. Không ghi đè âm thầm.
5. Thử nhập chi vượt tồn, mượn vượt số lượng, sửa phiếu đã duyệt, đăng ký trùng. Kiểm tra SQL thật phản hồi lỗi phù hợp; không chỉ kiểm tra giao diện.
6. Vào Báo cáo > chọn khoảng thời gian > xuất XLSX, DOCX, CSV. PDF: chọn In / PDF > Save as PDF. Kiểm tra font và số liệu. Mở trên điện thoại và iPad, thử chụp ảnh/tải ảnh.
7. Sao lưu JSON trước khi thử phục hồi, chỉ dùng project thử nghiệm. Bản sao lưu không chứa tài khoản Auth; không mã hóa và không phải backup PostgreSQL toàn phần. Lịch sử audit hiện tại giữ lại khi restore, không nhập nhật ký từ file. Bảo vệ bản sao lưu và không chia sẻ công khai.
8. Dữ liệu demo không tự đưa lên database. Có thể nhập bản backup JSON cũ qua Sao lưu & phục hồi (admin) nếu đúng cấu trúc, giới hạn 8 MB và qua kiểm tra DB. **Không khuyến nghị nhập toàn bộ demo vào project thật.** Tạo project thử nghiệm riêng hoặc nhập dữ liệu chính thức từ đầu.
9. Sau nghiệm thu, khởi tạo project production trống, cấp quyền từng người, kiểm tra chính sách công khai, thiết lập quy trình sao lưu và phân quyền. Không lưu thông tin thật cho tới khi xác minh quyền trực tiếp trên Supabase.

## 9. Vận hành
- Admin tạo ban, thành viên, thiết bị, hoạt động; người dùng khách đăng ký trực tuyến. Admin/leader duyệt hồ sơ và hoạt động, phân công nhiệm vụ, sản phẩm, khen thưởng. Admin xử lý tài chính và báo cáo. Nhấn Làm mới để nhận cập nhật.
- Mỗi lần lưu có thông báo xác nhận đồng bộ. Nếu lỗi, ứng dụng hoàn tác về dữ liệu đã tải; nhấn Làm mới trước khi nhập lại. Sau lỗi mạng có thể server đã ghi thành công, kiểm tra trước khi tạo lần nữa.
- Chỉnh số dư đầu kỳ chỉ khi đối chiếu đúng kỳ mở sổ. Không dùng số dư mở sổ để che sai sót. Dùng đảo giao dịch đã duyệt theo quy trình của CLB. Bản này chưa có khóa sổ.
- Sao lưu thường xuyên, lưu nơi mã hóa. Tệp JSON có CRC32 chỉ phát hiện lỗi vô ý, không chống giả mạo. Sao lưu cơ sở dữ liệu chính thức theo công cụ Supabase/gói dịch vụ.
- Đổi mật khẩu bằng nút Đổi mật khẩu, có thể bị yêu cầu xác thực lại tùy cấu hình Auth. Quên mật khẩu: liên hệ admin Supabase. Đăng xuất sau khi dùng máy chung.

## 10. Xử lý lỗi thường gặp
| Biểu hiện | Cách khắc phục |
|---|---|
| Chưa thiết lập SUPABASE_URL... | Thêm đúng biến trong Vercel và Redeploy. Kiểm tra build log. |
| Invalid API key / 401 | Đối chiếu URL và publishable key cùng project. Không dùng secret key. |
| Failed to fetch | Kiểm tra mạng, project hoạt động, URL, Data API và HTTPS. |
| PGRST202 / function not found | Chạy toàn bộ 01-SETUP.sql, kiểm tra schema public và refresh schema cache. |
| Invalid login credentials | Kiểm tra email/mật khẩu, trạng thái xác nhận trong Authentication > Users. |
| Tài khoản chưa được cấp quyền | Chạy 02-CAP-QUYEN.sql, kiểm tra đúng email. |
| relation already exists | Chỉ chạy SQL đi kèm đúng phiên bản; nếu có bảng trùng cấu trúc từ dự án khác, dùng project mới. Không DROP dữ liệu. |
| MCMS_CONFLICT | Nhấn Làm mới; kiểm tra dữ liệu mới và thao tác lại. |
| Dữ liệu vượt 8 MB | Giảm số ảnh và dung lượng; sao lưu. Cần nâng cấp Storage và cấu trúc DB nếu tăng quy mô. |
| Không thấy dữ liệu trên máy khác | Kiểm tra cùng URL Vercel và Supabase; nhấn Làm mới. Demo offline không đồng bộ. |
| 404 trang chủ | Root Directory đúng, buildCommand npm run build, Output Directory dist; redeploy. |
| Không mở được YouTube/Drive | Kiểm tra quyền chia sẻ và cho phép nhúng từ dịch vụ nguồn. |

## 11. Cập nhật phiên bản
Sửa file nguồn trong `src/`, commit lên nhánh main. Vercel tự build khi GitHub được liên kết. Sao lưu trước khi thay đổi SQL; thử trên project staging riêng. Không sửa tệp `dist/index.html` như mã nguồn chính vì nó được build lại. Tách dữ liệu production và preview.

## 12. Tài liệu chính thức
- Supabase dashboard: https://supabase.com/dashboard
- Project URL/API keys: https://supabase.com/docs/guides/getting-started/api-keys
- Auth users: https://supabase.com/docs/guides/auth/users
- Bảo mật production: https://supabase.com/docs/guides/security/production-checklist
- Vercel deploy: https://vercel.com/docs/deployments
- Vercel biến môi trường: https://vercel.com/docs/environment-variables
- GitHub: https://github.com/new
