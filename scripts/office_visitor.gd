class_name OfficeVisitor
extends UsePoint
## Người đến văn phòng theo giấy triệu tập (mô hình tạm: viên nang), bấm nút Dùng (D) để hỏi cung.

const ACTION_PREFIX := "interrogate:"


func setup(witness: Dictionary) -> void:
	var id := str(witness.get("id", ""))
	name = "Visitor_%s" % id
	action = StringName(ACTION_PREFIX + id)
	prompt_text = "Hỏi cung: %s" % witness.get("name", id)
	reach = 2.8
	size = Vector3(1.0, 2.0, 1.0)


func _ready() -> void:
	super()
	add_to_group("office_visitors")
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.6
	body.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.72, 0.68)
	body.material_override = mat
	body.position = Vector3(0, 0.8, 0)
	add_child(body)
