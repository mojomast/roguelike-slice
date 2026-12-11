#ifndef VFX_PALETTE_INC
#define VFX_PALETTE_INC
// Palette helpers: Inigo Quilez cosine palettes and cycling.

vec3 cosine_palette(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return a + b * cos(6.28318530718 * (c * t + d));
}

// Neon cycle (cyan -> magenta -> amber) for capsules and power-up flashes.
vec3 neon_cycle(float t) {
	return cosine_palette(t, vec3(0.5), vec3(0.5), vec3(1.0), vec3(0.0, 0.33, 0.67));
}

#endif
