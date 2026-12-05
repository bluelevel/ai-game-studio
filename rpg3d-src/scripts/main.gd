extends Node2D
## 게임 전체 상태와 규칙: 이동, 전투, 퀘스트, 가방, 저장

const PlayerS = preload("res://scripts/player.gd")
const EnemyS = preload("res://scripts/enemy.gd")
const NpcS = preload("res://scripts/npc.gd")
const PropS = preload("res://scripts/prop.gd")
const GroundS = preload("res://scripts/ground.gd")
const HudS = preload("res://scripts/hud.gd")
const PanelsS = preload("res://scripts/panels.gd")
const View3DS = preload("res://scripts/view3d.gd")

const WORLD := Rect2(0, 0, 1600, 3000)
const SPAWN := Vector2(800, 2650)
const ARENA := Vector2(800, 330)
const SAVE_PATH := "user://save.json"
const SKILL_IDS := ["attack", "strike", "charge", "whirl", "rally", "potion"]
const MENU_IDS := ["bag", "quest", "menu"]
const KEY_SKILLS := {KEY_1: "attack", KEY_2: "strike", KEY_3: "charge", KEY_4: "whirl", KEY_5: "rally", KEY_6: "potion", KEY_R: "potion", KEY_SPACE: "attack"}
const SPEED := 165.0

var rng := RandomNumberGenerator.new()
var ground
var entities: Node2D
var tele_layer: Node2D
var overlay: Node2D
var player
var camera: Camera2D
var hud
var panels
var enemies: Array = []
var npcs: Array = []
var props: Array = []
var view3d
var ov: Control

# 캐릭터 상태 (저장됨)
var level := 1
var xp := 0
var gold := 0
var hp := 100.0
var rage := 0.0
var potions := 3
var bag: Array = []
var equip := {"weapon": "sword0", "armor": "vest0", "trinket": ""}
var quests := {}
var started := false
var won := false

# 전투/이동
var target = null
var auto_attack := false
var chase := false
var move_target = null
var talk_npc = null
var gcd := 0.0
var cds := {"charge": 0.0, "whirl": 0.0, "rally": 0.0, "potion": 0.0}
var swing_t := 0.0
var combat_t := 0.0
var dead := false
var charge_t := 0.0
var stuck_t := 0.0

# 효과/메시지
var telegraphs: Array = []
var floats: Array = []
var toasts: Array = []
var msg := {"text": "", "t": 0.0, "color": Color.WHITE}
var big := {"text": "", "sub": "", "t": 0.0, "color": Color.WHITE}
var zone := ""
var zone_t := 0.0
var save_t := 0.0
var marker := {"pos": Vector2.ZERO, "t": 0.0}

# 터치
var joy_index := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var touches := {}
var touch := true          # 터치 화면이면 조이스틱을 쓰고, 아니면 키보드·마우스
var opts := {"shadows": true}


func _ready() -> void:
	rng.randomize()
	ground = GroundS.new()
	ground.main = self
	add_child(ground)
	tele_layer = Node2D.new()
	tele_layer.z_index = -5
	add_child(tele_layer)
	tele_layer.draw.connect(_draw_tele)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	overlay = Node2D.new()
	overlay.z_index = 40
	add_child(overlay)
	overlay.draw.connect(_draw_overlay)

	build_world()

	player = PlayerS.new()
	player.main = self
	player.position = SPAWN
	entities.add_child(player)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	camera.limit_left = int(WORLD.position.x)
	camera.limit_top = int(WORLD.position.y)
	camera.limit_right = int(WORLD.end.x)
	camera.limit_bottom = int(WORLD.end.y)
	player.add_child(camera)

	var hl := CanvasLayer.new()
	hl.layer = 10
	add_child(hl)
	hud = HudS.new()
	hud.main = self
	hl.add_child(hud)
	panels = PanelsS.new()
	panels.main = self
	add_child(panels)

	# 게임 규칙은 2D 노드로 돌리고, 화면은 3D로 그린다
	ground.visible = false
	entities.visible = false
	tele_layer.visible = false
	overlay.visible = false
	view3d = View3DS.new()
	view3d.main = self
	add_child(view3d)
	var ol := CanvasLayer.new()
	ol.layer = 5
	add_child(ol)
	ov = Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ol.add_child(ov)
	ov.draw.connect(_draw_overlay3d)

	touch = DisplayServer.is_touchscreen_available()
	get_tree().root.size_changed.connect(_on_resize)
	_on_resize()

	hp = max_hp()
	if load_game():
		camera.reset_smoothing()
		view3d.snap_camera()
		zone = zone_at(player.position.y)
		zone_t = 3.0
	else:
		panels.call_deferred("show_intro")


# ───────────────────────── 세계 만들기 ─────────────────────────

func road_x(y: float) -> float:
	return 800.0 + 90.0 * sin(y / 230.0)


