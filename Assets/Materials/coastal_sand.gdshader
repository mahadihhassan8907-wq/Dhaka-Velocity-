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
	float grain = sand_noise(floor(world_position.xz * 1.8));
	float dune = sin(world_position.x * 0.045 + world_position.y * 0.02) * 0.035;
	vec3 wet_sand = vec3(0.43, 0.37, 0.25);
	vec3 dry_sand = vec3(0.68, 0.59, 0.40);
	ALBEDO = mix(wet_sand, dry_sand, 0.48 + dune + grain * 0.12);
	ROUGHNESS = 1.0;
}
