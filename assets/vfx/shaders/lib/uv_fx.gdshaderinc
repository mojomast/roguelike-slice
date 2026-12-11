#ifndef VFX_UV_FX_INC
#define VFX_UV_FX_INC
// UV transforms: scrolling, polar coordinates, sine waves, flipbooks.

vec2 uv_scroll(vec2 uv, vec2 speed, float t) {
	return uv + speed * t;
}

// Returns (angle 0..1, radius) around `center`.
vec2 uv_polar(vec2 uv, vec2 center) {
	vec2 d = uv - center;
	return vec2(atan(d.y, d.x) / 6.28318530718 + 0.5, length(d));
}

vec2 uv_wave(vec2 uv, float amp, float freq, float speed, float t) {
	return vec2(uv.x, uv.y + sin(uv.x * freq - t * speed) * amp);
}

// UV for frame `frame` of a cols x rows sheet.
vec2 uv_flipbook(vec2 uv, int cols, int rows, int frame) {
	int f = frame % (cols * rows);
	vec2 cell = vec2(float(f % cols), float(f / cols));
	return (uv + cell) / vec2(float(cols), float(rows));
}

#endif
