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
var _dust: CPUParticles3D


func _ready() -> void:
	top_level = true
	_player = get_parent() as Player
	_spot = get_parent().get_node_or_null("Flashlight") as SpotLight3D
	_build_cone()
	_build_dust()
	visible = false


func _process(_delta: float) -> void:
	if _held == null or not is_instance_valid(_held):
		_held = get_parent().find_child("FlashlightHeld", true, false) as Node3D
	var vm: FlashlightViewmodel = _player.viewmodel if _player != null else null
	var use_vm := vm != null and vm.is_active()
	var show_beam := _player != null and _player.flashlight_on and (use_vm or (_held != null and _held.visible))
	visible = show_beam
	if _dust != null:
		_dust.emitting = show_beam
	if not show_beam or _spot == null:
		return
	var forward := -_spot.global_transform.basis.z.normalized()
	var origin := vm.lens_global_position() if use_vm else _held.to_global(lens_offset)
	global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP), origin)


func _build_cone() -> void:
	var half_angle := deg_to_rad(_spot.spot_angle) if _spot != null else deg_to_rad(30.0)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.04
	mesh.bottom_radius = tan(half_angle) * beam_length * 0.9
	mesh.height = beam_length
	mesh.radial_segments = 12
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


## Hạt bụi nhỏ lơ lửng trong tia sáng. Hạt ở lại trong không gian thế giới nên khi tia quét qua sẽ lấp lánh.
func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 8
	_dust.lifetime = 2.2
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.7, 0.4, beam_length * 0.45)
	_dust.position = Vector3(0.0, 0.0, -beam_length * 0.5)
	_dust.direction = Vector3(0.0, 1.0, 0.0)
	_dust.spread = 180.0
	_dust.gravity = Vector3.ZERO
	_dust.initial_velocity_min = 0.03
	_dust.initial_velocity_max = 0.12
	_dust.scale_amount_min = 0.7
	_dust.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 0.95, 0.7, 0.0), Color(1, 0.95, 0.7, 0.9),
			Color(1, 0.95, 0.7, 0.9), Color(1, 0.95, 0.7, 0.0)])
	_dust.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	quad.material = mat
	_dust.mesh = quad
	_dust.emitting = false
	add_child(_dust)