func build_world() -> void:
	var wr := RandomNumberGenerator.new()
	wr.seed = 7
	var walls := StaticBody2D.new()
	add_child(walls)
	for r in [Rect2(-100, -100, 1800, 100), Rect2(-100, 3000, 1800, 100), Rect2(-100, 0, 100, 3000), Rect2(1600, 0, 100, 3000)]:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.get_center()
		walls.add_child(cs)

	var spawns: Array = []
	_add_spawns("wolf", 11, Rect2(130, 1900, 1340, 360), spawns, wr)
	_add_spawns("boar", 9, Rect2(150, 1390, 1300, 420), spawns, wr)
	_add_spawns("goblin", 9, Rect2(220, 780, 1160, 470), spawns, wr)
	spawns.append(["boss", ARENA])

	var blockers: Array = []   # [pos, radius] — 나무가 피해야 할 곳
	for h in [Vector2(610, 2465), Vector2(990, 2455), Vector2(555, 2745), Vector2(1045, 2750), Vector2(800, 2875)]:
		_add_prop("house", h, wr)
		blockers.append([h + Vector2(0, -30), 110.0])
	_add_prop("well", Vector2(885, 2700), wr)
	blockers.append([Vector2(885, 2700), 60.0])
	for t in [Vector2(560, 985), Vector2(1040, 945), Vector2(640, 1185), Vector2(985, 1205), Vector2(800, 865)]:
		_add_prop("tent", t, wr)
		blockers.append([t, 80.0])
	for c in [Vector2(725, 1040), Vector2(905, 1085)]:
		_add_prop("fire", c, wr)
		blockers.append([c, 50.0])
	for i in 34:
		var a := TAU * i / 34.0
		if absf(wrapf(a - PI / 2.0, -PI, PI)) < 0.36:
			continue
		_add_prop("rock", ARENA + Vector2(cos(a), sin(a)) * (335.0 + wr.randf_range(-8, 14)), wr)
	for n in NPCS_LIST():
		blockers.append([Data.NPCS[n].pos, 70.0])

	var placed: Array = []
	var tries := 0
	while placed.size() < 240 and tries < 6000:
		tries += 1
		var p := Vector2(wr.randf_range(30, 1570), wr.randf_range(700, 2975))
		var keep := 1.0
		if p.y > 2380:
			keep = 0.55 if absf(p.x - 800) > 430 else 0.0
		elif p.y > 1880:
			keep = 1.0
		elif p.y > 1340:
			keep = 0.3
		else:
			keep = 0.45
		if wr.randf() > keep:
			continue
		if absf(p.x - road_x(p.y)) < 62:
			continue
		if p.distance_to(Vector2(800, 2580)) < 230:
			continue
		var ok := true
		for s in spawns:
			if p.distance_to(s[1]) < 46:
				ok = false
				break
		if ok:
			for b in blockers:
				if p.distance_to(b[0]) < b[1]:
					ok = false
					break
		if ok:
			for q in placed:
				if p.distance_to(q) < 36:
					ok = false
					break
		if not ok:
			continue
		placed.append(p)
		_add_prop("pine" if (p.y < 2000 and wr.randf() < 0.55) else "tree", p, wr)
	# 동굴 지역 바위
	var rocks := 0
	tries = 0
	while rocks < 46 and tries < 2000:
		tries += 1
		var p2 := Vector2(wr.randf_range(30, 1570), wr.randf_range(20, 720))
		if p2.distance_to(ARENA) < 400 or absf(p2.x - road_x(p2.y)) < 70:
			continue
		_add_prop("rock", p2, wr)
		rocks += 1

	for s in spawns:
		var e = EnemyS.new()
		e.setup(self, s[0], s[1])
		entities.add_child(e)
		enemies.append(e)
	for id in NPCS_LIST():
		var n = NpcS.new()
		n.setup(self, id)
		entities.add_child(n)
		npcs.append(n)


func NPCS_LIST() -> Array:
	return Data.NPCS.keys()


func _add_spawns(kind: String, n: int, area: Rect2, spawns: Array, wr: RandomNumberGenerator) -> void:
	var made := 0
	var tries := 0
	while made < n and tries < 500:
		tries += 1
		var p := Vector2(wr.randf_range(area.position.x, area.end.x), wr.randf_range(area.position.y, area.end.y))
		var ok := true
		for s in spawns:
			if p.distance_to(s[1]) < 95:
				ok = false
				break
		for t in [Vector2(560, 985), Vector2(1040, 945), Vector2(640, 1185), Vector2(985, 1205), Vector2(800, 865)]:
			if p.distance_to(t) < 70:
				ok = false
		if ok:
			spawns.append([kind, p])
			made += 1


func _add_prop(kind: String, pos: Vector2, wr: RandomNumberGenerator) -> void:
	var p = PropS.new()
	p.kind = kind
	p.seed_v = wr.randi()
	p.position = pos
	entities.add_child(p)
	props.append(p)


# ───────────────────────── 능력치 ─────────────────────────

func stat(key: String) -> float:
	var s := 0.0
	for slot in equip:
		var id: String = equip[slot]
		if id != "":
			s += float(Data.item(id).get(key, 0))
	return s


func max_hp() -> float:
	return 90.0 + 20.0 * (level - 1) + stat("sta") * 10.0


func strength() -> float:
	return 10.0 + 2.0 * (level - 1) + stat("str")


func armor() -> float:
	return stat("arm") + level


func hit_dmg() -> float:
	return stat("dmg") + strength() * 0.5


func xp_need() -> int:
	return Data.XP_NEED[level] if level < Data.MAX_LEVEL else 0


# ───────────────────────── 매 프레임 ─────────────────────────

