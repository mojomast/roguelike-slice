shader_type canvas_item;
render_mode unshaded;
// Level 3 only. Wet sinew, a slow vein pulse, and ceiling/floor drips on the
// Crimson Vein backdrops and set pieces. The gameplay lane (the middle of the
// UV) is left alone so bullets stay readable. No white noise.

uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec2 uv = UV;
	float fiber = 0.5 + 0.5 * sin(uv.y * 74.0 + sin(uv.x * 16.0 + TIME * 0.35) * 2.6);
	float vein = smoothstep(0.76, 0.96, 0.5 + 0.5 * sin(uv.x * 20.0 + uv.y * 5.0 + TIME * 1.6));
	float pulse = 0.62 + 0.38 * sin(TIME * 2.3);
	vec3 meat = tex.rgb * mix(vec3(1.0), vec3(0.55, 0.16, 0.18), fiber * 0.5 * amount);
	meat = mix(meat, vec3(0.62, 0.03, 0.07), vein * 0.42 * pulse * amount * tex.a);
	float band = smoothstep(0.16, 0.0, uv.y) + smoothstep(0.84, 1.0, uv.y);
	float column = abs(fract(uv.x * 13.0 + 0.08 * sin(TIME * 0.7)) - 0.5);
	float drip = smoothstep(0.045, 0.0, column) * band * (0.4 + 0.6 * sin(TIME * 2.6 + uv.x * 28.0));
	meat = mix(meat, vec3(0.70, 0.05, 0.08), drip * 0.85);
	float spec = smoothstep(0.88, 1.0, fiber) * band * 0.16 * amount;
	meat += vec3(0.93, 0.84, 0.70) * spec * tex.a;
	float extra = drip * 0.42 * amount * band * (1.0 - tex.a);
	COLOR = vec4(meat, clamp(tex.a + extra, 0.0, 1.0));
}
