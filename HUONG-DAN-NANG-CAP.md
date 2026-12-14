# MCMS VIP PRO v5.0 — Hướng dẫn nâng cấp từ v4.0

## 1. Điều kiện và phạm vi

Bản nâng cấp giữ nguyên dữ liệu JSONB, Auth, các tài khoản và quyền v4, QR, báo cáo Cron Supabase, Realtime, PWA. Không xóa các giao dịch hoặc bảng hiện có khi cài đặt. **Chưa kiểm thử trên Supabase/Vercel thật**; nên tạo project kiểm thử với dữ liệu giả, nghiệm thu trước khi nâng cấp hệ thống chính thức. Chỉ dùng file 07/08 cho database v4 đã hoạt động. Không chạy lại bộ SQL 00–06 hoặc dùng SQL cài mới trên database chính thức.

## 2. Sao lưu trước nâng cấp

1. Admin vào MCMS v4 → Hệ thống → Sao lưu & phục hồi → Tải bản sao JSON. Lưu ngoài GitHub.
2. Nếu có thể, tạo backup PostgreSQL và Storage, ghi lại cấu hình Auth/roles, Cron, Vercel env. JSON nghiệp vụ không bao gồm tài khoản Auth, quyền, lịch sử đầy đủ.
3. Tạm dừng nhập liệu và ghi nhận số lượng thành viên, thiết bị, giao dịch, hoạt động; ghi lại số dư quỹ và tài khoản Admin đang hoạt động.
4. Trên Supabase SQL Editor, kiểm tra `select to_regclass('auth.mfa_factors'), to_regclass('storage.buckets'), to_regprocedure('public.mcms_v4_finance(bigint,text,jsonb,text)');`. Cả 3 phải khác NULL.

## 3. SQL migration

- Mở `supabase/07-UPGRADE-PRO-v5.sql` bằng VS Code/Notepad. Ctrl+A/C, dán vào New query. Kiểm tra đầu file có `begin;`, cuối file có `commit;`. Không bôi đen một phần rồi Run. Cảnh báo destructive có thể xuất hiện vì thay trigger; kiểm tra đúng file và đã backup trước khi xác nhận. Nếu lỗi, dừng lại, không chạy SQL cài mới.
- Chạy `08-KIEM-TRA-v5.sql` (chỉ đọc). Kiểm tra số lượng dữ liệu giữ nguyên, 3 bảng v5 có RLS = true, trigger `mcms_v5_schedule_notice` có tgenabled = O, bucket private = false ở cột public. Các cột `must_false` phải false, `must_true` phải true.
- `09-TEST-LICH-ROLLBACK.sql`: **chỉ chạy trên project thử nghiệm** để kiểm thử thật trigger tạo lịch, sửa địa điểm, không sinh trùng khi không thay đổi, hủy lịch. Khối lệnh rollback toàn bộ. Không tự ý chạy test giả trên database chính thức.
- Cron tổng hợp báo cáo v3 và Realtime `mcms_signal` giữ nguyên. Không thêm bảng chứa hồ sơ hay tài chính vào publication.

## 4. GitHub và Vercel

Giữ repository và project hiện tại. Giải nén ZIP, tải các tệp/thư mục bên trong lên đúng gốc GitHub, bao gồm `api/`, `lib/`, `src/`, `public/`, `branding/`, `scripts/`, `build.mjs`, `package.json`, `package-lock.json`, `vercel.json`. Không upload nguyên ZIP hoặc dist, .env thật, backup. Commit main.

Vercel → Settings → Environment Variables, Production:

| Key | Type | Yêu cầu |
|---|---|---|
| SUPABASE_URL | Config | Giữ nguyên URL đúng project |
| SUPABASE_PUBLISHABLE_KEY | Config | Giữ nguyên khóa công khai |
| SUPABASE_SECRET_KEY | Secret | Bắt buộc cho tạo tài khoản, xóa/khôi phục kinh phí và ảnh Storage |

Secret chỉ lấy ở Supabase Project Settings → API Keys → Secret keys. Không gửi qua ChatGPT, không đưa vào JS/HTML/GitHub. Có thể dùng khóa service_role cũ nếu project chưa có secret key mới. Không dùng làm publishable key. Bản build chỉ nhúng URL và khóa công khai.

Framework Other; Root ./ nếu package.json ở gốc; Build `npm run build`; Output `dist`; Install mặc định. Kiểm tra Vercel Deployments, Production, Build Logs có `mcms-my-ngai@5.0.0` và `Built dist/index.html; mode: online configured`. Sau khi đổi biến môi trường phải redeploy. Mở đúng domain Production, Ctrl+F5 hoặc cửa sổ ẩn danh. Nếu PWA vẫn cũ, đóng mọi cửa sổ PWA và mở lại, có thể gỡ/cài lại nếu cần. Không xóa database.

