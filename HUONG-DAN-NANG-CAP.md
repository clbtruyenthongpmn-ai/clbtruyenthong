# HƯỚNG DẪN NÂNG CẤP MCMS VIP PRO v7.0 → v8.0

## 1. Chuẩn bị

- Bản này nâng cấp từ v7.0 đã hoạt động. Giữ nguyên Project Supabase và Vercel đang dùng, không tạo lại project.
- Tạm dừng nhập liệu. Admin tải bản sao JSON trong Hệ thống → Sao lưu & phục hồi. Sao lưu database riêng (bao gồm các bảng chat, lịch sử, quyền phiên; JSON nghiệp vụ không chứa toàn bộ). Lưu commit GitHub v7.0 và Deployment đang hoạt động. Nên dùng project thử nghiệm/staging với dữ liệu giả trước khi chạy Production.
- Ghi nhận số thành viên, lịch, nhiệm vụ, tồn quỹ trước nâng cấp để đối chiếu. Không tự ý xóa bảng cũ.

## 2. Supabase

1. Mở https://supabase.com/dashboard → Project MCMS → SQL Editor → New query.
2. Mở `supabase/14-UPGRADE-v8.sql` bằng trình soạn văn bản; sao chép toàn bộ, kể cả `begin;` và `commit;`, dán vào SQL Editor rồi Run. Migration có preflight v7, thêm bảng/hàm/trigger, không xóa dữ liệu v7. Nếu báo lỗi, dừng; chụp nguyên thông báo, không chạy tiếp SQL 15 hoặc deploy v8.
3. Tạo truy vấn mới, dán toàn bộ `supabase/15-KIEM-TRA-v8.sql` rồi Run. Tất cả 10 cột kết quả phải là `true`: four_tables_rls, document_direct_blocked, guest_documents_blocked, document_rpc_granted, chat_rpc_granted, review_rpc_granted, push_server_only, recall_trigger_exists, push_reset_trigger_exists, resource_catalog_exists. Đây chỉ là kiểm tra cấu trúc/quyền thực thi, không thay thế nghiệm thu hành vi.
4. Không chạy lại SQL 07–13 nếu đã nâng cấp v7.0 thành công. Nếu đang ở v6, hoàn tất 12 và 13 trước.

## 3. GitHub

Mở https://github.com/clbtruyenthongpmn-ai/clbtruyenthong, giải nén gói v8.0 vào một thư mục. Đảm bảo thư mục `api`, `lib`, `branding`, `public`, `src`, `supabase`, `templates`, `scripts`, `tests` và file `build.mjs`, `package.json`, `package-lock.json`, `vercel.json` nằm trực tiếp ở root repository (không thêm một tầng thư mục MCMS-v8). Upload/replace bằng Add file → Upload files hoặc dùng Git/GitHub Desktop. Nếu GitHub web không cho tải cả thư mục, dùng GitHub Desktop để chép vào thư mục repository, kiểm tra Changes, Commit to nhánh thử nghiệm và Push origin. Không xóa các tệp cấu hình riêng đang dùng. Không tải `dist/`, `node_modules/`, `.env` hoặc bản sao dữ liệu cá nhân. Giữ khóa bí mật tại Vercel. Bản v8 đã vô hiệu AI theo v6.

Các tệp cần đặc biệt chú ý: `src/v8.js`, `src/v7.js`, `src/report-logic.js`, `src/report-template.js`, `src/index.template.html`, `build.mjs`, `api/push.js`, `public/sw.js`, `templates/MAU-BAO-CAO-MCMS.docx`. Mẫu DOCX thực sự được xuất từ `src/report-template.js` (các phần OOXML chuyển đổi từ mẫu gốc); nếu đổi mẫu Word về sau cần tạo lại module tương ứng, không chỉ thay tệp DOCX trong thư mục templates.

## 4. Vercel

Mở https://vercel.com/dashboard → Project MCMS → Settings. Giữ Framework Preset Other, Root Directory `./`, Install Command `npm install`, Build Command `npm run build`, Output Directory `dist`. Environment Variables: giữ nguyên SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY (server-only), VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT, CRON_SECRET. Không thêm khóa OpenAI/Groq/Google. Nếu chưa cấu hình Web Push, chức năng chat trong app vẫn hoạt động nhưng push ngoài app cần bộ VAPID hợp lệ. Không đổi cặp VAPID đã dùng.

Khi commit được push, Vercel tự tạo Deployment. Kiểm tra Build Logs: `mcms-my-ngai@8.0.0 build`, `SUPABASE_URL: OK`, `SUPABASE_PUBLISHABLE_KEY: OK`, `Built dist/index.html; mode: online configured`. Nếu báo thiếu jsQR, kiểm tra dependency và Install Command; không bỏ kiểm tra build production. Sau Ready, mở Preview/Staging để nghiệm thu, rồi mới Promote/merge sang Production. Truy cập website, Ctrl+F5; đăng nhập lại nếu phiên cũ hết hạn.

