extends CharacterBody2D
## 몬스터: 배회 → 추격·공격 → (너무 멀어지면) 제자리로 돌아가며 회복

var main
var kind := "wolf"
var def: Dictionary = {}
var level := 1
var max_hp := 40
var hp := 40
var dmg := 6.0
var speed := 100.0
var radius := 16.0
var spawn_pos := Vector2.ZERO
var state := "idle"     # idle, chase, return, dead
var wander_to := Vector2.ZERO
var wander_t := 0.0
var atk_t := 0.0
var facing := Vector2.RIGHT
var stun_t := 0.0
var hurt_t := 0.0
var atk_anim := 0.0
var respawn_t := 0.0
var dead_t := 0.0
var anim := 0.0
var moving := false
var rng := RandomNumberGenerator.new()
# 보스 전용
var slam_t := 8.0
var rock_t := 5.0
var cast_t := 0.0
var enraged := false


func setup(m, k: String, pos: Vector2) -> void:
	main = m
	kind = k
	def = Data.MOBS[k]
	spawn_pos = pos
	position = pos
	radius = float(def.r)
	rng.randomize()
	anim = rng.randf() * 10.0
	_roll()


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius * 0.6
	cs.shape = c
	cs.position = Vector2(0, -3)
	add_child(cs)


func _roll() -> void:
	level = rng.randi_range(def.lv[0], def.lv[1])
	var up: int = level - int(def.lv[0])
	max_hp = int(round(def.hp * (1.0 + 0.2 * up)))
	hp = max_hp
	dmg = def.dmg * (1.0 + 0.15 * up)
	speed = float(def.spd)
	enraged = false
	slam_t = 8.0
	rock_t = 5.0
	cast_t = 0.0


func engage() -> void:
	if state == "idle":
		state = "chase"
		atk_t = 0.6
		main.pull_nearby(self)
		if kind == "boss":
			main.warn("무쇠턱 고르그: 감히 내 동굴에 발을 들이다니!")


func take_hit(d: int) -> void:
	hp -= d
	hurt_t = 0.15
	if state == "idle":
		engage()


func stun(t: float) -> void:
	stun_t = t


func die() -> void:
	state = "dead"
	hp = 0
	dead_t = 0.0
	respawn_t = 120.0 if kind == "boss" else 25.0
	collision_layer = 0


func start_return() -> void:
	state = "return"
	cast_t = 0.0
	if main.target == self:
		main.target = null
		main.auto_attack = false


func _respawn() -> void:
	position = spawn_pos
	_roll()
	state = "idle"
	collision_layer = 4


func _physics_process(dt: float) -> void:
	anim += dt
	hurt_t = maxf(0.0, hurt_t - dt)
	atk_anim = maxf(0.0, atk_anim - dt)
	if state == "dead":
		dead_t += dt
		respawn_t -= dt
		if respawn_t <= 0.0:
			_respawn()
		queue_redraw()
		return
	stun_t = maxf(0.0, stun_t - dt)
	var p = main.player
	var to_p: Vector2 = p.position - position
	var d := to_p.length()
	velocity = Vector2.ZERO
	match state:
		"idle":
			wander_t -= dt
			if wander_t <= 0.0:
				wander_t = rng.randf_range(2.0, 5.0)
				wander_to = spawn_pos + Vector2(rng.randf_range(-70, 70), rng.randf_range(-70, 70))
				if kind == "boss":
					wander_to = spawn_pos + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20))
			var w := wander_to - position
			if w.length() > 6.0:
				velocity = w.normalized() * speed * 0.3
			if main.started and not main.dead and d < float(def.aggro):
				engage()
		"chase":
			main.combat_t = maxf(main.combat_t, 2.0)
			var too_far := position.distance_to(spawn_pos) > 430.0
			if kind == "boss":
				too_far = p.position.distance_to(Vector2(800, 330)) > 560.0
			if main.dead or too_far:
				start_return()
			elif stun_t > 0.0:
				pass
			elif cast_t > 0.0:
				cast_t -= dt
				facing = to_p.normalized()
			else:
				var reach := radius + 22.0
				if d > reach:
					velocity = to_p.normalized() * speed
					for o in main.enemies:
						if o != self and o.state == "chase":
							var away: Vector2 = position - o.position
							var od := away.length()
							if od < radius + o.radius and od > 0.1:
								velocity += away / od * 50.0
				else:
					atk_t -= dt
					if atk_t <= 0.0:
						atk_t = float(def.atk) * (0.65 if enraged else 1.0)
						atk_anim = 0.3
						main.damage_player(dmg * rng.randf_range(0.85, 1.15))
				if d > 0.1:
					facing = to_p.normalized()
				if kind == "boss":
					_boss_ai(dt)
		"return":
			var back := spawn_pos - position
			hp = mini(max_hp, hp + int(ceil(max_hp * 0.6 * dt)))
			if back.length() > 8.0:
				velocity = back.normalized() * speed * 1.6
				facing = back.normalized()
			else:
				hp = max_hp
				state = "idle"
				enraged = false
				slam_t = 8.0
				rock_t = 5.0
	moving = velocity.length() > 5.0
	move_and_slide()
	queue_redraw()


