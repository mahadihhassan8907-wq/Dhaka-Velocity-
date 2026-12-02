shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

void vertex() {
	float wave_a = sin(VERTEX.x * 0.055 + TIME * 0.72);
	float wave_b = cos(VERTEX.z * 0.073 - TIME * 0.58);
	float wave_c = sin((VERTEX.x + VERTEX.z) * 0.035 + TIME * 0.34);
	VERTEX.y += wave_a * 0.028 + wave_b * 0.022 + wave_c * 0.012;
}

void fragment() {
	vec2 flow_uv = UV * vec2(38.0, 31.0);
	float ripple_a = sin(flow_uv.x * 1.7 + TIME * 0.8);
	float ripple_b = cos(flow_uv.y * 2.1 - TIME * 0.55);
	float ripple = (ripple_a + ripple_b) * 0.5;
	float shimmer = smoothstep(0.52, 0.92, ripple) * 0.12;
	vec3 deep_water = vec3(0.018, 0.105, 0.145);
	vec3 shallow_water = vec3(0.035, 0.205, 0.225);
	ALBEDO = mix(deep_water, shallow_water, 0.34 + ripple * 0.10) + vec3(shimmer * 0.35, shimmer, shimmer);
	ROUGHNESS = 0.24;
	METALLIC = 0.12;
	SPECULAR = 0.72;
}
