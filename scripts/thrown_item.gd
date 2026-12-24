class_name ThrownItem
extends Interactable
## Món đồ đã ném ra: bay một đường cong, nằm trên sàn và nhặt lại được.

## Món trong túi (đúng Dictionary của Inventory) để trả lại khi nhặt.
var item: Dictionary = {}


func _init(bag_item: Dictionary = {}) -> void:
	item = bag_item
	clue_id = StringName(str(item.get("id", "")))
	display_name = str(item.get("name", ""))
	reach = 2.5
	add_to_group("interactable")
	add_to_group("thrown_items")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.3, 0.5)
	shape.shape = box
	add_child(shape)
	if str(item.get("id", "")) == "tool_flashlight":
		var lamp := Node3D.new()
		lamp.rotation_degrees.z = 90.0
		add_child(lamp)
		FlashlightMesh.build(lamp, false)
	else:
		var model := Node3D.new()
		add_child(model)
		if DeskItemMesh.build(model, str(item.get("id", ""))):
			return
		var mesh := MeshInstance3D.new()
		var paper := BoxMesh.new()
		paper.size = Vector3(0.28, 0.06, 0.2)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.75, 0.52)
		paper.material = mat
		mesh.mesh = paper
		add_child(mesh)


## Ném từ tay `thrower` về phía trước; dừng trước tường, rơi xuống mặt sàn bên dưới.
func launch(thrower: CharacterBody3D, forward: Vector3) -> void:
	var space := thrower.get_world_3d().direct_space_state
	var hand := thrower.global_position + Vector3.UP * 1.1
	var far := hand + forward * 2.2
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(hand, far, 0xFFFFFFFF, [thrower.get_rid()]))
	if not wall.is_empty():
		far = (wall["position"] as Vector3) - forward * 0.25
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(far, far + Vector3.DOWN * 4.0, 0xFFFFFFFF, [thrower.get_rid()]))
	var land := Vector3(far.x, thrower.global_position.y, far.z)
	if not floor_hit.is_empty():
		land = floor_hit["position"]
	land.y += 0.05
	global_position = hand
	create_tween().tween_method(func(t: float) -> void:
		global_position = hand.lerp(land, t) + Vector3.UP * sin(t * PI) * 0.5
		, 0.0, 1.0, 0.45)
