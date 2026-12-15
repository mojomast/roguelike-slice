shader_type canvas_item;
render_mode unshaded;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float motion = 0.0;

void fragment() {
	// Godot already applied the texture AND canvas modulation to fragment COLOR.
	// Keep painted alpha intact, including the holes between the set pieces.
	float t = TIME * motion;
	float pulse = 0.5 + 0.5 * sin(t * 2.3);
	float wall = smoothstep(0.15, 0.41, abs(UV.y - 0.5));
	float x = UV.x * 6.2831853;
	float fold = UV.y * 82.0 + sin(x * 3.0 + t * 0.35) * 3.0;
	fold += sin(x * 7.0 - UV.y * 13.0 + pulse) + sin(x * 19.0) * 0.28;
	float ridge = 0.5 + 0.5 * sin(fold);
	float glint = smoothstep(0.94, 1.0, ridge) * smoothstep(0.0, 1.0, sin(x * 11.0 + fold));
	float film = amount * wall * smoothstep(0.02, 0.36, COLOR.r);
	COLOR.rgb *= 1.0 + film * (ridge * 0.52 + pulse * 0.18 - 0.16);
	COLOR.rgb += film * glint * vec3(0.34, 0.15, 0.12);
}
