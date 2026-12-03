shader_type spatial;
render_mode cull_disabled;
// Rumput: helai-helai digambar di quad silang, bergoyang tertiup angin
varying vec3 vc;

void vertex() {
	vc = COLOR.rgb;
	float h = 1.0 - UV.y;
	float sw = sin(TIME * 1.7 + MODEL_MATRIX[3].x * 0.6 + MODEL_MATRIX[3].z * 0.4) * 0.18;
	VERTEX.x += sw * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float h = 1.0 - UV.y;
	float m = 0.0;
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float c = 0.1 + fi * 0.16;
		float hh = 0.55 + 0.45 * fract(sin(fi * 12.9898) * 43758.5453);
		float lean = (fract(sin(fi * 78.233) * 43758.5453) - 0.5) * 0.25;
		float x = UV.x - c - lean * h;
		float w = 0.05 * (1.0 - h / hh);
		if (h < hh && abs(x) < w) m = 1.0;
	}
	if (m < 0.5) discard;
	vec3 base = vec3(0.05, 0.14, 0.03);
	ALBEDO = mix(base, vc, h);
	ROUGHNESS = 1.0;
}
