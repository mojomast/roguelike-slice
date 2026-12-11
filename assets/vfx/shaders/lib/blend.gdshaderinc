#ifndef VFX_BLEND_INC
#define VFX_BLEND_INC
// Blend helpers for building glowing looks from a core and a halo.

vec3 blend_screen(vec3 a, vec3 b) {
	return 1.0 - (1.0 - a) * (1.0 - b);
}

vec3 blend_soft_light(vec3 a, vec3 b) {
	return mix(2.0 * a * b + a * a * (1.0 - 2.0 * b), sqrt(a) * (2.0 * b - 1.0) + 2.0 * a * (1.0 - b), step(0.5, b));
}

// Distance across a beam (0 = centre) to a white core plus coloured halo.
vec4 glow_core(float dist, float core_width, float glow_width, vec3 color, float intensity) {
	float core = 1.0 - smoothstep(core_width * 0.5, core_width, dist);
	float halo = exp(-dist * dist / max(glow_width * glow_width, 1e-5) * 3.0);
	vec3 rgb = mix(color * halo, vec3(1.0), core) * intensity;
	return vec4(rgb, clamp(max(core, halo), 0.0, 1.0));
}

#endif