func _physics_process(dt: float) -> void:
	gcd = maxf(0.0, gcd - dt)
	for k in cds:
		cds[k] = maxf(0.0, cds[k] - dt)
	if started:
		_update_player(dt)
		_update_telegraphs(dt)
		combat_t = maxf(0.0, combat_t - dt)
		if combat_t <= 0.0 and not dead:
			hp = minf(max_hp(), hp + max_hp() * 0.05 * dt)
			rage = maxf(0.0, rage - 5.0 * dt)
		var z := zone_at(player.position.y)
		if z != zone:
			zone = z
			zone_t = 3.0
		save_t += dt
		if save_t > 12.0:
			save_game()
	_update_effects(dt)
	hud.queue_redraw()


func zone_at(y: float) -> String:
	if y > 2380:
		return "은빛개울 마을"
	if y > 1880:
		return "속삭이는 숲"
	if y > 1340:
		return "가시멧돼지 언덕"
	if y > 700:
		return "고블린 야영지"
	return "무쇠턱 동굴"


func _update_player(dt: float) -> void:
	if dead:
		player.velocity = Vector2.ZERO
		player.moving = false
		return
	if target != null and (not is_instance_valid(target) or target.state == "dead"):
		_clear_target()
	var dir := Vector2.ZERO
	var spd := SPEED
	if charge_t > 0.0:
		charge_t -= dt
		if target != null and player.position.distance_to(target.position) > target.radius + 26:
			dir = (target.position - player.position).normalized()
			spd = 700.0
		else:
			charge_t = 0.0
	elif joy_vec.length() > 0.18 or _key_vec() != Vector2.ZERO:
		dir = _key_vec() if _key_vec() != Vector2.ZERO else joy_vec
		move_target = null
		talk_npc = null
		chase = false
	elif chase and target != null:
		if player.position.distance_to(target.position) > target.radius + 28:
			dir = (target.position - player.position).normalized()
		else:
			chase = false
	elif talk_npc != null:
		if player.position.distance_to(talk_npc.position) > 58:
			dir = (talk_npc.position - player.position).normalized()
		else:
			var n = talk_npc
			talk_npc = null
			panels.show_npc(n.id)
	elif move_target != null:
		var v: Vector2 = move_target - player.position
		if v.length() > 8.0:
			dir = v.normalized()
		else:
			move_target = null
	player.velocity = dir.limit_length(1.0) * spd
	player.move_and_slide()
	var moved: float = player.get_real_velocity().length()
	if dir.length() > 0.05:
		player.facing = dir.normalized()
		if moved < 12.0:
			stuck_t += dt
			if stuck_t > 0.5:
				move_target = null
				talk_npc = null
				stuck_t = 0.0
		else:
			stuck_t = 0.0
	player.moving = moved > 12.0

	swing_t = maxf(0.0, swing_t - dt)
	if target != null and auto_attack and in_melee(target):
		player.facing = (target.position - player.position).normalized()
		if swing_t <= 0.0:
			swing_t = 2.0
			player.swing()
			hit_enemy(target, hit_dmg() * rng.randf_range(0.85, 1.15))
			rage = minf(100.0, rage + 12.0)


func in_melee(e) -> bool:
	return player.position.distance_to(e.position) <= e.radius + 38.0


## 가로 화면(PC)은 1280x720, 세로 화면(폰)은 400x860 을 기준으로 UI 크기를 맞춘다
func _on_resize() -> void:
	var ws := get_tree().root.size
	var want := Vector2i(1280, 720) if ws.x > ws.y else Vector2i(400, 860)
	if get_tree().root.content_scale_size != want:
		get_tree().root.content_scale_size = want


func landscape() -> bool:
	var s := get_viewport().get_visible_rect().size
	return s.x > s.y


## 키보드 안내를 보여줄지 (가로 화면이거나 터치가 없으면)
func kb() -> bool:
	return landscape() or not touch


func _key_vec() -> Vector2:
	if panels.visible or not started:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized()


func _clear_target() -> void:
	target = null
	auto_attack = false
	chase = false


func _update_telegraphs(dt: float) -> void:
	for t in telegraphs.duplicate():
		t.t += dt
		if not is_instance_valid(t.owner) or t.owner.state != "chase":
			telegraphs.erase(t)
			continue
		if t.t >= t.dur:
			telegraphs.erase(t)
			add_burst(t.pos, t.r)
			if not dead and player.position.distance_to(t.pos) <= t.r + 8.0:
				damage_player(max_hp() * t.pct, true)
				add_float(player.position + Vector2(0, -60), t.name, Color("ff9a3c"), 16)


func _update_effects(dt: float) -> void:
	for f in floats.duplicate():
		f.t += dt
		if f.t > f.life:
			floats.erase(f)
	for t in toasts.duplicate():
		t.t += dt
		if t.t > 3.5:
			toasts.erase(t)
	msg.t = maxf(0.0, msg.t - dt)
	big.t = maxf(0.0, big.t - dt)
	zone_t = maxf(0.0, zone_t - dt)
	marker.t = maxf(0.0, marker.t - dt)


# ───────────────────────── 전투 ─────────────────────────

func hit_enemy(e, amount: float) -> void:
	if e.state == "dead":
		return
	if e.state == "return":
		add_float(e.position + Vector2(0, -e.radius - 20), "회피", Color.WHITE, 16)
		return
	var crit := rng.randf() < 0.1
	if crit:
		amount *= 1.8
	var d := maxi(1, int(round(amount)))
	e.take_hit(d)
	add_float(e.position + Vector2(rng.randf_range(-12, 12), -e.radius - 18), str(d) + ("!" if crit else ""),
		Color("ffb020") if crit else Color("ffe14d"), 24 if crit else 18)
	combat_t = 6.0
	if e.hp <= 0:
		kill_enemy(e)


