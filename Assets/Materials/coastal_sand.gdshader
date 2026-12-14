shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;

float sand_noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 shore_uv = world_position.xz;
	float broad_grain = sand_noise(floor(shore_uv * 1.8));
	float fine_grain = sand_noise(floor(shore_uv * 5.4));
	float tidal_ripple = sin(shore_uv.x * 0.24 + sin(shore_uv.y * 0.11) * 0.55) * 0.5 + 0.5;
	float moisture_wave = sin(shore_uv.x * 0.017 + shore_uv.y * 0.021 + sin(shore_uv.x * 0.007) * 0.8) * 0.5 + 0.5;
	float moisture = clamp(0.46 + (moisture_wave - 0.5) * 0.42 + (broad_grain - 0.5) * 0.18, 0.0, 1.0);

	vec3 dry_sand = vec3(0.68, 0.59, 0.40);
	vec3 damp_sand = vec3(0.54, 0.46, 0.32);
	vec3 wet_sand = vec3(0.37, 0.33, 0.25);
	vec3 colour = mix(dry_sand, damp_sand, smoothstep(0.22, 0.62, moisture));
	colour = mix(colour, wet_sand, smoothstep(0.62, 0.90, moisture));
	colour += (fine_grain - 0.5) * 0.035 + (tidal_ripple - 0.5) * 0.018;

	ALBEDO = colour;
	ROUGHNESS = mix(0.98, 0.62, moisture);
	SPECULAR = mix(0.08, 0.24, moisture);
}
