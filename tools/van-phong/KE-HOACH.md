# Văn phòng agent: kế hoạch

## Đã chốt
- Claude là agent chính, người dùng chạy tay ở từng tài khoản. App chỉ soạn phiếu giao việc.
- Gemini free là thực tập sinh: chỉ soạn nháp, người dùng duyệt mới ghi.
- Công cụ sẽ tách sang repo riêng khi người dùng tạo xong. Tạm nằm ở nhánh `tool/van-phong`.
- Tự viết giao diện pixel, không dùng mã hay hình của pixel-agents: gọn, không phụ thuộc thư viện.
- Việc gộp nhánh do chat Claude vai Điều phối làm; app chỉ đọc GitHub.

## Còn lại
- Tạo bảng Tasks thật và nối Notion.
- Deploy Render, chạy thử một task thật.
- Sau đó mới xét: báo qua Telegram, agent tự chạy.
