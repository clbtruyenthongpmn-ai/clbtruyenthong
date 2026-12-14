# MCMS VIP PRO v7.0 — DIGITAL WORKSPACE

Bản nâng cấp dành cho hệ thống MCMS v6.0 đang chạy trên Supabase và Vercel. Không tạo project mới, không cần mua dịch vụ AI hoặc lưu trữ mới.

## 1. Sao lưu trước khi nâng cấp

1. Đăng nhập Admin → Hệ thống → Sao lưu & phục hồi. Tải bản sao JSON, và bản sao kèm ảnh nếu đang sử dụng chức năng này.
2. Sao lưu PostgreSQL/Supabase riêng, gồm các bảng chat, Auth/quyền, thông báo, bản sao kinh phí, Storage nếu có. JSON nghiệp vụ không chứa đầy đủ lịch sử chat và các bảng riêng. Không khôi phục bản demo lên dữ liệu thật.
3. Giữ lại commit/ZIP v6.0 và biến môi trường Vercel hiện tại. Không công khai secret. Tạm dừng nhập dữ liệu và thử migration trên project staging trước.

## 2. Nâng cấp Supabase

Mở đúng project hiện tại → SQL Editor → New query.

- Mở toàn bộ `supabase/12-UPGRADE-v7.sql`, sao chép vào SQL Editor, nhấn Run. File bắt đầu `begin;` và kết thúc `commit;`. Chỉ chạy toàn bộ file, không chạy từng đoạn. Migration bổ sung trường cho bảng chat v6, năm bảng riêng và RPC; giữ lại bảng nghiệp vụ, sổ kinh phí, lịch, tài khoản, quyền và dữ liệu chat cũ. Mỗi phiên vẫn phải qua kiểm tra tuổi phiên 18 giờ và MFA từ v6. Nếu có lỗi, đọc lỗi đầy đủ; không chạy các SQL cũ để sửa thử.
- Chạy `supabase/13-KIEM-TRA-v7.sql`. Tất cả 12 cột kết quả phải là `true`: truy vấn này dùng phép phủ định cho các quyền cần bị cấm. Kiểm tra thêm các luồng thực tế ở mục 5. Kết quả `true` chỉ xác nhận cấu trúc/quyền khai báo, không chứng minh mọi luồng bảo mật.
- Không chạy lại SQL 07–11 nếu v6.0 đang hoạt động. Nếu v6.0 chưa được triển khai, phải hoàn tất đúng các migration cũ trước; preflight của 12 sẽ kiểm tra các thành phần thiết yếu.

## 3. Cập nhật GitHub/Vercel

1. Giải nén `MCMS-VIP-PRO-v7.0-Vercel.zip`, tải nội dung bên trong vào thư mục gốc repository (không lồng thêm một thư mục v7). Cập nhật đủ `src/`, `api/`, `lib/`, `public/`, `branding/`, `scripts/`, `supabase/`, `build.mjs`, `package.json`, `package-lock.json`, `vercel.json`. Giữ lại `.git` của repo. Không đưa `.env` chứa khóa lên GitHub.
2. Commit changes. Trên Vercel giữ Framework Other, Root Directory `./`, Build Command `npm run build`, Output Directory `dist`, Install Command `npm install` (hoặc cài dependency theo lockfile). Không dùng `node build.mjs` thay cho bước cài dependency. `jsqr` phiên bản 1.4.0 là dependency kế thừa v6 cho trình duyệt không có BarcodeDetector.
3. Giữ nguyên `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SECRET_KEY`; giữ `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`, `VAPID_SUBJECT`, `CRON_SECRET` nếu đã bật Web Push. Không cần OpenAI/Groq API Key, không cần Google API Key hoặc OAuth để dùng liên kết Drive.
4. Kiểm tra Deployment Ready, Build Logs có `mcms-my-ngai@7.0.0`, `Built dist/index.html; mode: online configured`. Mở Production, tải lại Ctrl+F5. PWA có cache phiên bản v7; nếu thấy UI cũ, đóng mọi cửa sổ MCMS rồi mở lại. Phiên v6 đang hợp lệ có thể tiếp tục; khi hết 18 giờ, đăng nhập lại.

## 4. Sử dụng tính năng mới

### Dashboard

Menu và trang đầu ưu tiên Không gian làm việc → Nhiệm vụ → Lịch làm việc → Trao đổi công việc → Thông báo → Nhắc việc. Dashboard hiển thị nhiệm vụ chưa hoàn thành/quá hạn, lịch sắp tới, số tin chưa đọc, thông báo; tiếp theo là Drive, thống kê cá nhân, nhân sự/thiết bị/sản phẩm, cuối cùng là kinh phí. Kinh phí tổng hợp vẫn hiển thị cho tài khoản nội bộ, quyền thao tác không đổi.

