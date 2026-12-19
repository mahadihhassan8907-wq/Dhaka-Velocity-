shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.025, 0.15, 0.22, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.34, 0.38, 0.94);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float long_wave = sin(UV.x * 1.9 + TIME * 0.52 + sin(UV.y * 1.15 - TIME * 0.28) * 0.65);
	float cross_wave = sin(UV.y * 2.8 - TIME * 0.43 + UV.x * 0.7);
	float rain_ripple = sin(UV.x * 35.0 + TIME * 3.2) * sin(UV.y * 29.0 - TIME * 2.6);
	float ripple = clamp(0.5 + long_wave * 0.24 + cross_wave * 0.12 + rain_ripple * rain_intensity * 0.055, 0.0, 1.0);
	float micro_ripple = sin(UV.x * 17.0 + TIME * 1.1) * sin(UV.y * 13.0 - TIME * 0.86);
	float glint = pow(max(0.0, sin(UV.x * 4.2 + UV.y * 3.1 + TIME * 0.7)), 12.0);
	float crest = smoothstep(0.78, 0.96, ripple + micro_ripple * 0.08);
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 water_colour = mix(deep_color.rgb, shallow_color.rgb, ripple * 0.72 + glint * 0.12);
	water_colour = mix(water_colour, vec3(0.38, 0.55, 0.52), crest * 0.14 + fresnel * 0.20);
	ALBEDO = water_colour;
	ROUGHNESS = mix(mix(0.22, 0.085, clamp(fresnel + glint * 0.25, 0.0, 1.0)), 0.34, rain_intensity * 0.58);
	METALLIC = 0.08;
	SPECULAR = 0.82;
	ALPHA = mix(deep_color.a, shallow_color.a, ripple);
}
