# Hướng dẫn triển khai MCMS VIP PRO v11.0

Dành cho CLB Truyền thông Đoàn phường Mỹ Ngãi.

## 1. Chuẩn bị
- Sao lưu dữ liệu từ MCMS (Admin → Sao lưu) và nếu có quyền, backup database Supabase. Ghi lại commit GitHub đang chạy, giữ deployment Vercel cũ.
- Xác nhận đúng Supabase project ref: eiurraqmyatowztcprcm; repository clbtruyenthongpmn-ai/clbtruyenthong; website quanlyclbtruyenthong.vercel.app.
- Bản này cần đã chạy SQL 18 v10. Nếu còn v8 hoặc v9, chạy các SQL nâng cấp thiếu theo hướng dẫn lưu trữ; không chạy lại toàn bộ từ đầu. Không cần chạy SQL 19 cũ nếu Cron đã bật.

## 2. Cập nhật Supabase
Mở SQL Editor → New query, dán nguyên nội dung từng file, Run theo thứ tự:
1. **21-UPGRADE-v11.sql**: tạo bảng riêng cho cấu hình quyền và tệp chat, thay đổi quyền điểm danh; giữ hồ sơ hoạt động/công việc/kinh phí.
2. **22-CRON-v11.sql**: chạy lịch đóng hoạt động mỗi phút và dọn tệp mỗi giờ (phút 15). Không cài lại pg_cron, không REVOKE CASCADE. Nếu chưa có Cron, bật tại Integrations → Cron; nếu báo lỗi 2BP01, không xóa quyền, kiểm tra Cron Integration hoặc liên hệ Supabase trước khi thử tiếp.
3. **23-KIEM-TRA-v11.sql**: kiểm tra RPC, quyền, cron.active. chief_configured có thể false trước khi chỉ định.
- Sau khi cron chạy, kiểm tra Integrations → Cron → Job runs. Tệp bị chặn tải đúng 30 ngày; nội dung nhị phân được thu dọn tối đa khoảng 1 giờ sau nếu job hoạt động. Tệp cũ v8 cũng bị xóa sau 30 ngày, kể cả các tệp đã quá hạn khi cập nhật. Sao lưu hoặc tải tệp cần giữ trước khi bật cron.
- Xóa không đồng nghĩa dung lượng hóa đơn/đĩa vật lý giảm ngay (Postgres cần vacuum, backup có thể giữ lịch sử theo chính sách riêng).

## 3. Cập nhật mã nguồn
Giải nén ZIP. Đưa toàn bộ các file mã nguồn ở gốc (không phải bọc thêm thư mục) vào repository GitHub hiện hữu, commit với tên v11.0. Không đưa .env thật, key bí mật hoặc dữ liệu backup lên repo.
Giữ các biến môi trường SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY và các biến API server-side hiện hữu trong Vercel. Không thêm key mới. Vercel sẽ build tự động sau commit; nếu cần chọn Deployments → Redeploy. Khi build lỗi, gửi log đầy đủ.
Trình duyệt tải lại Ctrl+F5. App PWA cập nhật service worker phiên bản mới. 

## 4. Chỉ định Chủ nhiệm (bắt buộc)
Đăng nhập Admin → Cài đặt → Quyền điểm danh → Chọn tài khoản Chủ nhiệm. Chọn đúng email của Chủ nhiệm (vai trò Admin hoặc Ban Chủ nhiệm đang hoạt động), xác nhận. Chỉ một tài khoản được chọn. Không tự suy đoán tên/email. Nếu không chỉ định, thao tác điểm danh bị khóa, kể cả Admin.
Nếu thay người phụ trách, vào cùng mục để chọn tài khoản thay thế. Đổi vai trò hoặc khóa tài khoản đã chọn sẽ khiến quyền điểm danh mất hiệu lực.
Chủ nhiệm vào Tham gia & điểm danh, chọn lịch đã bắt đầu, chọn Xác nhận từng người; có thể xử lý sau khi lịch kết thúc. Thành viên đăng ký một chạm tại lịch, xem trạng thái ở danh sách tham gia. Không dùng QR điểm danh; QR thiết bị vẫn còn.

## 5. Lịch và trang khách
Tuần có thanh 7 ngày, chỉ hiển thị những ngày có hoạt động chưa kết thúc; bấm ngày để xem riêng. Lịch đã qua hoặc hủy không xuất hiện ở Ngày/Tuần; mục Danh sách có lịch sử riêng. Tháng vẫn giữ lịch sử để đối chiếu. Lịch đang diễn ra xuất hiện trước các lịch tương lai, theo thời gian bắt đầu. Dữ liệu cũ không bị xóa.
Trang khách hiển thị dữ liệu công khai hiện hữu, không tạo số liệu giả, không đưa tài chính/nhân sự nội bộ ra ngoài. Đăng ký tham gia trong giao diện mới dành cho tài khoản đăng nhập; đăng ký thành viên vẫn có trên trang khách.

## 6. Chat và bộ nhớ
- Gửi tin nhắn văn bản tối đa 2.000 ký tự, ghi chú 500 ký tự, màu và định dạng toàn tin (đậm/nghiêng/gạch chân). HTTPS link bấm được, không tự tải nội dung liên kết.
- Mỗi tin một tệp: JPG/JPEG/PNG/WebP ≤ 1 MiB; MP3/WAV/OGG/M4A ≤ 2 MiB; PDF/DOCX/TXT UTF-8 ≤ 512 KiB. Không hỗ trợ video/zip/exe. Bấm Tải tệp để lưu về thiết bị; không thu âm trực tiếp.
- Kho mới 30 MiB cho toàn CLB, kho tài liệu cũ v8 tối đa 10 MiB riêng. Tệp quá hạn không thể tải về, nội dung tự dọn qua Cron; tệp thu hồi bị xóa. Giữ tên tệp và thông báo hết hạn, tin nhắn văn bản thường và ghi chú để duy trì trao đổi; chỉ tệp văn bản đính kèm hết hạn. Nếu cần giữ tài liệu, lưu trên Drive trước khi hết hạn.
- Không gửi tệp lớn: gửi liên kết Google Drive, cấp đúng quyền người nhận. Không đưa tài liệu nhạy cảm lên public Drive.

## 7. Xác nhận sau deploy
- Tạo tài khoản thử hoặc dùng tài khoản hiện hữu: Admin, Chủ nhiệm đã chỉ định, một Ban Chủ nhiệm khác, thành viên, khách. Kiểm tra phân quyền.
- Lịch mẫu hôm nay/hôm qua/ngày mai, trong tuần, nhiều ngày; lịch hoàn thành và hủy, thứ tự giờ.
- Đăng ký một lần bằng thành viên, thử bấm lại; Chủ nhiệm xác nhận sau khi bắt đầu. Ban Chủ nhiệm khác/Admin không được chỉ định phải không thể duyệt.
- Gửi tệp mẫu nhỏ mỗi loại, chat nhóm/riêng, tải lại ở người nhận, thử tải ngoài cuộc trò chuyện (phải bị từ chối), thu hồi, kiểm tra job lịch sử.
- Kiểm tra lỗi mạng, đăng nhập, mất kết nối, đồng bộ 2 thiết bị, không mất bản nháp.
- Khuyến nghị chạy thử trên preview deployment trước khi áp dụng Production. Nếu cần quay lại trước khi bắt đầu dọn tệp, dừng job mcms-v11-expire-files và rollback deployment; không tự khôi phục bảng hoặc xóa dữ liệu theo các script cũ. Quyền Chủ nhiệm ở DB vẫn nghiêm ngặt.
