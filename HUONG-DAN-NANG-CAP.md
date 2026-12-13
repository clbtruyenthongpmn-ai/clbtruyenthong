# MCMS Online v3.0 — Hướng dẫn nâng cấp từ v2.0

**Phạm vi:** Dự án Vercel hiện tại và Supabase hiện tại. Không tạo lại dữ liệu. V3 dùng tiếp JSONB `mcms_state`, thêm cột vào `mcms_roles`, bảng QR, kho báo cáo và tín hiệu Realtime. Không chuyển sang Next.js hay 44 bảng. Không ghi đè dữ liệu bằng dữ liệu demo. Mã nguồn dùng logo gốc của CLB.

## A. Sao lưu và kiểm thử trước
1. Đăng nhập Admin trên v2 → Sao lưu & phục hồi → Tải JSON. Lưu tệp tại thư mục an toàn; không upload GitHub. JSON không chứa Auth, role mapping hoặc toàn bộ hạ tầng. Nếu có thể, tạo bản sao database theo công cụ quản trị Supabase trước khi nâng cấp.
2. Lưu danh sách role hiện có từ `select * from public.mcms_roles;` vào nơi an toàn. Giữ commit v2.0 để rollback giao diện. Không chạy `00-SETUP-NEW-PROJECT.sql` trên project đang dùng.
3. Ưu tiên tạo project Supabase kiểm thử và chạy `00-SETUP-NEW-PROJECT.sql`, sau đó `01-UPGRADE-v3.sql`. Dùng dữ liệu giả và tài khoản thử. Vercel Preview nên dùng project DB thử riêng. SQL v3 chưa được chạy thực tế trong môi trường tạo gói.
4. Trên DB hiện tại, chạy `00-PREFLIGHT.sql` (chỉ đọc). Lưu số lượng bản ghi. Nếu truy vấn tồn kho trả về dòng, xử lý thực tế mượn quá số lượng trước khi nâng cấp.

## B. Nâng cấp Supabase hiện tại
1. https://supabase.com/dashboard → Project của CLB → SQL Editor → New query.
2. Mở `supabase/01-UPGRADE-v3.sql` bằng Notepad/VS Code. Ctrl+A, Ctrl+C. Dán toàn bộ, bỏ chọn vùng text. File có BEGIN/COMMIT, không tách giữa hàm. Run. Nếu lỗi: không chạy tiếp, gửi nguyên thông báo lỗi. Không xóa bảng. Migration thiết kế chạy lại an toàn với schema v2 chuẩn, nhưng chưa xác nhận trên project thực.
3. Chạy `04-KIEM-TRA.sql`. Kiểm tra số lượng thành viên, thiết bị, kinh phí bằng trước khi chạy. Kiểm tra RLS true và publication có **mcms_signal**, tuyệt đối không thêm mcms_state hoặc mcms_roles vào publication. Nếu chưa có mcms_signal, Supabase Dashboard → Database/Replication (hoặc Publications) bật bảng này cho supabase_realtime; hoặc chạy `ALTER PUBLICATION supabase_realtime ADD TABLE public.mcms_signal;` một lần nếu publication tồn tại và bảng chưa được thêm.
4. Bật Cron: Supabase Dashboard → Integrations → Cron → Enable pg_cron (hoặc Database → Extensions → pg_cron). Chạy `02-CRON.sql`. Nếu chưa hỗ trợ Cron, vẫn dùng báo cáo trực tiếp; chạy `select public.mcms_v3_run_reports();` trong SQL Editor để tạo bản chụp gần nhất.
5. Kiểm tra `select jobname,schedule,active from cron.job where jobname='mcms-v3-periodic-reports';`. Lịch mặc định 17:15 UTC = 00:15 ngày hôm sau tại VN; nếu cron timezone khác UTC, điều chỉnh. Cron tạo 3 kỳ gần nhất đã kết thúc, không ghi đè bản chụp cũ. Kiểm tra lịch sử job và lỗi trong Cron Dashboard. Muốn bổ sung kỳ cũ chạy `select public.mcms_v3_archive_period('month','2026-10-01'::date);` (thay kỳ, quarter/year cũng được). Bản chụp là số liệu tại lúc chạy, không phải lịch sử bất biến tại ngày kết thúc nếu tạo muộn. Số liệu thành viên/thiết bị là hiện trạng lúc lập. Nhiệm vụ tính theo hạn, điểm danh theo ngày hoạt động, mượn theo ngày dự kiến; không suy diễn ngày hoàn thành nếu v2 không ghi.

