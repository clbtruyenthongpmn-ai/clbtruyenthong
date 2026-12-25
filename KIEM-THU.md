# Kết quả kiểm thử MCMS VIP PRO v11.0
- Build: npm run build thành công (cấu hình local không có Supabase URL/key).
- Node tests: 66/66 pass (59 kiểm thử hồi quy, 7 kiểm thử v11).
- Kiểm thử v11: thứ tự lịch, lọc hoàn thành/hủy/hết giờ, lịch ngày-only, kiểm tra tĩnh SQL quyền duy nhất, hạn tệp và quota, Cron không tạo lại extension, trang khách chỉ lấy dữ liệu công khai.
- Kiểm tra tích hợp tất cả adapter JS bằng VM thành công. 
- Thử chạy trình duyệt Playwright thất bại vì môi trường thiếu executable Chromium thực tế. Chưa xác nhận trực quan trên desktop/mobile.
- Chưa thực thi SQL trên PostgreSQL/Supabase thật, chưa kiểm thử gửi tải tệp, Cron và phân quyền nhiều tài khoản trên production; cần UAT theo hướng dẫn.
- Không có số đo latency production. Các tối ưu đồng bộ v9 được giữ và tránh render khi bản nháp chat có dữ liệu.
