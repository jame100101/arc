shader_type canvas_item;
render_mode unshaded;

// A continuous gradient under the text, not a separate panel, border or bar.
void fragment() {
	vec2 p = UV;
	float left = 1.0 - smoothstep(0.20, 0.64, p.x);
	float lower = smoothstep(0.43, 0.95, p.y);
	float edge = smoothstep(0.38, 0.82, length((p - vec2(0.66, 0.40)) * vec2(1.0, 0.68)));
	float alpha = 1.0 - (1.0 - left * 0.88) * (1.0 - lower * 0.92) * (1.0 - edge * 0.24);
	COLOR = vec4(0.033, 0.059, 0.071, alpha);
}
