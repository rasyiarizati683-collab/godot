extends Node3D
## Alam HD — port dari Three.js (alam-hd.html) ke Godot 4.3+
## Seluruh dunia dibuat prosedural lewat kode; main.tscn hanya berisi node ini.

const W := 240.0
const CS := 30.0
const N := 8
const WL := -1.6
const SEG := 180

const SH_TINT := preload("res://shaders/tinted.gdshader")
const SH_GRASS := preload("res://shaders/grass.gdshader")
const SH_FLOWER := preload("res://shaders/flower.gdshader")
const SH_WATER := preload("res://shaders/water.gdshader")

const QS := {
	"Low": {"pr": 0.75, "sh": 0, "tex": 512, "an": 2, "trees": 250, "grass": 300, "gd": 40.0},
	"Medium": {"pr": 0.9, "sh": 1024, "tex": 1024, "an": 4, "trees": 600, "grass": 800, "gd": 60.0},
	"High": {"pr": 1.0, "sh": 2048, "tex": 2048, "an": 8, "trees": 1000, "grass": 1600, "gd": 80.0},
	"Ultra": {"pr": 1.25, "sh": 4096, "tex": 2048, "an": 16, "trees": 1500, "grass": 3000, "gd": 100.0},
}

const TM := {
	"Pagi": {"sd": Vector3(.9, .3, .3), "hz": Color(.96, .78, .64), "zn": Color(.35, .55, .85), "sun": Color(1, .824, .627), "si": 1.5, "hi": .6, "am": Color(.75, .78, .9), "ex": 1.05},
	"Siang": {"sd": Vector3(.5, .8, .35), "hz": Color(.75, .85, .93), "zn": Color(.22, .48, .85), "sun": Color(1, .941, .847), "si": 1.9, "hi": .8, "am": Color(.75, .85, 1.0), "ex": 1.05},
	"Sore": {"sd": Vector3(-.9, .3, .4), "hz": Color(1, .6, .35), "zn": Color(.3, .35, .65), "sun": Color(1, .604, .314), "si": 1.4, "hi": .55, "am": Color(.8, .65, .6), "ex": 1.05},
	"Malam": {"sd": Vector3(.3, .6, .2), "hz": Color(.05, .08, .16), "zn": Color(.01, .02, .08), "sun": Color(.498, .596, .847), "si": .7, "hi": .55, "am": Color(.2, .26, .45), "ex": 1.5},
}

# --- state ---
var map_id := 1
var mode := "explore"
var quality := "High"
var fov_s := 70.0
var chunk_n := 5
var aa := "MSAA"
var tm := "Siang"
var coarse := false

var qd: Dictionary
var world: Node3D
var chunks: Array = []
var far := 150.0
var g_dist := 60.0

var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var win_light: OmniLight3D

var tex_soft: ImageTexture
var tex_fine: ImageTexture
var tex_cell: ImageTexture

# kamera
var yaw := 0.0
var pitch := 0.0
var px := 0.0
var pz := 0.0
var orb_a := 0.0
var orb_h := 14.0
var orb_r := 34.0
var orb_c := Vector3.ZERO
var Z := 1.0
var Zt := 1.0

# input
var jx := 0.0
var jy := 0.0
var joy_id := -1
var touches := {}
var pinch_d := 0.0
var mouse_drag := false

# UI
var ui: CanvasLayer
var panel: PanelContainer
var tools_box: VBoxContainer
var top_bar: HBoxContainer
var menu_btn: Button
var joy: Panel
var knob: Panel
var title_lbl: Label
var fps_lbl: Label
var zoom_lbl: Label
var toast_lbl: Label
var toast_pnl: PanelContainer
var hint_lbl: Label
var loading: ColorRect
var seg := {}
var fps_t := 0.0


# =========================================================== util
func sst(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func H(x: float, z: float) -> float:
	var n := sin(x * .05) * cos(z * .04) * 2.6 + sin(x * .13 + z * .11) * .9 + sin(x * .29 - z * .23) * .3
	if map_id == 1:
		return n * sst(12.0, 34.0, Vector2(x, z).length())
	var d := absf(z - sin(x * .035) * 22.0)
	var t := 1.0 - sst(5.0, 19.0, d)
	return n * .8 * (1.0 - t) - 3.4 * t


# tinggi pijakan (di atas dek jembatan)
func G(x: float, z: float) -> float:
	if map_id == 2 and absf(x) < 1.45 and absf(z) < 19.0:
		return maxf(H(x, z), .75)
	return H(x, z)


func key(k: Key) -> bool:
	return Input.is_key_pressed(k)


# =========================================================== init
func _ready() -> void:
	coarse = DisplayServer.is_touchscreen_available()
	quality = "Medium" if coarse else "High"
	aa = "FXAA" if coarse else "MSAA"

	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 600.0
	add_child(cam)
	cam.current = true

	sun = DirectionalLight3D.new()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)

	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)

	build_ui()
	sync_ui()
	apply_aa()
	await get_tree().process_frame
	await get_tree().process_frame
	build()
	loading.visible = false
	get_tree().create_timer(7.0).timeout.connect(func(): hint_lbl.modulate.a = 0.0)