func _boss_ai(dt: float) -> void:
	slam_t -= dt
	rock_t -= dt
	if slam_t <= 0.0:
		slam_t = 11.0
		cast_t = 2.0
		main.add_telegraph(position, 145.0, 2.0, 0.45, "땅 내려찍기", self)
		main.warn("고르그가 땅을 내려찍으려 합니다! 붉은 원 밖으로!")
	elif rock_t <= 0.0 and cast_t <= 0.0:
		rock_t = 7.0
		main.add_telegraph(main.player.position, 70.0, 1.6, 0.3, "바위 던지기", self)
	if not enraged and hp < max_hp * 0.3:
		enraged = true
		main.warn("고르그가 광폭해집니다!")


# ───────────────────────── 그리기 ─────────────────────────

func _draw() -> void:
	if state == "dead":
		if dead_t > 10.0:
			return
		modulate.a = clampf(1.5 - dead_t / 8.0, 0.0, 0.8)
	else:
		modulate.a = 1.0
	var s := radius / 16.0
	U.ellipse(self, Vector2(0, 2), 16 * s, 6 * s, Color(0, 0, 0, 0.28))
	var tint := Color(1.6, 1.6, 1.6) if hurt_t > 0.0 else Color.WHITE
	if enraged:
		tint = tint * Color(1.3, 0.75, 0.75)
	var flip := -1.0 if facing.x < 0 else 1.0
	var lunge := sin((0.3 - atk_anim) / 0.3 * PI) * 6.0 if atk_anim > 0.0 else 0.0
	var step := sin(anim * 14.0) * 3.0 if moving else 0.0
	if state == "dead":
		draw_set_transform(Vector2(0, -6), PI * 0.5 * flip, Vector2(s, s))
	else:
		draw_set_transform(Vector2(lunge * flip, 0), 0.0, Vector2(s * flip, s))
	match kind:
		"wolf":
			_wolf(step, tint)
		"boar":
			_boar(step, tint)
		"goblin":
			_goblin(step, tint)
		"boss":
			_boss(step, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if stun_t > 0.0 and state == "chase":
		for i in 3:
			var a := anim * 5.0 + i * TAU / 3.0
			draw_circle(Vector2(cos(a) * 12, -radius * 2.2 + sin(a) * 4), 3, Color("ffe14d"))


func _wolf(step: float, t: Color) -> void:
	var fur := Color("8d939c") * t
	var dark := Color("5e646d") * t
	draw_line(Vector2(-8, -10), Vector2(-9, 0 + step), dark, 4)
	draw_line(Vector2(8, -10), Vector2(9, 0 - step), dark, 4)
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -16), Vector2(-28, -24 + step * 0.5), Vector2(-25, -14)]), dark)
	U.ellipse(self, Vector2(0, -14), 17, 8.5, fur)
	U.ellipse(self, Vector2(0, -11), 13, 4, Color("c3c7cc") * t)
	draw_line(Vector2(-5, -10), Vector2(-4, 0 - step), fur, 4)
	draw_line(Vector2(11, -10), Vector2(12, 0 + step), fur, 4)
	draw_circle(Vector2(15, -21), 8, fur)
	draw_colored_polygon(PackedVector2Array([Vector2(18, -24), Vector2(29, -19), Vector2(18, -16)]), fur)
	draw_circle(Vector2(28, -19), 2, Color("222"))
	draw_colored_polygon(PackedVector2Array([Vector2(10, -26), Vector2(12, -36), Vector2(16, -27)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(15, -27), Vector2(19, -36), Vector2(20, -26)]), dark)
	draw_circle(Vector2(18, -23), 1.8, Color("ffdd44"))


