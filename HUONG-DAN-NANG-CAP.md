# HƯỚNG DẪN NÂNG CẤP MCMS VIP PRO v4.0

## 1. Phạm vi và nguyên tắc
- Dành cho project MCMS v3.0 đã nâng cấp thành công. Giữ repository GitHub, project Vercel, project Supabase, tài khoản Auth và dữ liệu hiện có. Không dùng file thiết lập database mới.
- Dashboard mới cho 4 nhóm tài khoản: tổng nhân sự, thiết bị, số lượng khả dụng, sản phẩm, lịch hoạt động, tổng thu/chi/tồn quỹ, thông báo chưa đọc. Thành viên/quản lý ban chỉ nhận tổng hợp tài chính, không nhận giao dịch/chứng từ. Chi tiết hồ sơ người khác vẫn theo phạm vi ban; lịch nội bộ hiển thị các trường thiết yếu (không mở rộng ghi chú riêng). Khách không nhận tổng tài chính.
- Quyền `admin` và `leader` (Ban Chủ nhiệm) được thêm/sửa/xóa kinh phí, xem lịch sử sửa/xóa, báo cáo và chứng từ. `manager`/`member` chỉ xem tổng hợp. Lãnh đạo vẫn không được sao lưu, phục hồi, quản trị tài khoản hoặc cấu hình số dư đầu kỳ.
- Giao dịch mới ghi sổ ngay khi lưu. Không có chọn tiền mặt/tài khoản hoặc bước phê duyệt. Các phiếu cũ đã duyệt vẫn tính, phiếu chờ duyệt/từ chối cũ không tự ghi sổ (tránh thay đổi số dư ngoài ý muốn). Có thể sửa và ghi sổ phiếu cũ thông thường nếu có căn cứ. Phiếu đảo cũ (reversalOf/reversedBy) giữ nguyên lịch sử, không cho sửa/xóa trực tiếp; cần điều chỉnh bằng giao dịch mới có ghi chú rõ. Tổng tồn đầu kỳ = openingCash + openingBank; khi lưu cấu hình mới thì ghi tổng vào openingCash, openingBank=0. Tất cả số dư tính theo một quỹ chung. Không cho âm số dư theo ngày ghi sổ.
- Khi xóa: nhập mật khẩu của chính tài khoản đang đăng nhập và lý do. Vercel Function kiểm tra JWT người gọi, quyền quản lý, xác thực lại bằng Supabase Auth đúng người dùng, rồi gọi RPC chỉ service_role có thể thực thi. Giao dịch được loại khỏi sổ; bản ghi trước xóa, người xóa, lý do và ngày giờ vẫn nằm trong lịch sử kiểm toán. Không truyền mật khẩu vào SQL hoặc lưu mật khẩu trong bảng nghiệp vụ.
- Thông báo chưa đọc lưu theo tài khoản trong database. Bấm **Đọc** rồi **Đã đọc**, hoặc đánh dấu tất cả. Ban Chủ nhiệm có thể chọn **Ai chưa đọc**. Thông báo chỉnh sửa được tính là chưa đọc lại. Có badge, nhắc trên Dashboard và thông báo hệ điều hành nếu được cấp quyền và app đang mở. Chưa có Web Push khi app đã đóng.
- QR, báo cáo tháng/quý/năm, PWA, Cron, Realtime tín hiệu được kế thừa từ v3. Báo cáo kho lưu bản chụp lịch sử, không tự sửa sau chỉnh sửa kinh phí; báo cáo trực tiếp luôn lấy số liệu mới. Các tính năng này vẫn phụ thuộc cấu hình thực tế của Supabase/Vercel.

## 2. Trước khi cập nhật
1. Chọn giờ ít người sử dụng và yêu cầu tạm dừng nhập liệu, đặc biệt kinh phí.
2. Đăng nhập Admin ở bản cũ, tải Sao lưu & phục hồi → bản sao JSON. Lưu ngoại tuyến, không upload GitHub.
3. Nếu có điều kiện, tạo bản sao hạ tầng database (PostgreSQL/Supabase backup) và chạy migration ở project kiểm thử riêng trước. Bản JSON không chứa Auth, lịch sử QR, kho báo cáo và các bảng lịch sử/đã đọc v4.0.
4. Ghi lại số lượng thành viên, thiết bị, giao dịch và số dư trước nâng cấp. Dùng truy vấn đọc dưới đây nếu cần:
```sql
select revision, jsonb_array_length(data->'members') as members,
 jsonb_array_length(data->'finance') as finance_records
from public.mcms_state where id=1;
```
5. Không chạy lại `00-SETUP-NEW-PROJECT.sql`, `01-UPGRADE-v3.sql`, `02-CRON.sql` hoặc các file SQL đời trước khi đang dùng v3.0. Chúng chỉ được giữ để tham khảo/cài đặt mới đúng trình tự, chạy lại có thể ghi đè chức năng v4.

