# Văn phòng theo dõi tiến độ: kế hoạch

Trạng thái: **chưa viết code**. Người dùng đã bật quyền cài gói npm, cần làm tiếp trong chat mới.

## Mục tiêu
Giao diện văn phòng pixel cho 4 vai (Db, Be, Fe, Điều phối), lấy tiến độ từ Notion, deploy Render free.
Chỉ dùng dịch vụ miễn phí. Token Notion chỉ nằm ở máy chủ.
Không chạy Claude trong app, không gom tài khoản Claude, không quản lý token Claude.

## Nguồn
- Mã nền: https://github.com/pablodelucca/pixel-agents (MIT, đã đọc ở commit 746663c). Giữ LICENSE và ghi công tác giả hình.
- Notion: trang "Dự án: Thám vụ tử án" và "Hướng dẫn cho Claude" (vai trò, trạng thái task).

## Hành vi
| Trạng thái task | Nhân vật |
| --- | --- |
| Doing | ngồi gõ, hiện tên task |
| Blocked, Cần sửa | bong bóng báo cần người dùng |
| To do, Chờ tích hợp, Done | đi dạo |

Bảng tiến độ: % theo hạng mục, task chia theo To do, Doing, Chờ tích hợp, Done, Blocked, Cần sửa.
Mỗi vai có nút "Copy lệnh giao việc" và "Mở Claude".

## Thay đổi
- `core/`: không sửa.
- `server/src/notion/`: `notionCli.ts` (khởi động, không terminal/hook), `notionClient.ts` (chỉ đọc),
  `boardSync.ts` (cập nhật ~30 giây khi có người xem), `auth.ts` (mật khẩu cho web và `/ws`).
- `server/src/httpServer.ts`: lớp mật khẩu và `GET /api/board`.
- `esbuild.js`: build `dist/notion-cli.js`.
- `webview-ui/`: `BoardPanel.tsx`, gắn vào `App.tsx`.
- `render.yaml`: `NOTION_TOKEN`, `NOTION_DATA_SOURCE_ID`, `DASHBOARD_PASSWORD`.

## Còn thiếu
Bảng Tasks trong Notion chưa tạo xong. Cấu trúc dự kiến: Tên, Hạng mục, Trạng thái, Phụ thuộc,
Kết quả, Phản hồi, Đọc thêm, Nhánh. Người dùng duyệt trước khi tạo.
Trong lúc chờ, phát triển và test bằng dữ liệu mẫu.
