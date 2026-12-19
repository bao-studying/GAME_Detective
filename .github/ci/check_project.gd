extends SceneTree
## Kiểm tra dự án trước khi cập nhật task: nạp mọi script và scene, báo lỗi nếu nạp không được.
## Chạy: godot --headless --path . --script .github/ci/check_project.gd

const SKIP_DIRS := [".git", ".godot", ".github", "build", "addons"]


func _initialize() -> void:
	var failures: Array[String] = []
	var checked := 0
	for path in _collect("res://"):
		checked += 1
		var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			failures.append(path)
		elif res is GDScript and not (res as GDScript).can_instantiate():
			# Godot vẫn trả về đối tượng script khi biên dịch lỗi, nên phải hỏi can_instantiate().
			failures.append(path)
		else:
			# Scene/resource thiếu file phụ thuộc vẫn nạp được (chỉ in lỗi), nên kiểm từng phụ thuộc.
			for dep in ResourceLoader.get_dependencies(path):
				var dep_path := _dep_path(dep)
				if dep_path != "" and not ResourceLoader.exists(dep_path):
					printerr("%s cần %s nhưng file không tồn tại" % [path, dep_path])
					failures.append(path)
					break
	for path in failures:
		printerr("KHÔNG NẠP ĐƯỢC: ", path)
	print("Đã kiểm %d file (.gd, .tscn, .tres), lỗi: %d" % [checked, failures.size()])
	quit(1 if failures.size() > 0 else 0)


## Phụ thuộc có dạng "res://đường/dẫn" hoặc "uid://...::Kiểu::res://đường/dẫn".
func _dep_path(dep: String) -> String:
	var path := dep.get_slice("::", dep.get_slice_count("::") - 1)
	if path.begins_with("uid://"):
		var id := ResourceUID.text_to_id(path)
		return ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else path
	return path


func _collect(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for sub in dir.get_directories():
		if sub in SKIP_DIRS or sub.begins_with("."):
			continue
		found.append_array(_collect(dir_path.path_join(sub)))
	for file in dir.get_files():
		if file.get_extension() in ["gd", "tscn", "tres"]:
			found.append(dir_path.path_join(file))
	return found
