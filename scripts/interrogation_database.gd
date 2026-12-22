class_name InterrogationDatabase
extends RefCounted
## Đọc data/interrogations.json: nhân chứng được triệu tập, câu hỏi, vật chứng làm họ khai thêm.
## Nạp bằng load() để file có mặt trong bản xuất web.

const PATH := "res://data/interrogations.json"


static func all_witnesses() -> Array:
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return []
	return json.data.get("witnesses", [])


static func get_witness(id: String) -> Dictionary:
	for w in all_witnesses():
		if str(w.get("id", "")) == id:
			return w
	return {}


## Nội dung các lời khai đã ghi của một vụ án, theo đúng thứ tự người chơi nhận được.
static func testimony_lines(case_id: String, ids: Array) -> Array[String]:
	var texts := {}
	for w in all_witnesses():
		if str(w.get("case", "")) != case_id:
			continue
		var cards: Dictionary = w.get("testimonies", {})
		for t_id in cards:
			texts[str(t_id)] = "%s: %s" % [w.get("name", "?"), cards[t_id]]
	var out: Array[String] = []
	for id in ids:
		if texts.has(id):
			out.append(str(texts[id]))
	return out
