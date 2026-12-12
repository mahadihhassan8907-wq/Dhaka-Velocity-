shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_water : source_color = vec3(0.025, 0.16, 0.22);
uniform vec3 shallow_water : source_color = vec3(0.06, 0.31, 0.34);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wave_a = sin(world_position.x * 0.035 + world_position.z * 0.018 + TIME * 0.72);
	float wave_b = sin(world_position.z * 0.052 - world_position.x * 0.014 - TIME * 0.48);
	float ripple = (wave_a + wave_b) * 0.5;
	float crest = smoothstep(0.68, 0.96, ripple);
	vec3 water = mix(deep_water, shallow_water, 0.38 + ripple * 0.16);
	water = mix(water, vec3(0.28, 0.48, 0.46), crest * 0.18);
	ALBEDO = water;
	ROUGHNESS = 0.24;
	METALLIC = 0.08;
	EMISSION = water * 0.025;
}
