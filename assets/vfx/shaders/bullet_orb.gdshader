shader_type canvas_item;
render_mode unshaded;
// Round enemy bullet: white-hot core, dark readable rim, soft coloured halo.
// Instance COLOR carries the bullet colour; node modulate adds over-bright.

#include "res://assets/vfx/shaders/lib/sdf2d.gdshaderinc"
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

uniform float body_radius : hint_range(0.1, 1.0) = 0.62;
uniform float core_radius : hint_range(0.0, 1.0) = 0.34;
uniform float rim_darkness : hint_range(0.0, 1.0) = 0.18;
uniform float halo_strength : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = sd_circle(p, body_radius);
	float body = sdf_fill(d, 0.08);
	float core = sdf_fill(sd_circle(p, core_radius), 0.18);
	float rim = body * (1.0 - core);
	float halo = sdf_glow(d, 0.35) * halo_strength * (1.0 - body);
	vec3 rgb = vfx_hot(COLOR.rgb, core) * core + COLOR.rgb * rim_darkness * rim + COLOR.rgb * halo;
	COLOR = vec4(rgb / max(body + halo, 1e-4), COLOR.a * vfx_saturate(body + halo));
}