func kill_enemy(e) -> void:
	e.die()
	telegraphs = telegraphs.filter(func(t): return t.owner != e)
	if target == e:
		_clear_target()
	var diff: int = e.level - level
	var gain := int(round((18 + 9 * e.level) * clampf(1.0 + 0.12 * diff, 0.1, 1.4)))
	if e.kind == "boss":
		gain = 400
	if level < Data.MAX_LEVEL:
		add_float(player.position + Vector2(0, -78), "+%d 경험치" % gain, Color("d59cff"), 16)
		add_xp(gain)
	_quest_kill(e.kind)
	_loot(e)
	save_t = 100.0


func _loot(e) -> void:
	var def: Dictionary = Data.MOBS[e.kind]
	var g := rng.randi_range(def.gold[0], def.gold[1])
	gold += g
	toast("골드 +%d" % g, Color("ffd34d"))
	for l in def.loot:
		var id: String = l[0]
		var it := Data.item(id)
		if it.has("quest"):
			var qid: String = it.quest
			if qs(qid) != 1:
				continue
		if rng.randf() < l[1]:
			give_item(id)
	if e.kind != "boss":
		var r := rng.randf()
		if r < 0.025:
			give_item(Data.BLUE_DROPS[rng.randi() % Data.BLUE_DROPS.size()])
		elif r < 0.115:
			give_item(Data.GREEN_DROPS[rng.randi() % Data.GREEN_DROPS.size()])


func give_item(id: String, force := false) -> bool:
	if bag.size() >= Data.BAG_SIZE and not force:
		error("가방이 가득 찼습니다")
		return false
	var it := Data.item(id)
	var slot: String = it.get("slot", "")
	if slot != "" and equip.get(slot, "") == "":
		equip[slot] = id
		toast("획득 후 착용: [%s]" % it.name, Data.item_color(id))
	else:
		bag.append(id)
		toast("획득: [%s]" % it.name, Data.item_color(id))
	_refresh_collect()
	return true


func damage_player(amount: float, ignore_armor := false) -> void:
	if dead or not started:
		return
	var a := armor()
	var d := amount if ignore_armor else amount * (1.0 - a / (a + 45.0))
	var di := maxi(1, int(round(d)))
	hp -= di
	rage = minf(100.0, rage + 2.0 + di * 0.35)
	combat_t = 6.0
	player.hurt_t = 0.2
	add_float(player.position + Vector2(rng.randf_range(-10, 10), -48), "-%d" % di, Color("ff5a4f"), 18)
	if hp <= 0.0:
		hp = 0.0
		die()


func heal(n: float) -> void:
	var before := hp
	hp = minf(max_hp(), hp + n)
	player.heal_t = 0.8
	add_float(player.position + Vector2(0, -52), "+%d" % int(round(hp - before)), Color("5cff7a"), 18)


func die() -> void:
	dead = true
	_clear_target()
	move_target = null
	talk_npc = null
	telegraphs.clear()
	for e in enemies:
		if e.state == "chase":
			e.start_return()
	panels.show_death()


func revive() -> void:
	dead = false
	player.position = SPAWN
	camera.reset_smoothing()
	view3d.snap_camera()
	hp = max_hp() * 0.6
	rage = 0.0
	combat_t = 0.0
	panels.close()
	save_game()


func add_telegraph(pos: Vector2, r: float, dur: float, pct: float, tname: String, owner) -> void:
	telegraphs.append({"pos": pos, "r": r, "dur": dur, "t": 0.0, "pct": pct, "name": tname, "owner": owner})


func pull_nearby(e) -> void:
	for o in enemies:
		if o != e and o.state == "idle" and o.kind == e.kind and o.position.distance_to(e.position) < 60:
			o.engage()


# ───────────────────────── 기술 ─────────────────────────

## 0 사용 가능, 1 레벨 부족, 2 분노 부족, 3 사거리 밖, 4 물약 없음
func skill_state(id: String) -> int:
	if id == "attack":
		return 0
	if id == "potion":
		return 4 if potions <= 0 else 0
	var s: Dictionary = Data.SKILLS[id]
	if level < s.lv:
		return 1
	if rage < s.rage:
		return 2
	if id == "strike" and target != null and not in_melee(target):
		return 3
	if id == "charge" and target != null:
		var d: float = player.position.distance_to(target.position)
		if d < 90.0 or d > 330.0:
			return 3
	return 0


