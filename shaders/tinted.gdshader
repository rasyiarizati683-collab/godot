shader_type spatial;
// Material serbaguna: noise grayscale -> gradien 2 warna (+ papan kayu / genteng / pasir opsional)
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 c1 : source_color = vec3(0.2, 0.4, 0.15);
uniform vec3 c2 : source_color = vec3(0.4, 0.6, 0.25);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float contrast = 1.6;
uniform float rough = 0.9;
uniform bool use_vcol = false;
uniform bool use_sand = false;
uniform vec3 sand : source_color = vec3(0.78, 0.66, 0.42);
uniform float planks = 0.0;
uniform float shingles = 0.0;
varying vec3 vcol;
varying float va;

void vertex() {
	vcol = COLOR.rgb;
	va = COLOR.a;
}

void fragment() {
	float n = texture(noise_tex, UV * uv_scale).r;
	n = clamp((n - 0.5) * contrast + 0.5, 0.0, 1.0);
	vec3 c = mix(c1, c2, n);
	if (planks > 0.5) {
		float r = fract(UV.y * planks);
		c *= mix(0.35, 1.0, smoothstep(0.0, 0.06, r) * smoothstep(0.0, 0.06, 1.0 - r));
	}
	if (shingles > 0.5) {
		float row = floor(UV.y * shingles);
		float cc = fract(UV.x * shingles * 1.4 + 0.5 * mod(row, 2.0));
		float r = fract(UV.y * shingles);
		c *= mix(0.4, 1.0, smoothstep(0.0, 0.1, r)) * mix(0.55, 1.0, smoothstep(0.0, 0.05, cc) * smoothstep(0.0, 0.05, 1.0 - cc));
	}
	if (use_sand) c = mix(c, sand * (0.75 + 0.5 * n), va);
	if (use_vcol) c *= vcol;
	ALBEDO = c;
	ROUGHNESS = rough;
}
