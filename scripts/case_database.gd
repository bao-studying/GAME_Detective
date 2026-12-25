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
## Mỗi suy luận đúng (nối chỉ đỏ ở bảng liên kết) điền các ô khai báo trong "fills" của sợi chỉ đó.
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


## Ô chính của hồ sơ (cần điền đủ mới được kết luận); ba ô còn lại là ô thưởng cho người khám xét kỹ.
## Mỗi vụ có thể ghi đè bằng khoá "main_fields" trong data/deductions.json.
const MAIN_FIELDS := ["who", "why", "how"]


static func main_fields(case_id: String) -> Array:
	var board := DeductionDatabase.get_case(case_id)
	var arr: Array = board.get("main_fields", MAIN_FIELDS)
	return arr


static func is_main_field(case_id: String, field_id: String) -> bool:
	return main_fields(case_id).has(field_id)


## (số ô chính đã điền, tổng số ô chính).
static func main_progress(case_id: String, deductions: Array) -> Vector2i:
	var filled := filled_fields(case_id, deductions)
	var mains := main_fields(case_id)
	var done := 0
	for f in mains:
		if filled.has(str(f)):
			done += 1
	return Vector2i(done, mains.size())


## (số ô thưởng đã điền, tổng số ô thưởng).
static func bonus_progress(case_id: String, deductions: Array) -> Vector2i:
	var filled := filled_fields(case_id, deductions)
	var done := 0
	var total := 0
	for f in FILE_FIELDS:
		if is_main_field(case_id, str(f[0])):
			continue
		total += 1
		if filled.has(str(f[0])):
			done += 1
	return Vector2i(done, total)


## Điều kiện mở màn kết luận: điền đủ các ô chính của hồ sơ.
static func ready_to_conclude(case_id: String, deductions: Array) -> bool:
	var p := main_progress(case_id, deductions)
	return p.y > 0 and p.x >= p.y
