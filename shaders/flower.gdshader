shader_type spatial;
render_mode cull_disabled;
// Bunga: batang + kelopak 6 + putik, warna kelopak dari warna instance
varying vec3 vc;

void vertex() {
	vc = COLOR.rgb;
	float h = 1.0 - UV.y;
	VERTEX.x += sin(TIME * 1.7 + MODEL_MATRIX[3].x * 0.6 + MODEL_MATRIX[3].z * 0.4) * 0.18 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float stem = step(abs(p.x), 0.025) * step(p.y, 0.62);
	vec2 q = p - vec2(0.0, 0.7);
	float d = length(q);
	float ang = atan(q.y, q.x);
	float petals = step(d, 0.14 * (0.75 + 0.25 * cos(ang * 6.0)));
	float center = step(d, 0.05);
	if (stem + petals < 0.5) discard;
	vec3 col = vec3(0.04, 0.2, 0.02);
	if (petals > 0.5) col = vc;
	if (center > 0.5) col = vec3(1.0, 0.75, 0.15);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
