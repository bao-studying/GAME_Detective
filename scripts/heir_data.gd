class_name HeirData
extends RefCounted
## Nội dung case ba người con trai (data/heir.json): tên, đáp án, ảnh và lời thư.

const PATH := "res://data/heir.json"


static func get_data() -> Dictionary:
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return {}
	return json.data