func use_skill(id: String) -> void:
	if dead or not started:
		return
	if id == "attack":
		_basic_attack()
		return
	if id == "potion":
		_use_potion()
		return
	var s: Dictionary = Data.SKILLS[id]
	if level < s.lv:
		error("레벨 %d에 배웁니다" % s.lv)
		return
	if cds.get(id, 0.0) > 0.0:
		error("아직 준비되지 않았습니다")
		return
	if gcd > 0.0 and id != "charge":
		return
	if rage < s.rage:
		error("분노가 부족합니다")
		return
	match id:
		"strike":
			_ensure_target(220.0)
			if target == null:
				error("대상이 없습니다")
				return
			if not in_melee(target):
				chase = true
				auto_attack = true
				error("너무 멉니다")
				return
			rage -= s.rage
			gcd = 1.0
			player.swing()
			auto_attack = true
			hit_enemy(target, hit_dmg() * 1.5 + 8.0)
		"charge":
			_ensure_target(330.0)
			if target == null:
				error("대상이 없습니다")
				return
			var d: float = player.position.distance_to(target.position)
			if d < 90.0:
				error("너무 가깝습니다")
				return
			if d > 330.0:
				error("너무 멉니다")
				return
			cds.charge = s.cd
			charge_t = 0.7
			rage = minf(100.0, rage + 15.0)
			auto_attack = true
			chase = false
			move_target = null
			target.stun(1.5)
			target.engage()
			player.charge_fx = 0.4
		"whirl":
			rage -= s.rage
			cds.whirl = s.cd
			gcd = 1.0
			player.whirl_t = 0.4
			for e in enemies.duplicate():
				if e.state != "dead" and player.position.distance_to(e.position) <= 95.0 + e.radius:
					hit_enemy(e, hit_dmg() * 0.9 + 6.0)
		"rally":
			cds.rally = s.cd
			gcd = 1.0
			rage = minf(100.0, rage + 10.0)
			player.rally_t = 0.8
			heal(max_hp() * 0.3)


## 평타: 분노·쿨다운·대상 없이 언제든. 휘두르는 동작 동안만 다시 누를 수 없다
func _basic_attack() -> void:
	if player.swing_t > 0.0 or charge_t > 0.0:
		return
	_ensure_target(220.0)
	player.swing()
	if target == null:
		return
	auto_attack = true
	if in_melee(target):
		player.facing = (target.position - player.position).normalized()
		hit_enemy(target, hit_dmg() * 0.45)
		rage = minf(100.0, rage + 5.0)
		swing_t = maxf(swing_t, 0.6)
	else:
		chase = true
		move_target = null


func _ensure_target(rng_max: float) -> void:
	if target != null and target.state != "dead":
		return
	var best = null
	var bd := rng_max
	for e in enemies:
		if e.state == "dead" or e.state == "return":
			continue
		var d: float = player.position.distance_to(e.position)
		if d < bd:
			bd = d
			best = e
	target = best


func _use_potion() -> void:
	if potions <= 0:
		error("물약이 없습니다. 상인 토마에게서 살 수 있어요")
		return
	if cds.potion > 0.0:
		error("아직 준비되지 않았습니다")
		return
	if hp >= max_hp() - 0.5:
		error("이미 생명력이 가득합니다")
		return
	potions -= 1
	cds.potion = 20.0
	heal(max_hp() * 0.45)


# ───────────────────────── 경험치·퀘스트 ─────────────────────────

func add_xp(n: int) -> void:
	if level >= Data.MAX_LEVEL:
		return
	xp += n
	while level < Data.MAX_LEVEL and xp >= xp_need():
		xp -= xp_need()
		_level_up()
	if level >= Data.MAX_LEVEL:
		xp = 0


func _level_up() -> void:
	level += 1
	hp = max_hp()
	player.lvl_t = 1.6
	var sub := "레벨 %d 달성" % level
	for k in Data.SKILLS:
		if Data.SKILLS[k].lv == level:
			sub = "새 기술: " + Data.SKILLS[k].name
	announce("레벨 업!", sub, Color("ffd34d"))


func qs(id: String) -> int:
	return int(quests.get(id, {}).get("s", 0))


func qc(id: String) -> int:
	return int(quests.get(id, {}).get("c", 0))


func q_available(id: String) -> bool:
	var q: Dictionary = Data.QUESTS[id]
	return qs(id) == 0 and (q.req == "" or qs(q.req) == 3) and level >= int(q.minlv)


func q_locked_reason(id: String) -> String:
	var q: Dictionary = Data.QUESTS[id]
	if qs(id) != 0 or (q.req != "" and qs(q.req) != 3):
		return ""
	if level < int(q.minlv):
		return "레벨 %d부터" % int(q.minlv)
	return ""


func accept_quest(id: String) -> void:
	quests[id] = {"s": 1, "c": 0}
	_refresh_collect()
	toast("퀘스트 수락: " + Data.QUESTS[id].title, Color("ffd34d"))
	save_game()


func _quest_kill(kind: String) -> void:
	for id in Data.QUEST_ORDER:
		var q: Dictionary = Data.QUESTS[id]
		if q.kind == "kill" and q.target == kind and qs(id) == 1:
			quests[id].c = qc(id) + 1
			if qc(id) >= int(q.need):
				quests[id].s = 2
				announce("목표 완료", q.title, Color("ffd34d"))
			else:
				toast("%s: %d/%d" % [Data.MOBS[kind].name, qc(id), q.need], Color("ffe9a8"))


func _refresh_collect() -> void:
	for id in Data.QUEST_ORDER:
		var q: Dictionary = Data.QUESTS[id]
		if q.kind != "collect" or not (qs(id) in [1, 2]):
			continue
		var c := bag.count(q.item_id)
		var was := qs(id)
		quests[id].c = mini(c, int(q.need))
		quests[id].s = 2 if c >= int(q.need) else 1
		if was == 1 and qs(id) == 2:
			announce("목표 완료", q.title, Color("ffd34d"))


