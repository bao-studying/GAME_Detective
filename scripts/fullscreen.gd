class_name Fullscreen
extends RefCounted
## Bật / tắt toàn màn hình. Trên trình duyệt chỉ gọi được ngay sau một cú bấm của người chơi.

## iPhone (Safari) không cho trang web tự mở toàn màn hình.
const UNSUPPORTED := "Trình duyệt này không cho mở toàn màn hình. Trên iPhone: bấm Chia sẻ, chọn \"Thêm vào MH chính\" rồi mở game từ biểu tượng đó."


const _ENTER_OR_EXIT := """(function(){
	var on = document.fullscreenElement || document.webkitFullscreenElement;
	var el = on ? document : document.documentElement;
	var f = on ? (el.exitFullscreen || el.webkitExitFullscreen) : (el.requestFullscreen || el.webkitRequestFullscreen);
	var p = f.call(el);
	if (p) p.catch(function(){});
})()"""


## Trên web phải phóng cả trang, không dùng DisplayServer: Godot chỉ phóng riêng canvas, còn ô nhập ẩn
## dùng để gọi bàn phím điện thoại nằm ngoài canvas nên toàn màn hình thì không gõ được.
static func is_on() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("!!(document.fullscreenElement || document.webkitFullscreenElement)", true))
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static func supported() -> bool:
	if not OS.has_feature("web"):
		return true
	return bool(JavaScriptBridge.eval("!!(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true))


## False nếu trình duyệt không hỗ trợ.
static func toggle() -> bool:
	if not supported():
		return false
	if OS.has_feature("web"):
		JavaScriptBridge.eval(_ENTER_OR_EXIT, true)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_on() else DisplayServer.WINDOW_MODE_FULLSCREEN)
	return true
