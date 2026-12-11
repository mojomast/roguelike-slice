shader_type canvas_item;
render_mode unshaded;
// Post pass 3 (optional, F6): scanlines, aperture mask and gentle barrel
// curvature. Off by default; style auditions can turn it on.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float intensity : hint_range(0.0, 1.0) = 0.6;
uniform float curvature : hint_range(0.0, 0.2) = 0.06;
uniform float scanline_count = 360.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv * 2.0 - 1.0;
	c *= 1.0 + curvature * dot(c, c) * intensity;
	vec2 cuv = c * 0.5 + 0.5;
	vec3 col = textureLod(screen_tex, cuv, 0.0).rgb;
	float scan = 0.75 + 0.25 * sin(cuv.y * scanline_count * 6.2831853);
	float mask_x = mod(FRAGCOORD.x, 3.0);
	vec3 mask = vec3(mask_x < 1.0 ? 1.0 : 0.8, mask_x >= 1.0 && mask_x < 2.0 ? 1.0 : 0.8, mask_x >= 2.0 ? 1.0 : 0.8);
	vec3 crt = col * scan * mask * 1.15;
	float inside = step(0.0, cuv.x) * step(cuv.x, 1.0) * step(0.0, cuv.y) * step(cuv.y, 1.0);
	COLOR = vec4(mix(col, crt, intensity) * inside, 1.0);
}