func turn_in(id: String) -> void:
	var q: Dictionary = Data.QUESTS[id]
	if qs(id) != 2:
		return
	if q.kind == "collect":
		for i in int(q.need):
			bag.erase(q.item_id)
	quests[id].s = 3
	gold += int(q.gold)
	give_item(q.item, true)
	if int(q.xp) > 0:
		add_xp(int(q.xp))
	if big.t <= 0.0:
		announce("퀘스트 완료", q.title, Color("ffd34d"))
	save_game()
	if id == "q4":
		won = true
		panels.call_deferred("show_victory")


func quest_mark(npc_id: String) -> String:
	var active := false
	for id in Data.QUEST_ORDER:
		if Data.QUESTS[id].giver != npc_id:
			continue
		if qs(id) == 2:
			return "?"
		if qs(id) == 1:
			active = true
	for id in Data.QUEST_ORDER:
		if Data.QUESTS[id].giver == npc_id and q_available(id):
			return "!"
	return "~" if active else ""


## 다음에 가야 할 곳 (화살표 안내용)
func guide_point():
	for id in Data.QUEST_ORDER:
		if qs(id) == 2:
			return Data.NPCS[Data.QUESTS[id].giver].pos
	for id in Data.QUEST_ORDER:
		if qs(id) == 1:
			return Data.QUESTS[id].area
	for id in Data.QUEST_ORDER:
		if q_available(id):
			return Data.NPCS[Data.QUESTS[id].giver].pos
	return null


# ───────────────────────── 가방·상점 ─────────────────────────

func equip_item(idx: int) -> void:
	if idx < 0 or idx >= bag.size():
		return
	var id: String = bag[idx]
	var slot: String = Data.item(id).get("slot", "")
	if slot == "":
		return
	var old: String = equip.get(slot, "")
	var ratio := hp / max_hp()
	equip[slot] = id
	bag.remove_at(idx)
	if old != "":
		bag.insert(idx, old)
	hp = max_hp() * ratio
	toast("착용: [%s]" % Data.item(id).name, Data.item_color(id))
	save_game()


func sell_item(idx: int) -> void:
	if idx < 0 or idx >= bag.size():
		return
	var id: String = bag[idx]
	var p := Data.sell_price(id)
	gold += p
	bag.remove_at(idx)
	toast("판매: [%s] +%d골드" % [Data.item(id).name, p], Color("ffd34d"))
	save_game()


func junk_value() -> int:
	var v := 0
	for id in bag:
		if int(Data.item(id).get("rarity", 1)) == 0:
			v += Data.sell_price(id)
	return v


func sell_junk() -> void:
	var v := junk_value()
	bag = bag.filter(func(id): return int(Data.item(id).get("rarity", 1)) != 0)
	gold += v
	toast("잡동사니 판매 +%d골드" % v, Color("ffd34d"))
	save_game()


func buy_potion() -> bool:
	if gold < 12:
		error("골드가 부족합니다")
		return false
	gold -= 12
	potions += 1
	save_game()
	return true


# ───────────────────────── 메시지 ─────────────────────────

func error(t: String) -> void:
	msg = {"text": t, "t": 1.6, "color": Color("ff5a4f")}


func warn(t: String) -> void:
	msg = {"text": t, "t": 2.4, "color": Color("ff9a3c")}


func announce(t: String, sub: String, col: Color) -> void:
	big = {"text": t, "sub": sub, "t": 2.6, "color": col}


func toast(t: String, col: Color) -> void:
	toasts.append({"text": t, "color": col, "t": 0.0})
	while toasts.size() > 5:
		toasts.pop_front()


func add_float(pos: Vector2, t: String, col: Color, size := 18) -> void:
	floats.append({"pos": pos, "text": t, "color": col, "size": size, "t": 0.0, "life": 1.1})


func add_burst(pos: Vector2, r: float) -> void:
	floats.append({"pos": pos, "text": "", "burst": r, "color": Color("ff8a3c"), "size": 0, "t": 0.0, "life": 0.45})


