shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float wetness : hint_range(0.0, 1.0) = 0.16;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV * vec2(118.0, 176.0);
	float aggregate = noise2(uv * 0.32);
	float grain = hash21(floor(uv * 3.7));
	float patch = noise2(UV * vec2(7.0, 11.0));
	float fine = hash21(floor(uv * 8.0));
	float stain = smoothstep(0.67, 0.91, patch) * 0.16;
	float micro_roughness = grain * 0.09 + fine * 0.04;
	vec3 asphalt = vec3(0.052, 0.058, 0.065);
	asphalt *= 0.91 + aggregate * 0.15;
	asphalt += (grain - 0.5) * 0.022;
	asphalt -= stain * 0.035;
	float puddle_mask = smoothstep(0.74, 0.94, noise2(UV * vec2(12.0, 18.0) + vec2(5.0, 9.0)));
	float glint = pow(max(0.0, sin(TIME * 0.55 + UV.x * 34.0 + UV.y * 19.0)), 18.0);
	ALBEDO = asphalt + vec3(glint * puddle_mask * wetness * 0.08);
	ROUGHNESS = clamp(0.94 - puddle_mask * wetness * 0.58 + micro_roughness, 0.24, 1.0);
	METALLIC = 0.0;
}
