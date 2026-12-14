shader_type canvas_item;
render_mode unshaded, blend_mix;
// One atlas of four gib sprites. INSTANCE_CUSTOM.x is the frame 0..3.
// COLOR tints and fades; the atlas keeps the bone and meat readable.

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float frame = clamp(floor(v_custom.x + 0.01), 0.0, 3.0);
	vec2 suv = vec2((UV.x + frame) / 4.0, UV.y);
	vec4 tex = texture(TEXTURE, suv);
	if (tex.a < 0.03) {
		discard;
	}
	COLOR = vec4(tex.rgb * COLOR.rgb, tex.a * COLOR.a);
}
