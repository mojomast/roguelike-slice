shader_type canvas_item;

// Full-screen desaturation for the typing lock-on iris. Mixes the screen
// colour towards its luminance; works in Forward+ and Compatibility.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec4 screen = texture(screen_tex, SCREEN_UV);
	float luminance = dot(screen.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 grey = vec3(luminance);
	COLOR = vec4(mix(screen.rgb, grey, amount), screen.a);
}