func _boar(step: float, t: Color) -> void:
	var hide := Color("8a5a3c") * t
	var dark := Color("5a3826") * t
	draw_line(Vector2(-10, -8), Vector2(-10, 0 + step), dark, 5)
	draw_line(Vector2(8, -8), Vector2(8, 0 - step), dark, 5)
	U.ellipse(self, Vector2(-1, -14), 19, 11, hide)
	for i in 6:
		var x := -14.0 + i * 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, -23), Vector2(x + 1, -31 - (i % 2) * 2), Vector2(x + 4, -23)]), dark)
	draw_line(Vector2(-5, -8), Vector2(-5, 0 - step), hide, 5)
	draw_line(Vector2(12, -8), Vector2(12, 0 + step), hide, 5)
	draw_circle(Vector2(16, -15), 9, hide)
	U.ellipse(self, Vector2(25, -13), 4, 5, Color("d79b8a") * t)
	draw_circle(Vector2(18, -19), 1.8, Color("1a1a1a"))
	draw_line(Vector2(21, -10), Vector2(27, -18), Color("f4efe2"), 2.5)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -22), Vector2(12, -29), Vector2(15, -22)]), dark)


func _goblin(step: float, t: Color) -> void:
	var skin := Color("6fae4f") * t
	draw_circle(Vector2(-4, -1 + step), 4, Color("3a2a1e"))
	draw_circle(Vector2(5, -1 - step), 4, Color("3a2a1e"))
	U.ellipse(self, Vector2(0, -13), 10, 10, Color("7a5230") * t)
	draw_rect(Rect2(-9, -10, 18, 3), Color("3e2a16"))
	draw_circle(Vector2(0, -28), 10, skin)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, -31), Vector2(-21, -38), Vector2(-9, -25)]), skin)
	draw_colored_polygon(PackedVector2Array([Vector2(8, -31), Vector2(21, -38), Vector2(9, -25)]), skin)
	draw_circle(Vector2(3, -29), 2.2, Color("ffe14d"))
	draw_circle(Vector2(8, -29), 2.2, Color("ffe14d"))
	draw_circle(Vector2(3.5, -29), 1, Color("111"))
	draw_circle(Vector2(8.5, -29), 1, Color("111"))
	draw_line(Vector2(2, -23), Vector2(9, -23), Color("2d4a1f"), 1.5)
	var ang := -0.6 + (sin((0.3 - atk_anim) / 0.3 * PI) * 1.6 if atk_anim > 0.0 else 0.0)
	var hand := Vector2(10, -15)
	var dir := Vector2(cos(ang), sin(ang))
	draw_line(hand, hand + dir * 16, Color("b8bec6"), 3)
	draw_circle(hand, 3, skin)


func _boss(step: float, t: Color) -> void:
	var skin := Color("7d6b98") * t
	var dark := Color("54476a") * t
	draw_circle(Vector2(-7, -1 + step * 0.5), 6, Color("3a2a1e"))
	draw_circle(Vector2(7, -1 - step * 0.5), 6, Color("3a2a1e"))
	U.ellipse(self, Vector2(0, -17), 16, 15, dark)
	U.ellipse(self, Vector2(1, -16), 13, 12, skin)
	draw_rect(Rect2(-14, -10, 28, 5), Color("4a3020"))
	draw_circle(Vector2(-13, -24), 6, skin)
	draw_circle(Vector2(2, -38), 11, skin)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -46), Vector2(-10, -56), Vector2(-2, -48)]), Color("e8e0cc"))
	draw_colored_polygon(PackedVector2Array([Vector2(7, -47), Vector2(10, -57), Vector2(11, -46)]), Color("e8e0cc"))
	draw_rect(Rect2(-3, -36, 15, 7), Color("8e98a3"))
	draw_line(Vector2(-3, -33), Vector2(12, -33), Color("5b6570"), 1.5)
	draw_circle(Vector2(6, -41), 2, Color("ff5a3c"))
	var ang := -1.2 + (sin((0.3 - atk_anim) / 0.3 * PI) * 2.0 if atk_anim > 0.0 else 0.0)
	if cast_t > 0.0:
		ang = -2.4
	var hand := Vector2(13, -22)
	var dir := Vector2(cos(ang), sin(ang))
	draw_line(hand, hand + dir * 26, Color("6b4422"), 6)
	draw_circle(hand + dir * 26, 7, Color("5a3a1e"))
	for i in 3:
		var sp := hand + dir * (19 + i * 4) + dir.orthogonal() * 7
		draw_circle(sp, 1.8, Color("cfd5db"))
	draw_circle(hand, 5, skin)
