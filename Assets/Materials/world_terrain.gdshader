shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = world_position.xz * 0.075;
	float broad = noise2d(p * 0.34);
	float fine = noise2d(p * 2.8);
	float patch = noise2d(p * 0.9 + vec2(17.0, 8.0));
	float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
	float height_band = smoothstep(15.0, 31.0, world_position.y);

	vec3 lush_grass = vec3(0.12, 0.29, 0.13);
	vec3 field_grass = vec3(0.24, 0.37, 0.17);
	vec3 dry_grass = vec3(0.39, 0.36, 0.20);
	vec3 dark_soil = vec3(0.22, 0.18, 0.12);
	vec3 exposed_rock = vec3(0.38, 0.37, 0.33);

	vec3 colour = mix(lush_grass, field_grass, smoothstep(0.28, 0.68, broad));
	colour = mix(colour, dry_grass, smoothstep(0.58, 0.86, patch) * 0.72);
	colour = mix(colour, dark_soil, smoothstep(0.70, 0.90, fine) * 0.30);
	colour = mix(colour, exposed_rock, smoothstep(0.30, 0.68, slope) * 0.78);
	colour = mix(colour, exposed_rock * 0.92, height_band * 0.34);
	colour *= 0.90 + fine * 0.18;

	ALBEDO = colour;
	ROUGHNESS = 0.96;
}
