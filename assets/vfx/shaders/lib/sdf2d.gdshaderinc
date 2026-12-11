#ifndef VFX_SDF2D_INC
#define VFX_SDF2D_INC
// 2D signed distance functions (negative inside) and falloffs.

float sd_circle(vec2 p, float r) {
	return length(p) - r;
}

float sd_box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float sd_capsule(vec2 p, vec2 a, vec2 b, float r) {
	return sd_segment(p, a, b) - r;
}

// 1 inside, smooth fade to 0 over `softness` outside the surface.
float sdf_fill(float d, float softness) {
	return 1.0 - smoothstep(0.0, max(softness, 1e-4), d);
}

// Inverse-square style glow around a distance field.
float sdf_glow(float d, float radius) {
	float x = max(d, 0.0) / max(radius, 1e-4);
	return 1.0 / (1.0 + x * x * 8.0);
}

#endif