## 5. Sử dụng tính năng mới

### Chat và văn bản

- Trao đổi công việc → chọn Nhóm chung hoặc cá nhân → Gửi tin nhắn. Tìm tin nhắn theo từ khóa; Ghim/Bỏ ghim là danh sách ghim cá nhân, không phải ghim cho cả nhóm. Nhắc tên @ hỗ trợ chèn tên thành viên vào nội dung, chưa gửi thông báo riêng theo mention. Chỉ dùng chat cho nghiệp vụ.
- Gửi văn bản → chọn PDF, DOCX thường hoặc TXT UTF-8 → thêm ghi chú → Gửi văn bản. Mỗi file tối đa 512 KiB, tổng payload văn bản đang lưu tối đa 10 MiB toàn CLB. Không nhận ảnh, video, DOCM, EXE, ZIP, XLSX hay file khác. Tệp lớn đưa lên Drive rồi dán link. Tải văn bản bằng nút bên dưới tin nhắn; không tự động hiển thị hoặc tải tệp trong luồng chat.
- Chỉ người có quyền đọc tin nhắn mới được tải file; chat riêng chỉ người gửi và người nhận qua ứng dụng. Admin không có chức năng đọc hộp chat riêng người khác qua UI. Quản trị database vẫn có quyền kỹ thuật. Thu hồi tin nhắn xóa payload khỏi bảng hoạt động, không thể thu hồi bản đã tải. Backup/WAL có thể còn bản cũ. Hệ thống kiểm tra định dạng cơ bản nhưng không có công cụ quét mã độc; chỉ mở văn bản từ nguồn đáng tin.
- Bật Web Push trong Thông báo trên từng thiết bị. Tin nhắn mới yêu cầu gửi push sau khi lưu, có Cron dự phòng mỗi ngày khoảng 08:00 Việt Nam (lịch Vercel hiện có). Nội dung push chung, không hiển thị nội dung chat/văn bản trên màn hình khóa. Tối đa 25 đăng ký mỗi lượt, giới hạn theo thiết bị; không cam kết gửi tức thì hoặc đến mọi thiết bị ngay, nhất là gói free. Nhắc nhiệm vụ sắp đến hạn/quá hạn và lịch trong 24h sử dụng đợt gửi dự phòng; nhắc trong app khi mở. Không có lịch push chính xác từng phút.

### Nhiệm vụ và lịch

- Giao nhiệm vụ độc lập/cho nhiều thành viên như v7. Thành viên cập nhật tiến độ, nộp đường dẫn sản phẩm và chuyển Chờ duyệt. Người có quyền chọn nhiệm vụ → Nghiệm thu → chấp nhận và chấm điểm 1–5 hoặc yêu cầu chỉnh sửa (nhập nhận xét). Bản ghi nghiệm thu dùng cho thống kê chất lượng, không tự động quyết định khen thưởng. Cơ chế duyệt nhiệm vụ cũ được giữ để tương thích; nên dùng luồng nghiệm thu mới nếu cần ghi điểm và nhận xét.
- Lịch ngày/tuần/tháng, 24h, Sáng/Chiều/Tối giữ nguyên. Khi thêm/chỉnh lịch có thời gian giao nhau với lịch đang hiển thị, cảnh báo trước khi lưu; có thể tiếp tục vì CLB có hoạt động song song. Lịch cá nhân dựa vào lịch đã xác nhận tham gia; không đồng bộ Google Calendar hai chiều.

### Drive và giao diện

- Dashboard → Google Drive CLB → Cấu hình liên kết: giữ đường dẫn thư mục gốc. Danh mục liên kết → Thêm liên kết: phân loại theo Hoạt động/Nhiệm vụ/Sản phẩm/Văn bản/Khác; chọn bản ghi liên quan nếu có. MCMS lưu URL, không sao chép file. Chỉ sử dụng link Google Drive/Docs được chia sẻ đúng quyền; không đặt cả kho nội bộ ở chế độ public nếu không cần.
- Sáng/Tối: tùy chỉnh riêng trên thiết bị. Dashboard → Tùy chỉnh: ẩn/hiện các khu vực phụ (Drive, Hoạt động cá nhân, Nguồn lực). Nhiệm vụ, lịch, trao đổi và thông báo ưu tiên ở đầu; kinh phí vẫn cuối. Tùy chỉnh hiển thị không làm mất dữ liệu, không thay đổi quyền.

### Báo cáo Word theo mẫu CLB

