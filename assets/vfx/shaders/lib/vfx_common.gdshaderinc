#ifndef VFX_COMMON_INC
#define VFX_COMMON_INC
// Shared constants and helpers. HDR 2D renders in linear space, so every
// colour uniform and sampler in the library uses source_color.

const float VFX_PI = 3.14159265359;
const float VFX_TAU = 6.28318530718;

float vfx_saturate(float x) {
	return clamp(x, 0.0, 1.0);
}

float vfx_remap(float v, float in_min, float in_max, float out_min, float out_max) {
	return out_min + (v - in_min) * (out_max - out_min) / (in_max - in_min);
}

// Pushes a colour above 1.0 so the WorldEnvironment glow picks it up.
vec3 vfx_hdr(vec3 c, float intensity) {
	return c * intensity;
}

// Hot core: blends towards white as intensity rises past 1.
vec3 vfx_hot(vec3 c, float heat) {
	return mix(c, vec3(1.0), vfx_saturate(heat));
}

#endif
