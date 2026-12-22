class_name DeductionDatabase
extends RefCounted
## Đọc data/deductions.json: dữ liệu bảng chứng cứ của từng vụ án (bố cục thẻ, các sợi chỉ đỏ hợp lệ,
## số suy luận cần có và câu hỏi kết luận). Nạp bằng load() để file có mặt trong bản xuất web.

const PATH := "res://data/deductions.json"

static var _cases: Dictionary = {}
static var _loaded: bool = false


## Dữ liệu bảng của một vụ án; rỗng nếu chưa có.
static func get_case(case_id: String) -> Dictionary:
	_ensure_loaded()
	return _cases.get(case_id, {})


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return
	for entry in json.data.get("cases", []):
		if entry is Dictionary and entry.has("case"):
			_cases[str(entry["case"])] = entry