# ───────────────────────── 입력 ─────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event.physical_keycode)
		return
	if event is InputEventMouseButton and event.pressed and not panels.visible:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			view3d.zoom = clampf(view3d.zoom - 0.08, 0.6, 1.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view3d.zoom = clampf(view3d.zoom + 0.08, 0.6, 1.5)
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if panels.visible or not started:
				return
			var b: String = hud.button_at(p)
			if b != "":
				touches[event.index] = {"kind": "btn", "id": b, "pos": p}
				if b in SKILL_IDS:
					hud.press(b)
					use_skill(b)
				return
			if hud.in_joy_zone(p):
				joy_index = event.index
				joy_origin = p
				joy_vec = Vector2.ZERO
				touches[event.index] = {"kind": "joy", "pos": p}
				return
			touches[event.index] = {"kind": "world", "pos": p}
		else:
			var st = touches.get(event.index)
			touches.erase(event.index)
			if event.index == joy_index:
				joy_index = -1
				joy_vec = Vector2.ZERO
			if st == null or panels.visible:
				return
			if st.kind == "btn" and st.id in MENU_IDS and hud.button_at(p) == st.id:
				if st.id == "bag":
					panels.show_bag()
				elif st.id == "menu":
					panels.show_menu()
				else:
					panels.show_log()
			elif st.kind == "world" and p.distance_to(st.pos) < 26.0:
				_world_tap(p)
	elif event is InputEventScreenDrag:
		if event.index == joy_index:
			joy_vec = ((event.position - joy_origin) / 55.0).limit_length(1.0)


func _key(k: int) -> void:
	if k == KEY_F11 or (k == KEY_ENTER and Input.is_key_pressed(KEY_ALT)):
		toggle_fullscreen()
		return
	if k == KEY_ESCAPE:
		if panels.visible:
			if panels.kind in ["intro", "death", "reset"]:
				return
			panels.close()
		elif target != null:
			_clear_target()
		else:
			panels.show_menu()
		return
	if not started or dead:
		return
	if k == KEY_B or k == KEY_I:
		if panels.visible and panels.kind == "bag":
			panels.close()
		elif not panels.visible:
			panels.show_bag()
		return
	if k == KEY_L or k == KEY_J:
		if panels.visible and panels.kind == "log":
			panels.close()
		elif not panels.visible:
			panels.show_log()
		return
	if panels.visible:
		return
	if k == KEY_TAB:
		_tab_target()
	elif KEY_SKILLS.has(k):
		var id: String = KEY_SKILLS[k]
		hud.press(id)
		use_skill(id)


## Tab: 가까운 적부터 차례로 대상 바꾸기
func _tab_target() -> void:
	var list: Array = []
	for e in enemies:
		if e.state != "dead" and e.state != "return" and e.position.distance_to(player.position) < 420.0:
			list.append(e)
	if list.is_empty():
		error("주변에 적이 없습니다")
		return
	list.sort_custom(func(a, b): return a.position.distance_to(player.position) < b.position.distance_to(player.position))
	var i := list.find(target)
	target = list[(i + 1) % list.size()]
	auto_attack = false
	chase = false


func toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func set_shadows(on: bool) -> void:
	opts.shadows = on
	view3d.sun.shadow_enabled = on
	save_game()


func _world_tap(p: Vector2) -> void:
	if dead:
		return
	var hit = view3d.screen_to_world(p)
	if hit == null:
		return
	var wp: Vector2 = hit
	var best = null
	var bd := 9999.0
	for n in npcs:
		var dv: Vector2 = wp - n.position
		if absf(dv.x) < 34.0 and dv.y > -84.0 and dv.y < 16.0 and dv.length() < bd:
			bd = dv.length()
			best = n
	if best != null:
		talk_npc = best
		chase = false
		move_target = null
		return
	best = null
	bd = 9999.0
	for e in enemies:
		if e.state == "dead":
			continue
		var ev: Vector2 = wp - e.position
		var d2: float = ev.length()
		if absf(ev.x) < e.radius + 24.0 and ev.y > -e.radius * 2.0 - 34.0 and ev.y < 20.0 and d2 < bd:
			bd = d2
			best = e
	if best != null:
		target = best
		chase = true
		auto_attack = true
		move_target = null
		talk_npc = null
		return
	move_target = wp
	marker = {"pos": wp, "t": 0.6}
	chase = false
	talk_npc = null


# ───────────────────────── 그리기 (월드) ─────────────────────────

func _draw_tele() -> void:
	var c := tele_layer
	if marker.t > 0.0:
		var k: float = marker.t / 0.6
		U.ellipse_line(c, marker.pos, 14.0 + (1.0 - k) * 10.0, 6.0 + (1.0 - k) * 4.0, Color(0.6, 1.0, 0.6, k), 2.5)
	if target != null and is_instance_valid(target) and target.state != "dead":
		var tr: float = target.radius
		U.ellipse_line(c, target.position + Vector2(0, 2), tr + 8.0, (tr + 8.0) * 0.42, Color("ff4a3a"), 3.0)
	for t in telegraphs:
		var k2: float = clampf(t.t / t.dur, 0.0, 1.0)
		c.draw_circle(t.pos, t.r, Color(1, 0.15, 0.1, 0.16))
		c.draw_circle(t.pos, t.r * k2, Color(1, 0.25, 0.1, 0.28))
		c.draw_arc(t.pos, t.r, 0, TAU, 48, Color(1, 0.3, 0.2, 0.9), 3.0, true)


func _draw_overlay() -> void:
	var c := overlay
	var pp: Vector2 = player.position
	var view := Rect2(pp - Vector2(320, 560), Vector2(640, 1120))
	for n in npcs:
		if not view.has_point(n.position):
			continue
		U.text(c, n.position + Vector2(0, -58), n.def.name, 14, Color("7dff8a"), 4, 1)
		U.text(c, n.position + Vector2(0, -42), n.def.sub, 11, Color("c9f5cf"), 3, 1)
		var m := quest_mark(n.id)
		if m != "":
			var bob := sin(Time.get_ticks_msec() / 260.0) * 3.0
			var col := Color("ffd200") if m != "~" else Color("b0b0b0")
			U.text(c, n.position + Vector2(0, -70 + bob), "?" if m == "~" else m, 30, col, 6, 1)
	for e in enemies:
		if e.state == "dead" or not view.has_point(e.position):
			continue
		var top: float = -e.radius * 2.0 - 16.0
		if e.kind == "boss":
			top -= 22.0
		var ncol := Color("ffcc33") if e.kind == "boss" else Color("ff7a6a")
		var label := "%s" % Data.MOBS[e.kind].name
		U.text(c, e.position + Vector2(0, top), label, 13, ncol, 4, 1)
		if e.hp < e.max_hp or target == e:
			U.bar(c, Rect2(e.position + Vector2(-26, top + 5), Vector2(52, 6)), float(e.hp) / e.max_hp, Color("e23b2e"))
	var gp = guide_point()
	if gp != null and not dead:
		var v: Vector2 = gp - pp
		if v.length() > 260.0:
			var d := v.normalized()
			var base := pp + Vector2(0, -16) + d * 62.0
			var a := 0.55 + 0.25 * sin(Time.get_ticks_msec() / 200.0)
			var pts := PackedVector2Array([base + d * 16.0, base + d.orthogonal() * 10.0 - d * 6.0, base - d.orthogonal() * 10.0 - d * 6.0])
			c.draw_colored_polygon(pts, Color(1, 0.85, 0.2, a))
			c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, a * 0.7), 2.0, true)
	for f in floats:
		var k: float = f.t / f.life
		if f.has("burst"):
			c.draw_arc(f.pos, f.burst * (0.7 + 0.4 * k), 0, TAU, 48, Color(1, 0.55, 0.2, 1.0 - k), 6.0 * (1.0 - k) + 1.0, true)
			continue
		var col: Color = f.color
		col.a = 1.0 - maxf(0.0, k - 0.6) / 0.4
		var pop := 1.0 + maxf(0.0, 0.15 - f.t) * 3.0
		U.text(c, f.pos + Vector2(0, -36.0 * k), f.text, int(f.size * pop), col, 4, 1)


