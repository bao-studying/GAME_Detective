class_name CaseDatabase
extends RefCounted
## Đọc data/cases.json: danh sách vụ án đã nhận (id, code, title, status, location, summary, scene, start, start_yaw, areas).
## Nạp bằng load() để file JSON có mặt trong bản xuất web (giống ClueDatabase).

const PATH := "res://data/cases.json"


static func all_cases() -> Array:
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return []
	return json.data.get("cases", [])


## Số manh mối (trong data/clues.json) thuộc các khu vực của vụ án, và số đã thu thập.
static func clue_progress(case_data: Dictionary, found_clues: Array) -> Vector2i:
	var areas: Array = case_data.get("areas", [])
	var json := load(ClueDatabase.PATH) as JSON
	var total := 0
	var found := 0
	if json == null or not (json.data is Dictionary):
		return Vector2i.ZERO
	for entry in json.data.get("clues", []):
		if entry is Dictionary and areas.has(entry.get("area", "")):
			total += 1
			if found_clues.has(str(entry.get("id", ""))):
				found += 1
	return Vector2i(found, total)
