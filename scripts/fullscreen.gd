class_name Fullscreen
extends RefCounted
## Bật / tắt toàn màn hình. Trên trình duyệt chỉ gọi được ngay sau một cú bấm của người chơi.

## iPhone (Safari) không cho trang web tự mở toàn màn hình.
const UNSUPPORTED := "Trình duyệt này không cho mở toàn màn hình. Trên iPhone: bấm Chia sẻ, chọn \"Thêm vào MH chính\" rồi mở game từ biểu tượng đó."


static func is_on() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static func supported() -> bool:
	if not OS.has_feature("web"):
		return true
	return bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true))


## False nếu trình duyệt không hỗ trợ.
static func toggle() -> bool:
	if not supported():
		return false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_on() else DisplayServer.WINDOW_MODE_FULLSCREEN)
	return true
