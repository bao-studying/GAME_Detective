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


## Sáu câu hỏi của hồ sơ vụ án: id ô, nhãn hiển thị.
const FILE_FIELDS := [
	["who", "AI"],
	["when", "KHI NÀO"],
	["where", "Ở ĐÂU"],
	["what", "CHUYỆN GÌ"],
	["why", "VÌ SAO"],
	["how", "BẰNG CÁCH NÀO"],
]


## Các dòng đã điền cho từng ô của hồ sơ: { field_id: [text, ...] }. Ô nào chưa có suy luận thì không có khoá.
## Mỗi suy luận đúng (nối chỉ đỏ ở bảng chứng cứ) điền các ô khai báo trong "fills" của sợi chỉ đó.
static func filled_fields(case_id: String, deductions: Array) -> Dictionary:
	var out := {}
	var board := DeductionDatabase.get_case(case_id)
	for link in board.get("links", []):
		if not (link is Dictionary) or not deductions.has(str(link.get("id", ""))):
			continue
		for f in link.get("fills", []):
			var arr: Array = out.get(str(f["field"]), [])
			arr.append(str(f["text"]))
			out[str(f["field"])] = arr
	return out
