extends Node
## Lưu và tải game bằng một file JSON trong thư mục dữ liệu người dùng (user://).
## Trên bản web, user:// nằm trong IndexedDB của trình duyệt.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
## Bản web ghi thêm một bản vào localStorage: ghi ngay lập tức, còn IndexedDB (user://) ghi trễ
## nên tải lại trang quá nhanh hay đóng tab có thể mất lần lưu cuối.
const WEB_KEY := "thamvu_save"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or not _web_read().is_empty()


func save_game(data: Dictionary) -> bool:
	# Giữ nguyên thứ tự khoá (sort_keys = false): thứ tự ghim là thứ tự chồng thẻ trên bảng.
	var text := JSON.stringify({"version": SAVE_VERSION, "saved_at": Time.get_unix_time_from_system(),
			"data": data}, "\t", false)
	var mirrored := _web_write(text)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Không thể ghi file lưu: %s" % error_string(FileAccess.get_open_error()))
		return mirrored
	file.store_string(text)
	file.close()
	return true


func load_game() -> Dictionary:
	var texts: Array[String] = [_web_read()]
	if FileAccess.file_exists(SAVE_PATH):
		texts.append(FileAccess.get_file_as_string(SAVE_PATH))
	return newest(texts)


## Trong các bản lưu đọc được, lấy phần dữ liệu của bản ghi sau cùng.
static func newest(texts: Array[String]) -> Dictionary:
	var best := {}
	var best_time := -1.0
	for text in texts:
		if text.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(text)
		if not (parsed is Dictionary and parsed.get("data") is Dictionary):
			push_warning("File lưu hỏng hoặc sai định dạng, bỏ qua.")
			continue
		var time := float(parsed.get("saved_at", 0.0))
		if time > best_time:
			best_time = time
			best = parsed["data"]
	return best


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{localStorage.removeItem('%s')}catch(e){}" % WEB_KEY, true)


func _ready() -> void:
	# Xin trình duyệt đừng tự xoá dữ liệu trang khi thiếu chỗ.
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{navigator.storage.persist()}catch(e){}", true)


func _web_write(text: String) -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s',%s);return true}catch(e){return false}})()"
			% [WEB_KEY, JSON.stringify(text)], true))


func _web_read() -> String:
	if not OS.has_feature("web"):
		return ""
	var v: Variant = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % WEB_KEY, true)
	return v if v is String else ""