# ───────────────────────── 저장 ─────────────────────────

func save_game() -> void:
	save_t = 0.0
	if not started:
		return
	var d := {"v": 1, "level": level, "xp": xp, "gold": gold, "hp": hp, "potions": potions, "bag": bag,
		"equip": equip, "quests": quests, "won": won, "opts": opts, "pos": [player.position.x, player.position.y]}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	level = clampi(int(d.get("level", 1)), 1, Data.MAX_LEVEL)
	xp = int(d.get("xp", 0))
	gold = int(d.get("gold", 0))
	potions = int(d.get("potions", 3))
	bag = []
	for id in d.get("bag", []):
		if Data.ITEMS.has(id):
			bag.append(id)
	var eq: Dictionary = d.get("equip", {})
	for slot in equip:
		var id: String = str(eq.get(slot, ""))
		equip[slot] = id if (id == "" or Data.ITEMS.has(id)) else ""
	quests = {}
	var q: Dictionary = d.get("quests", {})
	for id in q:
		if Data.QUESTS.has(id):
			quests[id] = {"s": int(q[id].get("s", 0)), "c": int(q[id].get("c", 0))}
	won = bool(d.get("won", false))
	var o = d.get("opts", {})
	if o is Dictionary:
		opts.shadows = bool(o.get("shadows", true))
	view3d.sun.shadow_enabled = opts.shadows
	hp = clampf(float(d.get("hp", max_hp())), max_hp() * 0.3, max_hp())
	var pos = d.get("pos", null)
	if pos is Array and pos.size() == 2 and float(pos[1]) > 720.0:
		player.position = Vector2(float(pos[0]), float(pos[1]))
	started = true
	return true


func reset_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	get_tree().reload_current_scene()


func start_game() -> void:
	started = true
	hp = max_hp()
	panels.close()
	zone = zone_at(player.position.y)
	zone_t = 3.0
	save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


# ───────────────────────── 3D 화면 위 글자 ─────────────────────────

const NAME_H := {"wolf": 1.15, "boar": 1.15, "goblin": 1.75, "boss": 4.0}


func _draw_overlay3d() -> void:
	var c := ov
	var pp: Vector2 = player.position
	for n in npcs:
		if n.position.distance_to(pp) > 800.0:
			continue
		var sp = view3d.to_screen(n.position, 2.15)
		if sp == null:
			continue
		U.text(c, sp, n.def.name, 14, Color("7dff8a"), 4, 1)
		U.text(c, sp + Vector2(0, 15), n.def.sub, 11, Color("c9f5cf"), 3, 1)
		var m := quest_mark(n.id)
		if m != "":
			var bob := sin(Time.get_ticks_msec() / 260.0) * 3.0
			var col := Color("ffd200") if m != "~" else Color("b0b0b0")
			U.text(c, sp + Vector2(0, -18 + bob), "?" if m == "~" else m, 32, col, 6, 1)
	for e in enemies:
		if e.state == "dead" or e.position.distance_to(pp) > 800.0:
			continue
		var sp2 = view3d.to_screen(e.position, NAME_H[e.kind])
		if sp2 == null:
			continue
		var ncol := Color("ffcc33") if e.kind == "boss" else Color("ff7a6a")
		U.text(c, sp2, Data.MOBS[e.kind].name, 13, ncol, 4, 1)
		if e.hp < e.max_hp or target == e:
			U.bar(c, Rect2(sp2 + Vector2(-26, 5), Vector2(52, 6)), float(e.hp) / e.max_hp, Color("e23b2e"))
	for f in floats:
		if f.has("burst"):
			continue
		var sp3 = view3d.to_screen(f.pos, 1.0)
		if sp3 == null:
			continue
		var k: float = f.t / f.life
		var col2: Color = f.color
		col2.a = 1.0 - maxf(0.0, k - 0.6) / 0.4
		var pop := 1.0 + maxf(0.0, 0.15 - f.t) * 3.0
		U.text(c, sp3 + Vector2(0, -40.0 * k), f.text, int(f.size * pop), col2, 4, 1)
