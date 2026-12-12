#[compute]
#version 450

layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

layout(set = 0, binding = 0, std430) restrict buffer Positions {
	vec2 data[];
} positions;

layout(set = 0, binding = 1, std430) restrict buffer Velocities {
	vec2 data[];
} velocities;

layout(set = 0, binding = 2, std430) restrict readonly buffer Depths {
	float data[];
} depths;

layout(set = 0, binding = 3, std140) uniform Params {
	vec4 field_rect;
	vec4 cool_color;
	vec4 warm_color;
	float dt;
	uint mote_count;
	uint impulse_count;
	uint frame_index;
	vec4 impulses[16];
} params;

layout(rgba16f, set = 0, binding = 4) uniform writeonly image2D output_image;

float hash01(uint value) {
	value ^= value >> 16;
	value *= 0x7feb352dU;
	value ^= value >> 15;
	value *= 0x846ca68bU;
	value ^= value >> 16;
	return float(value & 0x00ffffffU) / 16777215.0;
}

void splat(ivec2 pixel, vec4 color) {
	ivec2 size = imageSize(output_image);
	if (pixel.x >= 0 && pixel.y >= 0 && pixel.x < size.x && pixel.y < size.y) {
		imageStore(output_image, pixel, color);
	}
}

void main() {
	uint index = gl_GlobalInvocationID.x;
	if (index >= params.mote_count) {
		return;
	}
	vec2 p = positions.data[index];
	vec2 v = velocities.data[index];
	float depth = depths.data[index];
	for (uint i = 0U; i < params.impulse_count; i++) {
		vec4 impulse = params.impulses[i];
		vec2 d = p - impulse.xy;
		float l2 = dot(d, d);
		float r2 = impulse.z * impulse.z;
		if (l2 < r2 && l2 > 0.01) {
			float k = (1.0 - l2 / r2) * impulse.w * 420.0 * (0.5 + depth);
			v += normalize(d) * k;
		}
	}
	v *= max(0.0, 1.0 - params.dt * 2.5);
	vec2 drift = vec2(-60.0 * (0.3 + depth * 2.2), 0.0);
	vec2 previous = p;
	p += (drift + v) * params.dt;
	bool wrapped = false;
	if (p.x < params.field_rect.x) {
		p.x = params.field_rect.x + params.field_rect.z;
		uint salt = index * 747796405U + params.frame_index * 2891336453U;
		p.y = params.field_rect.y + hash01(salt) * params.field_rect.w;
		wrapped = true;
	} else if (p.x > params.field_rect.x + params.field_rect.z) {
		p.x = params.field_rect.x;
		wrapped = true;
	}
	if (p.y < params.field_rect.y) {
		p.y = params.field_rect.y + params.field_rect.w;
		wrapped = true;
	} else if (p.y > params.field_rect.y + params.field_rect.w) {
		p.y = params.field_rect.y;
		wrapped = true;
	}
	if (wrapped) {
		previous = p;
	}
	positions.data[index] = p;
	velocities.data[index] = v;
	float heat = clamp(length(v) / 300.0, 0.0, 1.0);
	vec3 rgb = mix(params.cool_color.rgb, params.warm_color.rgb, heat) * (1.0 + heat);
	float alpha = 0.12 + depth * 0.3 + heat * 0.4;
	vec2 motion = p - previous;
	int steps = clamp(int(ceil(length(motion))), 1, 10);
	vec2 origin = params.field_rect.xy;
	for (int i = 0; i < steps; i++) {
		float t = steps == 1 ? 1.0 : float(i + 1) / float(steps);
		vec2 point = mix(previous, p, t) - origin;
		vec4 color = vec4(rgb, alpha * mix(0.35, 1.0, t));
		splat(ivec2(floor(point)), color);
	}
	if (depth > 0.65) {
		vec2 point = p - origin;
		splat(ivec2(floor(point)) + ivec2(0, 1), vec4(rgb, alpha * 0.55));
	}
}