## 5. Tạo và quản lý tài khoản ngay trên ứng dụng

Admin → Hệ thống → Cài đặt → Quản trị tài khoản trực tiếp. Nhấn Tạo tài khoản. Nhập email, mật khẩu ban đầu (12–128 ký tự), vai trò. Nếu email giống hồ sơ đang hoạt động, hệ thống gợi ý tự chọn hồ sơ duy nhất. Nếu khác email, chọn thủ công đúng người. Member/manager bắt buộc liên kết hồ sơ; manager bắt buộc chọn ban đang hoạt động mà người đó thuộc về. Admin/leader có thể không gắn hồ sơ (muốn tự QR phải gắn). Không chọn hồ sơ đã liên kết người khác. Nhập mật khẩu Admin hiện tại để xác nhận. Máy chủ kiểm tra quyền Admin, xác thực mật khẩu, kiểm tra liên kết ở DB, tạo Auth và cấp quyền.

Tài khoản có sẵn: chọn Sửa quyền. Không tạo lại email đã tồn tại. Nếu tạo Auth thành công nhưng cấp quyền thất bại, hệ thống thông báo PARTIAL_CREATE: làm mới danh sách rồi chọn Sửa quyền, không tạo lại. Có thể khóa/mở khóa quyền MCMS (không xóa Auth hoặc nhân sự), đặt lại mật khẩu, xem nhật ký. Không tự khóa hoặc đổi quyền chính mình. Chỉ người sở hữu tài khoản nên nhận mật khẩu qua kênh an toàn; đổi mật khẩu ngay khi đăng nhập lần đầu. Đặt lại mật khẩu không phải bảo đảm hủy ngay JWT đã phát, dùng khóa quyền nếu cần chặn ngay dữ liệu. Khi khóa, tài khoản có thể vẫn xác thực Auth nhưng không đọc được dữ liệu nội bộ; chức năng công khai còn xem được. Việc tạo Auth và cấp quyền là hai thao tác dịch vụ, không phải một transaction duy nhất.

## 6. Lịch hoạt động → Thông báo (tự động)

Admin/Ban Chủ nhiệm vào Hoạt động → Lịch hoạt động → Thêm hoặc Sửa → Lưu. Trigger database tự tạo thông báo khi:
- Tạo hoạt động mới: `Lịch mới: ...`.
- Sửa thời gian, địa điểm, nội dung, số người, người phụ trách, trạng thái và các trường lịch: `Cập nhật lịch: ...`.
- Hủy hoặc xóa lịch: `Hủy lịch: ...` (xóa có thể bị chặn nếu dữ liệu liên quan còn tồn tại).

Thông báo chứa giờ/địa điểm/trạng thái trước và sau, thời gian cập nhật theo giờ Việt Nam. Không sao chép chi tiết ghi chú nội bộ hoặc thông tin tài chính. Tất cả tài khoản nội bộ có quyền hợp lệ nhận thông báo chưa đọc. Khách không thấy thông báo lịch tự động, kể cả khi lịch được công khai. Khi mở thông báo, nút Xem lịch hoạt động mở hoạt động nếu vẫn tồn tại. Ban Chủ nhiệm xem Ai chưa đọc. Không cần tạo thông báo thủ công. Không tạo trùng nếu chỉ lưu mà thông tin lịch không đổi. Realtime gửi tín hiệu thay đổi và tải lại dữ liệu có phân quyền; khi WebSocket không kết nối sẽ kiểm tra dự phòng, không làm mất biểu mẫu đang nhập.

## 7. Đặt lại và phục hồi kinh phí

Admin → Kinh phí → Khôi phục và bảo trì → Đặt lại sổ. Nhập lý do, `XAC NHAN`, mật khẩu Admin. **Toàn bộ thu, chi, phiếu đảo, tồn đầu kỳ về 0; giữ mã số phiếu đang chạy, không thay nhân sự/thiết bị/lịch.** Máy chủ tự lưu bản sao riêng gồm sổ kinh phí và tồn đầu kỳ trong cùng transaction, rồi ghi nhật ký. Bản sao sổ → Phục hồi: thay thế sổ bằng snapshot đã chọn, đồng thời sao lưu sổ hiện tại. Giao dịch đã xóa → Phục hồi: chỉ phiếu thông thường, kiểm tra trùng ID/mã, số dư theo ngày, hoạt động liên kết. Các báo cáo định kỳ lưu trước đó không bị ghi đè tự động; báo cáo trực tiếp lấy số liệu hiện tại. Nên xuất và đối chiếu báo cáo trước/sau.

