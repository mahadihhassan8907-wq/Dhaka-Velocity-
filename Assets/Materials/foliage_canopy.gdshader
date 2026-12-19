shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 foliage_tint : source_color = vec4(0.12, 0.29, 0.16, 1.0);
uniform float wind_strength : hint_range(0.0, 0.08) = 0.032;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 local_position;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
	float height_mask = smoothstep(-0.15, 1.9, VERTEX.y);
	float phase = world_position.x * 0.035 + world_position.z * 0.027;
	float gust = sin(TIME * 1.15 + phase) * 0.65 + sin(TIME * 0.63 + phase * 1.7) * 0.35;
	VERTEX.x += gust * wind_strength * height_mask;
	VERTEX.z += cos(TIME * 0.82 + phase) * wind_strength * 0.45 * height_mask;
}

void fragment() {
	float variation = hash21(floor(world_position.xz * 1.7));
	float height_gradient = smoothstep(-1.8, 2.4, local_position.y);
	vec3 shadow_green = foliage_tint.rgb * 0.62;
	vec3 sun_green = foliage_tint.rgb * 1.22;
	vec3 colour = mix(shadow_green, sun_green, height_gradient * 0.72 + variation * 0.18);
	colour = mix(colour, colour * vec3(0.68, 0.75, 0.72), rain_wetness * 0.28);
	ALBEDO = colour;
	ROUGHNESS = mix(0.94, 0.48, rain_wetness * 0.62);
	SPECULAR = mix(0.18, 0.42, rain_wetness);
}
