class_name GameSettings
extends RefCounted
## Tuỳ chọn của người chơi, lưu ở user://settings.cfg (trên web nằm trong IndexedDB của trình duyệt).
## quality: 0 tự động (điện thoại 75%, máy tính 100%), 1 thấp 60%, 2 vừa 80%, 3 cao 100% độ phân giải 3D.

const PATH := "user://settings.cfg"

static var quality: int = 0
static var look: float = 1.0
static var volume: float = 1.0
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("video", "quality", 0)), 0, 3)
	look = clampf(float(cfg.get_value("controls", "look", 1.0)), 0.5, 2.0)
	volume = clampf(float(cfg.get_value("audio", "volume", 1.0)), 0.0, 1.0)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", quality)
	cfg.set_value("controls", "look", look)
	cfg.set_value("audio", "volume", volume)
	cfg.save(PATH)


static func is_touch_device() -> bool:
	if OS.has_feature("mobile"):
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("(navigator.maxTouchPoints || 0) > 0 && window.matchMedia('(pointer: coarse)').matches", true))
	return false


static func render_scale() -> float:
	match quality:
		1: return 0.6
		2: return 0.8
		3: return 1.0
	return 0.75 if is_touch_device() else 1.0


## Áp dụng tuỳ chọn đã lưu: độ phân giải 3D của viewport và âm lượng tổng.
static func apply(viewport: Viewport) -> void:
	ensure_loaded()
	var s := render_scale()
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = s
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
