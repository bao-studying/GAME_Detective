# Văn phòng agent

Công cụ điều hành dự án: xem task trong Notion, giao việc cho Claude, nhờ thực tập sinh AI chạy việc vặt.
Không cần cài thư viện nào (Node 20 trở lên).

- **Claude** làm dự án chính. Bạn bấm "Giao cho Claude", copy phiếu, dán vào chat ở tài khoản của vai đó.
  App không đăng nhập hay điều khiển Claude. Tài khoản đó phải nối được Notion và GitHub.
- **Thực tập sinh** (Gemini free) đọc task, ghi chú, kiểm tra task, tóm tắt tiến độ, đọc log lỗi, soạn task nháp.
  Chúng không tự ghi vào Notion hay GitHub. Bạn duyệt thì app mới ghi.

## Chạy thử (dữ liệu mẫu)

```
cd tools/van-phong
npm start        # http://localhost:10000
npm test
```

## Nối Notion thật

1. Vào https://www.notion.so/my-integrations tạo integration nội bộ, lấy token.
2. Mở trang "Dự án: Thám vụ tử án" → `...` → Connections → thêm integration đó.
3. Tạo bảng Tasks (một lần). ID trang là 32 ký tự cuối trong link trang:
   ```
   NOTION_TOKEN=... NOTION_PARENT_PAGE_ID=437c4afafef681a5ad9fc5a3b7603452 npm run setup-notion
   ```
4. Ghi lại `NOTION_DATA_SOURCE_ID` mà lệnh in ra.

Không dán token vào chat hay commit vào repo.

## Đưa lên Render (Web Service, gói Free)

| Mục | Giá trị |
| --- | --- |
| Branch | `tool/van-phong` |
| Root Directory | `tools/van-phong` |
| Build Command | `echo ok` |
| Start Command | `npm start` |

| Biến môi trường | Bắt buộc | Ý nghĩa |
| --- | --- | --- |
| `DASHBOARD_PASSWORD` | có | Mật khẩu vào web, đặt dài |
| `NOTION_TOKEN` | có (nếu dùng Notion) | Token integration |
| `NOTION_DATA_SOURCE_ID` | có (nếu dùng Notion) | ID bảng Tasks |
| `GEMINI_API_KEY` | không | Bật thực tập sinh |
| `GEMINI_MODELS` | không | Danh sách model, cách nhau bằng dấu phẩy |
| `GITHUB_REPO` | không | Mặc định `bao-studying/GAME_Detective` |
| `GITHUB_TOKEN` | không | Chỉ cần quyền đọc; cần khi repo riêng tư |

## Lưu ý

- Gemini gói miễn phí: Google được dùng nội dung gửi lên để cải thiện sản phẩm và có thể có người đọc.
  Đừng dán mật khẩu, token hay dữ liệu cá nhân vào ô của thực tập sinh.
- Render free ngủ khi không có truy cập, lần mở đầu sẽ chậm. Đăng nhập lại sau mỗi lần máy chủ khởi động.
- Đổi vai, thư mục, nhánh: sửa `lib/rules.js`.