## 8. TOTP và quản lý phiên

Tài khoản → Bảo mật (thanh trên) → Thiết lập TOTP. Bảo đảm Supabase Auth hỗ trợ TOTP enroll/verify. Dùng ứng dụng Authenticator quét QR, nhập mã 6 số, xác nhận. Sau khi xác minh factor, SQL yêu cầu JWT AAL2 đối với tài khoản có MFA verified. Tài khoản chưa đăng ký MFA vẫn đăng nhập bằng mật khẩu. Lần đăng nhập sau có bước mã TOTP. **Thử với tài khoản thành viên thử trước, sau đó mới bật trên Admin.** Không gửi ảnh QR hoặc khóa bí mật. Nếu mất thiết bị TOTP, liên hệ chủ project Supabase để xử lý factor bằng công cụ Auth quản trị chính thức; giữ tài khoản Admin dự phòng an toàn. MCMS chỉ hỗ trợ TOTP, chưa hỗ trợ factor điện thoại/WebAuthn. Đăng xuất tất cả thiết bị thu hồi refresh token; access JWT có thể còn hiệu lực tới hết hạn. Nhật ký ghi đăng nhập thành công qua MCMS và thao tác quản trị, không phải toàn bộ Auth logs.

## 9. Supabase Storage riêng

Migration tạo bucket `mcms-v5-private`, private, file size limit 700000 byte, MIME PNG/JPEG/WebP. Ảnh mới do Admin/Ban Chủ nhiệm tải lên được nén và lưu ở bucket; JSON lưu tham chiếu theo hash. Server chỉ cấp signed URL 5 phút cho đường dẫn ảnh có trong projection người dùng. Các URL đã phát còn có thể dùng tới khi hết hạn, không chia sẻ chúng. Không đổi bucket thành public hoặc tạo policy cho tất cả mọi người. Ảnh cũ nội tuyến vẫn hiển thị; không tự chuyển ảnh cũ, đơn đăng ký công khai vẫn dùng ảnh nén nội tuyến. Nếu upload lỗi, kiểm tra `SUPABASE_SECRET_KEY` và bucket; ứng dụng không giả báo lưu. File upload có thể còn tồn tại nếu nghiệp vụ ghi sau đó thất bại.

Sao lưu & phục hồi → Tải ZIP dữ liệu + ảnh: JSON và tệp ảnh đang được tham chiếu, tối đa 100 MB ảnh; không bao gồm toàn bộ lịch sử, Auth, ảnh không còn tham chiếu hoặc snapshot riêng. Để khôi phục trên project khác, tải lại các ảnh vào bucket giữ nguyên tên hash trước khi phục hồi JSON theo quy trình quản trị. JSON một mình không chứa bytes của ảnh Storage. Nên sao lưu toàn bucket và DB độc lập. Kiến trúc JSONB giới hạn 8 MB vẫn giữ; chưa chuyển toàn bộ sang bảng quan hệ.

## 10. Web Push tùy chọn (không bắt buộc để nhận thông báo trong app)

1. Cài Node.js trên máy tính nếu chưa có. Mở Terminal trong thư mục dự án, chạy `node scripts/generate-vapid.mjs`. Lưu kết quả tại nơi riêng, không đưa vào repository. Thay VAPID_SUBJECT thành mailto:email quản trị thật.
2. Vercel → Settings → Environment Variables → Add: `VAPID_PUBLIC_KEY` (Config), `VAPID_PRIVATE_KEY` (Secret), `VAPID_SUBJECT` (Config), `CRON_SECRET` (Secret). Lấy từ lần sinh khóa duy nhất. Giữ ổn định khóa qua các phiên bản; nếu đổi khóa, người dùng cần tắt/bật lại đăng ký Push.
3. Redeploy Production. `vercel.json` chứa lịch GET `/api/push` 01:00 UTC mỗi ngày (08:00 VN, có thể trễ theo gói). Nếu không dùng Push, có thể bỏ mục `crons` khỏi vercel.json để không gọi job không cấu hình. Kiểm tra giới hạn Cron của gói Vercel trước khi deploy. Hobby có giới hạn chạy hằng ngày; muốn nhắc nhiều lần trong ngày phải dùng gói/dịch vụ scheduler phù hợp. Cron Supabase báo cáo cũ độc lập.
4. Mỗi tài khoản vào Thông báo → Bật Web Push, đồng ý quyền trình duyệt. Trên iPhone/iPad cần hệ điều hành/trình duyệt hỗ trợ và cài PWA vào màn hình chính. Push gửi thông báo chung, không gửi tên người, tài chính, địa điểm lên màn hình khóa. Service worker có thể hiện khi đóng web nếu OS hỗ trợ. Khi lưu lịch/thông báo, ứng dụng quản lý yêu cầu gửi ngay 1 đợt tối đa 25 thiết bị; có nút Gửi nhắc ngay. Cron là dự phòng, có cơ chế lease một phút và chống gửi cùng trạng thái chưa đọc. Không cam kết tức thời/mọi thiết bị; browser/OS/nhà cung cấp push có thể trì hoãn hoặc từ chối. Với số thiết bị lớn cần scheduler thường xuyên hơn. Tắt Web Push để hủy đăng ký trên thiết bị; nên tắt trên máy dùng chung trước khi đăng xuất. Endpoint được giới hạn nhà cung cấp phổ biến, các endpoint khác có thể không hỗ trợ.
5. Kiểm thử thực tế trên Chrome/Edge/Android và iOS PWA trước khi vận hành. Chưa thử dịch vụ push thật trong môi trường lập trình. Thông báo trong app luôn hoạt động độc lập với cấu hình này.

