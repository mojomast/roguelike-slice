shader_type canvas_item;
render_mode unshaded;
// Post pass 2: radial chromatic aberration (pulsed by big hits), a white
// screen flash and a soft vignette that frames the action for capture.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float chroma : hint_range(0.0, 0.03) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float vignette : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	vec2 split = d * chroma * 2.0;
	vec3 c;
	c.r = textureLod(screen_tex, uv - split, 0.0).r;
	c.g = textureLod(screen_tex, uv, 0.0).g;
	c.b = textureLod(screen_tex, uv + split, 0.0).b;
	float v = 1.0 - vignette * smoothstep(0.35, 0.85, length(d * vec2(1.0, 0.8)));
	c = mix(c * v, flash_color.rgb * 1.5, flash);
	COLOR = vec4(c, 1.0);
}
