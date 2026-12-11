shader_type canvas_item;
// Hit flash for sprites and placeholder art. One shared material; each
// sprite drives its own `flash` through set_instance_shader_parameter, so
// flashing never duplicates materials or breaks batching.

instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_intensity : hint_range(1.0, 6.0) = 2.5;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb * flash_intensity, flash);
}