## 3. Thêm khóa máy chủ vào Vercel (bắt buộc để xóa kinh phí)
1. Mở https://supabase.com/dashboard → đúng Project của MCMS → Project Settings → API Keys.
2. Tìm **Secret keys**. Tạo hoặc sao chép khóa `sb_secret_...` dành riêng cho MCMS. Nếu project chỉ có legacy `service_role`, code hỗ trợ legacy nhưng ưu tiên khóa mới. Không sử dụng publishable key ở biến secret.
3. Mở https://vercel.com/dashboard → đúng project MCMS → Settings → Environment Variables → Add New.
4. Type: **Secret** nếu giao diện có lựa chọn. Key: `SUPABASE_SECRET_KEY`. Value: dán nguyên khóa bí mật. Environment: **Production**. Lưu. Nếu dùng Preview, dùng project kiểm thử riêng và khóa tương ứng, không dùng database thật.
5. Giữ nguyên hai biến cũ `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`. Cả ba phải thuộc cùng Supabase project.
6. KHÔNG dán khóa bí mật vào GitHub, JavaScript, chat, ảnh chụp màn hình hoặc SQL Editor. Chỉ nhập trực tiếp vào Vercel. Khóa có quyền cao, phải bảo vệ và xoay vòng nếu bị lộ. Build không nhúng biến này vào HTML. Không cần khóa bí mật để chỉ xem hoặc thêm/sửa; nếu chưa có thì xóa bị từ chối an toàn.

Tham khảo: https://supabase.com/docs/guides/getting-started/api-keys ; https://vercel.com/docs/functions/runtimes/node-js

## 4. SQL Migration (chỉ một file nâng cấp)
1. Supabase → SQL Editor → New query. Mở `supabase/05-UPGRADE-VIP-PRO.sql` bằng Notepad/VS Code. Ctrl+A, Ctrl+C, dán nguyên file. Kiểm tra có `begin;` và dòng cuối `commit;`. Không chạy phần bôi đen, không tách giữa các cặp `$$` hay `$vip$`.
2. Nhấn Run. Nếu cảnh báo Potential issue detected, kiểm tra đúng file và đã sao lưu trước khi xác nhận. Migration tạo hai bảng bảo vệ RLS, thay hàm RPC. Không có DROP TABLE/TRUNCATE hoặc lệnh xóa các bản ghi nghiệp vụ. Transaction giúp tránh áp dụng một nửa nếu lỗi SQL.
3. Mở New query và chạy `supabase/06-KIEM-TRA-VIP-PRO.sql`. Đối chiếu số bản ghi trước/sau và kết quả cột `MUST_BE_TRUE/FALSE`. Đặc biệt direct delete cho authenticated và anon phải false; service_delete phải true. `authenticated_finance_entry=true` là quyền gọi hàm, hàm vẫn tự kiểm tra role admin/leader. Bảng đọc thông báo/lịch sử kinh phí RLS true.
4. Nếu lỗi, dừng nâng cấp, lưu nguyên thông báo và gửi kỹ thuật. Không chạy lại toàn bộ SQL setup hoặc tự cấp quyền rộng hơn. Nếu transaction đã thất bại, dùng query mới để kiểm tra trước khi tiếp tục.

## 5. Cập nhật GitHub và Vercel
1. Giải nén `MCMS-VIP-PRO-v4.0-Vercel.zip`. Mở repository đang kết nối: https://github.com/clbtruyenthongpmn-ai/clbtruyenthong .
2. Tải các file/thư mục bên trong ZIP lên đúng vị trí gốc repository (không upload ZIP). Cần bảo đảm `api/finance-delete.js`, `src/v4.js`, `src/cloud.js`, `src/v3.js`, `src/index.template.html`, `build.mjs`, `package.json`, `package-lock.json`, `public/`, `vercel.json` được cập nhật. Logo giữ nguyên. Commit changes. Nếu dùng Git CLI, `git status` rồi commit/push sau khi chép mã mới; không upload `.env` hoặc bản sao dữ liệu.
3. Vercel → Project MCMS → Settings → Build and Deployment: Framework Other; Build Command `npm run build`; Output Directory `dist`; Root Directory `./` nếu mã nguồn ở gốc; Install mặc định.
4. Kiểm tra cả ba biến môi trường Production đã lưu. Vercel tự build khi commit; nếu biến được thêm sau lần deploy thì Redeploy Production (bỏ cache nếu cần). Build log phải có `mcms-my-ngai@4.0.0`, `Built dist/index.html; mode: online configured`. Build thành công chưa chứng minh kết nối SQL hoặc secret đúng.
5. Mở tên miền Production, kiểm tra ứng dụng có `VIP PRO v4.0`. Ctrl+F5 hoặc thử cửa sổ ẩn danh. PWA dùng network-first cho HTML, cache v4 mới cho icon. Nếu đã cài PWA cũ, mở online rồi tải lại; nếu vẫn cũ, gỡ PWA/cài lại từ website (không xóa cơ sở dữ liệu Supabase).
6. Vercel deployment phải có Function `/api/finance-delete`. Truy cập đường dẫn này bằng GET sẽ nhận JSON 405 `Chỉ hỗ trợ POST`, không phải trang 404. Không thử POST trực tiếp bằng mật khẩu trên console.