### Lịch làm việc

Chọn Ngày / Tuần / Tháng / Danh sách. Ngày và Tuần chia Sáng 00:00–11:59, Chiều 12:00–17:59, Tối 18:00–23:59. Hoạt động nằm ở buổi theo giờ bắt đầu, có giờ bắt đầu/kết thúc, địa điểm. Lịch qua ngày hiển thị ở các ngày liên quan. Thêm/sửa lịch bằng ngày và giờ `HH:mm` (ví dụ 08:00, 14:30, 19:00); không dùng AM/PM; múi giờ GMT+7. Kết thúc phải sau bắt đầu. Mã lịch, đăng ký và thông báo lịch cũ không thay đổi.

Xuất lịch ICS → nhập thủ công trong Google Calendar nếu cần. Chưa tích hợp đồng bộ hai chiều qua Google Calendar API.

### Giao nhiệm vụ nhiều người

Admin/Ban Chủ nhiệm/Quản lý ban → Nhiệm vụ → Giao việc cho nhiều thành viên. Chọn người đang hoạt động, tên việc, hạn, ưu tiên, nội dung. Lịch liên quan tùy chọn. Mỗi người nhận một bản ghi nhiệm vụ độc lập và tiến độ riêng. Quản lý ban chỉ giao trong phạm vi được phép. Thành viên cập nhật tiến độ, dán link kết quả Drive/YouTube theo quy trình hiện tại và chuyển Chờ duyệt; lãnh đạo nghiệm thu. Dashboard ưu tiên việc quá hạn và khẩn/cao. Nhắc việc vẫn hiển thị các hạn trong 3 ngày tới như v6. Không tải file sản phẩm lên chat.

### Chat văn bản

Trao đổi công việc → Nhóm chung CLB hoặc người nhận. Tối đa 2.000 ký tự/tin, chỉ văn bản, không có ảnh, video hoặc đính kèm. Có trả lời tin, thu hồi tin của chính mình, số chưa đọc, xác nhận đã đọc trong chat riêng, chỉ báo có hoạt động trong 2 phút gần đây. Thu hồi thay nội dung trong database bằng thông báo thu hồi, không thể xóa bản đã sao chép/chụp màn hình. Chat tải nội dung khoảng 5 giây khi mở chat; chỉ báo và Dashboard khoảng 15 giây khi ứng dụng đang mở. Không tự tải tệp hoặc nhúng link Drive. Tin chưa đọc cũ có thể được tính lần đầu sau migration; mở cuộc trò chuyện để đánh dấu đọc. Các thông báo chat là trong ứng dụng; Web Push hiện có tiếp tục phục vụ thông báo/lịch nghiệp vụ, chưa có Web Push riêng cho chat.

### Google Drive CLB

Admin → Dashboard → Google Drive CLB → Cấu hình liên kết. Dán URL thư mục `https://drive.google.com/drive/folders/ID?usp=sharing` rồi Lưu. Thành viên mở bằng nút Mở Google Drive, trình duyệt sử dụng quyền chia sẻ Drive sẵn có. Không cần public thư mục nếu đã cấp quyền cho Google account thành viên. Nếu chia sẻ công khai, chỉ đặt Người xem với thư mục/tệp thực sự được phép công khai; người có link có thể truy cập ngoài MCMS. Link được lưu trong bảng riêng, không tải danh sách, không sao chép file hay lưu ảnh/video. Không cấp quyền Editor công khai. Để trống rồi Lưu để gỡ liên kết. Chưa có link thật trong bản phát hành.

### Điểm danh tại bàn liên tục

- Thành viên đã đăng ký và được xác nhận: Quét mã QR → Mã QR cá nhân để điểm danh tại bàn → Chọn hoạt động → Tạo mã QR cá nhân. Mã ngẫu nhiên có hiệu lực 2 phút, dùng một lần; chỉ cấp trong khoảng 30 phút trước giờ bắt đầu đến 30 phút sau giờ kết thúc.
- Admin/Ban Chủ nhiệm: Quét mã QR → Máy quét điểm danh tại bàn (liên tục) → Chọn đúng hoạt động → Quét liên tục → Cho phép camera. Đưa mã cá nhân từng người trước camera. Máy chủ kiểm tra mã, vai trò, thời hạn, hoạt động, hồ sơ và đăng ký trước khi ghi nhận. Mã cũ tự điểm danh/mượn trả v6 vẫn có thể dùng ở máy quét cũ. Có nhập mã `MCMS7:...` nếu không mở được camera. Dừng quét khi xong.
- Chọn hoạt động → Xuất điểm danh để nhận XLSX. Đi muộn = giờ ghi nhận sau giờ bắt đầu; vắng mặt = đã xác nhận nhưng chưa điểm danh khi hoạt động đã kết thúc/hoàn thành, trừ lịch hủy. Bản ghi điểm danh cũ không có thời gian được ghi rõ là chưa có giờ ghi nhận, không suy diễn. Thao tác điểm danh thủ công mới ghi thời gian máy người dùng, QR tại bàn ghi giờ máy chủ. Camera chỉ giải mã tại thiết bị, không tải ảnh lên máy chủ. Điểm danh QR không chứng minh GPS hoặc chống việc thành viên chia sẻ ảnh mã cho người khác; cán bộ phải đối chiếu trực tiếp.

