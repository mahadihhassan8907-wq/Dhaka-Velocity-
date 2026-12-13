shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.025, 0.15, 0.22, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.34, 0.38, 0.94);

void fragment() {
	float long_wave = sin(UV.x * 1.9 + TIME * 0.52 + sin(UV.y * 1.15 - TIME * 0.28) * 0.65);
	float cross_wave = sin(UV.y * 2.8 - TIME * 0.43 + UV.x * 0.7);
	float ripple = clamp(0.5 + long_wave * 0.24 + cross_wave * 0.12, 0.0, 1.0);
	float glint = pow(max(0.0, sin(UV.x * 4.2 + UV.y * 3.1 + TIME * 0.7)), 10.0);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, ripple * 0.72 + glint * 0.12);
	ROUGHNESS = 0.16;
	METALLIC = 0.08;
	SPECULAR = 0.72;
	ALPHA = mix(deep_color.a, shallow_color.a, ripple);
}