1. Admin/Ban Chủ nhiệm → Báo cáo → Soạn báo cáo Word theo mẫu.
2. Chọn khoảng ngày (ngày bắt đầu có thể để trống để tổng hợp đến ngày kết thúc), ngày ký, số văn bản và tên người ký (mặc định Ngô Tín Nhiệm).
3. Tạo dự thảo. Thống kê lấy từ dữ liệu người có quyền đang xem; tài chính theo kỳ, hoạt động theo ngày bắt đầu, sản phẩm và khen thưởng theo ngày ghi nhận; nhân sự, số ban và thiết bị là số liệu hiện có, trạng thái hoàn thành tại thời điểm lập. Đây không phải bản chụp hồi tố của cơ sở dữ liệu.
4. Sửa các phần Ưu điểm, Khó khăn/hạn chế, Nguyên nhân và Phương hướng 1–5 nếu cần; chọn Xuất Word DOCX. Mở bằng Word, kiểm tra tên đơn vị, số văn bản, ký tên, nơi nhận, số liệu và ngắt trang trước khi ban hành. Mẫu dùng bố cục, thể thức, đoạn văn và bảng tài chính của văn bản đã gửi; phần nội dung động tự điền, có thể thay đổi số trang. Không sử dụng AI.
5. Báo cáo Excel/PDF và báo cáo định kỳ cũ giữ nguyên. Để lấy PDF đúng mẫu mới, mở DOCX trong Word → File → Export/Save as PDF. Mẫu Word mới không tự động áp dụng cho các định dạng báo cáo cũ.

## 6. Checklist nghiệm thu trước Production

- So sánh số thành viên, nhiệm vụ, lịch, tồn quỹ với bản sao trước nâng cấp; đăng nhập Admin, Leader, Manager, Member, Guest; xác nhận đăng nhập 18h, MFA, QR và các chức năng cũ.
- Gửi tin thường, trả lời, ghim, tìm kiếm, gửi TXT/DOCX/PDF nhỏ, tải đúng nội dung, từ chối file >512 KiB và tổng >10 MiB. Thu hồi rồi kiểm tra không còn tải được. Dùng A/B/C kiểm tra C không thể đọc/tải văn bản chat riêng A↔B kể cả gọi trực tiếp RPC bằng quyền C. Guest bị từ chối.
- Nghiệm thu nhiệm vụ, yêu cầu sửa, điểm, lịch sử; kiểm tra quản lý ban không nghiệm thu ngoài phạm vi. Kiểm tra nhiệm vụ độc lập và nhiều người.
- Tạo/sửa/hủy lịch, thử trùng lịch và lịch cá nhân; kiểm tra thông báo lịch cũ và Web Push trên Chrome/Android/iOS PWA, chat riêng chỉ người nhận phù hợp; xác nhận Cron và giới hạn gói.
- Thêm link Drive theo phân loại, kiểm tra người dùng có quyền phù hợp; không tự động tải file. Thử Dark Mode, tùy chỉnh Dashboard, giao diện điện thoại.
- Xuất báo cáo Word với dữ liệu thử, kiểm tra bảng thu chi và số dư, tên người ký, nơi nhận, câu chữ sửa trước khi xuất. Đối chiếu sổ kế toán, số liệu thực tế, không ký ngay dự thảo.

## 7. Giới hạn, backup và rollback

Không có kết nối trực tiếp tới Supabase/Vercel production trong quá trình phát triển. SQL chỉ kiểm tra tĩnh, chưa chạy trên PostgreSQL thật; kiểm thử trình duyệt dùng API giả lập. Dữ liệu chat và văn bản, pin, nghiệm thu, liên kết Drive lưu bảng riêng nên JSON backup nghiệp vụ không đủ; sao lưu database. Quota 10 MiB chỉ tính payload văn bản đang lưu, không phải toàn bộ dung lượng database, không gồm metadata, WAL hoặc backup. Không thêm ảnh/video, không có công cụ quét mã độc, không tự động xóa lịch sử. Chưa có đồng bộ Calendar hai chiều, thông báo @ riêng, SLA push tức thời, hay đo lường hiệu năng production. Vercel free có giới hạn dịch vụ; theo dõi usage.

Nếu SQL lỗi: dừng, rollback transaction theo thông báo, không chạy bước tiếp. Nếu SQL đã commit nhưng frontend lỗi, redeploy commit v7 từ Vercel/GitHub để khôi phục giao diện cũ. Giữ nguyên các bảng mới để tránh mất tin/văn bản/đánh giá đã tạo; tính năng mới không hiển thị trên v7. Không chạy DROP hoặc reset database. Nếu cần hoàn tác cả database, dùng quy trình backup/restore đã được nghiệm thu và xem xét dữ liệu phát sinh sau backup.