### Thiết bị và bảo mật

Bảo mật → Thiết bị đăng nhập. Hiển thị các phiên của chính tài khoản trong 18 giờ gần đây theo thông tin user-agent; tên thiết bị có thể không đầy đủ. Thu hồi quyền MCMS của phiên khác (không tự thu hồi phiên hiện tại; dùng Đăng xuất). RPC kiểm tra session bị thu hồi, quyền, tuổi phiên và MFA. Thiết bị khác không còn quyền gọi RPC nội bộ sau thu hồi; giao diện có thể còn dữ liệu đang hiển thị đến lần làm mới/kiểm tra phiên. Không thu hồi Auth của ứng dụng khác. MFA và đăng xuất toàn bộ từ v6 được giữ.

## 5. Nghiệm thu trên staging trước khi đưa lên Production

- So sánh số lượng thành viên, lịch, nhiệm vụ, tồn quỹ, báo cáo và ảnh cũ trước/sau. Đăng nhập Admin, Leader, Manager, Member, Guest. Guest không thấy Drive nội bộ/chat.
- Chat A→B, kiểm tra tài khoản C kể cả Admin không đọc được cuộc trò chuyện riêng A↔B; kiểm tra quyền gửi/thu hồi, trả lời tin khác phòng bị từ chối, tin chưa đọc và trạng thái đọc, đăng xuất/xóa cache.
- Giao cùng tên nhiệm vụ cho hai người không cần lịch. Kiểm tra mỗi người chỉ thấy/đổi nhiệm vụ trong phạm vi; quản lý ban không giao cho ban khác. Nộp link và duyệt.
- Tạo/sửa/hủy lịch 08:00, 14:30, 19:00; kiểm tra ngày/tuần/tháng, xuất ICS, thông báo lịch và Web Push cũ. Tạo lịch qua ngày; không nhập kết thúc trước bắt đầu.
- Kiểm tra QR tại bàn trên webcam và điện thoại thật, hai thành viên với mã khác nhau, mã hết hạn, trùng, sai hoạt động, người chưa xác nhận. Kiểm tra thiết bị iOS/Safari có jsQR sau build. Đối chiếu giờ điểm danh và Excel.
- Gắn link Drive thử trên thư mục không nhạy cảm. Thành viên chỉ mở Drive theo quyền chia sẻ; Guest gọi RPC bị từ chối. Kiểm tra không phát sinh lưu file mới.
- Dùng hai trình duyệt/thiết bị, thu hồi phiên thứ hai từ phiên thứ nhất. Phiên thứ hai bị chặn RPC nội bộ khi truy cập lại. Kiểm tra hết 18 giờ, khôi phục phiên, không bị lộ tin chat khi đổi tài khoản. Dùng staging để kiểm tra MFA thật.

## 6. Giới hạn và rollback

Bản v7 đã kiểm thử tự động Node và giao diện Chromium với API giả lập; SQL chưa thực thi trên PostgreSQL/Supabase thật. Camera được kiểm thử bằng stream và decoder mô phỏng, không phải thiết bị thực. Môi trường build cục bộ thiếu jsQR đã cài; Vercel sẽ cài từ package manifest, cần nghiệm thu. Tin chat và metadata tích lũy trong database nên cần theo dõi quota; không tự động xóa lịch sử và không tạo kho tệp. JSON backup không chứa các bảng chat, Drive, quyền phiên, mã QR; sao lưu database riêng. Nếu migration lỗi transaction sẽ không commit, không xóa dữ liệu. Nếu SQL đã commit nhưng frontend có lỗi, có thể redeploy commit v6.0 để quay lại giao diện cũ; không tự ý xóa bảng v7 hoặc chạy lại migration cũ. Chức năng thu hồi phiên v7 vẫn giữ ở database; nên nghiệm thu và có bản sao lưu trước khi rollback.
