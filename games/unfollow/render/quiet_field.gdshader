shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.73, 0.91, 0.70, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.65;
uniform float fill_strength : hint_range(0.0, 1.0) = 0.11;
uniform float edge_width : hint_range(0.01, 0.2) = 0.035;

void fragment() {
	float r = length((UV - vec2(0.5)) * 2.0);
	float ring = 1.0 - smoothstep(edge_width * 0.3, edge_width, abs(r - 0.93));
	float fill = (1.0 - smoothstep(0.72, 0.94, r)) * fill_strength;
	ALBEDO = tint.rgb;
	ALPHA = clamp((ring * 0.83 + fill) * opacity, 0.0, 1.0);
}
