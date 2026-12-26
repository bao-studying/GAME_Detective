# Thám vụ tử án

Game thám tử 3D indie, làm bằng **Godot 4.7.1** (GDScript, renderer Compatibility).
Cốt truyện noir u tối, nét vẽ hoạt hoạ nhẹ nhàng. Mục tiêu: PC Windows, Android và bản web demo (itch.io).

> Trạng thái hiện tại: **khung dự án + không gian chính là Văn phòng thám tử** (`scenes/locations/detective_office.tscn`,
> dựng bởi `scripts/office_decor.gd`): bàn máy chữ, bảng liên kết dây đỏ, tủ hồ sơ, két sắt, cửa kính "DETECTIVE RONK".
> Nhặt đèn pin vàng cạnh cửa ra vào (phím R bật/tắt, F nhặt/ghi chép), xem bảng liên kết. Mọi vật chứng nằm ở hiện trường, không ở văn phòng.
> Đèn pin và bàn tay cầm đèn góc nhìn thứ nhất: `scripts/flashlight_mesh.gd` (mô hình) + `scripts/flashlight_viewmodel.gd`.
> Căn nhà phố cũ (`scenes/locations/crime_area.tscn`) vẫn còn trong repo nhưng không còn nằm trong `main.tscn`.

## Chạy thử trên máy

1. Cài [Godot 4.7.1](https://godotengine.org/download) (bản thường, không cần .NET).
2. Mở `project.godot`, nhấn **F5**.
3. Điều khiển: mũi tên để di chuyển; `Q`/`E` xoay; `W`/`S` nhìn lên/xuống; `F` nhặt đồ, ghi chép vật chứng vào sổ tay (phải mang sổ trong giỏ; không mang vật chứng theo); `D` tương tác (công tắc đèn, NPC, sự kiện); `R` bật/tắt đèn pin; `G` ném món đang cầm (nhặt đèn pin khi tay không, hoặc lấy đồ từ ngăn kéo, là cầm luôn; muốn đổi món thì mở giỏ rồi bấm "Cầm trên tay"); `V` đổi góc nhìn; sổ tay lấy từ ngăn kéo bàn ở văn phòng (đứng trước bàn nhấn `D`, `←`/`→` chọn, `D` lấy), cầm trên tay rồi nhấn `D` để mở (sổ tay mở thẳng trang manh mối); muốn triệu tập ai thì mở máy tính, vào Mail công an, viết họ tên người đó rồi gửi; đứng trước bảng liên kết ở văn phòng nhấn `D` để mở bảng (kéo chỉ đỏ nối các vật chứng ăn khớp).
   Trên điện thoại (màn hình nằm ngang): đặt ngón tay vào nửa trái màn hình, joystick ảo xuất hiện đúng chỗ chạm
   và nhích theo ngón tay; đứng gần đồ vật rồi bấm nút trong cụm điều khiển (không chạm trực tiếp vào vật).

Toàn màn hình: Tùy chọn ở menu chính.

## Cấu trúc thư mục

| Thư mục | Nội dung |
| --- | --- |
| `scenes/` | Scene: `characters/`, `locations/`, `ui/`, và `main.tscn` |
| `scripts/` | Mã GDScript (`snake_case`) |
| `data/` | Dữ liệu manh mối, nghi phạm (JSON) |
| `dialogue/` | Hội thoại |
| `art/`, `audio/` | Hình ảnh, font, âm thanh (chỉ dùng asset miễn phí, ghi rõ giấy phép) |
| `addons/` | Add-on của Godot |

## Build và triển khai

Mỗi lần push lên `main`, GitHub Actions (`.github/workflows/export-web.yml`) sẽ:

1. Cài Godot 4.7.1 và export template web (bản không dùng thread, nên không cần header đặc biệt).
2. Xuất bản web vào `build/web`.
3. Lưu thành artifact `web-build` và đẩy lên nhánh **`web-build`**.

### Đưa lên Render (Static Site)

1. Render → **New** → **Static Site** → chọn repo này.
2. **Branch**: `web-build`. **Publish Directory**: `.`
3. **Build Command**: để trống (nếu Render yêu cầu, nhập `echo skip`).

Render sẽ tự deploy lại mỗi khi nhánh `web-build` có bản build mới.

### Đưa lên itch.io

Vào tab **Actions** → chọn lần chạy mới nhất → tải artifact `web-build` → nén nội dung thành `.zip` (file `index.html` ở gốc) → tải lên itch.io, chọn "This file will be played in the browser".

## Giấy phép asset

- Font **Black Ops One** (James Grieshaber, Eben Sorkin), giấy phép SIL OFL 1.1: xem `art/fonts/OFL-BlackOpsOne.txt`.

## Tạo lại texture và giấy sổ tay

Texture môi trường (`art/textures/`) và giấy sổ manh mối (`art/ui/`) do script tự vẽ, không dùng asset ngoài:
`python3 tools/make_textures.py` và `python3 tools/make_ui_art.py` (cần `numpy`, `Pillow`).
Font Lora Bold, Patrick Hand, Xanh Mono và Black Ops One đều theo giấy phép OFL (xem `art/fonts/OFL-*.txt`).

## Test logic

`godot --headless --path . --import` rồi `godot --headless --path . --script tests/test_case_progress.gd` (in `OK` và thoát mã 0 là đạt).
