# MCMS VIP PRO v11.0.1 — sửa lỗi YouTube 153 và ảnh đại diện sản phẩm

## Nguyên nhân
- Vercel đặt Referrer-Policy: no-referrer, không cung cấp HTTP Referer khi trình phát nhúng YouTube yêu cầu nhận dạng nguồn. Lỗi 153 được YouTube mô tả tại https://developers.google.com/youtube/iframe_api_reference#onError .
- Trang chủ v11.0 nhận ảnh base64 nội tuyến nhưng không nhận dạng tham chiếu `storage:<hash>.webp/png/jpeg`, mặc dù màn hình chi tiết đã dùng cơ chế ký URL ảnh.

## Sửa đổi
- Header Vercel và iframe YouTube sử dụng strict-origin-when-cross-origin; khi chuyển sang trang HTTPS khác chỉ chia sẻ origin, không gửi đường dẫn/truy vấn. Trình phát giữ youtube-nocookie; có nút mở video trên YouTube riêng nếu nhúng bị chặn.
- Chuẩn hóa link YouTube watch, youtu.be, Shorts, live, embed. Chỉ chấp nhận ID 11 ký tự từ tên miền YouTube hợp lệ.
- Trang chủ và thư viện sản phẩm dùng cùng bộ hiển thị ảnh; ưu tiên ảnh đã tải lên, có hỗ trợ ảnh base64 và ảnh Storage. Ảnh lỗi/chưa có dùng biểu tượng thay thế; cập nhật URL ký ngay trên thẻ khi tải xong, không render lại biểu mẫu đang nhập.
- Giữ kiểm tra quyền ký URL hiện tại, không công khai bucket ảnh, không thay đổi SQL hoặc nội dung người dùng.

## Cập nhật
Nếu đã triển khai v11.0:
1. Sao lưu commit GitHub đang dùng.
2. Giải nén MCMS-PATCH-v11.0.1.zip, chép đè file theo đúng đường dẫn (giữ nguyên thư mục src, public, tests).
3. Commit lên repository hiện tại. Vercel sẽ build; nếu cần chọn Deployments → Redeploy.
4. Mở website, Ctrl+F5; trên điện thoại đóng rồi mở lại PWA.
5. Kiểm tra video sản phẩm SP-0005, kiểm tra ảnh trang chủ/Thư viện/Sản phẩm và cả tài khoản khách. Không cần tải lại ảnh đã có.
Không chạy lại SQL 21,22,23; không thay biến môi trường. Nếu chưa cập nhật lên v11.0 thì dùng bộ nguồn đầy đủ v11.0.1 và triển khai SQL v11 lần đầu theo hướng dẫn gốc.

Nếu lỗi 153 vẫn xảy ra: xem Network của trình duyệt xác nhận Referrer-Policy tại URL website đã deploy là strict-origin-when-cross-origin, iframe đúng thuộc tính; thử trình duyệt không có tiện ích chặn theo dõi. Nếu lỗi 101/150, kiểm tra quyền cho phép nhúng trong YouTube Studio; nếu video riêng tư/hạn chế thì mở trực tiếp trên YouTube theo quyền hiện có.

Nếu ảnh vẫn không hiện: kiểm tra sản phẩm có ảnh và đang công khai, kiểm tra Network /api/media trả về urls (không gửi token hoặc key bí mật cho người khác). Sản phẩm chưa có ảnh vẫn hiển thị biểu tượng.

## Kiểm thử
- npm test: 72/72 đạt (66 hồi quy và 6 kiểm thử bản vá).
- npm run build thành công.
- Chưa chạy trực tiếp trên trình duyệt của website Vercel production, chưa kiểm tra luồng YouTube/Storage thực tế. Không thực hiện deploy từ đây.
