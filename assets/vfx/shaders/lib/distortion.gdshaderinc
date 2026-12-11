#ifndef VFX_DISTORTION_INC
#define VFX_DISTORTION_INC
// Screen-space offsets for shockwaves and rail-gun warps. Offsets are in UV
// units; `aspect` = viewport width / height keeps rings circular.

vec2 ring_offset(vec2 uv, vec2 center, float radius, float width, float strength, float aspect) {
	vec2 d = (uv - center) * vec2(aspect, 1.0);
	float len = length(d);
	float band = 1.0 - smoothstep(0.0, width, abs(len - radius));
	vec2 dir = len > 1e-5 ? d / len : vec2(0.0);
	return dir * band * strength / vec2(aspect, 1.0);
}

vec2 segment_offset(vec2 uv, vec2 a, vec2 b, float width, float strength, float aspect) {
	vec2 p = uv * vec2(aspect, 1.0);
	vec2 pa = p - a * vec2(aspect, 1.0);
	vec2 ba = (b - a) * vec2(aspect, 1.0);
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	vec2 n = pa - ba * h;
	float len = length(n);
	float band = 1.0 - smoothstep(0.0, width, len);
	vec2 dir = len > 1e-5 ? n / len : vec2(0.0);
	return dir * band * strength / vec2(aspect, 1.0);
}

#endif
