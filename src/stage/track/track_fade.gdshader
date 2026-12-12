shader_type canvas_item;
// Track chunks fade in across their left `fade_px` (local pixels), so each
// segment's strip dissolves over the previous one inside the overlap.
// One shared material; each chunk sets its own fade as an instance uniform.

instance uniform float fade_px = 0.0;
varying float local_x;

void vertex() {
	local_x = VERTEX.x;
}

void fragment() {
	if (fade_px > 0.0) {
		COLOR.a *= clamp(local_x / fade_px, 0.0, 1.0);
	}
}