## C. Cập nhật GitHub và Vercel
1. Giải nén ZIP. Mở Repository `clbtruyenthong` hiện có. Cập nhật **các tệp ở cấp gốc** và các thư mục `src/`, `public/`, `branding/`. Không upload nguyên ZIP, `dist/`, `node_modules/`, dữ liệu backup hay .env thật. Tệp `supabase/` chỉ là mã migration, có thể lưu trong repo riêng tư. Có thể giữ tệp v2 cũ không dùng nhưng không chạy lại SQL v2.
2. Add file → Upload files → kéo các tệp/thư mục đúng vị trí → Commit changes. Nếu GitHub web không giữ cây thư mục, dùng Git trên Windows (`git clone ...`, copy file đã giải nén vào repo, `git add .`, `git commit -m "Upgrade MCMS v3.0"`, `git push`).
3. Vercel → Project đang sử dụng → Settings → Build and Deployment: Framework Other; Root Directory `./` nếu package.json ở gốc; Build Command `npm run build`; Output `dist`; Install mặc định. `vercel.json` cũng đã cấu hình. Không cần tạo project mới.
4. Environment Variables giữ nguyên `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` cho Production. Tên biến là chữ cố định; Value là URL và publishable key riêng biệt. Không dùng service_role/secret. Build mới sẽ dừng nếu thiếu biến khi VERCEL=1. Không copy key vào mã nguồn.
5. Deployments → commit mới → Production → kiểm tra Ready và Build Logs:
```
SUPABASE_URL: OK
SUPABASE_PUBLISHABLE_KEY: OK
Built dist/index.html; mode: online configured
```
6. Mở đúng tên miền production, Ctrl+F5. Đăng nhập tài khoản admin cũ. Không cần đổi Site URL nếu vẫn tên miền cũ. Nếu dùng tên miền mới thì Supabase Authentication → URL Configuration → Site URL cập nhật tương ứng. Không đăng nhập nếu giao diện còn v2.0; kiểm tra bản deploy mới.
7. Khi có lỗi: nếu lỗi frontend, rollback deployment v2 trong Vercel. V2 không hiểu 2 vai trò mới nên người dùng manager/member sẽ không dùng được giao diện cũ. SQL v3 giữ các hàm v2 tương thích admin/leader. Không tự chạy lại SQL v2 để rollback, vì sẽ mất logic kiểm tra mới. Không phục hồi dữ liệu cũ nếu đã có phát sinh mới.

## D. Bốn nhóm tài khoản
- Admin: toàn quyền nghiệp vụ, tài chính, báo cáo, backup, cài đặt. Tạo tài khoản Auth/cấp role trong Supabase SQL Editor, không tự nâng quyền qua trình duyệt.
- Leader: quản lý toàn CLB trừ tài chính, backup, cài đặt/audit. Có báo cáo nghiệp vụ (không tiền), phát QR, duyệt yêu cầu.
- Manager: quản lý **một ban** được gắn tài khoản. Xem thông tin nghiệp vụ thành viên của ban (không xem số điện thoại/địa chỉ riêng của người khác), giao nhiệm vụ, cập nhật tiến độ và hoàn thành nhiệm vụ trong ban; tự đăng ký hoạt động/mượn thiết bị; không được sửa toàn bộ hồ sơ ban hoặc duyệt tài chính.
- Member: xem hồ sơ bản thân, nhiệm vụ, sản phẩm liên quan, lịch công khai, thiết bị đã công khai trong nội bộ, đăng ký hoạt động/mượn, cập nhật tiến độ/gửi duyệt nhiệm vụ, tự xác nhận QR. Không sửa hồ sơ tự do, không tự xác nhận hoàn thành nhiệm vụ.
- Guest: vẫn xem nội dung công khai và gửi đăng ký công khai như v2.

Cách cấp quyền:
1. Admin tạo hồ sơ thành viên, gắn ban chuyên môn đang hoạt động (nếu chưa có). Trạng thái hồ sơ Đang hoạt động.
2. Supabase → Authentication → Users → Add user. Email thật, mật khẩu mạnh, xác nhận email nếu phù hợp. Không đăng ký Auth tự do. Có thể dùng tài khoản cũ.
3. MCMS → Cài đặt → Công cụ SQL cấp quyền: điền email; chọn vai trò; chọn hồ sơ liên kết và ban nếu manager. Nhấn Tạo SQL → Sao chép SQL. Dán và chạy ở Supabase SQL Editor. Kết quả RETURNING phải có một dòng. Không chạy mã giả chưa thay giá trị.
4. Mỗi hồ sơ gắn tối đa một tài khoản. Manager phải thuộc ban được giao, member bắt buộc có hồ sơ. Admin/leader cũng cần gắn hồ sơ nếu muốn tự quét QR. Thay vai trò bằng cách tạo lại SQL; giữ tối thiểu một admin hoạt động. Kiểm tra bằng `03-CAP-QUYEN.sql` (các SELECT).
5. Nếu thu hồi quyền, xóa hàng tương ứng trong mcms_roles bằng SQL Editor; không xóa hồ sơ. Nếu chuyển ban/ngừng hoạt động hồ sơ, quyền manager/member không còn hợp lệ theo kiểm tra tại DB. Đăng xuất/đăng nhập lại.

