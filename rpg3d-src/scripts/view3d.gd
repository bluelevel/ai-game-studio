extends Node3D
## 3D 화면. 게임 규칙은 2D 좌표(픽셀)로 돌아가고, 여기서 그 상태를 3D 모델로 보여준다.
## 2D (x, y) 픽셀 → 3D (x, 0, y) 미터, 32픽셀 = 1미터

const K := 1.0 / 32.0
const GroundS = preload("res://scripts/ground.gd")
const CAM_OFFSET := Vector3(0, 9.8, 6.8)

var main
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var ground_mat: StandardMaterial3D
var fx_mesh: ImmediateMesh
var fx_mat: StandardMaterial3D
var flash_mat: StandardMaterial3D
var rage_mat: StandardMaterial3D
var xray_mat: StandardMaterial3D
var models := {}
var mats := {}
var meshes := {}
var fires: Array = []
var cam_focus := Vector3.ZERO
var zoom := 1.0
var time := 0.0
var fx_v := PackedVector3Array()
var fx_c := PackedColorArray()


static func W(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x * K, h, p.y * K)


func _ready() -> void:
	_make_shared_materials()
	_environment()
	_ground()
	_props()
	for e in main.enemies:
		_add_model(e, e.kind)
	for n in main.npcs:
		_add_model(n, "npc_" + n.id)
	_add_model(main.player, "player")
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 44.0
	cam.near = 0.5
	cam.far = 95.0
	add_child(cam)
	cam.current = true
	fx_mesh = ImmediateMesh.new()
	var fxi := MeshInstance3D.new()
	fxi.mesh = fx_mesh
	fxi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fxi)
	cam_focus = W(main.player.position)
	_update_camera(1.0)
	# 휴대폰 고해상도 화면에서는 3D만 조금 낮은 해상도로 그린다 (글자는 그대로 선명)
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		var ws := get_window().size
		if ws.x > 0:
			get_viewport().scaling_3d_scale = clampf(900.0 / ws.x, 0.5, 1.0)


func snap_camera() -> void:
	cam_focus = W(main.player.position)
	_update_camera(1.0)


# ───────────────────────── 재료·도형 ─────────────────────────

func _make_shared_materials() -> void:
	fx_mat = StandardMaterial3D.new()
	fx_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx_mat.vertex_color_use_as_albedo = true
	fx_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = Color(0.7, 0.55, 0.5)
	rage_mat = flash_mat.duplicate()
	rage_mat.albedo_color = Color(0.45, 0.0, 0.0)
	xray_mat = StandardMaterial3D.new()
	xray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xray_mat.no_depth_test = true
	xray_mat.albedo_color = Color(0.55, 0.75, 1.0, 0.35)
	xray_mat.render_priority = -1


func mat(c: Color, glow := false) -> StandardMaterial3D:
	var key := c.to_html() + ("g" if glow else "")
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats[key] = m
	return m


func _mesh(kind: String, a := 0.0, b := 0.0, c := 0.0) -> Mesh:
	var key := "%s_%s_%s_%s" % [kind, a, b, c]
	if meshes.has(key):
		return meshes[key]
	var m: Mesh
	match kind:
		"box":
			var bm := BoxMesh.new()
			bm.size = Vector3(a, b, c)
			m = bm
		"sphere":
			var sm := SphereMesh.new()
			sm.radius = a
			sm.height = a * 2.0
			sm.radial_segments = 12
			sm.rings = 6
			m = sm
		"hemi":
			var hm := SphereMesh.new()
			hm.radius = a
			hm.height = a
			hm.is_hemisphere = true
			hm.radial_segments = 12
			hm.rings = 4
			m = hm
		"cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = a
			cm.bottom_radius = b
			cm.height = c
			cm.radial_segments = 10
			cm.rings = 1
			m = cm
		"caps":
			var ca := CapsuleMesh.new()
			ca.radius = a
			ca.height = b
			ca.radial_segments = 12
			ca.rings = 4
			m = ca
		"prism":
			var pm := PrismMesh.new()
			pm.size = Vector3(a, b, c)
			m = pm
	meshes[key] = m
	return m


