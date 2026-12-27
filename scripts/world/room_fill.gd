extends RefCounted
## A vertex-colour material for interiors that adds a little light of its own (a stand-in for the
## ambient light a real room gets from bounce), so dark rooms stay readable without more lights.
## One tiny shader, no extra lights, no shadows: cheap on a phone.

const FILL := 0.32   ## how much of each surface's own colour it glows with

static var _cache := {}
const STORY_FILL := 0.45   ## story sets (hotel, offices) are darker still and have no other ambient


static func material(fill := FILL) -> ShaderMaterial:
	var key := snappedf(fill, 0.001)
	if not _cache.has(key):
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
uniform float fill = 0.32;
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	EMISSION = COLOR.rgb * fill;
}
"""
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("fill", fill)
		_cache[key] = material
	return _cache[key]
