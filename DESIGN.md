# Giao diện — quy ước chung

Chốt dần theo từng màn. Hiện đã chốt: **HUD** (2026-12-24).

## HUD
- Kính mờ, **không viền**, bo tròn hết cỡ (`scripts/glass.gd`).
- Nút **chỉ có icon**, không chữ (`scripts/glass_button.gd`); icon trong `art/ui/icons/` (Lucide, giấy phép ISC; `throw.svg` tự vẽ).
- Góc phải dưới: Nhặt (to nhất), Dùng, Ném, Ý tưởng. Không có nút đèn pin riêng: cầm đèn rồi bấm Dùng để bật/tắt (bàn phím vẫn có `R`); cầm sổ tay bấm Dùng để mở sổ, cầm đơn bấm Dùng để viết đơn. Giỏ da cũ đứng một mình ở góc phải trên, không khung.
- Không hiện hình món đang cầm.
- Thông báo giữ chữ ngắn.

## Chú thích (2026-12-24)
Tương tác, kiểm tra / suy diễn, ý tưởng / nhiệm vụ, vật chứng / tài liệu dùng chung `scripts/note.gd`: giữa phía trên, chữ trắng dịu, không khung nền, nền tối mờ ôm theo nét chữ; Inter Light Italic (`art/fonts/Inter-LightItalic.otf`, OFL); cảm ứng dùng chữ to hơn (28, máy tính 22).

## Màu
| Vai trò | Giá trị |
| --- | --- |
| Kính (thường) | `#1C2733`, độ đục 42% |
| Kính (dùng được ngay) | `#F2B84B`, độ đục 88%, icon `#1C2733` |
| Icon / chữ | `#F4EBD9` |
| Túi đầy | `#D96B61` |

## Chữ
Inter nghiêng cho chú thích; Black Ops One cho tiêu đề; Xanh Mono cho chữ số và phím (cỡ nhỏ dễ đọc hơn).

## Ngăn kéo (2026-12-24)
- Camera cúi xuống, tay trái kéo ngăn ra; bên trong có sổ tay, đơn, kính lúp, chìa khoá, bút.
- Sổ tay và đơn là đồ trong giỏ như đèn pin.
- Mỗi món có nhãn kính mờ: ô icon, tên, cách lấy (theo ảnh tham chiếu của chủ dự án).
