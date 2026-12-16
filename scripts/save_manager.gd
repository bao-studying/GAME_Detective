extends Node
## Lưu và tải game bằng một file JSON trong thư mục dữ liệu người dùng (user://).
## Trên bản web, user:// nằm trong IndexedDB của trình duyệt.

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(data: Dictionary) -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Không thể ghi file lưu: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify({"version": SAVE_VERSION, "data": data}, "\t"))
	file.close()
	return true


func load_game() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Không thể đọc file lưu: %s" % error_string(FileAccess.get_open_error()))
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary and parsed.get("data") is Dictionary:
		return parsed["data"]
	push_warning("File lưu hỏng hoặc sai định dạng, bỏ qua.")
	return {}


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