# =========================================================== tekstur & material
func noise_tex(size: int, freq: float, type: int, oct: int, sd: int = 1) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.seed = sd
	if oct <= 1:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	else:
		n.fractal_octaves = oct
	var img := n.get_seamless_image(size, size)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func tmat(tex: Texture2D, c1: Color, c2: Color, uvs: Vector2 = Vector2.ONE, contrast: float = 1.6, rough: float = 0.9, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_TINT
	m.set_shader_parameter("noise_tex", tex)
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("uv_scale", uvs)
	m.set_shader_parameter("contrast", contrast)
	m.set_shader_parameter("rough", rough)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func smat(c: Color, rough: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


# =========================================================== mesh helper
func merge_meshes(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		st.append_from(p[0], 0, p[1])
	return st.commit()


func cyl(top: float, bot: float, h: float, segs: int, y: float) -> Array:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bot
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return [c, Transform3D(Basis.IDENTITY, Vector3(0, y, 0))]


func blob(r: float, c: Vector3, sx: float = 1.0) -> Array:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 9
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	for i in v.size():
		var p := v[i]
		var k := 1.0 + .16 * sin(p.x * 3.1 + p.y * 2.3) * cos(p.z * 2.7 + p.x)
		p = Vector3(p.x * k * sx, p.y * k, p.z * k * sx)
		nrm[i] = p.normalized()
		v[i] = p + c
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return [m, Transform3D.IDENTITY]


func cone(r: float, h: float, y: float) -> Array:
	return cyl(0.0, r, h, 10, y)


func rock_mesh() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 9
	sm.rings = 7
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	for i in v.size():
		var p := v[i]
		var k := 1.0 + .28 * sin(p.x * 4.0 + p.y * 3.0) * cos(p.z * 5.0 + p.x * 2.0)
		p *= k
		v[i] = p
		nrm[i] = p.normalized()
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# dua quad bersilangan (rumput & bunga); UV (0,0) kiri-atas
func cross_quad(w: float, h: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for q in 2:
		var o := v.size()
		var dir := Vector3(1, 0, 0) if q == 0 else Vector3(0, 0, 1)
		v.append(-dir * w * .5)
		v.append(dir * w * .5)
		v.append(dir * w * .5 + Vector3(0, h, 0))
		v.append(-dir * w * .5 + Vector3(0, h, 0))
		uv.append(Vector2(0, 1))
		uv.append(Vector2(1, 1))
		uv.append(Vector2(1, 0))
		uv.append(Vector2(0, 0))
		for i in 4:
			n.append(Vector3.UP)
		idx.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func make_terrain() -> ArrayMesh:
	var n1 := SEG + 1
	var step := W / SEG
	var cnt := n1 * n1
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	v.resize(cnt)
	nm.resize(cnt)
	uv.resize(cnt)
	col.resize(cnt)
	var i := 0
	var e := 0.6
	for iz in n1:
		for ix in n1:
			var x := -W * .5 + ix * step
			var z := -W * .5 + iz * step
			var h := H(x, z)
			v[i] = Vector3(x, h, z)
			nm[i] = Vector3(H(x - e, z) - H(x + e, z), 2.0 * e, H(x, z - e) - H(x, z + e)).normalized()
			uv[i] = Vector2(ix, iz) / float(SEG)
			var vv := .85 + .15 * sin(x * .7) * cos(z * .6)
			var s := 0.0
			if map_id == 2:
				s = sst(-.3, -1.6, h)
			col[i] = Color(vv, vv, vv, s)
			i += 1
	var idx := PackedInt32Array()
	idx.resize(SEG * SEG * 6)
	var k := 0
	for iz in SEG:
		for ix in SEG:
			var a := iz * n1 + ix
			var b := a + 1
			var c := a + n1
			var d := c + 1
			idx[k] = a
			idx[k + 1] = b
			idx[k + 2] = c
			idx[k + 3] = b
			idx[k + 4] = d
			idx[k + 5] = c
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func make_mm(mesh: Mesh, mat: Material, xf: Array, cols: Array, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
		if mm.use_colors:
			mm.set_instance_color(k, cols[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, shadows: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# =========================================================== build dunia
func build() -> void:
	if world:
		world.queue_free()
	world = Node3D.new()
	add_child(world)
	chunks.clear()
	win_light = null

	qd = QS[quality]
	apply_quality()
	var sh: bool = qd["sh"] > 0
	var T: int = qd["tex"]
	var B: int = maxi(512, int(T * 0.5))

	tex_soft = noise_tex(T, 0.012, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 5, 3)
	tex_fine = noise_tex(B, 0.035, FastNoiseLite.TYPE_SIMPLEX, 4, 7)
	tex_cell = noise_tex(B, 0.03, FastNoiseLite.TYPE_CELLULAR, 1, 11)

	# --- terrain ---
	var m_ground := tmat(tex_soft, Color(.14, .29, .10), Color(.36, .55, .20), Vector2(50, 50), 2.2, 1.0, {"use_vcol": true, "use_sand": map_id == 2})
	var ter := MeshInstance3D.new()
	ter.mesh = make_terrain()
	ter.material_override = m_ground
	ter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ter)

	if map_id == 2:
		var wm := ShaderMaterial.new()
		wm.shader = SH_WATER
		wm.set_shader_parameter("noise_tex", tex_fine)
		var pm := PlaneMesh.new()
		pm.size = Vector2(W, W)
		var wmi := MeshInstance3D.new()
		wmi.mesh = pm
		wmi.material_override = wm
		wmi.position.y = WL
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(wmi)
		make_bridge(sh)
	else:
		make_house(sh)

	# --- jenis pohon ---
	var m_bark := tmat(tex_fine, Color(.18, .12, .08), Color(.38, .27, .17), Vector2(4, 3), 2.0, .95)
	var m_bark_b := tmat(tex_fine, Color(.85, .83, .78), Color(.22, .20, .17), Vector2(1, 3), 3.0, .8)
	var vc := {"use_vcol": true}
	var m_leaf := tmat(tex_fine, Color(.10, .30, .09), Color(.44, .68, .22), Vector2(3, 3), 2.0, .8, vc)
	var m_pine := tmat(tex_fine, Color(.05, .17, .10), Color(.16, .42, .22), Vector2(3, 3), 2.0, .9, vc)
	var m_bush := tmat(tex_fine, Color(.12, .33, .11), Color(.45, .66, .22), Vector2(3, 3), 2.0, .8, vc)
	var m_birch := tmat(tex_fine, Color(.20, .38, .10), Color(.62, .74, .24), Vector2(3, 3), 2.0, .8, vc)

	var TT: Array = [
		{"tg": merge_meshes([cyl(.22, .42, 5.6, 8, 2.8)]), "cg": merge_meshes([blob(2.3, Vector3(0, 5.4, 0)), blob(1.7, Vector3(1.3, 4.5, .7)), blob(1.8, Vector3(-1.1, 4.7, -.8)), blob(1.5, Vector3(.1, 7, .1))]), "tm": m_bark, "cm": m_leaf, "m": 1.0, "hue": .23},
		{"tg": merge_meshes([cyl(.18, .38, 7.5, 7, 3.75)]), "cg": merge_meshes([cone(2.5, 3, 2.6), cone(2.1, 2.8, 4.3), cone(1.7, 2.6, 5.9), cone(1.25, 2.4, 7.4), cone(.8, 2.2, 8.8)]), "tm": m_bark, "cm": m_pine, "m": .9, "hue": .38},
		{"tg": merge_meshes([cyl(.25, .45, 3.2, 8, 1.6)]), "cg": merge_meshes([blob(1.9, Vector3(0, 3.9, 0)), blob(1.4, Vector3(1.1, 3.3, .5)), blob(1.5, Vector3(-1, 3.4, -.6))]), "tm": m_bark, "cm": m_bush, "m": .85, "hue": .26},
		{"tg": merge_meshes([cyl(.14, .24, 6.5, 8, 3.25)]), "cg": merge_meshes([blob(1.5, Vector3(0, 6.2, 0), .8), blob(1.2, Vector3(.5, 5.2, .3), .8), blob(1.1, Vector3(-.4, 7.2, 0), .8), blob(1.0, Vector3(.3, 4.4, -.3), .8)]), "tm": m_bark_b, "cm": m_birch, "m": 1.0, "hue": .16},
	]

	# --- sebar pohon ke chunk ---
	var rnd := RandomNumberGenerator.new()
	rnd.seed = map_id * 7919
	var tb: Array = []
	for i in N * N:
		tb.append([])
	var cnt := 0
	var a := 0
	while a < qd["trees"] * 4 and cnt < qd["trees"]:
		a += 1
		var x := (rnd.randf() - .5) * W * .99
		var z := (rnd.randf() - .5) * W * .99
		var h := H(x, z)
		if map_id == 1 and Vector2(x, z).length() < 17.0:
			continue
		if map_id == 2 and (h < -1.0 or (absf(x) < 4.0 and absf(z) < 22.0)):
			continue
		if rnd.randf() > .55 + .45 * sin(x * .06 + 1.0) * cos(z * .05):
			continue
		var u := rnd.randf()
		var ty := 0 if u < .35 else (1 if u < .65 else (2 if u < .8 else 3))
		var ci := clampi(int(floor((x + W * .5) / CS)), 0, N - 1) * N + clampi(int(floor((z + W * .5) / CS)), 0, N - 1)
		tb[ci].append([x, h, z, .8 + rnd.randf() * .9, rnd.randf() * TAU, ty])
		cnt += 1

	# --- material rumput / bunga / batu ---
	var m_grass := ShaderMaterial.new()
	m_grass.shader = SH_GRASS
	var m_flower := ShaderMaterial.new()
	m_flower.shader = SH_FLOWER
	var m_rock := tmat(tex_cell, Color(.30, .29, .27), Color(.62, .60, .55), Vector2(2, 2), 1.5, .95)
	var grass_mesh := cross_quad(1.4, 1.0)
	var flower_mesh := cross_quad(1.0, 1.0)
	var rk_mesh := rock_mesh()
	var fpal := [Color(.96, .95, .91), Color(1, .82, .23), Color(.91, .31, .42), Color(.6, .42, 1), Color(1, .54, .16)]

	for i in N * N:
		var cx := -W * .5 + (float(i / N) + .5) * CS
		var cz := -W * .5 + (float(i % N) + .5) * CS
		var grp := Node3D.new()
		var tr: Array = tb[i]

		for ty in 4:
			var tl: Array = tr.filter(func(t): return t[5] == ty)
			if tl.is_empty():
				continue
			var xf: Array = []
			var cols: Array = []
			var T4: Dictionary = TT[ty]
			for t in tl:
				var r: float = t[4]
				var s: float = t[3]
				var mm: float = T4["m"]
				var sc := Vector3(s * mm, s * mm * (.9 + fposmod(r, 1.0) * .3), s * mm)
				xf.append(Transform3D(Basis(Vector3.UP, r) * Basis.from_scale(sc), Vector3(t[0], t[1] - .3, t[2])))
				cols.append(Color.from_hsv(T4["hue"] + fposmod(r * 7.0, 1.0) * .05, .22, .8 + fposmod(r * 13.0, 1.0) * .2))
			grp.add_child(make_mm(T4["tg"], T4["tm"], xf, [], sh))
			grp.add_child(make_mm(T4["cg"], T4["cm"], xf, cols, sh))

		# rumput
		var gxf: Array = []
		var gcol: Array = []
		for k in qd["grass"]:
			var x := cx + (rnd.randf() - .5) * CS
			var z := cz + (rnd.randf() - .5) * CS
			var h := H(x, z)
			if map_id == 1 and Vector2(x, z).length() < 8.0:
				continue
			if h < -1.15:
				continue
			var r := rnd.randf()
			var s := .42 + r * .65
			gxf.append(Transform3D(Basis(Vector3.UP, r * TAU) * Basis.from_scale(Vector3(s, s * (.8 + r * .6), s)), Vector3(x, h - .02, z)))
			gcol.append(Color.from_hsv(.2 + r * .08, .65, .55 + r * .4))
		var gm: MultiMeshInstance3D = null
		if not gxf.is_empty():
			gm = make_mm(grass_mesh, m_grass, gxf, gcol, false)
			grp.add_child(gm)

		# bunga
		var fxf: Array = []
		var fcol: Array = []
		for k in int(qd["grass"] / 10):
			var x := cx + (rnd.randf() - .5) * CS
			var z := cz + (rnd.randf() - .5) * CS
			var h := H(x, z)
			if map_id == 1 and Vector2(x, z).length() < 8.0:
				continue
			if h < -.6:
				continue
			var r := rnd.randf()
			var s := .6 + r * .6
			fxf.append(Transform3D(Basis(Vector3.UP, r * TAU) * Basis.from_scale(Vector3(s, s, s)), Vector3(x, h - .02, z)))
			fcol.append(fpal[int(rnd.randf() * 5.0) % 5])
		var fm: MultiMeshInstance3D = null
		if not fxf.is_empty():
			fm = make_mm(flower_mesh, m_flower, fxf, fcol, false)
			grp.add_child(fm)

		# batu
		var kxf: Array = []
		for k in 22:
			var x := cx + (rnd.randf() - .5) * CS
			var z := cz + (rnd.randf() - .5) * CS
			var h := H(x, z)
			var u := rnd.randf()
			if map_id == 1:
				if Vector2(x, z).length() < 10.0 or u > .2:
					continue
			elif h < -3.0 or (h > .4 and u > .08):
				continue
			var s := .3 + rnd.randf() * 1.1
			var r := rnd.randf() * TAU
			kxf.append(Transform3D(Basis(Vector3.UP, r) * Basis.from_scale(Vector3(s, s * .7, s * 1.15)), Vector3(x, h - .1 * s, z)))
		if not kxf.is_empty():
			grp.add_child(make_mm(rk_mesh, m_rock, kxf, [], sh))

		world.add_child(grp)
		chunks.append({"cx": cx, "cz": cz, "grp": grp, "gm": gm, "fm": fm})

	apply_time()
	apply_dist()
	reset_cam()


func make_house(sh: bool) -> void:
	var g := Node3D.new()
	var mw := tmat(tex_fine, Color(.28, .17, .08), Color(.62, .42, .22), Vector2(3, 1.2), 1.8, .9, {"planks": 8.0})
	var mr := tmat(tex_cell, Color(.12, .05, .04), Color(.42, .18, .13), Vector2(4, 2), 1.2, .8, {"shingles": 10.0})
	var ms := tmat(tex_cell, Color(.17, .17, .16), Color(.50, .49, .46), Vector2(3, 1), 1.5, 1.0)
	var pc := smat(Color(.85, .79, .66))
	box(g, Vector3(10.6, .6, 8.6), ms, Vector3(0, .3, 0), Vector3.ZERO, sh)
	box(g, Vector3(10, 4, 8), mw, Vector3(0, 2.6, 0), Vector3.ZERO, sh)
	for s in [1.0, -1.0]:
		box(g, Vector3(11.6, .25, 5.45), mr, Vector3(0, 5.92, s * 2.25), Vector3(s * .6, 0, 0), sh)
	# gable segitiga
	var pr := PrismMesh.new()
	pr.size = Vector3(8, 2.74, .2)
	pr.left_to_right = .5
	for s in [1.0, -1.0]:
		var o := MeshInstance3D.new()
		o.mesh = pr
		o.material_override = pc
		o.rotation.y = PI * .5
		o.position = Vector3(s * 5.0, 4.6 + 1.37, 0)
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(o)
	box(g, Vector3(1.4, 2.6, .15), tmat(tex_fine, Color(.2, .11, .05), Color(.42, .26, .14), Vector2(2, 2), 1.8, .8), Vector3(0, 1.9, 4.05), Vector3.ZERO, sh)
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color(.62, .78, .88)
	gl.emission_enabled = true
	gl.emission = Color(1, .85, .54)
	gl.emission_energy_multiplier = .55
	gl.roughness = .1
	gl.metallic = .3
	var fr := smat(Color(.94, .93, .89), .8)
	for x in [-3.1, 3.1]:
		box(g, Vector3(1.9, 1.7, .12), fr, Vector3(x, 3.1, 4.02), Vector3.ZERO, sh)
		box(g, Vector3(1.5, 1.3, .16), gl, Vector3(x, 3.1, 4.04), Vector3.ZERO, false)
	box(g, Vector3(1, 3.4, 1), ms, Vector3(3.4, 6.9, -1.4), Vector3.ZERO, sh)
	box(g, Vector3(4, .3, 2), ms, Vector3(0, .15, 5.2), Vector3.ZERO, sh)
	box(g, Vector3(3, .2, .8), ms, Vector3(0, .1, 6.3), Vector3.ZERO, sh)
	# cahaya hangat dari jendela (sore/malam)
	win_light = OmniLight3D.new()
	win_light.position = Vector3(0, 3.0, 6.5)
	win_light.omni_range = 14.0
	win_light.light_energy = 1.4
	win_light.light_color = Color(1, .8, .5)
	g.add_child(win_light)
	world.add_child(g)


func make_bridge(sh: bool) -> void:
	var g := Node3D.new()
	var dk := tmat(tex_fine, Color(.28, .17, .08), Color(.62, .42, .22), Vector2(1.5, 6), 1.8, .9, {"planks": 12.0})
	var wd := tmat(tex_fine, Color(.18, .12, .08), Color(.38, .27, .17), Vector2(2, 2), 2.0, .95)
	box(g, Vector3(3, .3, 38), dk, Vector3(0, .6, 0), Vector3.ZERO, sh)
	for s in [-1.0, 1.0]:
		box(g, Vector3(.12, .12, 38), wd, Vector3(s * 1.4, 1.5, 0), Vector3.ZERO, sh)
		box(g, Vector3(.1, .1, 38), wd, Vector3(s * 1.4, 1.05, 0), Vector3.ZERO, sh)
		for z in range(-18, 19, 3):
			box(g, Vector3(.18, 1.2, .18), wd, Vector3(s * 1.4, 1.05, float(z)), Vector3.ZERO, sh)
		for z in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			var c := CylinderMesh.new()
			c.top_radius = .3
			c.bottom_radius = .35
			c.height = 4.4
			c.radial_segments = 8
			var o := MeshInstance3D.new()
			o.mesh = c
			o.material_override = wd
			o.position = Vector3(s * 1.1, -1.6, z)
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.add_child(o)
	world.add_child(g)


# =========================================================== pengaturan grafis
func apply_quality() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = qd["pr"]
	vp.set("anisotropic_filtering_level", clampi(int(log(float(qd["an"])) / log(2.0) + 0.5), 1, 4))
	var sh: bool = qd["sh"] > 0
	sun.shadow_enabled = sh
	RenderingServer.directional_shadow_atlas_set_size(qd["sh"] if sh else 1024, true)


func apply_aa() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X if "MSAA" in aa else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if "FXAA" in aa else Viewport.SCREEN_SPACE_AA_DISABLED


func apply_time() -> void:
	var t: Dictionary = TM[tm]
	var sd: Vector3 = (t["sd"] as Vector3).normalized()
	sun.global_transform = Transform3D(Basis.looking_at(-sd, Vector3.UP), sd * 130.0)
	sun.light_color = t["sun"]
	sun.light_energy = float(t["si"]) * .75
	var hz: Color = t["hz"]
	sky_mat.sky_top_color = t["zn"]
	sky_mat.sky_horizon_color = hz
	sky_mat.ground_horizon_color = hz
	sky_mat.ground_bottom_color = hz.darkened(.4)
	env.fog_light_color = hz
	env.ambient_light_color = t["am"]
	env.ambient_light_energy = t["hi"]
	env.tonemap_exposure = t["ex"]
	if is_instance_valid(win_light):
		win_light.visible = tm == "Malam" or tm == "Sore"


func apply_dist() -> void:
	far = chunk_n * CS
	g_dist = minf(far, qd["gd"])
	env.fog_depth_begin = far * .35
	env.fog_depth_end = far


# =========================================================== kamera & kontrol
func reset_cam() -> void:
	set_zoom(1.0, true)
	if map_id == 1:
		px = 0.0
		pz = 34.0
		yaw = 0.0
		orb_a = .6
		orb_h = 12.0
		orb_r = 34.0
		orb_c = Vector3(0, 3, 0)
	else:
		px = -20.0
		pz = 30.0
		yaw = -.5
		orb_a = .3
		orb_h = 16.0
		orb_r = 40.0
		orb_c = Vector3(0, -1, 0)
	pitch = -.05
	cam.position = Vector3(px, H(px, pz) + 1.7, pz)


func set_zoom(z: float, instant: bool = false) -> void:
	Zt = clampf(z, .4, 3.0)
	if instant:
		Z = Zt
	if zoom_lbl:
		zoom_lbl.text = "%.1fx" % Zt


func look(rel: Vector2) -> void:
	if mode == "explore":
		yaw -= rel.x * .005
		pitch = clampf(pitch - rel.y * .005, -1.4, 1.4)
	else:
		orb_a -= rel.x * .005
		orb_h = clampf(orb_h + rel.y * .15, 3.0, 60.0)


func over_ui(p: Vector2) -> bool:
	for c in [panel, tools_box, top_bar]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return false


func joy_move(p: Vector2) -> void:
	var c := joy.get_global_rect().get_center()
	var v := (p - c) / 50.0
	if v.length() > 1.0:
		v = v.normalized()
	jx = v.x
	jy = v.y
	knob.position = Vector2(35, 35) + v * 35.0


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t: InputEventScreenTouch = e
		if t.pressed:
			if joy.visible and joy_id < 0 and joy.get_global_rect().grow(20).has_point(t.position):
				joy_id = t.index
				joy_move(t.position)
			elif not over_ui(t.position):
				touches[t.index] = t.position
				panel.visible = false
				if touches.size() == 2:
					var ks := touches.keys()
					pinch_d = (touches[ks[0]] as Vector2).distance_to(touches[ks[1]])
		else:
			if t.index == joy_id:
				joy_id = -1
				jx = 0.0
				jy = 0.0
				knob.position = Vector2(35, 35)
			touches.erase(t.index)
			pinch_d = 0.0
	elif e is InputEventScreenDrag:
		var d: InputEventScreenDrag = e
		if d.index == joy_id:
			joy_move(d.position)
		elif touches.has(d.index):
			touches[d.index] = d.position
			if touches.size() >= 2:
				var ks := touches.keys()
				var nd := (touches[ks[0]] as Vector2).distance_to(touches[ks[1]])
				if pinch_d > 0.0:
					set_zoom(Zt * nd / pinch_d)
				pinch_d = nd
			else:
				look(d.relative)
	elif e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not over_ui(mb.position):
				mouse_drag = true
				panel.visible = false
			elif not mb.pressed:
				mouse_drag = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and not over_ui(mb.position):
			set_zoom(Zt * 1.1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not over_ui(mb.position):
			set_zoom(Zt * .91)
	elif e is InputEventMouseMotion:
		var mm: InputEventMouseMotion = e
		if mm.device != InputEvent.DEVICE_ID_EMULATION and mouse_drag:
			look(mm.relative)


func _process(delta: float) -> void:
	if world == null:
		return
	var dt := minf(delta, .05)
	if mode == "explore":
		var f := (1.0 if key(KEY_W) or key(KEY_UP) else 0.0) - (1.0 if key(KEY_S) or key(KEY_DOWN) else 0.0) - jy
		var r := (1.0 if key(KEY_D) or key(KEY_RIGHT) else 0.0) - (1.0 if key(KEY_A) or key(KEY_LEFT) else 0.0) + jx
		var sp := (12.0 if key(KEY_SHIFT) else 6.0) * dt
		var nx := clampf(px + (-sin(yaw) * f + cos(yaw) * r) * sp, -W * .5 + 3.0, W * .5 - 3.0)
		var nz := clampf(pz + (-cos(yaw) * f - sin(yaw) * r) * sp, -W * .5 + 3.0, W * .5 - 3.0)
		if map_id == 2:
			var was_on := absf(px) < 1.45
			var on_deck := was_on and absf(pz) < 19.0
			if absf(nz) < 18.5 and was_on != (absf(nx) < 1.45):
				nx = px
			if not on_deck:
				for s in [-1.0, 1.0]:
					for q in [-12.0, -6.0, 0.0, 6.0, 12.0]:
						if Vector2(nx - s * 1.1, nz - q).length() < .8:
							nx = px
							nz = pz
		px = nx
		pz = nz
		var ny := cam.position.y + (G(px, pz) + 1.7 - cam.position.y) * minf(1.0, dt * 10.0)
		cam.position = Vector3(px, ny, pz)
		cam.rotation = Vector3(pitch, yaw, 0)
	else:
		orb_a += dt * .05
		var rr := orb_r / Z
		var hh := orb_h / sqrt(Z)
		var x := orb_c.x + sin(orb_a) * rr
		var z := orb_c.z + cos(orb_a) * rr
		cam.position = Vector3(x, maxf(orb_c.y + hh, H(x, z) + 3.0), z)
		cam.look_at(Vector3(orb_c.x, orb_c.y + 2.0, orb_c.z))

	Z += (Zt - Z) * (1.0 - exp(-dt * 2.5))
	var tf := clampf(fov_s / Z if mode == "explore" else fov_s, 25.0, 120.0)
	if absf(cam.fov - tf) > .05:
		cam.fov = tf

	var cp := cam.position
	for c in chunks:
		var dd := Vector2(c["cx"] - cp.x, c["cz"] - cp.z).length()
		(c["grp"] as Node3D).visible = dd < far + CS
		var gv := dd < g_dist + CS * .7
		if c["gm"]:
			(c["gm"] as Node3D).visible = gv
		if c["fm"]:
			(c["fm"] as Node3D).visible = gv

	fps_t += dt
	if fps_t >= .5:
		fps_t = 0.0
		fps_lbl.text = "%d fps" % Engine.get_frames_per_second()


# =========================================================== UI
func flat(c: Color, rad: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(margin)
	return s


func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	th.set_stylebox("normal", "Button", flat(Color(.04, .08, .05, .82), 14, 10))
	th.set_stylebox("hover", "Button", flat(Color(.10, .16, .11, .9), 14, 10))
	th.set_stylebox("pressed", "Button", flat(Color(.56, .82, .42), 14, 10))
	th.set_stylebox("hover_pressed", "Button", flat(Color(.56, .82, .42), 14, 10))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_pressed_color", "Button", Color(.06, .12, .04))
	th.set_color("font_hover_pressed_color", "Button", Color(.06, .12, .04))
	th.set_stylebox("panel", "PanelContainer", flat(Color(.04, .07, .05, .88), 18, 14))
	return th


func pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(Color(.04, .08, .05, .82), 20, 8))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func tool_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(64, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	tools_box.add_child(b)
	return b


func add_seg(parent: Control, label: String, k: String, items: Array) -> void:
	var l := Label.new()
	l.text = label
	l.modulate = Color(1, 1, 1, .75)
	parent.add_child(l)
	var fl := HFlowContainer.new()
	parent.add_child(fl)
	seg[k] = []
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(100, 46)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_seg.bind(k, it[1]))
		fl.add_child(b)
		seg[k].append([b, it[1]])


func add_slider(parent: Control, label: String, lo: float, hi: float, val: float, cb: Callable) -> void:
	var l := Label.new()
	l.text = "%s: %d" % [label, int(val)]
	l.modulate = Color(1, 1, 1, .75)
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = val
	s.custom_minimum_size = Vector2(0, 36)
	s.value_changed.connect(func(v: float):
		l.text = "%s: %d" % [label, int(v)]
		cb.call(v))
	parent.add_child(s)


func build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	ui.add_child(root)

	var inset := 0.0
	if coarse:
		inset = DisplayServer.get_display_safe_area().position.y / maxf(.01, get_viewport().get_final_transform().get_scale().y)

	# bar atas
	top_bar = HBoxContainer.new()
	top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	top_bar.offset_top = 10.0 + inset
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	var pl := pill()
	var hb := HBoxContainer.new()
	title_lbl = Label.new()
	fps_lbl = Label.new()
	fps_lbl.text = "-- fps"
	hb.add_child(title_lbl)
	var dot := Label.new()
	dot.text = "·"
	hb.add_child(dot)
	hb.add_child(fps_lbl)
	pl.add_child(hb)
	top_bar.add_child(pl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp)
	menu_btn = Button.new()
	menu_btn.text = "Pengaturan"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(func(): panel.visible = not panel.visible)
	top_bar.add_child(menu_btn)

	# tools kanan
	tools_box = VBoxContainer.new()
	tools_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	tools_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tools_box)
	tool_btn("+", func(): set_zoom(Zt * 1.25))
	var zp := pill()
	zoom_lbl = Label.new()
	zoom_lbl.text = "1.0x"
	zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zp.add_child(zoom_lbl)
	tools_box.add_child(zp)
	tool_btn("−", func(): set_zoom(Zt / 1.25))
	tool_btn("Foto", take_shot)
	tool_btn("Layar", toggle_landscape)

	# joystick (HP)
	joy = Panel.new()
	joy.custom_minimum_size = Vector2(120, 120)
	joy.size = Vector2(120, 120)
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.offset_left = 24
	joy.offset_right = 144
	joy.offset_bottom = -34
	joy.offset_top = -154
	var jb := flat(Color(1, 1, 1, .12), 60, 0)
	jb.border_color = Color(1, 1, 1, .3)
	jb.set_border_width_all(2)
	joy.add_theme_stylebox_override("panel", jb)
	joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy)
	knob = Panel.new()
	knob.size = Vector2(50, 50)
	knob.position = Vector2(35, 35)
	knob.add_theme_stylebox_override("panel", flat(Color(1, 1, 1, .55), 25, 0))
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy.add_child(knob)

	# hint
	hint_lbl = Label.new()
	hint_lbl.text = "Joystick untuk jalan · seret layar untuk melihat · cubit untuk zoom" if coarse else "WASD / panah untuk jalan · Shift lari · seret mouse untuk melihat · scroll untuk zoom"
	hint_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 14)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_lbl)

	# toast
	toast_pnl = pill()
	toast_lbl = Label.new()
	toast_pnl.add_child(toast_lbl)
	toast_pnl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	toast_pnl.offset_top = 70.0 + inset
	toast_pnl.modulate.a = 0.0
	root.add_child(toast_pnl)

	# panel pengaturan
	panel = PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = .42
	panel.anchor_bottom = 1.0
	panel.visible = false
	root.add_child(panel)
	var scr := ScrollContainer.new()
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scr)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scr.add_child(vb)
	add_seg(vb, "Map", "map", [["Rumah & Hutan", "1"], ["Sungai", "2"]])
	add_seg(vb, "Mode", "mode", [["Explore", "explore"], ["Diam", "diam"]])
	add_seg(vb, "Grafis", "q", [["Low", "Low"], ["Medium", "Medium"], ["High", "High"], ["Ultra", "Ultra"]])
	add_seg(vb, "Waktu", "tm", [["Pagi", "Pagi"], ["Siang", "Siang"], ["Sore", "Sore"], ["Malam", "Malam"]])
	add_seg(vb, "Anti-aliasing", "aa", [["Off", "Off"], ["FXAA", "FXAA"], ["MSAA 4x", "MSAA"], ["MSAA+FXAA", "MSAA+FXAA"]])
	add_slider(vb, "FOV (°)", 45, 110, fov_s, func(v: float): fov_s = v)
	add_slider(vb, "Chunk (jarak render)", 2, 8, chunk_n, func(v: float):
		chunk_n = int(v)
		apply_dist())

	# loading
	loading = ColorRect.new()
	loading.color = Color(.047, .10, .063)
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ll := Label.new()
	ll.text = "Membangun dunia…"
	ll.set_anchors_preset(Control.PRESET_FULL_RECT)
	ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading.add_child(ll)
	root.add_child(loading)


func get_state(k: String) -> String:
	match k:
		"map": return str(map_id)
		"mode": return mode
		"q": return quality
		"tm": return tm
		"aa": return aa
	return ""


func sync_ui() -> void:
	for k in seg:
		for it in seg[k]:
			(it[0] as Button).set_pressed_no_signal(get_state(k) == it[1])
	title_lbl.text = "Rumah & Hutan" if map_id == 1 else "Sungai Hutan"
	joy.visible = coarse and mode == "explore"


func _on_seg(k: String, v: String) -> void:
	match k:
		"map":
			map_id = int(v)
			rebuild()
		"mode":
			mode = v
			hint_lbl.modulate.a = .85
			get_tree().create_timer(4.0).timeout.connect(func(): hint_lbl.modulate.a = 0.0)
		"q":
			quality = v
			rebuild()
		"tm":
			tm = v
			apply_time()
		"aa":
			aa = v
			apply_aa()
	sync_ui()


func rebuild() -> void:
	loading.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	build()
	loading.visible = false
	sync_ui()


func toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_pnl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_property(toast_pnl, "modulate:a", 0.0, .3)


func take_shot() -> void:
	ui.visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	ui.visible = true
	var path := "user://alam-hd-map%d-%s.png" % [map_id, tm.to_lower()]
	if img.save_png(path) == OK:
		toast("Screenshot disimpan: " + ProjectSettings.globalize_path(path))
	else:
		toast("Screenshot gagal disimpan")


func toggle_landscape() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		toast("Mode layar penuh / landscape")