## E. QR điểm danh và mượn trả
- Thành viên đăng nhập → Lịch hoạt động → Đăng ký. Lãnh đạo/Admin → Đăng ký / điểm danh → Sửa trạng thái thành Đã xác nhận, chọn đúng hồ sơ nếu đăng ký công khai.
- Trong khung giờ sự kiện ±30 phút, lãnh đạo/Admin → Lịch hoạt động → QR điểm danh. QR có hạn 10 phút; tạo mã mới sẽ vô hiệu mã cũ cùng hoạt động. Thành viên dùng Camera điện thoại quét QR, mở website, đăng nhập (nếu chưa đăng nhập), nhấn Xác nhận QR. Hệ thống kiểm tra đăng ký đã xác nhận và không cho điểm danh lần hai.
- Mượn: thành viên → Trang thiết bị → Đăng ký mượn, nhập số lượng và ngày. Admin/leader → Mượn–trả → QR nhận ở phiếu Chờ duyệt. Việc phát QR là bước cho phép bàn giao. Khi nhận thực tế, người mượn quét và xác nhận tình trạng; hệ thống kiểm tra đúng tài khoản, ngày nhận, trạng thái và số lượng còn khả dụng, chuyển sang Đang mượn. QR trả tương tự, chuyển Đã trả, ghi ngày giờ và tình trạng. Mã nhận/trả chỉ dùng một lần. Nhân sự có quyền vẫn có thao tác thủ công v2.
- QR không thu GPS, không chứng minh có mặt; chỉ hiển thị tại nơi bàn giao/điểm danh, không gửi công khai. Không cần bật camera permission của web vì dùng camera mặc định của điện thoại; có thể dán link/mã trong trang Quét QR.

## F. Báo cáo, thông báo và PWA
- Báo cáo: chọn tháng tham chiếu → Tháng, Quý hoặc Năm. Xuất Excel/Word/CSV hoặc in PDF. Admin có tài chính; leader không có số tiền. Kho báo cáo định kỳ lấy bản chụp từ DB, xem và tải Excel. Cron tạo bản chụp mỗi ngày cho kỳ vừa kết thúc, bỏ qua kỳ đã có. Nhận xét, hạn chế, phương hướng vẫn cần người phụ trách nhập và kiểm duyệt.
- Nhắc việc tự động: menu Nhắc việc tự động hiển thị nhiệm vụ/thiết bị đến hạn 3 ngày, quá hạn, hoạt động sắp tới, hồ sơ chờ duyệt theo phạm vi. Bật thông báo thiết bị nếu trình duyệt cho phép; chỉ khi app đang mở, không có Web Push/email nền.
- Realtime: app đăng nhập kết nối Supabase WebSocket đến bảng mcms_signal. Khi có cập nhật app gọi lại RPC đọc theo quyền. Nếu socket thất bại, thăm dò ~25 giây khi app mở, hoạt động và không chỉnh sửa biểu mẫu; chờ đóng modal trước khi cập nhật. Không dùng Realtime để truyền toàn bộ hồ sơ. Dữ liệu khách làm mới thủ công.
- PWA: Chrome/Edge chọn Cài ứng dụng (thanh địa chỉ hoặc menu); Android Chrome thêm vào màn hình chính; iPhone/iPad Safari → Chia sẻ → Thêm vào MH chính. Menu Cài ứng dụng hướng dẫn. Cache chỉ tài nguyên công khai/màn hình ngoại tuyến; không cache API/nội dung nội bộ, không sửa ngoại tuyến.

## G. Nghiệm thu và giới hạn
Kiểm tra với 4 tài khoản, 2 ban, 2 thiết bị giả: admin/leader CRUD như v2; manager không thấy người ngoài ban; member chỉ thấy hồ sơ mình; gọi API ghi toàn bộ với member phải bị từ chối; thử đổi member_id từ trình duyệt không có tác dụng; QR hết hạn, sai tài khoản, trùng điểm danh, mượn quá số lượng phải lỗi; tài khoản A sửa, B tự cập nhật; thử mất mạng, cài PWA, Cron tạo kỳ; xuất báo cáo đối chiếu sổ quỹ. Xem KIEM-THU.md.
Hệ thống vẫn là JSONB tập trung, giới hạn 8 MB và ảnh nội tuyến. Bảo mật được tăng cường bằng RPC/RLS, giới hạn phạm vi, mã QR ngắn hạn, cache an toàn và CSP; vẫn dùng inline JS v2, chưa kiểm thử xâm nhập, MFA chưa bắt buộc, biểu mẫu public chưa CAPTCHA, chưa có Storage riêng, khóa sổ kế toán hoặc Web Push nền. Không khẳng định sẵn sàng vận hành dữ liệu thật trước khi kiểm thử SQL/RLS trên project thật.
