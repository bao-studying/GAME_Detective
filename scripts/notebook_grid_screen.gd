class_name NotebookGridScreen
extends ModalPanel
## Sổ tay: bảng loại trừ 3×3×3 và phần người chơi tự phân loại nghi phạm / nhân chứng.
## Game không tự gạch và không chấm đúng sai. Nội dung ba nhóm ở data/notebook.json.

signal changed

const PATH := "res://data/notebook.json"
const ROLE_NAMES := {"": "Chưa phân loại", "suspect": "Nghi phạm", "witness": "Nhân chứng"}
const MARKS := {"": " ", "x": "✗", "v": "✓"}

var _state: CaseProgress


static func data() -> Dictionary:
	var json := load(PATH) as JSON
	if json == null or not (json.data is Dictionary):
		push_error("Không đọc được %s" % PATH)
		return {}
	return json.data


## Người đã gặp mới hiện tên trong sổ.
static func is_known(state: CaseProgress, person: Dictionary) -> bool:
	if person.has("story"):
		return str(person["story"]) in state.stories_seen
	return (person.get("summons", []) as Array).any(func(id: String) -> bool: return state.is_present(id))


func open(state: CaseProgress) -> void:
	_state = state
	_rebuild()
	visible = true


func _rebuild() -> void:
	_clear()
	var d := data()
	_text("SỔ TAY: PHÂN LOẠI", 28, C_STAMP)
	_text("Bấm để đổi. Ai là nghi phạm, ai là nhân chứng do bạn quyết.", 18)
	var people: Array = []
	for p in d.get("suspects", []):
		var known := is_known(_state, p)
		people.append(p if known else {"id": p["id"], "short": "???"})
		if known:
			var id := str(p["id"])
			_button("%s:  %s" % [p["name"], ROLE_NAMES[_state.role_of(id)]], _on_role.bind(id))
	_text("BẢNG LOẠI TRỪ", 24, C_STAMP)
	_text("Bấm vào ô: trống → ✗ → ✓.", 18)
	_grid("Người × Vật gây án", people, d.get("weapons", []))
	_grid("Người × Nơi chốn", people, d.get("places", []))
	_grid("Vật gây án × Nơi chốn", d.get("weapons", []), d.get("places", []))
	_text("ĐIỀU ĐÃ BIẾT", 24, C_STAMP)
	for line in _facts(str(d.get("case", ""))):
		_text("• " + line, 18)
	_button("Gấp sổ", close)


func _facts(case_id: String) -> Array[String]:
	var out := InterrogationDatabase.testimony_lines(case_id, _state.testimonies)
	for link in DeductionDatabase.get_case(case_id).get("links", []):
		if str(link.get("id", "")) in _state.deductions:
			out.append(str(link.get("conclusion", "")))
	return out


func _grid(title: String, rows: Array, cols: Array) -> void:
	_text(title, 20)
	var grid := GridContainer.new()
	grid.columns = cols.size() + 1
	body.add_child(grid)
	grid.add_child(_head(""))
	for c in cols:
		grid.add_child(_head(str(c["short"])))
	for r in rows:
		grid.add_child(_head(str(r["short"])))
		for c in cols:
			var key := "%s|%s" % [r["id"], c["id"]]
			var cell := Button.new()
			cell.name = "Cell_%s_%s" % [r["id"], c["id"]]
			cell.text = MARKS[_state.mark_of(key)]
			cell.custom_minimum_size = Vector2(110, 64)
			cell.add_theme_font_size_override("font_size", 30)
			cell.add_theme_stylebox_override("normal", _flat(Color(0.86, 0.80, 0.64)))
			cell.add_theme_stylebox_override("hover", _flat(Color(0.96, 0.90, 0.72)))
			cell.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			for k in ["font_color", "font_hover_color", "font_pressed_color"]:
				cell.add_theme_color_override(k, C_INK)
			cell.pressed.connect(_on_cell.bind(cell, key))
			grid.add_child(cell)


func _head(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(120, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", C_INK)
	return l


func _on_cell(cell: Button, key: String) -> void:
	cell.text = MARKS[_state.cycle_mark(key)]
	changed.emit()


func _on_role(id: String) -> void:
	_state.cycle_role(id)
	changed.emit()
	_rebuild.call_deferred()