## 11. Trợ lý AI tùy chọn

Tạo API key riêng tại OpenAI Platform, kiểm tra billing, model được phép sử dụng. Thêm `OPENAI_API_KEY` (Secret), `OPENAI_MODEL` (Config, tên model API thực tế) vào Vercel Production, Redeploy. Không dùng mật khẩu hoặc gói ChatGPT thay API key. Báo cáo → Trợ lý AI → Soạn báo cáo/Đánh giá hoạt động/Gợi ý tiêu chí khen thưởng → Chọn kỳ → Tạo dự thảo. Chỉ gửi số liệu tổng hợp (bao gồm thu/chi trong kỳ), không gửi hồ sơ cá nhân, tên cá nhân, chứng từ, nội dung liên kết. Dữ liệu tổng hợp vẫn có thể là nội bộ, cần phê duyệt của CLB trước khi dùng. Có thể phát sinh phí API. Bản dự thảo cần người có thẩm quyền kiểm tra; không tự quyết định khen thưởng. AI không bắt buộc cho báo cáo thông thường. Chưa kiểm thử OpenAI API thật.

## 12. Nghiệm thu và xử lý sự cố

- Dùng project thử trước: tạo và đăng nhập 4 vai trò; xác nhận member không truy cập API admin, mật khẩu sai không được reset quỹ; kiểm thử liên kết đúng/sai, tài khoản bị khóa, TOTP AAL1/AAL2, xóa và phục hồi dữ liệu giả; so sánh số dư trước/sau.
- Tạo/sửa/hủy lịch thử: hai trình duyệt Admin và member; kiểm tra số chưa đọc, mở thông báo về lịch, kiểm tra ai chưa đọc, đánh dấu đã đọc, kiểm tra khách không nhận nội dung. Chạy `09-TEST-LICH-ROLLBACK.sql` trên staging.
- Thử ảnh mới, ảnh cũ, tài khoản không có quyền ảnh, backup ZIP; thử Push khi app đóng, thử AI nếu đã cấu hình.
- `MCMS_ROLE`: kiểm tra khóa tài khoản, hồ sơ đang hoạt động, ban và MFA. `PGRST202`: kiểm tra migration và schema cache. `SERVER_CONFIG`: kiểm tra Secret Key chỉ trên Vercel và redeploy. Lỗi Auth credential: kiểm tra email/mật khẩu đúng project. Lỗi Storage: kiểm tra bucket private và server env.
- Nếu bản mới có lỗi, không chạy lại SQL v4 lên database đã nâng cấp. Dừng nhập liệu, xác định lỗi và phục hồi theo backup/kiểm thử. Rollback mã frontend không tự rollback migration; v4 không có luồng MFA mới. Khi có người đã dùng TOTP, chỉ rollback frontend có thể làm họ không vào được. Không xóa bảng mcms_state.

## 13. Phạm vi kiểm thử

20 kiểm thử Node (bao gồm v4 và v5), kiểm thử giao diện Chromium với API mô phỏng; SQL migration kiểm tra tĩnh. Chưa chạy PostgreSQL thật, Auth admin, MFA thật, Web Push thật, Storage thật, API AI thật, Vercel deploy hay kiểm thử iOS thật. Đọc KIEM-THU.md. Không tuyên bố production-ready cho tới khi nghiệm thu.
