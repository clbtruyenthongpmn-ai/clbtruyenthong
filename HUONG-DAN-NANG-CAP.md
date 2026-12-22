# MCMS VIP PRO v10.0 – HƯỚNG DẪN NÂNG CẤP
Dành cho hệ thống MCMS v9 đã có SQL 16. Phát hành 22/12/2026.

## 1. Sao lưu và rà soát quyền riêng tư
**Quan trọng:** v10 đưa tất cả thông báo hiện có sang công khai, kể cả các thông báo nội bộ trước đây. Khách chưa đăng nhập có thể đọc chúng. Trước khi chạy SQL 18, rà soát và loại bỏ/biên tập nội dung riêng tư, số điện thoại, dữ liệu cá nhân hoặc thông tin không được phép công bố. Lịch cũ riêng tư không tự công khai khi hệ thống chỉ chuyển trạng thái Hoàn thành; khi tạo hoặc chỉnh sửa lịch, nội dung lịch sẽ công khai. Các hồ sơ thành viên, danh sách đăng ký, kinh phí, quyền và tin nhắn vẫn theo phân quyền cũ.
- Tải bản sao JSON của MCMS và sao lưu database/Storage (JSON không bao gồm tất cả bảng phụ). Giữ deployment v9/revision Git.
- Nên thử trên dự án staging đã loại bỏ thông tin nhạy cảm. Không chạy SQL reset/cài mới.
- Quyền mới: chỉ tài khoản có role leader (Ban Chủ nhiệm) được duyệt điểm danh. Admin có quyền xem/quản lý hồ sơ đăng ký chưa điểm danh nhưng không duyệt điểm danh; nếu Admin đồng thời thuộc Ban Chủ nhiệm, sử dụng tài khoản role leader được cấp quyền hợp lệ. Không tắt kiểm tra quyền.

## 2. Cập nhật Supabase
1. Mở đúng dự án MCMS → SQL Editor → New query.
2. Copy toàn bộ supabase/18-UPGRADE-v10.sql → Run. Migration thêm các hàm, trigger và quyền; không xóa bản ghi nghiệp vụ. Chuyển lịch quá hạn đang mở sang Hoàn thành; công khai thông báo hiện có và giữ trạng thái đã đọc đúng fingerprint. QR điểm danh cũ bị chặn; QR thiết bị không đổi.
3. SQL Editor → New query → chạy supabase/19-CRON-v10.sql. Cron tên mcms-v10-close-activities chạy mỗi phút ngay cả không ai mở web. Nếu lỗi pg_cron, bật Supabase Cron tại Integrations → Cron (hoặc extension pg_cron) rồi chạy lại SQL 19. Dừng nếu chưa thành công. Không chạy reset.
4. New query → chạy supabase/20-KIEM-TRA-v10.sql. Dự kiến 11 kiểm tra true (10 dòng tập đầu + một dòng kiểm tra giờ Việt Nam). Nếu bất kỳ false hoặc lỗi nào, chưa triển khai production; gửi thông báo lỗi để xử lý.
5. Kiểm tra Integrations → Cron, đảm bảo job hoạt động, xem lịch sử chạy thành công. Job chỉ tăng revision khi có lịch cần hoàn thành, không ghi thêm nếu không đổi.
Tài liệu Cron: https://supabase.com/docs/guides/cron

## 3. GitHub/Vercel
- Giải nén MCMS-VIP-PRO-v10.0-SMART-SCHEDULE-Vercel.zip. Chép nội dung trực tiếp vào root repo MCMS hiện tại (api, lib, src, supabase, tests, public, branding, templates, scripts và package/build/vercel).
- Không chép dist, node_modules, .env, dữ liệu sao lưu. Giữ các cấu hình riêng.
- Commit lên nhánh thử nghiệm, push, kiểm tra deployment Preview trước khi merge production. Giữ SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY (server-only), VAPID_* và CRON_SECRET nếu đã dùng. Build npm run build; output dist.
- Chờ Ready. Mở web/PWA khi có mạng và Ctrl+F5. Không cần xóa dữ liệu trình duyệt. Bản cũ không có nút nghiệp vụ mới; SQL 18 đã khóa điểm danh QR, do đó nên cập nhật frontend cùng đợt.

