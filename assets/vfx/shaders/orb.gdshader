shader_type canvas_item;
render_mode unshaded, blend_add;
// Additive glow sprite: hot core, soft halo and optional lens-flare spikes.
// Used for muzzle flashes, explosion cores, options and the boss core.

#include "res://assets/vfx/shaders/lib/sdf2d.gdshaderinc"
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

uniform float core_radius : hint_range(0.0, 1.0) = 0.18;
uniform float halo_radius : hint_range(0.01, 1.0) = 0.55;
uniform float spikes : hint_range(0.0, 1.0) = 0.35;
uniform float spike_count : hint_range(0.0, 8.0) = 4.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = sdf_fill(sd_circle(p, core_radius), 0.12);
	float halo = exp(-r * r / (halo_radius * halo_radius) * 2.5);
	float a = atan(p.y, p.x);
	float spike = pow(abs(cos(a * spike_count * 0.5)), 60.0) * (1.0 - smoothstep(0.0, 1.0, r)) * spikes;
	float edge = 1.0 - smoothstep(0.85, 1.0, r);
	vec3 rgb = vfx_hot(COLOR.rgb, core) * (core + halo + spike);
	COLOR = vec4(rgb, COLOR.a * vfx_saturate(core + halo + spike) * edge);
}