## 6. Vận hành / nghiệm thu
1. Admin cũ và leader đăng nhập. Không tạo lại tài khoản nếu đã có role hợp lệ. Kiểm tra Dashboard và số dư với bản cũ. Bảo đảm không còn mục Nhịp độ hoạt động.
2. Leader vào Kinh phí → Thêm thu/Thêm chi → lưu giao dịch thử. Không có trường quỹ hay duyệt. Sửa nội dung/số tiền, nhập lý do. Kiểm tra số dư thay đổi.
3. Thử xóa giao dịch thử: nhập lý do, nhập mật khẩu sai (phải từ chối, không thay số dư); nhập đúng mật khẩu tài khoản đang đăng nhập (phải xóa khỏi sổ và có lịch sử). Không thử với giao dịch thật.
4. Đăng nhập manager và member ở hai cửa sổ riêng, xác nhận Dashboard xem tổng tài chính, không có menu Kinh phí/chứng từ/lịch sử. Xem nhân sự theo ban/cá nhân; kiểm tra lịch và thiết bị. Kiểm tra khách không nhận tổng thu chi.
5. Leader tạo thông báo thử (nội bộ nếu chọn Công khai Không). Member thấy badge, mở thông báo → Đã đọc, badge giảm. Leader chọn Ai chưa đọc; thấy đúng tài khoản. Sửa thông báo và thử lại. Có thể bật thông báo thiết bị trong trang Thông báo hoặc Nhắc việc. App đóng không nhận Web Push.
6. Kiểm tra QR, đăng ký/mượn trả, Cron, kho báo cáo, xuất Excel/Word/PDF và Realtime như v3. Kiểm tra cả desktop, Android, iPad/iPhone thực tế. Các bản chụp kho báo cáo cũ không tự ghi đè khi sửa kinh phí; dùng Báo cáo trực tiếp để xuất số liệu đã cập nhật.
7. Thử lỗi đăng nhập sai mật khẩu, tắt mạng và tài khoản chưa cấp quyền. Màn hình phải giữ email, xóa mật khẩu và báo nguyên nhân. Supabase không phân biệt email không tồn tại với mật khẩu sai vì bảo mật.
8. Backup JSON vẫn hỗ trợ nghiệp vụ thông thường; **không phục hồi sổ tài chính khác qua hàm ghi tổng thể**, tránh bỏ qua mật khẩu xác nhận xóa. Nếu cần phục hồi sổ tài chính từ bản sao, quản trị viên database cần quy trình riêng, đối chiếu và sao lưu trước. Bảng lịch sử kiểm toán và biên nhận thông báo cần backup hạ tầng database.

## 7. Tra cứu lỗi
| Hiện tượng | Cách xử lý |
|---|---|
| Invalid login credentials | Kiểm tra email/mật khẩu Auth đúng project; không dùng mật khẩu Vercel hoặc DB. Supabase không xác định chính xác email hay mật khẩu sai. |
| Không thể kết nối / timeout | Kiểm tra Internet, DNS/VPN, trạng thái Supabase, URL/key đúng project. |
| Auth thành công nhưng không tải quyền | Kiểm tra mcms_roles, hồ sơ thành viên đang hoạt động, SQL 05 đã hoàn tất và PGRST/RPC. |
| Chưa có dữ liệu VIP PRO | Chạy đúng migration 05 trên đúng project và kiểm tra 06; không chạy lại setup cũ. |
| Chưa cấu hình SUPABASE_SECRET_KEY | Tạo biến Secret Production và Redeploy. Không dùng service_role ở biến publishable. |
| Function /api/finance-delete 404 | Kiểm tra file api/finance-delete.js ở gốc GitHub, commit/deploy mới, Vercel Function được tạo. |
| Mật khẩu xác nhận không đúng | Nhập mật khẩu chính tài khoản đang đăng nhập; nếu Supabase Auth lỗi mạng, thử lại sau. |
| MCMS_CONFLICT | Nhấn Làm mới, kiểm tra giao dịch hiện tại rồi thao tác lại; không gửi lại nếu giao dịch đã thành công. |
| Số dư quỹ CLB không hợp lệ | Việc sửa/xóa làm âm quỹ ở một ngày ghi sổ. Đối chiếu lại số liệu, không bỏ kiểm tra. |
| Phiếu cũ chưa ghi sổ | Không tự tính vào tồn quỹ. Chỉ chỉnh sửa/ghi sổ sau khi đối chiếu chứng từ. |

## 8. Giới hạn và bảo mật
Vẫn sử dụng JSONB khoảng 8 MB, ảnh nội tuyến, chưa có Storage riêng. Kiểm thử UI và API cục bộ là mô phỏng, chưa chạy SQL trên PostgreSQL/Supabase thật, chưa deploy Vercel thật. Chưa có kiểm thử xâm nhập độc lập, MFA bắt buộc, CAPTCHA, Web Push nền. Secret key là khóa quyền cao, chỉ dùng server; thu hồi/đổi nếu lộ. Giữ quyền truy cập Vercel/Supabase cho người quản trị tin cậy. Không lưu dữ liệu thật vào bản demo hoặc repository.
