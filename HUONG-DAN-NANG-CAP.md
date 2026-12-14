# MCMS VIP PRO v6.0 – nâng cấp từ v5.0

## 1. Chuẩn bị
- Dùng đúng project Supabase và Vercel hiện tại đã nâng cấp tới SQL 07/08 của v5.0.
- Sao lưu JSON, ảnh và database theo quy trình hiện có. Kiểm tra số dư, số hồ sơ và các hoạt động. Tạm dừng nhập liệu.
- Nên tạo project thử nghiệm trước. Không chạy lại SQL khởi tạo hoặc xóa mcms_state.

## 2. Supabase
- SQL Editor > New query. Mở `supabase/10-UPGRADE-v6.sql`, chọn toàn bộ, dán và chạy. File có `begin;` và `commit;`.
- Thay đổi tạo bảng chat riêng và ba RPC; cập nhật mcms_current_role để giới hạn phiên Auth từ thời điểm tạo session 18 giờ, giữ kiểm tra quyền, trạng thái khóa, hồ sơ và MFA v5. Không sửa/xóa dữ liệu nghiệp vụ cũ. Sau migration phiên cũ quá 18h phải đăng nhập mới.
- Chạy `supabase/11-KIEM-TRA-v6.sql`. Kỳ vọng theo thứ tự: true, true, false, true, false, true. Không cấp quyền SELECT trực tiếp cho authenticated hoặc anon. Thử bằng ít nhất ba tài khoản thật A/B/C: A gửi riêng B, C không đọc được; khách không gọi được RPC; tất cả tài khoản nội bộ xem nhóm chung. Thử cả tài khoản đã khóa và MFA.
- Kiểm tra các phân hệ cũ vẫn hoạt động trước khi đưa vào sử dụng. SQL mới chưa được thực thi trên PostgreSQL thật trong môi trường xây dựng.

## 3. GitHub và Vercel
- Giải nén ZIP. Tải toàn bộ các tệp vào cấp gốc repository hiện có, đặc biệt src/v6.js, src/cloud.js, src/index.template.html, src/v5.js, src/v3.js, build.mjs, package.json, package-lock.json, vercel.json, public/sw.js, api/assistant.js. Ghi đè tệp cũ đúng vị trí. API assistant.js mới trả 410 để vô hiệu hóa endpoint AI cũ kể cả khi GitHub không xóa tệp.
- Framework Other; Root Directory ./; Install Command mặc định (npm install hoặc npm ci); Build Command npm run build; Output Directory dist. Không bỏ qua cài dependencies: jsQR 1.4.0 được khai báo để hỗ trợ trình duyệt không có BarcodeDetector. Vercel build kiểm tra thư viện tồn tại và sao chép vào dist/jsQR.js. Không cần CDN. Nếu npm ci/install thất bại xem Build Logs; thử npm install tại máy có Internet và commit package-lock mới. Môi trường xây dựng hiện tại không có DNS để lấy gói, do đó chưa thử được nhánh jsQR.
- Giữ SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY; giữ VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT, CRON_SECRET nếu đã bật push. Không thêm biến mới. Có thể bỏ GROQ_API_KEY, GROQ_MODEL, OPENAI_API_KEY, OPENAI_MODEL nếu không dùng ở nơi khác; thu hồi khóa riêng MCMS nếu không còn dùng. Không đưa khóa vào repository.
- Commit changes, Vercel deploy Production. Kiểm tra build log phiên bản 6.0.0, online configured. Mở domain Production, Ctrl+F5. Lần đầu nâng cấp đăng nhập lại một lần. Không cần cài lại PWA nếu vẫn dùng cùng domain.

## 4. Chat
- Mở menu Trao đổi công việc. Chọn Nhóm chung CLB hoặc một người trong danh sách nội bộ. Nhập tin nhắn tối đa 2000 ký tự và nhấn Gửi. Nhấn Tin cũ hơn để đọc thêm. Tự tải lại cuộc trò chuyện khoảng 5 giây khi trang chat đang mở. Không yêu cầu Web Push hay AI. Chưa có thông báo push cho chat, đính kèm, trạng thái đã đọc, nhóm riêng theo ban hoặc mã hóa đầu cuối.
- Tin nhắn riêng chỉ người gửi/nhận được đọc qua RPC; quản trị cơ sở dữ liệu vẫn có khả năng truy cập. Bảng chat không nằm trong JSONB và không tự có trong bản sao JSON của v5. Sao lưu riêng bằng công cụ backup PostgreSQL/Supabase hoặc xuất bảng mcms_v6_chat bằng công cụ quản trị có quyền. Bảo vệ bản sao, không đưa lên GitHub.

