shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec3 world_position;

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
}

void fragment() {
	vec2 p = world_position.xz * 0.075;
	float broad = noise2d(p * 0.34);
	float fine = noise2d(p * 2.8);
	float patch = noise2d(p * 0.9 + vec2(17.0, 8.0));
	vec3 grass = vec3(0.16, 0.34, 0.17);
	vec3 dry_grass = vec3(0.34, 0.36, 0.19);
	vec3 soil = vec3(0.31, 0.25, 0.16);
	vec3 colour = mix(grass, dry_grass, smoothstep(0.42, 0.78, broad));
	colour = mix(colour, soil, smoothstep(0.72, 0.88, patch) * 0.32);
	colour *= 0.91 + fine * 0.16;
	ALBEDO = colour;
	ROUGHNESS = 1.0;
}
