shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 grain_uv = UV * vec2(92.0, 148.0);
	vec2 cell = floor(grain_uv);
	float aggregate = hash21(cell);
	float fine_grain = hash21(grain_uv * 3.7);
	float patch = hash21(floor(UV * vec2(7.0, 11.0)));
	float speckle = smoothstep(0.72, 0.96, aggregate) * 0.10;
	vec3 asphalt = vec3(0.047, 0.053, 0.060);
	asphalt += (patch - 0.5) * 0.012;
	asphalt += (fine_grain - 0.5) * 0.018;
	asphalt += speckle;
	ALBEDO = asphalt;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
