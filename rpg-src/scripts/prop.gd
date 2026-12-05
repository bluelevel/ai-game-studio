extends Node2D
## 배경 물체: 나무, 침엽수, 바위, 집, 천막, 우물, 모닥불

var kind := "tree"
var seed_v := 0
var sc := 1.0
var tint := 0.0
var anim := 0.0


func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	sc = r.randf_range(0.85, 1.2)
	tint = r.randf_range(-0.07, 0.07)
	anim = r.randf() * 10.0
	set_process(kind in ["fire", "tree", "pine", "house", "tent"])
	if kind == "fire":
		return
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var cs := CollisionShape2D.new()
	match kind:
		"tree", "pine":
			var c := CircleShape2D.new()
			c.radius = 10.0 * sc
			cs.shape = c
			cs.position = Vector2(0, -4)
		"rock":
			var c2 := CircleShape2D.new()
			c2.radius = 17.0 * sc
			cs.shape = c2
			cs.position = Vector2(0, -6)
		"house":
			var rs := RectangleShape2D.new()
			rs.size = Vector2(116, 44)
			cs.shape = rs
			cs.position = Vector2(0, -22)
		"tent":
			var rs2 := RectangleShape2D.new()
			rs2.size = Vector2(70, 30)
			cs.shape = rs2
			cs.position = Vector2(0, -14)
		"well":
			var c3 := CircleShape2D.new()
			c3.radius = 22.0
			cs.shape = c3
			cs.position = Vector2(0, -8)
	body.add_child(cs)


func _process(dt: float) -> void:
	if kind == "fire":
		anim += dt
		queue_redraw()
		return
	# 플레이어나 대상이 뒤에 가려지면 반투명하게
	var m = get_parent().get_parent()
	var hide := false
	var half := 36.0 * sc if kind in ["tree", "pine"] else 70.0
	var tall := 70.0 * sc if kind in ["tree", "pine"] else 125.0
	for who in [m.player, m.target]:
		if who == null or not is_instance_valid(who):
			continue
		var dv: Vector2 = who.position - position
		if absf(dv.x) < half and dv.y < -2.0 and dv.y > -tall:
			hide = true
	modulate.a = move_toward(modulate.a, 0.4 if hide else 1.0, dt * 4.0)


func _draw() -> void:
	match kind:
		"tree":
			_tree()
		"pine":
			_pine()
		"rock":
			_rock()
		"house":
			_house()
		"tent":
			_tent()
		"well":
			_well()
		"fire":
			_fire()


func _shade(c: Color) -> Color:
	return c.lightened(tint) if tint > 0 else c.darkened(-tint)


func _tree() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	U.ellipse(self, Vector2(0, 2), 24, 9, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-4, -22, 8, 23), Color("6b4526"))
	var g := _shade(Color("3f7f37"))
	var gd := g.darkened(0.25)
	draw_circle(Vector2(-14, -30), 16, gd)
	draw_circle(Vector2(14, -30), 16, gd)
	draw_circle(Vector2(0, -38), 23, g)
	draw_circle(Vector2(0, -54), 15, g)
	draw_circle(Vector2(-7, -46), 9, g.lightened(0.18))
	draw_circle(Vector2(6, -57), 6, g.lightened(0.25))


func _pine() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	U.ellipse(self, Vector2(0, 2), 20, 8, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-3.5, -14, 7, 15), Color("5a3a20"))
	var g := _shade(Color("2d5e3a"))
	for i in 3:
		var y := -12.0 - i * 16.0
		var w := 24.0 - i * 6.0
		draw_colored_polygon(PackedVector2Array([Vector2(-w, y), Vector2(w, y), Vector2(0, y - 26)]), g.darkened(0.1 * (2 - i)))
		draw_colored_polygon(PackedVector2Array([Vector2(-w * 0.2, y - 4), Vector2(w * 0.6, y - 2), Vector2(0, y - 24)]), g.lightened(0.12))


