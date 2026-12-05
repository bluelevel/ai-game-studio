extends CharacterBody2D
## 플레이어 (검사) — 움직임은 main 이 정하고, 여기서는 모습만 그린다

var main
var facing := Vector2.DOWN
var moving := false
var anim := 0.0
var swing_t := 0.0
var whirl_t := 0.0
var hurt_t := 0.0
var lvl_t := 0.0
var heal_t := 0.0
var rally_t := 0.0
var charge_fx := 0.0

const ARMOR := Color("4a6fa5")
const ARMOR_D := Color("2f4b78")
const SKIN := Color("f1c58f")
const STEEL := Color("c7d0da")


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 11.0
	cs.shape = c
	cs.position = Vector2(0, -3)
	add_child(cs)


func swing() -> void:
	swing_t = 0.28


func _process(dt: float) -> void:
	anim += dt
	for v in ["swing_t", "whirl_t", "hurt_t", "lvl_t", "heal_t", "rally_t", "charge_fx"]:
		set(v, maxf(0.0, get(v) - dt))
	queue_redraw()


func _draw() -> void:
	U.ellipse(self, Vector2(0, 2), 15, 6, Color(0, 0, 0, 0.28))
	if main.dead:
		# 쓰러진 모습
		U.ellipse(self, Vector2(0, -6), 18, 8, Color(0.4, 0.45, 0.55, 0.8))
		draw_circle(Vector2(-14, -8), 8, Color(0.75, 0.7, 0.65, 0.8))
		return
	if lvl_t > 0.0:
		var k := 1.0 - lvl_t / 1.6
		for i in 3:
			var kk := fmod(k + i * 0.33, 1.0)
			U.ellipse_line(self, Vector2(0, -40.0 * kk), 22 + 6 * kk, 9 + 2 * kk, Color(1, 0.85, 0.3, 1.0 - kk), 3.0)
	if rally_t > 0.0:
		var k2 := 1.0 - rally_t / 0.8
		draw_arc(Vector2(0, -16), 20 + 40 * k2, 0, TAU, 40, Color(1, 0.8, 0.3, 1.0 - k2), 4.0, true)
	if whirl_t > 0.0:
		var k3 := 1.0 - whirl_t / 0.4
		draw_arc(Vector2(0, -12), 95, k3 * TAU * 1.3, k3 * TAU * 1.3 + 2.4, 32, Color(1, 1, 1, 0.75 * (1.0 - k3)), 10.0, true)
		draw_arc(Vector2(0, -12), 70, k3 * TAU * 1.3 + 0.4, k3 * TAU * 1.3 + 2.2, 24, Color(0.8, 0.9, 1, 0.5 * (1.0 - k3)), 6.0, true)
	if charge_fx > 0.0:
		for i in 4:
			var o := -facing * (14 + i * 12) + facing.orthogonal() * ((i % 2) * 2 - 1) * 6
			draw_line(o + Vector2(0, -14), o - facing * 16 + Vector2(0, -14), Color(1, 1, 1, charge_fx * 1.5), 3.0)

	var step := sin(anim * 13.0) * 3.5 if moving else 0.0
	var bob := absf(sin(anim * 13.0)) * -1.5 if moving else sin(anim * 2.0) * 0.6
	var tint := Color(1, 0.55, 0.55) if hurt_t > 0.0 else Color.WHITE
	var back := facing.y < -0.45
	var side := signf(facing.x) if absf(facing.x) > 0.3 else 0.0

	# 발
	draw_circle(Vector2(-5, -1 + step), 4.5, Color("3a2a1e"))
	draw_circle(Vector2(5, -1 - step), 4.5, Color("3a2a1e"))
	if back:
		_sword(bob)
	# 망토
	if not back:
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -24 + bob), Vector2(10, -24 + bob), Vector2(13, -4), Vector2(-13, -4)]), Color("8e2b2b") * tint)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -24 + bob), Vector2(12, -24 + bob), Vector2(15, -2), Vector2(-15, -2)]), Color("a33a3a") * tint)
	# 몸통 갑옷
	U.ellipse(self, Vector2(0, -15 + bob), 11, 11, ARMOR_D * tint)
	U.ellipse(self, Vector2(0, -16 + bob), 9.5, 10, ARMOR * tint)
	if not back:
		draw_rect(Rect2(-3, -24 + bob, 6, 16), Color("e9d9a6") * tint)
		draw_rect(Rect2(-10, -11 + bob, 20, 3), Color("5a3a22"))
	# 어깨 보호대
	draw_circle(Vector2(-10, -20 + bob), 5, STEEL * tint)
	draw_circle(Vector2(10, -20 + bob), 5, STEEL * tint)
	# 머리
	draw_circle(Vector2(0, -32 + bob), 10, SKIN * tint)
	# 투구
	draw_arc(Vector2(0, -32 + bob), 10.5, PI, TAU, 20, STEEL * tint, 6.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-11, -33 + bob), Vector2(11, -33 + bob), Vector2(0, -46 + bob)]), STEEL * tint)
	draw_rect(Rect2(-1.5, -50 + bob, 3, 8), Color("c0392b"))
	if not back:
		var ex := side * 3.0
		draw_circle(Vector2(-3.5 + ex, -30 + bob), 1.6, Color("2a1a10"))
		draw_circle(Vector2(3.5 + ex, -30 + bob), 1.6, Color("2a1a10"))
		_sword(bob)
	if heal_t > 0.0:
		for i in 5:
			var a := i * 1.3 + anim * 2.0
			var p := Vector2(cos(a) * 14, -10 - (1.0 - heal_t / 0.8) * 40 - i * 4)
			draw_line(p - Vector2(3, 0), p + Vector2(3, 0), Color(0.4, 1, 0.5, heal_t), 2.0)
			draw_line(p - Vector2(0, 3), p + Vector2(0, 3), Color(0.4, 1, 0.5, heal_t), 2.0)


func _sword(bob: float) -> void:
	var ang := facing.angle()
	if swing_t > 0.0:
		var k := 1.0 - swing_t / 0.28
		ang += lerpf(-1.5, 1.4, k)
		draw_arc(Vector2(0, -16 + bob), 30, facing.angle() - 1.5, facing.angle() - 1.5 + 2.9 * k, 16, Color(1, 1, 1, 0.45 * (1.0 - k)), 6.0, true)
	elif whirl_t > 0.0:
		ang += (1.0 - whirl_t / 0.4) * TAU * 1.3
	else:
		ang += 0.6
	var hand := Vector2(0, -16 + bob) + Vector2(cos(ang), sin(ang)) * 9.0
	var dir := Vector2(cos(ang), sin(ang))
	draw_line(hand, hand + dir * 26.0, STEEL, 4.0)
	draw_line(hand + dir * 26.0, hand + dir * 30.0, Color("eef3f8"), 2.5)
	draw_line(hand + dir.orthogonal() * 6.0, hand - dir.orthogonal() * 6.0, Color("c9a45c"), 3.0)
	draw_circle(hand, 3.0, Color("6b4422"))
