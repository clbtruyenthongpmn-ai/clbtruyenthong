# Báo cáo kiểm thử MCMS v2.0

Đã thực hiện trong môi trường tạo mã nguồn:
- Node.js build thành công khi không có cấu hình (hiển thị yêu cầu thiết lập) và có cấu hình công khai giả.
- Kiểm tra cú pháp JavaScript đã build bằng `node --check`.
- `npm test`: kiểm tra build, nhúng config, từ chối secret/service_role và URL không hợp lệ.
- Chromium/Playwright: nạp nội dung HTML trực tiếp với fetch và sessionStorage mô phỏng (môi trường chặn URL điều hướng); kiểm tra luồng đăng ký công khai, đăng nhập admin, thêm thành viên qua RPC giả, rollback khi xung đột, mở các phân hệ, tải Excel, giao diện rộng 390 px, đăng nhập leader và ẩn phân hệ cấm, không phát sinh lỗi JavaScript trong kịch bản.

**Chưa thực hiện:** chạy SQL trên PostgreSQL/Supabase thật, kiểm thử RLS/SECURITY DEFINER trực tiếp, kiểm thử API Auth thực tế, triển khai Vercel thật, tải đồng thời, pentest, kiểm thử trên iPhone/iPad vật lý. Không có thông tin truy cập project của người dùng. Các kiểm thử mock không chứng minh DB bảo mật hoặc kết nối thành công. Chạy `supabase/03-KIEM-TRA.sql` và nghiệm thu theo hướng dẫn trước khi dùng dữ liệu thật.

Giới hạn: hai bảng JSONB + roles; ảnh nội tuyến; max 8 MB; cập nhật bằng tải lại; chưa triển khai Storage riêng, phân quyền chi tiết, PWA, CAPTCHA, QR điểm danh, sao lưu định kỳ, khóa sổ. Bản v2 có hai vai trò quản lý và một chế độ khách, không phải 44 bảng quan hệ như đặc tả mở rộng.