## 5. Phiên đăng nhập
- Mở lại app trên cùng trình duyệt/domain sau khi đóng: phiên được khôi phục nếu còn hiệu lực và tài khoản còn quyền. Không lưu mật khẩu, nhưng access/refresh token lưu trong localStorage để duy trì phiên. Không dùng trên máy công cộng; đăng xuất thủ công khi bàn giao máy.
- Giới hạn tuyệt đối 18 giờ kể từ khi đăng nhập (không tự kéo dài bằng thao tác); không sử dụng 18 giờ cũng hết phiên. Khi đóng app, kiểm tra khi mở lại; khi đang mở, kiểm tra mỗi 5 giây, khi hiện lại hoặc trước khi gọi RPC. Database kiểm tra tuổi auth.sessions, không phụ thuộc đồng hồ client. MFA và phân quyền v5 vẫn giữ. Chưa thay đổi thiết lập thời hạn toàn hệ thống của Supabase; nếu Auth có giới hạn ngắn hơn vẫn phải đăng nhập lại sớm hơn. Mất mạng tạm thời không tự xóa phiên khi khôi phục/refresh.
- Đăng xuất xóa token cục bộ, yêu cầu thu hồi phiên nếu có mạng. Chế độ ẩn danh hoặc xóa dữ liệu website không duy trì phiên. Nếu gặp MCMS_ROLE sau migration, đăng xuất và đăng nhập mới, kiểm tra tài khoản đã cấp quyền và auth.sessions; không gỡ kiểm tra bảo mật tùy tiện.

## 6. Nhiệm vụ độc lập
- Mục Nhiệm vụ > Thêm. Nhập nội dung, thành viên, hạn hoàn thành, ưu tiên, ghi chú. Hoạt động liên quan (tùy chọn) có thể để trống. Nhiệm vụ cũ có liên kết lịch được giữ nguyên. Quản lý ban tiếp tục giao nhiệm vụ theo phạm vi ban, thành viên cập nhật tiến độ nhiệm vụ của mình.

## 7. Camera quét QR
- Vào Quét mã QR > Mở camera. Cho phép camera trên HTTPS. Camera sau được ưu tiên, dùng webcam trên PC nếu có. Khi đọc được mã hợp lệ của MCMS, camera dừng và điền mã vào ô xác nhận. Nhấn Xác nhận QR để ghi nhận; RPC cũ vẫn kiểm tra hiệu lực, đăng ký, chống trùng, quyền tài khoản. Không tự xác nhận chỉ vì đọc được QR. Camera dừng khi rời trang, ẩn tab hoặc hết phiên.
- Trình duyệt có BarcodeDetector dùng trực tiếp; nếu không dùng jsQR được cài trong build. Nếu không cấp quyền hoặc thiếu camera, dùng camera mặc định điện thoại hoặc dán mã. Kiểm thử iOS/iPadOS và Android thật. Không quét QR trên chính màn hình thiết bị đang mở camera; hiển thị QR trên thiết bị khác.

## 8. Nghiệm thu
- Kiểm tra tài khoản Admin, Leader, Manager, Member; mở lại cùng trình duyệt; đăng xuất; hết phiên; kiểm tra MFA.
- Chat nhóm, chat riêng và cách ly giữa A/B/C; nhập HTML như văn bản; gửi lại khi mạng lỗi; kiểm tra tin cũ.
- Giao nhiệm vụ độc lập, sửa nhiệm vụ cũ; quét QR điểm danh bằng camera thật và kiểm tra chống trùng.
- Kiểm tra báo cáo tháng/quý/năm, thông báo lịch, Web Push, quản lý kinh phí, Storage. Không còn nút báo cáo AI, endpoint cũ trả 410.

## 9. Quay lui
Sao lưu trước migration. Nếu cần quay lại, deploy lại mã nguồn v5 tương ứng và nhờ quản trị database khôi phục định nghĩa hàm mcms_current_role v5 từ bản sao/migration gốc; không xóa bảng chat hay chạy lại toàn bộ SQL cũ. Việc quay lui không được thực hiện trong thời gian đang nhập dữ liệu. Kiểm tra kỹ các phiên và quyền sau khi phục hồi.
