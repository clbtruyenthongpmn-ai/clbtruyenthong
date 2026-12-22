# HƯỚNG DẪN NÂNG CẤP MCMS VIP PRO v8.0 → v9.0 FAST SYNC
Ngày phát hành gói mã nguồn: 16/12/2026.

## 1. Trước khi nâng cấp
- Chỉ dùng với dự án MCMS v8 đã chạy ổn định cấu trúc SQL 14. Không chạy lại các SQL cài đặt hoặc xóa dữ liệu.
- Tải bản sao dữ liệu tại MCMS; sao lưu database Supabase theo cách hiện có, bao gồm bảng chat, quyền, tài khoản, lịch sử và tệp Storage (backup JSON riêng không chứa mọi bảng). Lưu bản v8/revision Git hiện tại và deployment Vercel trước khi thay.
- Thực hiện trên nhánh thử nghiệm trước, nếu có project Supabase staging thì dùng bản sao đã loại thông tin nhạy cảm. Không chia sẻ secret key.
## 2. Supabase
1. Mở đúng project → SQL Editor → New query.
2. Mở `supabase/16-UPGRADE-v9.sql` trong gói, copy toàn bộ vào SQL Editor, Run. SQL transaction thêm RPC đồng bộ có điều kiện; không xóa, sửa dữ liệu nghiệp vụ, không đổi quyền bảng.
3. Chỉ khi SQL 16 chạy thành công, mở query mới, copy `supabase/17-KIEM-TRA-v9.sql` và Run. Dự kiến 7 dòng đều true. Nếu lỗi hoặc false, dừng và gửi lỗi; không chạy reset.
4. Nếu thiếu v8, hoàn thành đúng bản nâng cấp v8 trước (xem HUONG-DAN-v8-LUU-TRU.md).
## 3. GitHub và Vercel
1. Giải nén gói. Chép toàn bộ nội dung vào root repository MCMS hiện có, giữ các cấu hình riêng. Không thêm lớp thư mục ZIP, không đưa .env/backup/node_modules/dist lên GitHub.
2. Commit thông điệp "MCMS v9.0 Fast Sync"; push nhánh thử nghiệm trước. Không xóa repository.
3. Vercel → Project đang dùng → Settings → Environment Variables: giữ SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY (server-only), VAPID_* và CRON_SECRET nếu đã dùng. Không tạo key OpenAI. Giữ Build Command npm run build, Output Directory dist, dependency jsqr theo package-lock. Deploy nhánh preview, kiểm tra, sau đó merge nhánh production và chờ Ready.
4. Mở web, làm mới Ctrl+F5 (điện thoại đóng mở PWA khi có mạng). Đăng nhập lại nếu phiên cũ thực sự hết hạn. Không cần xóa dữ liệu trình duyệt.
## 4. Kiểm tra thực tế
- Dùng hai tài khoản ở hai trình duyệt/thiết bị. Tạo/sửa nhiệm vụ, lịch, thông báo; thiết bị còn lại xem dữ liệu cập nhật.
- Thử ngắt Wi-Fi 30 giây sau khi đã đăng nhập. Dashboard giữ dữ liệu đã tải trong bộ nhớ, hiện kết nối lại; bật Wi-Fi và quan sát đồng bộ tự chạy. Khi tải lại cả trang trong khi mất mạng, không có dữ liệu nội bộ offline.
- Thử chat văn bản và tài liệu nhỏ; kiểm tra không gửi trùng, dấu đã đọc và cảnh báo khi có tin mới.
- Mở hai tab cùng tài khoản; kiểm tra khi refresh token. Đăng xuất thường chỉ yêu cầu scope local, chức năng đăng xuất tất cả thiết bị vẫn giữ. Các tab cùng origin chia sẻ phiên nên chuyển tài khoản/đăng xuất chủ động có thể ảnh hưởng tab còn lại; dùng profile khác để thử hai tài khoản.
- Thử tài khoản đã thu hồi/khóa; không được tiếp tục sử dụng dữ liệu. Giữ yêu cầu đăng xuất tối đa 18h (tính từ phiên login, kiểm tra tại máy chủ).
- Bấm trạng thái cạnh tiêu đề để xem lần đồng bộ, RTT, phiên còn lại, RPC v9, nút Đồng bộ ngay. Trong lúc nhập form hoặc chạy camera, thay đổi dữ liệu thường được hoãn để tránh mất nội dung. Thay đổi quyền được xử lý ưu tiên.
## 5. Mục tiêu tốc độ (không phải cam kết đo trên mạng thật)
- Realtime: nhận tín hiệu và đọc điều kiện ngay; dự phòng mỗi khoảng 12 giây khi socket đang hoạt động và ~3,5–4,5 giây khi không có socket, ở tab đang hiển thị.
- Chat khoảng 2 giây/lần; thông tin trao đổi trên dashboard ~6 giây; không dựng lại tin nhắn không đổi.
- Nếu không đổi revision, quyền, liên kết hoặc thông báo chưa đọc, RPC trả kết quả nhỏ thay vì toàn bộ data. Kiểm tra toàn bộ định kỳ khoảng 60 giây; có fallback v8 nếu chưa cài SQL.
- Timeout/mất mạng/quá tải: retry theo backoff 1–30 giây; khi có lại mạng kiểm tra ngay. Không lưu trữ nội bộ trên thiết bị ngoài phiên đăng nhập; không thêm dung lượng tài liệu.
- Không tự retry thao tác tài chính hoặc ghi dữ liệu khi mất phản hồi, vì server có thể đã xử lý. Luôn kiểm tra lại trước khi nhập lại. Xung đột revision không ghi đè; thao tác đang nhập có thể cần thực hiện lại sau làm mới.
## 6. Xử lý sự cố
- Không có RPC v9: kiểm tra SQL 16, 17 và bấm Đồng bộ ngay. Nếu chưa cài SQL, v8 read vẫn hoạt động, không có lợi ích payload nhẹ.
- Vẫn bị out: ghi lại thời điểm, trình duyệt, thiết bị, lỗi chính xác; kiểm tra xem phiên đã 18h, tài khoản bị khóa/thu hồi hay không; đối chiếu Authentication Logs và Realtime Logs. Kiểm tra custom Auth session settings, kết nối internet và quota Supabase; không vô hiệu bảo mật để tránh lỗi.
- Nếu gặp sự cố sau deploy: Vercel rollback về deployment v8 đã lưu; SQL 16 thêm hàm độc lập, không cần xóa/rerun SQL v8. Không phục hồi database toàn bộ khi chưa phân tích vì có thể mất những thay đổi mới.
