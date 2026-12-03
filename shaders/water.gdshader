shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;
// Air sungai: dua lapis noise yang bergerak + distorsi gelombang
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.30, 0.45);
uniform vec3 shallow : source_color = vec3(0.55, 0.82, 0.92);

void fragment() {
	vec2 q = UV * 24.0;
	vec2 w1 = vec2(sin(q.y * 7.0 + TIME * 1.4), cos(q.x * 6.0 + TIME * 1.1)) * 0.025;
	vec2 w2 = vec2(cos(q.y * 11.0 - TIME * 1.7), sin(q.x * 9.0 + TIME * 1.3)) * 0.02;
	float a = texture(noise_tex, q * 0.5 + w1 + vec2(TIME * 0.06, TIME * 0.03)).r;
	float b = texture(noise_tex, q * 0.8 + w2 - vec2(TIME * 0.04, -TIME * 0.07)).r;
	float n = (a + b) * 0.5;
	ALBEDO = mix(deep, shallow, smoothstep(0.35, 0.75, n));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = mix(0.78, 0.95, fres);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.8;
}
