shader_type canvas_item;
render_mode unshaded, blend_add;
// Velocity-stretched tracer: the quad is scaled along travel, the head sits
// at UV.x = 1 with a white-hot core and the tail fades out behind it.

#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

uniform float core_width : hint_range(0.0, 1.0) = 0.3;
uniform float tail : hint_range(0.0, 1.0) = 0.85;
uniform float heat : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	float x = UV.x;
	float y = abs(UV.y * 2.0 - 1.0);
	float along = smoothstep(1.0 - tail - 0.15, 0.85, x) * (1.0 - smoothstep(0.9, 1.0, x));
	float width = 1.0 - smoothstep(0.25, 1.0, y);
	float core = (1.0 - smoothstep(0.0, core_width, y)) * smoothstep(0.35, 0.9, x);
	vec3 rgb = vfx_hot(COLOR.rgb, core * heat);
	COLOR = vec4(rgb * (width + core), COLOR.a * along * vfx_saturate(width + core));
}
