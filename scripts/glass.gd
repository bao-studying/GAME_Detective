class_name Glass
extends ColorRect
## Mảng kính mờ không viền: làm mờ cảnh phía sau, phủ một lớp màu rất nhẹ, bo góc.
## Đặt làm con của bất kỳ Control nào; tự co theo kích thước của Control đó.

const TINT := Color(0.11, 0.153, 0.2, 0.42)
const TINT_LIT := Color(0.949, 0.722, 0.294, 0.88)
const SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color;
uniform vec2 rect_size;
uniform float radius;
void fragment() {
	float fade = COLOR.a;
	vec2 q = abs(UV * rect_size - rect_size * 0.5) - rect_size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	vec3 behind = textureLod(screen_tex, SCREEN_UV, 2.5).rgb;
	COLOR = vec4(mix(behind, tint.rgb, tint.a), fade * (1.0 - smoothstep(-1.0, 0.5, d)));
}
"""

static var _shader: Shader
## Bán kính bo góc; số lớn thành viên thuốc / hình tròn.
var radius := 999.0


func _init(corner_radius := 999.0) -> void:
	radius = corner_radius
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("tint", TINT)
	material = mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_fit)


func set_lit(lit: bool) -> void:
	(material as ShaderMaterial).set_shader_parameter("tint", TINT_LIT if lit else TINT)


func _fit() -> void:
	var mat := material as ShaderMaterial
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("radius", minf(radius, minf(size.x, size.y) / 2.0))
