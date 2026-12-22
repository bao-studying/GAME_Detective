class_name ClueDatabase
extends RefCounted
## Đọc data/clues.json: mỗi manh mối có id, name, description, area và no (số cọc vật chứng, khớp với cọc trong cảnh).
## Nạp bằng load() (không dùng FileAccess) để file JSON vẫn có mặt trong bản xuất web.

const PATH := "res://data/clues.json"

static var _clues: Dictionary = {}
static var _loaded: bool = false


## Thông tin một manh mối; rỗng nếu id không có trong dữ liệu.
static func get_clue(id: String) -> Dictionary:
	_ensure_loaded()
	return _clues.get(id, {})


static func has_clue(id: String) -> bool:
	_ensure_loaded()
	return _clues.has(id)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return
	for entry in json.data.get("clues", []):
		if entry is Dictionary and entry.has("id"):
			_clues[str(entry["id"])] = entry
	# Vật đối chiếu (đồ trong nhà): không vào túi, chỉ ghi lên bảng để so với vật chứng.
	for entry in json.data.get("references", []):
		if entry is Dictionary and entry.has("id"):
			_clues[str(entry["id"])] = entry
