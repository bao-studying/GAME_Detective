class_name BlobShadow
extends RefCounted
## Bóng đổ mềm giả dưới chân đồ vật: một vệt tối tròn mờ dần ra rìa, nằm sát mặt sàn.
## Rẻ hơn bóng thật rất nhiều nên hợp web và điện thoại. Dùng: parent.add_child(BlobShadow.make(Vector2(rộng, sâu))).

static var _material: ShaderMaterial


static func make(footprint: Vector2, strength := 0.42) -> MeshInstance3D:
	if _material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.42;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.02, 0.015, 0.03);
	ALPHA = smoothstep(1.0, 0.25, d) * strength;
}
"""
		_material = ShaderMaterial.new()
		_material.shader = shader
	var quad := QuadMesh.new()
	quad.size = footprint * 1.35
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _material
	mi.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.045, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
