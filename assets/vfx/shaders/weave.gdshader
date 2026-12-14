shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://assets/vfx/shaders/lib/vfx_common.gdshaderinc"

// The CPU can freeze the phase without stopping the simulation. No screen
// texture, noise texture, extra pass or material switch for mixed elements.
uniform float phase = 0.0;
varying flat vec4 params;

void vertex() {
	params = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 ink = COLOR.rgb;
	float d = abs(p.y) * 4.0;
	float dark = 0.0;
	if (params.x == 1.0) {
		d = abs(p.x) * 1.4 + abs(p.y) * 2.5;
	} else if (params.x == 2.0) {
		d = abs(length(p) - params.y) * 2.0 / max(0.001, params.z);
		if (params.w < 3.14 && abs(atan(p.y, p.x)) > params.w) {
			discard;
		}
	} else if (params.x >= 4.0) {
		// Deform a single field: e.g. toxic fire bends into liquid lobes,
		// ice facets cut the same silhouette that lightning displaces.
		int bits = int(params.x) - 4;
		float u = UV.x;
		float trail = 1.0 - u;
		float wave = sin(u * 13.0 + phase * 9.0);
		float width = 0.33;
		if ((bits & 1) != 0) { // rising heat
			p.y += trail * (0.23 + 0.16 * wave);
			width += 0.12 * sin(u * 22.0 + phase * 7.0);
		}
		if ((bits & 2) != 0) { // stepped electric break
			p.y += (fract(u * 5.0 + phase * 1.5) - 0.5) * trail * 0.55;
		}
		if ((bits & 4) != 0) { // crystalline bevel
			width += 0.18 * abs(fract(u * 3.0) - 0.5);
		}
		if ((bits & 8) != 0) { // viscous drops
			p.y -= trail * (0.24 + 0.2 * wave);
			width += 0.08 * wave;
		}
		if ((bits & 16) != 0) { // barbed cuts
			p.y = abs(p.y) - 0.18 * trail;
			width *= 0.6 + 0.5 * fract(u * 4.0);
		}
		if ((bits & 32) != 0) { // dark lens, luminous edge
			float r = length(vec2(p.x * 1.6, p.y));
			dark = 1.0 - smoothstep(0.32, 0.42, r);
			p.y += 0.32 * sin(5.0 * r - phase * 4.0);
		}
		d = abs(p.y) / width + abs(p.x - 0.27) * 0.85;
		ink = mix(params.yzw, ink, smoothstep(0.20, 0.73, u + 0.12 * wave - d * 0.09));
	}
	float aa = clamp(fwidth(d), 0.08, 1.0);
	float fill = 1.0 - smoothstep(0.77 - aa * 0.5, 0.95 + aa * 0.5, d);
	float halo = exp2(-1.4 * d);
	vec3 light = vfx_hot(ink, 0.74 * (1.0 - smoothstep(0.0, 0.68, d))) * fill;
	float alpha = COLOR.a;
	if (params.x == 1.0 || params.x >= 4.0) {
		// Feather the halo before it hits the underlying quad, especially
		// on long beams and the large diamond facets of ice reactions.
		vec2 edge = abs(UV * 2.0 - 1.0);
		alpha *= 1.0 - smoothstep(0.62, 1.0, max(edge.x, edge.y));
	}
	COLOR = vec4((light + ink * halo * 0.77) * (1.0 - dark), max(dark, fill * 0.84)) * alpha;
}
