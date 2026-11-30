shader_type spatial;
render_mode cull_back;

uniform vec4 night_color : source_color = vec4(0.11, 0.16, 0.22, 1.0);
uniform vec4 warm_color : source_color = vec4(0.34, 0.37, 0.30, 1.0);
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform vec2 quiet_center = vec2(0.0);
uniform float quiet_radius = 1.0;
varying vec2 ground_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = ground_pos;
	vec2 d = p - quiet_center;
	d.y /= 1.1791784;
	float local = 1.0 - smoothstep(quiet_radius * 0.65, quiet_radius * 1.15, length(d));
	float grain = hash21(floor(p * 27.0));
	float seam = smoothstep(0.94, 1.0, hash21(floor(p * vec2(1.7, 0.65))));
	float wet = 0.25 + seam * 0.40;
	vec3 base = mix(night_color.rgb, warm_color.rgb, clamp(warmth * 0.74 + local * 0.24, 0.0, 1.0));
	ALBEDO = base * (0.90 + grain * 0.18);
	ROUGHNESS = mix(0.76, 0.31, wet);
	METALLIC = 0.06;
}