func _rock() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	U.ellipse(self, Vector2(0, 2), 22, 8, Color(0, 0, 0, 0.3))
	var c := _shade(Color("7b7f86"))
	draw_colored_polygon(PackedVector2Array([Vector2(-21, 0), Vector2(-18, -18), Vector2(-6, -28), Vector2(10, -26), Vector2(21, -12), Vector2(19, 0)]), c.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([Vector2(-17, -6), Vector2(-15, -19), Vector2(-5, -26), Vector2(9, -24), Vector2(16, -12), Vector2(6, -6)]), c)
	draw_line(Vector2(-6, -24), Vector2(0, -14), c.darkened(0.3), 1.5)


func _house() -> void:
	U.ellipse(self, Vector2(0, 2), 70, 12, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-60, -70, 120, 70), Color("d4bd93"))
	for x in [-60, -20, 20, 56]:
		draw_rect(Rect2(x, -70, 4, 70), Color("6b4a2b"))
	draw_rect(Rect2(-60, -38, 120, 4), Color("6b4a2b"))
	draw_rect(Rect2(-11, -36, 22, 36), Color("5a3a20"))
	draw_circle(Vector2(6, -18), 2, Color("e0c060"))
	for wx in [-44, 30]:
		draw_rect(Rect2(wx, -30, 16, 14), Color("ffe9a8"))
		draw_rect(Rect2(wx + 7, -30, 2, 14), Color("6b4a2b"))
	draw_rect(Rect2(28, -132, 14, 30), Color("7a6a5a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-74, -64), Vector2(74, -64), Vector2(52, -118), Vector2(-52, -118)]), Color("a5473a"))
	for i in 4:
		var y := -76.0 - i * 12.0
		var w := 70.0 - i * 5.0
		draw_line(Vector2(-w, y), Vector2(w, y), Color("80352b"), 2.0)
	draw_line(Vector2(-52, -118), Vector2(52, -118), Color("6e2c24"), 4.0)


func _tent() -> void:
	U.ellipse(self, Vector2(0, 2), 42, 10, Color(0, 0, 0, 0.25))
	var c := _shade(Color("9c7a4f"))
	draw_colored_polygon(PackedVector2Array([Vector2(-40, 0), Vector2(40, 0), Vector2(0, -60)]), c)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(0, -30)]), Color("2a1e14"))
	draw_line(Vector2(-20, -30), Vector2(0, -60), c.darkened(0.3), 2.0)
	draw_line(Vector2(20, -30), Vector2(0, -60), c.darkened(0.3), 2.0)
	draw_line(Vector2(0, -60), Vector2(-4, -70), Color("5a3a20"), 3.0)
	draw_line(Vector2(0, -60), Vector2(5, -71), Color("5a3a20"), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(5, -71), Vector2(18, -67), Vector2(4, -63)]), Color("b03030"))


func _well() -> void:
	U.ellipse(self, Vector2(0, 2), 28, 10, Color(0, 0, 0, 0.25))
	U.ellipse(self, Vector2(0, -8), 24, 13, Color("8d8d8d"))
	U.ellipse(self, Vector2(0, -10), 17, 8, Color("3d6ea8"))
	draw_line(Vector2(-20, -8), Vector2(-20, -48), Color("6b4526"), 4.0)
	draw_line(Vector2(20, -8), Vector2(20, -48), Color("6b4526"), 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-28, -44), Vector2(28, -44), Vector2(0, -64)]), Color("a5473a"))
	draw_line(Vector2(-20, -36), Vector2(20, -36), Color("5a3a20"), 2.0)


func _fire() -> void:
	U.ellipse(self, Vector2(0, -4), 46, 20, Color(1, 0.55, 0.2, 0.12 + 0.04 * sin(anim * 9.0)))
	draw_line(Vector2(-14, 0), Vector2(14, -8), Color("5a3a20"), 6.0)
	draw_line(Vector2(-14, -8), Vector2(14, 0), Color("4a2e18"), 6.0)
	var f := 1.0 + 0.15 * sin(anim * 13.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-12, -4), Vector2(12, -4), Vector2(3 * sin(anim * 7), -30 * f)]), Color("ff7a1a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-7, -4), Vector2(7, -4), Vector2(2 * sin(anim * 9), -20 * f)]), Color("ffd23a"))
