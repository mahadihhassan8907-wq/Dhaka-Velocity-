shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.48, 0.46, 0.42, 1.0);
uniform float detail_scale : hint_range(0.1, 3.0) = 0.82;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 local_position;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
}

void fragment() {
	vec3 p = world_position * detail_scale;
	float broad = noise3(p * 0.42);
	float grain = noise3(p * 5.8);
	float streak = noise3(vec3(world_position.x * 1.8, world_position.y * 0.16, world_position.z * 1.8));
	float weathering = smoothstep(0.62, 0.88, streak) * 0.12;
	float pores = (grain - 0.5) * 0.055;
	vec3 concrete = base_color.rgb * (0.90 + broad * 0.16 + pores - weathering);
	float lower_dirt = 1.0 - smoothstep(-0.45, 0.15, local_position.y);
	concrete *= 1.0 - lower_dirt * 0.075;
	concrete = mix(concrete, concrete * vec3(0.70, 0.77, 0.80), rain_wetness * 0.20);
	ALBEDO = clamp(concrete, vec3(0.015), vec3(1.0));
	ROUGHNESS = mix(0.88 + grain * 0.08, 0.46 + grain * 0.08, rain_wetness * 0.72);
	METALLIC = 0.015;
	SPECULAR = mix(0.22, 0.46, rain_wetness);
}
