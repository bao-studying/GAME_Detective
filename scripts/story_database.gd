class_name StoryDatabase
extends RefCounted
## Đọc data/stories.json: cảnh mở đầu dạng trang truyện, hiện khi lần đầu đến hiện trường của "case".
## Ảnh khung nào chưa có file thì hiện ô trống.

const PATH := "res://data/stories.json"


static func all_stories() -> Array:
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return []
	return json.data.get("stories", [])


static func get_story(id: String) -> Dictionary:
	for s in all_stories():
		if str(s.get("id", "")) == id:
			return s
	return {}
