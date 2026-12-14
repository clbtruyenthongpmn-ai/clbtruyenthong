# MCMS VIP PRO v4.0 — kết quả kiểm thử cục bộ

## Đã thực hiện
- `npm test`: 13/13 đạt. 4 kiểm thử build/cấu hình, 7 kiểm thử Vercel Function với upstream Auth/RPC giả lập, 2 kiểm tra tĩnh SQL (giao dịch, cặp dollar quote, cấp quyền và guard ghi sổ). Có test từ chối sai mật khẩu, người không có quyền, sai danh tính, thiếu secret, xung đột, GET không hợp lệ; kiểm tra secret không được đưa vào HTML.
- Kiểm tra cú pháp JavaScript của HTML đã build, v3.js, v4.js và function server.
- `python tests/v4_mock.py` với Chromium: Dashboard admin, leader thêm/sửa kinh phí, xác nhận xóa đúng/sai mật khẩu (API mô phỏng), danh sách chưa đọc, member chỉ nhận tổng tài chính, mark read, yêu cầu mượn/QR, màn hình 390px, thông báo lỗi credentials/mạng và không có lỗi JavaScript. Tất cả 10 nhóm kiểm thử đạt.
- Ảnh chụp Dashboard là giao diện thực tế từ Chromium với dữ liệu minh họa; không phải dữ liệu thật.

## Chưa kiểm thử
- Không có PostgreSQL server trong môi trường kiểm thử, nên **SQL migration chưa được thực thi**; kiểm tra tĩnh không chứng minh SQL chạy đúng hoặc RLS an toàn trong thực tế.
- Chưa xác thực thật với Supabase Auth, chưa gọi Vercel Function thật, chưa chạy Cron, WebSocket, kiểm thử nhiều người dùng thật hay PWA trên iOS/Android thật. Chưa kiểm thử xâm nhập độc lập.
- Các kiểm thử cũ v3 có giả định leader không có quyền tài chính và menu không thu gọn; được lưu tham khảo trong tests/legacy, không thuộc bài kiểm thử v4.

## Cách chạy lại
```bash
npm test
SUPABASE_URL=https://mcms-test.supabase.co SUPABASE_PUBLISHABLE_KEY=sb_publishable_test npm run build
python tests/v4_mock.py
```
Python test cần Playwright + Chromium, có thể đặt CHROMIUM_PATH. Không dùng thông tin Supabase thật cho các bài mock. Khi nghiệm thu, ưu tiên một project test riêng với dữ liệu giả. Chỉ đưa vào sử dụng chính thức khi kiểm tra SQL thực tế, phân quyền và xóa có mật khẩu đạt.