## 4. Kiểm tra từng chức năng
### Lịch
- Thêm lịch ngày 25/12/2026, chọn giờ bắt đầu, quan sát ngày kết thúc tự theo ngày bắt đầu. Giờ kết thúc có thể chọn riêng. Đổi ngày kết thúc sang 26/12 rồi thay ngày bắt đầu: ngày kết thúc tùy chỉnh vẫn giữ. Khi sửa lịch có sẵn, ngày kết thúc không tự thay.
- Lưu lịch: không có lựa chọn Công khai/Không; lịch mới & chỉnh sửa công khai. Mở cửa sổ ẩn danh kiểm tra lịch được phép xem.
- Tạo lịch thử kết thúc sau vài phút, chờ qua thời gian kết thúc và tối đa khoảng một phút để Cron chạy. Lịch thành Hoàn thành; không tạo thông báo hàng loạt do chuyển trạng thái tự động. Lịch Đã hủy giữ nguyên. Việc tự hoàn thành lịch không tự duyệt điểm danh.
### Đăng ký và điểm danh
- Thành viên có hồ sơ hoạt động bấm Đăng ký tham gia một lần ở dashboard/lịch/chi tiết; trạng thái chuyển Đã xác nhận sau phản hồi máy chủ. Không tự điểm danh. Bấm lại không tạo bản ghi trùng; khi đủ sức chứa từ chối người mới.
- Khách công khai vẫn có thể gửi biểu mẫu họ tên, số liên hệ; trạng thái Chờ duyệt. Ban Chủ nhiệm có thể duyệt điểm danh đăng ký xác nhận hoặc đăng ký cũ chờ duyệt nếu hoạt động đã bắt đầu, kể cả lịch Hoàn thành. Không duyệt lịch hủy hoặc chưa bắt đầu.
- Thử role member, manager, admin: không có nút Duyệt điểm danh. Role leader có nút ở Đăng ký / điểm danh. Điểm danh tạo dấu thời gian và actor; lịch sử QR đã có giữ nguyên.
- Mã QR điểm danh cũ không còn dùng được. Menu QR thiết bị chỉ nhận/trả thiết bị.
### Thông báo
- Tạo thông báo mới; mở cửa sổ ẩn danh xem nội dung. Thông báo lịch tạo/sửa cũng công khai. Mỗi tài khoản vẫn có trạng thái đã đọc/chưa đọc riêng.
### Đồng bộ
- Dùng hai tài khoản trên hai trình duyệt: thay đổi lịch, đăng ký và duyệt điểm danh, quan sát màn hình thiết bị còn lại. Realtime ưu tiên cập nhật ngay, dự phòng ~2–2,5 giây khi socket mất; kiểm tra an toàn ~8 giây nếu socket còn kết nối. Guest tự kiểm tra ~12 giây. Chat ~2 giây, dashboard trao đổi ~6 giây như v9.
- Mất mạng 20–30 giây, kiểm tra dữ liệu đã tải vẫn hiện và đồng bộ lại khi có mạng. Không tự gửi lại thao tác ghi chưa xác nhận; kiểm tra trạng thái trước khi thao tác lại. Nếu đang nhập form hoặc quét QR thiết bị, cập nhật giao diện có thể được hoãn để bảo toàn thao tác.
### Tài khoản trùng email
- Email đã có sẽ được thông báo tiếng Việt và hướng dẫn Làm mới danh sách → Sửa quyền → Gắn hồ sơ thành viên. Không tự liên kết, không xóa hoặc đổi mật khẩu tài khoản cũ.

## 5. Nếu cần quay lại
Rollback frontend về deployment v9 có thể khôi phục giao diện cũ, nhưng quy tắc bảo mật DB v10 vẫn giữ (QR điểm danh vẫn chặn). Không tự xóa trigger hay phục hồi toàn bộ DB vì có thể mất dữ liệu mới. Nếu cần thay đổi chính sách, yêu cầu bản migration rollback phù hợp sau khi đối chiếu dữ liệu. Thông báo đã công khai có thể đã được người ngoài đọc; không thể bảo đảm thu hồi thông tin đã công bố.
