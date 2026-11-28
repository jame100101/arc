shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform sampler2D needle_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_value = 0.88;
uniform vec3 lens_world;
uniform vec3 torso_world;
uniform float clearance_strength = 0.0;
varying vec3 needle_world;
void vertex() {
	needle_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 texel = texture(needle_atlas, UV) * tint;
	ALBEDO = texel.rgb;
	ROUGHNESS = roughness_value;
	ALPHA = texel.a;
	float clearance = 0.0;
	if (clearance_strength > 0.001 && distance(INV_VIEW_MATRIX[3].xyz, lens_world) < 0.03) {
		vec3 span = torso_world - lens_world;
		float span_len = clamp(length(span), 0.05, 2.5);
		vec3 unit = normalize(span);
		vec3 from_lens = needle_world - lens_world;
		float along = dot(from_lens, unit);
		float radius = length(from_lens - unit * along);
		float local = (1.0 - smoothstep(0.38, 0.67, radius))
			* smoothstep(-0.08, 0.05, along) * (1.0 - smoothstep(span_len - 0.19, span_len + 0.04, along));
		clearance = local * clearance_strength;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.30 + clearance * 0.74;
	ALPHA_ANTIALIASING_EDGE = 0.4;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(needle_atlas, 0));
}
