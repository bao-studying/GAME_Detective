class_name Inventory
extends RefCounted
## Túi đeo chéo của thám tử: mang được tối đa CAPACITY món (công cụ như đèn pin + vật chứng đã thu thập).
## Mỗi món là Dictionary: id, name, kind ("tool" | "clue"), desc, no (số cọc vật chứng, 0 nếu không có).

signal changed

const CAPACITY := 7

var items: Array[Dictionary] = []
## Chỗ giữ cho công cụ đã ném ra, để lúc nào cũng nhặt/lấy lại được.
var reserved := 0


func count() -> int:
	return items.size()


func is_full() -> bool:
	return items.size() + reserved >= CAPACITY


func has_item(id: String) -> bool:
	for it in items:
		if it["id"] == id:
			return true
	return false


## Thêm một món; trả về false nếu túi đã đầy hoặc đã có món này.
func add(item: Dictionary) -> bool:
	if is_full() or has_item(str(item.get("id", ""))):
		return false
	items.append(item)
	changed.emit()
	return true


func remove(id: String) -> void:
	for i in items.size():
		if items[i]["id"] == id:
			items.remove_at(i)
			changed.emit()
			return


## Id các vật chứng trong túi (để lưu game; công cụ không lưu).
func clue_ids() -> Array:
	var out: Array = []
	for it in items:
		if it["kind"] == "clue":
			out.append(it["id"])
	return out
