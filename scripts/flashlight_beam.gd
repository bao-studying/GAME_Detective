class_name FlashlightBeam
extends Node3D
## Tia sáng nhìn thấy được phát ra từ đầu đèn pin nhân vật đang cầm.
## Không sửa DetectiveModel: tự tìm node "FlashlightHeld" trong Player/Model, lấy vị trí kính đèn làm gốc tia,
## còn hướng và độ rộng lấy theo đúng SpotLight "Flashlight" (nên tia khớp với vùng sáng thật).
## Tia chỉ hiện khi đèn đang bật và nhân vật đang cầm đèn (ẩn lúc nhặt đồ/khám xét).
## Đặt làm node con của Player.

@export var beam_length := 5.0
@export var beam_color := Color(1.0, 0.9, 0.55)
@export_range(0.0, 1.0) var beam_strength := 0.7
## Vị trí kính đèn trong hệ toạ độ của FlashlightHeld (đầu đèn nằm ở -Y).
@export var lens_offset := Vector3(0.0, -0.28, 0.0)

var _player: Player
var _spot: SpotLight3D
var _held: Node3D
var _cone: MeshInstance3D


func _ready() -> void:
	top_level = true
	_player = get_parent() as Player
	_spot = get_parent().get_node_or_null("Flashlight") as SpotLight3D
	_build_cone()
	visible = false


func _process(_delta: float) -> void:
	if _held == null or not is_instance_valid(_held):
		_held = get_parent().find_child("FlashlightHeld", true, false) as Node3D
	var show_beam := _player != null and _player.flashlight_on and _held != null and _held.visible
	visible = show_beam
	if not show_beam or _spot == null:
		return
	var forward := -_spot.global_transform.basis.z.normalized()
	global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP), _held.to_global(lens_offset))


func _build_cone() -> void:
	var half_angle := deg_to_rad(_spot.spot_angle) if _spot != null else deg_to_rad(30.0)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.04
	mesh.bottom_radius = tan(half_angle) * beam_length * 0.9
	mesh.height = beam_length
	mesh.radial_segments = 24
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 beam_color : source_color = vec4(1.0, 0.93, 0.66, 1.0);
uniform float strength = 0.28;
uniform float beam_height = 5.0;
varying float v_fade;
void vertex() {
	// Trục Y của hình trụ: +Y là đầu hẹp (gần đèn). 1.0 gần đèn, 0.0 ở cuối tia.
	v_fade = clamp((VERTEX.y + beam_height * 0.5) / beam_height, 0.0, 1.0);
}
void fragment() {
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float a = strength * pow(v_fade, 1.4) * rim;
	ALBEDO = beam_color.rgb * a;
	ALPHA = a;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("beam_color", beam_color)
	mat.set_shader_parameter("strength", beam_strength)
	mat.set_shader_parameter("beam_height", beam_length)
	_cone = MeshInstance3D.new()
	_cone.mesh = mesh
	_cone.material_override = mat
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Trục Y của hình trụ xoay thành +Z (phía sau đèn); tia đi về -Z nên dời ra nửa chiều dài.
	_cone.rotation = Vector3(deg_to_rad(90.0), 0.0, 0.0)
	_cone.position = Vector3(0.0, 0.0, -beam_length * 0.5)
	add_child(_cone)