func _put(parent: Node3D, m: Mesh, pos: Vector3, col: Color, rot := Vector3.ZERO, glow := false, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat(col, glow)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if glow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(p: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	return _put(p, _mesh("box", size.x, size.y, size.z), pos, col, rot)


func _ball(p: Node3D, r: float, pos: Vector3, col: Color, scl := Vector3.ONE, glow := false) -> MeshInstance3D:
	return _put(p, _mesh("sphere", r), pos, col, Vector3.ZERO, glow, scl)


func _cyl(p: Node3D, top: float, bottom: float, h: float, pos: Vector3, col: Color, rot := Vector3.ZERO, glow := false) -> MeshInstance3D:
	return _put(p, _mesh("cyl", top, bottom, h), pos, col, rot, glow)


func _pivot(p: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	p.add_child(n)
	return n


# ───────────────────────── 환경·땅 ─────────────────────────

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a8c8d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4d2e6")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("a8c8d8")
	env.fog_density = 0.01
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color("fff0d4")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	sun.shadow_bias = 0.04
	add_child(sun)


func _ground() -> void:
	var outer := MeshInstance3D.new()
	var op := PlaneMesh.new()
	op.size = Vector2(260, 260)
	outer.mesh = op
	outer.position = Vector3(25, -0.02, 47)
	outer.material_override = mat(Color("2a3d24"))
	add_child(outer)
	var mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(1600 * K, 3000 * K)
	mi.mesh = pl
	mi.position = Vector3(800 * K, 0, 1500 * K)
	ground_mat = StandardMaterial3D.new()
	ground_mat.albedo_color = Color("6ea54b")
	ground_mat.roughness = 1.0
	mi.material_override = ground_mat
	add_child(mi)
	# 2D 땅 그림(길, 광장, 투기장)을 한 번 그려서 3D 땅의 무늬로 쓴다
	var sv := SubViewport.new()
	sv.size = Vector2i(1536, 2880)
	sv.disable_3d = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var g = GroundS.new()
	g.main = main
	g.scale = Vector2(0.96, 0.96)
	sv.add_child(g)
	add_child(sv)
	_bake(sv)


func _bake(sv: SubViewport) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var tex := sv.get_texture()
	var img: Image = tex.get_image() if tex != null else null
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		ground_mat.albedo_texture = ImageTexture.create_from_image(img)
		ground_mat.albedo_color = Color.WHITE
	sv.queue_free()


# ───────────────────────── 배경 물체 (MultiMesh 로 묶어서 가볍게) ─────────────────────────

func _mm(m: Mesh, xf: Array, cols: Array, shadow := true) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.9
	mmi.material_override = mt
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _xf(pos: Vector3, scl: Vector3, rot_y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rot_y).scaled(scl), pos)


func _shade(c: Color, t: float) -> Color:
	return c.lightened(t) if t > 0 else c.darkened(-t)


func _props() -> void:
	var trunk_x: Array = []
	var trunk_c: Array = []
	var leaf_x: Array = []
	var leaf_c: Array = []
	var cone_x: Array = []
	var cone_c: Array = []
	var rock_x: Array = []
	var rock_c: Array = []
	for p in main.props:
		var r := RandomNumberGenerator.new()
		r.seed = p.seed_v
		var sc := r.randf_range(0.85, 1.2)
		var tint := r.randf_range(-0.08, 0.08)
		var base := W(p.position)
		var ry := r.randf() * TAU
		match p.kind:
			"tree":
				trunk_x.append(_xf(base + Vector3(0, 0.55 * sc, 0), Vector3(1, 1.1, 1) * sc, ry))
				trunk_c.append(Color("6b4526"))
				var g := _shade(Color("4a8f3c"), tint)
				leaf_x.append(_xf(base + Vector3(0, 1.75 * sc, 0), Vector3(1.05, 0.9, 1.05) * sc, ry))
				leaf_c.append(g)
				leaf_x.append(_xf(base + Vector3(0.45, 1.5, 0.25) * sc, Vector3(0.65, 0.6, 0.65) * sc, ry))
				leaf_c.append(g.darkened(0.12))
				leaf_x.append(_xf(base + Vector3(-0.4, 1.55, -0.2) * sc, Vector3(0.6, 0.55, 0.6) * sc, ry))
				leaf_c.append(g.darkened(0.06))
				leaf_x.append(_xf(base + Vector3(0.05, 2.45, 0.05) * sc, Vector3(0.6, 0.55, 0.6) * sc, ry))
				leaf_c.append(g.lightened(0.12))
			"pine":
				trunk_x.append(_xf(base + Vector3(0, 0.35 * sc, 0), Vector3(0.9, 0.7, 0.9) * sc, ry))
				trunk_c.append(Color("5a3a20"))
				var pg := _shade(Color("2f6640"), tint)
				for i in 3:
					var k := 1.0 - i * 0.24
					cone_x.append(_xf(base + Vector3(0, (0.95 + i * 0.7) * sc, 0), Vector3(1.05 * k, 1.05, 1.05 * k) * sc, ry + i))
					cone_c.append(pg.lightened(0.06 * i))
			"rock":
				rock_x.append(_xf(base + Vector3(0, 0.15, 0), Vector3(0.75, 0.55, 0.62) * sc, ry))
				rock_c.append(_shade(Color("858a91"), tint))
			"house":
				_house(base)
			"tent":
				_tent(base, tint)
			"well":
				_well(base)
			"fire":
				_fire(base)
	_mm(_mesh("cyl", 0.12, 0.19, 1.0), trunk_x, trunk_c)
	var leaf := SphereMesh.new()
	leaf.radius = 1.0
	leaf.height = 2.0
	leaf.radial_segments = 8
	leaf.rings = 5
	_mm(leaf, leaf_x, leaf_c)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.1
	cone.radial_segments = 7
	cone.rings = 1
	_mm(cone, cone_x, cone_c)
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 2.0
	rock.radial_segments = 6
	rock.rings = 3
	_mm(rock, rock_x, rock_c)
	_grass()


func _grass() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1234
	var gx: Array = []
	var gc: Array = []
	var fx: Array = []
	var fc: Array = []
	var flowers := [Color("ffe36b"), Color("ff8ab5"), Color("ffffff"), Color("9ecbff")]
	var tries := 0
	while gx.size() < 2600 and tries < 12000:
		tries += 1
		var p := Vector2(r.randf_range(10, 1590), r.randf_range(740, 2990))
		if absf(p.x - main.road_x(p.y)) < 34 or p.distance_to(Vector2(800, 2580)) < 135:
			continue
		var col: Color = main.ground.col_at(p.y).darkened(r.randf_range(0.0, 0.2))
		var s := r.randf_range(0.7, 1.3)
		gx.append(_xf(W(p, 0.12 * s), Vector3(s, s, s), r.randf() * TAU))
		gc.append(col)
		if p.y > 1900 and r.randf() < 0.12:
			fx.append(_xf(W(p + Vector2(6, 3), 0.18), Vector3.ONE, 0))
			fc.append(flowers[r.randi() % 4])
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.09
	blade.height = 0.26
	blade.radial_segments = 3
	blade.rings = 1
	_mm(blade, gx, gc, false)
	var fl := SphereMesh.new()
	fl.radius = 0.06
	fl.height = 0.12
	fl.radial_segments = 6
	fl.rings = 3
	_mm(fl, fx, fc, false)


func _house(b: Vector3) -> void:
	var h := _pivot(self, b)
	_box(h, Vector3(3.7, 2.2, 2.0), Vector3(0, 1.1, -1.0), Color("d9c49c"))
	for x in [-1.83, 1.83]:
		_box(h, Vector3(0.14, 2.2, 0.14), Vector3(x, 1.1, -0.02), Color("6b4a2b"))
		_box(h, Vector3(0.14, 2.2, 0.14), Vector3(x, 1.1, -1.98), Color("6b4a2b"))
	_box(h, Vector3(3.72, 0.12, 0.05), Vector3(0, 1.25, 0.0), Color("6b4a2b"))
	_box(h, Vector3(0.7, 1.2, 0.06), Vector3(0, 0.6, 0.01), Color("5a3a20"))
	for x in [-1.15, 1.15]:
		_put(h, _mesh("box", 0.55, 0.5, 0.06), Vector3(x, 1.55, 0.01), Color("ffe6a0"), Vector3.ZERO, true)
		_box(h, Vector3(0.06, 0.5, 0.08), Vector3(x, 1.55, 0.02), Color("6b4a2b"))
	_put(h, _mesh("prism", 2.6, 1.35, 4.4), Vector3(0, 2.87, -1.0), Color("9c3b30"), Vector3(0, PI / 2, 0))
	_box(h, Vector3(4.4, 0.1, 0.12), Vector3(0, 2.25, 0.3), Color("6e2c24"))
	_box(h, Vector3(0.4, 0.9, 0.4), Vector3(1.0, 3.2, -1.3), Color("7a6a5a"))


func _tent(b: Vector3, tint: float) -> void:
	var t := _pivot(self, b)
	var c := _shade(Color("a3814f"), tint)
	_put(t, _mesh("prism", 2.4, 1.9, 1.7), Vector3(0, 0.95, -0.5), c)
	_put(t, _mesh("prism", 0.7, 0.95, 0.05), Vector3(0, 0.48, 0.36), Color("2a1e14"))
	_cyl(t, 0.03, 0.03, 0.8, Vector3(0, 2.15, -0.5), Color("5a3a20"))
	_box(t, Vector3(0.45, 0.25, 0.03), Vector3(0.23, 2.4, -0.5), Color("b03030"))


func _well(b: Vector3) -> void:
	var w := _pivot(self, b + Vector3(0, 0, -0.25))
	_cyl(w, 0.7, 0.75, 0.6, Vector3(0, 0.3, 0), Color("8d8d8d"))
	_cyl(w, 0.58, 0.58, 0.02, Vector3(0, 0.55, 0), Color("3d6ea8"))
	for x in [-0.62, 0.62]:
		_cyl(w, 0.06, 0.06, 1.6, Vector3(x, 0.8, 0), Color("6b4526"))
	_put(w, _mesh("prism", 1.7, 0.6, 1.0), Vector3(0, 1.85, 0), Color("b04a3a"))


func _fire(b: Vector3) -> void:
	var f := _pivot(self, b)
	_cyl(f, 0.08, 0.08, 0.9, Vector3(0, 0.1, 0), Color("5a3a20"), Vector3(0, 0.5, PI / 2))
	_cyl(f, 0.08, 0.08, 0.9, Vector3(0, 0.1, 0), Color("4a2e18"), Vector3(0, -0.6, PI / 2))
	var flame := _cyl(f, 0.0, 0.28, 0.8, Vector3(0, 0.5, 0), Color("ff7a1a"), Vector3.ZERO, true)
	var inner := _cyl(f, 0.0, 0.16, 0.55, Vector3(0, 0.4, 0), Color("ffd23a"), Vector3.ZERO, true)
	var light := OmniLight3D.new()
	light.light_color = Color("ff9a40")
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(0, 1.0, 0)
	f.add_child(light)
	fires.append([flame, inner, light])


# ───────────────────────── 캐릭터 모델 ─────────────────────────

func _humanoid(root: Node3D, skin: Color, cloth: Color, legs: Color) -> Dictionary:
	var d := {}
	var body := _pivot(root, Vector3.ZERO)
	d.body = body
	d.leg_l = _pivot(body, Vector3(-0.11, 0.45, 0))
	d.leg_r = _pivot(body, Vector3(0.11, 0.45, 0))
	_box(d.leg_l, Vector3(0.15, 0.45, 0.17), Vector3(0, -0.22, 0), legs)
	_box(d.leg_r, Vector3(0.15, 0.45, 0.17), Vector3(0, -0.22, 0), legs)
	_put(body, _mesh("caps", 0.25, 0.8), Vector3(0, 0.82, 0), cloth)
	d.head = _pivot(body, Vector3(0, 1.38, 0))
	_ball(d.head, 0.21, Vector3.ZERO, skin)
	d.arm_l = _pivot(body, Vector3(-0.31, 1.08, 0))
	d.arm_r = _pivot(body, Vector3(0.31, 1.08, 0))
	for a in [d.arm_l, d.arm_r]:
		_box(a, Vector3(0.12, 0.4, 0.13), Vector3(0, -0.2, 0), cloth.darkened(0.1))
		_ball(a, 0.075, Vector3(0, -0.42, 0), skin)
	d.arm_l.rotation.x = 0.3
	d.arm_r.rotation.x = 0.5
	return d


func _eyes(head: Node3D, col: Color, y := 0.02, glow := false) -> void:
	for x in [-0.075, 0.075]:
		_ball(head, 0.035, Vector3(x, y, -0.185), col, Vector3.ONE, glow)


func _add_model(src, kind: String) -> void:
	var root := Node3D.new()
	add_child(root)
	var d := {"root": root, "kind": kind, "src": src, "phase": randf() * 10.0, "flash": 0}
	match kind:
		"player":
			d.merge(_humanoid(root, Color("f1c58f"), Color("4a6fa5"), Color("3a2a1e")))
			_eyes(d.head, Color("2a1a10"))
			_put(d.head, _mesh("hemi", 0.235), Vector3(0, 0.03, 0), Color("c7d0da"))
			_box(d.head, Vector3(0.05, 0.13, 0.3), Vector3(0, 0.26, 0.02), Color("c0392b"))
			_box(d.body, Vector3(0.18, 0.5, 0.03), Vector3(0, 0.8, -0.245), Color("ece0b6"))
			_box(d.body, Vector3(0.53, 0.08, 0.53), Vector3(0, 0.6, 0), Color("5a3a22"))
			_put(d.body, _mesh("box", 0.5, 0.72, 0.04), Vector3(0, 0.82, 0.26), Color("9a2e2e"), Vector3(-0.12, 0, 0))
			for x in [-0.3, 0.3]:
				_ball(d.body, 0.12, Vector3(x, 1.12, 0), Color("c7d0da"))
			# 검
			var sw := _pivot(d.arm_r, Vector3(0, -0.42, 0))
			_box(sw, Vector3(0.07, 0.05, 0.85), Vector3(0, 0, -0.5), Color("d6dde5"))
			_box(sw, Vector3(0.28, 0.05, 0.06), Vector3(0, 0, -0.07), Color("c9a45c"))
			_box(sw, Vector3(0.05, 0.05, 0.16), Vector3(0, 0, 0.04), Color("6b4422"))
			# 방패
			var sh := _cyl(d.arm_l, 0.27, 0.27, 0.05, Vector3(-0.08, -0.25, -0.02), Color("2f4b78"), Vector3(0, 0, PI / 2))
			_cyl(d.arm_l, 0.09, 0.09, 0.06, Vector3(-0.1, -0.25, -0.02), Color("c9a45c"), Vector3(0, 0, PI / 2))
			sh.scale = Vector3.ONE
		"goblin":
			root.scale = Vector3.ONE * 0.85
			d.merge(_humanoid(root, Color("6fae4f"), Color("7a5230"), Color("3e2a16")))
			_eyes(d.head, Color("ffe14d"), 0.03, true)
			for s in [-1.0, 1.0]:
				_cyl(d.head, 0.0, 0.08, 0.34, Vector3(s * 0.27, 0.04, 0.02), Color("6fae4f"), Vector3(0, 0, -s * 1.35))
			var dg := _pivot(d.arm_r, Vector3(0, -0.42, 0))
			_box(dg, Vector3(0.05, 0.04, 0.45), Vector3(0, 0, -0.25), Color("b8bec6"))
		"boss":
			root.scale = Vector3.ONE * 2.0
			d.merge(_humanoid(root, Color("7d6b98"), Color("5d4f75"), Color("3a2a1e")))
			_ball(d.body, 0.3, Vector3(0, 0.78, -0.08), Color("8c7aa8"))
			_eyes(d.head, Color("ff5a3c"), 0.05, true)
			_box(d.head, Vector3(0.3, 0.13, 0.16), Vector3(0, -0.1, -0.13), Color("8e98a3"))
			for s in [-1.0, 1.0]:
				_cyl(d.head, 0.0, 0.05, 0.22, Vector3(s * 0.12, 0.22, 0), Color("e8e0cc"), Vector3(0, 0, -s * 0.4))
			_box(d.body, Vector3(0.56, 0.09, 0.56), Vector3(0, 0.55, 0), Color("4a3020"))
			var club := _pivot(d.arm_r, Vector3(0, -0.42, 0))
			_cyl(club, 0.05, 0.08, 0.9, Vector3(0, 0, -0.45), Color("6b4422"), Vector3(PI / 2, 0, 0))
			_ball(club, 0.16, Vector3(0, 0, -0.9), Color("5a3a1e"))
			for i in 4:
				var a := i * TAU / 4.0
				_cyl(club, 0.0, 0.035, 0.12, Vector3(cos(a) * 0.16, sin(a) * 0.16, -0.9), Color("cfd5db"), Vector3(0, 0, a - PI / 2))
		"wolf":
			_quadruped(d, Color("8d939c"), 0.2, 0.85, 0.5)
			_ball(d.body, 0.17, Vector3(0, 0.66, -0.47), Color("8d939c"))
			_box(d.body, Vector3(0.12, 0.11, 0.24), Vector3(0, 0.6, -0.66), Color("9aa0a8"))
			_ball(d.body, 0.035, Vector3(0, 0.63, -0.78), Color("1a1a1a"))
			for s in [-1.0, 1.0]:
				_cyl(d.body, 0.0, 0.06, 0.16, Vector3(s * 0.08, 0.84, -0.44), Color("5e646d"))
				_ball(d.body, 0.03, Vector3(s * 0.07, 0.7, -0.62), Color("ffdd44"), Vector3.ONE, true)
			_ball(d.body, 0.14, Vector3(0, 0.52, -0.25), Color("c3c7cc"))
			d.tail = _cyl(d.body, 0.03, 0.07, 0.45, Vector3(0, 0.62, 0.55), Color("6e747d"), Vector3(-0.9, 0, 0))
		"boar":
			_quadruped(d, Color("8a5a3c"), 0.27, 0.9, 0.45)
			_ball(d.body, 0.22, Vector3(0, 0.5, -0.48), Color("8a5a3c"))
			_cyl(d.body, 0.1, 0.11, 0.14, Vector3(0, 0.45, -0.7), Color("d79b8a"), Vector3(PI / 2, 0, 0))
			for s in [-1.0, 1.0]:
				_cyl(d.body, 0.0, 0.03, 0.18, Vector3(s * 0.09, 0.45, -0.68), Color("f4efe2"), Vector3(-0.6, 0, -s * 0.3))
				_cyl(d.body, 0.0, 0.06, 0.14, Vector3(s * 0.12, 0.7, -0.45), Color("5a3826"))
				_ball(d.body, 0.03, Vector3(s * 0.09, 0.56, -0.66), Color("1a1a1a"))
			for i in 5:
				_cyl(d.body, 0.0, 0.05, 0.2, Vector3(0, 0.78, -0.25 + i * 0.13), Color("5a3826"))
		_:
			if kind.begins_with("npc_"):
				_npc(d, kind.substr(4))
	var list: Array = []
	_collect(root, list)
	d.meshes = list
	var stars := _pivot(root, Vector3(0, 0, 0))
	for i in 3:
		_ball(stars, 0.06, Vector3(cos(i * TAU / 3) * 0.3, 0, sin(i * TAU / 3) * 0.3), Color("ffe14d"), Vector3.ONE, true)
	stars.visible = false
	d.stars = stars
	models[src] = d


func _quadruped(d: Dictionary, col: Color, r: float, length: float, h: float) -> void:
	var body := _pivot(d.root, Vector3.ZERO)
	d.body = body
	_put(body, _mesh("caps", r, length), Vector3(0, h, 0), col, Vector3(PI / 2, 0, 0))
	d.legs = []
	var lh := h - r * 0.4
	for p in [Vector3(-0.12, lh, -0.26), Vector3(0.12, lh, -0.26), Vector3(-0.12, lh, 0.26), Vector3(0.12, lh, 0.26)]:
		var lg := _pivot(body, p)
		_box(lg, Vector3(0.08, lh, 0.09), Vector3(0, -lh / 2.0, 0), col.darkened(0.25))
		d.legs.append(lg)


func _npc(d: Dictionary, id: String) -> void:
	var def: Dictionary = Data.NPCS[id]
	var robe: Color = def.color
	d.merge(_humanoid(d.root, Color("f1c58f"), robe, Color("3a2a1e")))
	_cyl(d.body, 0.24, 0.38, 1.0, Vector3(0, 0.5, 0), robe)
	_eyes(d.head, Color("2a1a10"))
	match id:
		"baren":
			_put(d.head, _mesh("hemi", 0.225), Vector3(0, 0.02, 0.01), Color("e8e8e8"))
			_cyl(d.head, 0.12, 0.0, 0.32, Vector3(0, -0.22, -0.14), Color("eeeeee"))
			_cyl(d.arm_r, 0.035, 0.035, 1.8, Vector3(0, -0.2, -0.1), Color("7a4e2a"))
			_ball(d.arm_r, 0.09, Vector3(0, 0.72, -0.1), Color("7fd3ff"), Vector3.ONE, true)
			d.arm_r.rotation.x = 0.15
		"lina":
			_put(d.head, _mesh("hemi", 0.25), Vector3(0, 0.0, 0.02), Color("2f5a2a"))
			_cyl(d.body, 0.03, 0.03, 1.0, Vector3(0.05, 0.95, 0.28), Color("7a4e2a"), Vector3(0, 0, 0.35))
			_box(d.body, Vector3(0.16, 0.5, 0.12), Vector3(-0.12, 1.0, 0.26), Color("6b4422"), Vector3(0, 0, -0.3))
		"toma":
			_cyl(d.head, 0.34, 0.34, 0.04, Vector3(0, 0.15, 0), Color("5a3a1e"))
			_cyl(d.head, 0.17, 0.19, 0.2, Vector3(0, 0.27, 0), Color("5a3a1e"))
			_ball(d.body, 0.26, Vector3(-0.42, 0.7, 0.15), Color("c8a46a"))


func _collect(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_collect(c, out)


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(dt: float) -> void:
	time += dt
	for d in models.values():
		_animate(d, dt)
	for f in fires:
		var k := 1.0 + 0.18 * sin(time * 13.0) + 0.08 * sin(time * 23.0)
		f[0].scale = Vector3(1, k, 1)
		f[1].scale = Vector3(1, 2.0 - k, 1)
		f[2].light_energy = 1.2 + 0.4 * sin(time * 17.0)
	_update_camera(dt)
	_mood(dt)
	_fx()
	main.ov.queue_redraw()


func _update_camera(dt: float) -> void:
	var target := W(main.player.position)
	cam_focus = cam_focus.lerp(target, 1.0 - exp(-dt * 7.0))
	var land: bool = main.landscape()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT if land else Camera3D.KEEP_WIDTH
	cam.fov = 40.0 if land else 44.0
	cam.position = cam_focus + CAM_OFFSET * zoom * (1.45 if land else 1.0)
	cam.look_at(cam_focus + Vector3(0, 0.9, 0), Vector3.UP)
	sun.position = cam_focus


func _mood(dt: float) -> void:
	# 동굴 쪽으로 갈수록 어둡고 붉게
	var y: float = main.player.position.y
	var k := clampf((900.0 - y) / 400.0, 0.0, 1.0)
	var bg := Color("a8c8d8").lerp(Color("3a3038"), k)
	env.background_color = env.background_color.lerp(bg, dt * 2.0)
	env.fog_light_color = env.background_color
	sun.light_energy = lerpf(sun.light_energy, lerpf(0.95, 0.6, k), dt * 2.0)
	sun.light_color = Color("fff0d4").lerp(Color("ffb48a"), k)
	env.ambient_light_energy = lerpf(0.42, 0.32, k)


func _face(d: Dictionary, f: Vector2, dt: float, speed := 12.0) -> void:
	if f.length() < 0.01:
		return
	var want := atan2(-f.x, -f.y)
	d.root.rotation.y = lerp_angle(d.root.rotation.y, want, minf(1.0, dt * speed))


func _walk(d: Dictionary, moving: bool, dt: float, rate := 11.0) -> float:
	if moving:
		d.phase += dt * rate
	else:
		d.phase = lerpf(d.phase, round(d.phase / PI) * PI, minf(1.0, dt * 10.0))
	return sin(d.phase)


func _set_flash(d: Dictionary, want: int) -> void:
	if d.flash == want:
		return
	d.flash = want
	var m: Material = null
	if want == 1:
		m = flash_mat
	elif want == 2:
		m = rage_mat
	elif want == 3:
		m = xray_mat
	for mi in d.meshes:
		mi.material_overlay = m


func _animate(d: Dictionary, dt: float) -> void:
	var s = d.src
	var root: Node3D = d.root
	var kind: String = d.kind
	root.position = W(s.position)
	if kind == "player":
		_anim_player(d, s, dt)
	elif kind.begins_with("npc_"):
		_anim_npc(d, s, dt)
	else:
		_anim_enemy(d, s, dt)


func _limbs(d: Dictionary, sw: float, amount := 0.7) -> void:
	if d.has("leg_l"):
		d.leg_l.rotation.x = sw * amount
		d.leg_r.rotation.x = -sw * amount
	if d.has("legs"):
		d.legs[0].rotation.x = sw * amount
		d.legs[3].rotation.x = sw * amount
		d.legs[1].rotation.x = -sw * amount
		d.legs[2].rotation.x = -sw * amount


func _anim_player(d: Dictionary, s, dt: float) -> void:
	var root: Node3D = d.root
	if main.dead:
		root.rotation = Vector3(0, root.rotation.y, PI / 2)
		root.position.y = 0.25
		return
	root.rotation.z = 0.0
	_face(d, s.facing, dt)
	var sw := _walk(d, s.moving, dt)
	_limbs(d, sw)
	d.body.position.y = absf(sw) * 0.06 if s.moving else sin(time * 2.0) * 0.01
	d.arm_l.rotation.x = 0.3 - sw * 0.3
	if s.swing_t > 0.0:
		var k: float = 1.0 - s.swing_t / 0.28
		d.arm_r.rotation = Vector3(1.4, lerpf(1.3, -1.3, k), 0)
	elif s.whirl_t > 0.0:
		d.arm_r.rotation = Vector3(1.5, -1.4, 0)
	else:
		d.arm_r.rotation = Vector3(0.5 + sw * 0.3, 0, 0)
	d.body.rotation.y = (1.0 - s.whirl_t / 0.4) * TAU * 1.3 if s.whirl_t > 0.0 else 0.0
	if s.rally_t > 0.0:
		d.arm_r.rotation = Vector3(2.8, 0, 0)
		d.arm_l.rotation = Vector3(2.8, 0, 0)
	else:
		d.arm_l.rotation.y = 0.0
	_set_flash(d, 1 if s.hurt_t > 0.0 else (3 if _occluded(s.position) else 0))


## 카메라와 플레이어 사이에 나무나 집이 있으면 플레이어를 비쳐 보이게
func _occluded(p: Vector2) -> bool:
	for pr in main.props:
		var dv: Vector2 = pr.position - p
		if dv.y <= 0.0 or dv.y > 120.0:
			continue
		var half := 75.0 if pr.kind in ["house", "tent"] else 34.0
		if absf(dv.x) < half and pr.kind != "fire" and pr.kind != "rock":
			return true
	for e in main.enemies:
		if e.kind == "boss" and e.state != "dead":
			var bv: Vector2 = e.position - p
			if bv.y > 0.0 and bv.y < 110.0 and absf(bv.x) < 60.0:
				return true
	return false


func _anim_npc(d: Dictionary, s, dt: float) -> void:
	var to_p: Vector2 = main.player.position - s.position
	var f := to_p if to_p.length() < 140.0 else Vector2(0, 1)
	_face(d, f, dt, 4.0)
	d.body.position.y = sin(time * 2.0 + d.phase) * 0.012
	d.head.rotation.x = sin(time * 1.3 + d.phase) * 0.05


func _anim_enemy(d: Dictionary, s, dt: float) -> void:
	var root: Node3D = d.root
	if s.state == "dead":
		root.rotation = Vector3(0, root.rotation.y, PI / 2)
		root.position.y = 0.15 * root.scale.x - maxf(0.0, s.dead_t - 5.0) * 0.25
		root.visible = s.dead_t < 9.0
		d.stars.visible = false
		_set_flash(d, 0)
		return
	root.visible = true
	root.rotation.z = 0.0
	_face(d, s.facing, dt)
	var sw := _walk(d, s.moving, dt, 13.0 if d.has("legs") else 11.0)
	_limbs(d, sw, 0.8 if d.has("legs") else 0.7)
	var lunge := 0.0
	if s.atk_anim > 0.0:
		lunge = sin((0.3 - s.atk_anim) / 0.3 * PI)
	d.body.position.z = -lunge * 0.3
	d.body.position.y = absf(sw) * 0.05 if s.moving else 0.0
	if d.has("arm_r"):
		if s.kind == "boss" and s.cast_t > 0.0:
			d.arm_r.rotation = Vector3(-2.7, 0, 0)
			d.arm_l.rotation = Vector3(-2.5, 0, 0)
		else:
			d.arm_r.rotation = Vector3(0.5 + lunge * 1.6 + sw * 0.3, 0, 0)
			d.arm_l.rotation = Vector3(0.3 - sw * 0.3, 0, 0)
	if d.has("tail"):
		d.tail.rotation.z = sin(time * 6.0) * 0.3
	d.stars.visible = s.stun_t > 0.0
	if d.stars.visible:
		d.stars.position.y = (1.3 if d.has("legs") else 1.85)
		d.stars.rotation.y = time * 5.0
	_set_flash(d, 1 if s.hurt_t > 0.0 else (2 if s.enraged else 0))


# ───────────────────────── 바닥 효과 (붉은 원, 대상 표시 등) ─────────────────────────

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	fx_v.append(a)
	fx_v.append(b)
	fx_v.append(c)
	fx_c.append(col)
	fx_c.append(col)
	fx_c.append(col)


func _disc(c: Vector3, r: float, col: Color, n := 36) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		_tri(c, c + Vector3(cos(a0) * r, 0, sin(a0) * r), c + Vector3(cos(a1) * r, 0, sin(a1) * r), col)


func _ring(c: Vector3, r: float, w: float, col: Color, n := 40) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_tri(c + d0 * (r - w), c + d0 * r, c + d1 * r, col)
		_tri(c + d0 * (r - w), c + d1 * r, c + d1 * (r - w), col)


func _fx() -> void:
	fx_v.clear()
	fx_c.clear()
	var y := 0.05
	if main.marker.t > 0.0:
		var k: float = main.marker.t / 0.6
		_ring(W(main.marker.pos, y), 0.35 + (1.0 - k) * 0.35, 0.08, Color(0.6, 1.0, 0.6, k))
	var t = main.target
	if t != null and is_instance_valid(t) and t.state != "dead":
		var tr: float = t.radius * K * (2.0 if t.kind == "boss" else 1.0) + 0.35
		_ring(W(t.position, y + 0.01), tr, 0.09, Color(1, 0.28, 0.2, 0.95))
	for tg in main.telegraphs:
		var k2: float = clampf(tg.t / tg.dur, 0.0, 1.0)
		var c := W(tg.pos, y)
		var r: float = tg.r * K
		_disc(c, r, Color(1, 0.15, 0.1, 0.2), 40)
		_disc(c + Vector3(0, 0.005, 0), r * k2, Color(1, 0.3, 0.1, 0.3), 40)
		_ring(c + Vector3(0, 0.01, 0), r, 0.12, Color(1, 0.3, 0.2, 0.95), 48)
	for f in main.floats:
		if f.has("burst"):
			var kb: float = f.t / f.life
			_ring(W(f.pos, y + 0.02), f.burst * K * (0.7 + 0.4 * kb), 0.35 * (1.0 - kb) + 0.05, Color(1, 0.55, 0.2, 1.0 - kb), 48)
	var p = main.player
	var pc := W(p.position, y)
	if p.whirl_t > 0.0:
		var kw: float = 1.0 - p.whirl_t / 0.4
		_ring(pc + Vector3(0, 0.6, 0), 1.2 + kw * 1.9, 0.25, Color(1, 1, 1, 0.7 * (1.0 - kw)), 40)
	if p.rally_t > 0.0:
		var kr: float = 1.0 - p.rally_t / 0.8
		_ring(pc + Vector3(0, 0.3, 0), 0.6 + kr * 2.0, 0.12, Color(1, 0.8, 0.3, 1.0 - kr))
	if p.lvl_t > 0.0:
		var kl: float = 1.0 - p.lvl_t / 1.6
		for i in 3:
			var kk := fmod(kl + i * 0.33, 1.0)
			_ring(pc + Vector3(0, kk * 2.2, 0), 0.7 + kk * 0.2, 0.08, Color(1, 0.85, 0.3, 1.0 - kk))
	if p.heal_t > 0.0:
		_ring(pc + Vector3(0, (1.0 - p.heal_t / 0.8) * 1.8, 0), 0.5, 0.07, Color(0.4, 1, 0.5, p.heal_t / 0.8))
	var gp = main.guide_point()
	if gp != null and not main.dead:
		var v: Vector2 = gp - p.position
		if v.length() > 260.0:
			var dir := v.normalized()
			var d3 := Vector3(dir.x, 0, dir.y)
			var side := Vector3(-dir.y, 0, dir.x)
			var base := pc + d3 * 1.5
			var a := 0.6 + 0.25 * sin(time * 5.0)
			_tri(base + d3 * 0.55, base + side * 0.32 - d3 * 0.15, base - side * 0.32 - d3 * 0.15, Color(1, 0.85, 0.2, a))
	fx_mesh.clear_surfaces()
	if fx_v.is_empty():
		return
	fx_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, fx_mat)
	for i in fx_v.size():
		fx_mesh.surface_set_color(fx_c[i])
		fx_mesh.surface_add_vertex(fx_v[i])
	fx_mesh.surface_end()


# ───────────────────────── 화면 좌표 변환 ─────────────────────────

func to_screen(p: Vector2, h: float):
	var w := W(p, h)
	if cam.is_position_behind(w):
		return null
	return cam.unproject_position(w)


func screen_to_world(sp: Vector2):
	var o := cam.project_ray_origin(sp)
	var n := cam.project_ray_normal(sp)
	if absf(n.y) < 0.001:
		return null
	var t := -o.y / n.y
	if t < 0.0:
		return null
	var hit := o + n * t
	return Vector2(hit.x / K, hit.z / K)
