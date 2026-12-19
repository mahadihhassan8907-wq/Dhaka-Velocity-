shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_water : source_color = vec3(0.025, 0.16, 0.22);
uniform vec3 shallow_water : source_color = vec3(0.06, 0.31, 0.34);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wave_a = sin(world_position.x * 0.035 + world_position.z * 0.018 + TIME * 0.72);
	float wave_b = sin(world_position.z * 0.052 - world_position.x * 0.014 - TIME * 0.48);
	float rain_ripple = sin(world_position.x * 0.31 + TIME * 2.8) * sin(world_position.z * 0.27 - TIME * 2.4);
	float ripple = (wave_a + wave_b) * 0.5 + rain_ripple * rain_intensity * 0.055;
	float crest = smoothstep(0.68, 0.96, ripple);
	float micro_wave = sin(world_position.x * 0.19 + TIME * 1.1) * sin(world_position.z * 0.16 - TIME * 0.88);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.2);
	vec3 water = mix(deep_water, shallow_water, 0.38 + ripple * 0.16);
	water = mix(water, vec3(0.28, 0.48, 0.46), crest * 0.18);
	water += vec3(0.012, 0.022, 0.025) * micro_wave;
	water = mix(water, vec3(0.34, 0.54, 0.52), fresnel * 0.24);
	ALBEDO = water;
	ROUGHNESS = mix(mix(0.26, 0.09, fresnel), 0.32, rain_intensity * 0.52);
	METALLIC = 0.10;
	SPECULAR = 0.82;
	EMISSION = water * 0.018;
}
