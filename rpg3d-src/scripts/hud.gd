extends Control
## 화면 위 정보: 캐릭터·대상 창, 퀘스트 목록, 기술 버튼, 조이스틱, 경험치 바, 메시지

var main
var buttons := {}   # id -> {"c": Vector2, "r": float}
var menu := {}      # id -> Rect2
var pressed := {}

const GOLD := Color("c9a45c")
const PANEL := Color(0.07, 0.08, 0.11, 0.82)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(dt: float) -> void:
	for k in pressed.keys():
		pressed[k] -= dt
		if pressed[k] <= 0.0:
			pressed.erase(k)


func press(id: String) -> void:
	pressed[id] = 0.15


func vs() -> Vector2:
	return get_viewport_rect().size


const ORDER := ["attack", "strike", "charge", "whirl", "rally", "potion"]
const KEYS := {"attack": "1", "strike": "2", "charge": "3", "whirl": "4", "rally": "5", "potion": "R"}


func layout() -> void:
	var s := vs()
	if s.x > s.y:
		# PC: 아래 가운데 기술 막대
		buttons = {}
		var y := s.y - 84.0
		for i in ORDER.size():
			var id: String = ORDER[i]
			buttons[id] = {"c": Vector2(s.x / 2.0 + (i - 2.5) * 84.0, y), "r": 34.0}
	else:
		var c := Vector2(s.x - 66, s.y - 112)
		buttons = {
			"attack": {"c": c, "r": 42.0},
			"strike": {"c": c + Vector2(-100, 24), "r": 30.0},
			"charge": {"c": c + Vector2(-90, -66), "r": 30.0},
			"whirl": {"c": c + Vector2(-16, -108), "r": 30.0},
			"rally": {"c": c + Vector2(-178, -16), "r": 28.0},
			"potion": {"c": c + Vector2(-106, -152), "r": 24.0},
		}
	menu = {"bag": Rect2(10, 82, 64, 42), "quest": Rect2(80, 82, 70, 42), "menu": Rect2(156, 82, 56, 42)}


func button_at(p: Vector2) -> String:
	layout()
	for id in buttons:
		if p.distance_to(buttons[id].c) <= buttons[id].r + 8.0:
			return id
	for id in menu:
		if menu[id].grow(6).has_point(p):
			return id
	return ""


func in_joy_zone(p: Vector2) -> bool:
	if not main.touch:
		return false
	var s := vs()
	return p.x < s.x * 0.55 and p.y > s.y * 0.45


func _draw() -> void:
	if main == null or not main.started:
		return
	layout()
	_player_frame()
	_target_frame()
	_tracker()
	_menu()
	_joystick()
	_skills()
	_xp()
	_messages()


func _frame_bg(r: Rect2, border := GOLD) -> void:
	U.rounded(self, r, PANEL, 10, border, 2)


func _player_frame() -> void:
	var r := Rect2(8, 10, 196, 64)
	_frame_bg(r)
	var pc := Vector2(40, 42)
	draw_circle(pc, 25, Color("24324d"))
	draw_circle(pc + Vector2(0, 4), 13, Color("f1c58f"))
	draw_arc(pc + Vector2(0, 4), 13.5, PI, TAU, 18, Color("c7d0da"), 7.0)
	draw_colored_polygon(PackedVector2Array([pc + Vector2(-14, 2), pc + Vector2(14, 2), pc + Vector2(0, -16)]), Color("c7d0da"))
	draw_rect(Rect2(pc + Vector2(-1.5, -22), Vector2(3, 8)), Color("c0392b"))
	draw_circle(pc + Vector2(-4, 7), 1.7, Color("2a1a10"))
	draw_circle(pc + Vector2(4, 7), 1.7, Color("2a1a10"))
	draw_arc(pc, 25, 0, TAU, 32, GOLD, 2.0, true)
	draw_circle(Vector2(60, 64), 11, Color("1b1d24"))
	draw_arc(Vector2(60, 64), 11, 0, TAU, 20, GOLD, 2.0, true)
	U.text(self, Vector2(60, 69), str(main.level), 13, Color.WHITE, 3, 1)
	U.text(self, Vector2(74, 32), "검사", 16, Color.WHITE, 3)
	var mh: float = main.max_hp()
	U.bar(self, Rect2(74, 38, 122, 16), main.hp / mh, Color("2fae46"))
	U.text(self, Vector2(135, 51), "%d / %d" % [int(ceil(main.hp)), int(mh)], 12, Color.WHITE, 3, 1)
	U.bar(self, Rect2(74, 58, 122, 9), main.rage / 100.0, Color("c0392b"))
	if main.combat_t > 0.0:
		U.text(self, Vector2(196, 30), "전투 중", 11, Color("ff7a6a"), 3, 2)


func _target_frame() -> void:
	var t = main.target
	if t == null or not is_instance_valid(t) or t.state == "dead":
		return
	var s := vs()
	var boss: bool = t.kind == "boss"
	var r := Rect2(s.x - 204, 10, 196, 64)
	_frame_bg(r, Color("ffcc33") if boss else Color("a33a3a"))
	var def: Dictionary = Data.MOBS[t.kind]
	U.text(self, Vector2(r.position.x + 12, 32), def.name, 16, Color("ffcc33") if boss else Color("ff7a6a"), 3)
	var lv_col := Color("ff4a3a") if t.level >= main.level + 3 else (Color("ffd34d") if t.level >= main.level else Color("3ee03e"))
	U.text(self, Vector2(r.end.x - 10, 32), ("정예 " if boss else "") + "Lv %d" % t.level, 13, lv_col, 3, 2)
	U.bar(self, Rect2(r.position.x + 12, 40, 172, 18), float(t.hp) / t.max_hp, Color("2fae46"))
	var txt := "%d%%" % int(ceil(100.0 * t.hp / t.max_hp))
	if t.state == "return":
		txt = "돌아가는 중"
	U.text(self, Vector2(r.position.x + 98, 54), txt, 12, Color.WHITE, 3, 1)


func _tracker() -> void:
	var s := vs()
	var lines: Array = []
	for id in Data.QUEST_ORDER:
		var st: int = main.qs(id)
		if st != 1 and st != 2:
			continue
		var q: Dictionary = Data.QUESTS[id]
		lines.append([q.title, Color("ffd34d"), 15])
		if st == 2:
			lines.append(["완료! %s에게 돌아가기" % Data.NPCS[q.giver].name, Color("7dff8a"), 13])
		elif q.kind == "kill":
			lines.append(["%s %d/%d" % [Data.MOBS[q.target].name, main.qc(id), q.need], Color("f0e6d2"), 13])
		else:
			lines.append(["%s %d/%d" % [Data.item(q.item_id).name, main.qc(id), q.need], Color("f0e6d2"), 13])
	if lines.is_empty():
		for id in Data.QUEST_ORDER:
			if main.q_available(id):
				lines.append(["새 퀘스트", Color("ffd34d"), 15])
				lines.append(["%s에게 말을 거세요" % Data.NPCS[Data.QUESTS[id].giver].name, Color("f0e6d2"), 13])
				break
	if lines.is_empty():
		return
	var y := 96.0 if main.target == null else 96.0
	var x := s.x - 12.0
	var h := 10.0
	for l in lines:
		h += 20.0 if l[2] == 15 else 18.0
	var wmax := 0.0
	for l in lines:
		wmax = maxf(wmax, U.text_w(l[0], l[2]))
	U.rounded(self, Rect2(x - wmax - 14, y - 6, wmax + 20, h), Color(0, 0, 0, 0.35), 8)
	var yy := y + 12.0
	for l in lines:
		U.text(self, Vector2(x, yy), l[0], l[2], l[1], 3, 2)
		yy += 20.0 if l[2] == 15 else 18.0


func _menu() -> void:
	for id in menu:
		var r: Rect2 = menu[id]
		U.rounded(self, r, PANEL, 8, GOLD, 2)
		var label: String = {"bag": "가방", "quest": "퀘스트", "menu": "메뉴"}[id]
		if main.kb():
			label += {"bag": " B", "quest": " L", "menu": ""}[id]
		U.text(self, Vector2(r.get_center().x, r.position.y + 28), label, 15, Color("f0e6d2"), 3, 1)
	if main.bag.size() >= Data.BAG_SIZE:
		draw_circle(menu.bag.position + Vector2(menu.bag.size.x - 4, 4), 6, Color("ff4a3a"))


func _joystick() -> void:
	var s := vs()
	if main.joy_index >= 0:
		var o: Vector2 = main.joy_origin
		draw_circle(o, 55, Color(1, 1, 1, 0.08))
		draw_arc(o, 55, 0, TAU, 40, Color(1, 1, 1, 0.35), 2.5, true)
		draw_circle(o + main.joy_vec * 55.0, 24, Color(1, 1, 1, 0.35))
	elif main.touch and not main.landscape():
		var c := Vector2(86, s.y - 118)
		draw_arc(c, 50, 0, TAU, 40, Color(1, 1, 1, 0.14), 2.0, true)
		draw_circle(c, 20, Color(1, 1, 1, 0.08))
		U.text(self, c + Vector2(0, 6), "이동", 14, Color(1, 1, 1, 0.3), 0, 1)


func _skills() -> void:
	for id in ORDER:
		var b: Dictionary = buttons[id]
		var c: Vector2 = b.c
		var r: float = b.r
		var st: int = main.skill_state(id)
		var p := pressed.has(id)
		draw_circle(c, r + 3, Color(0, 0, 0, 0.6))
		draw_circle(c, r, Color("2a2533") if not p else Color("4a4256"))
		var icol := Color("f0e6d2")
		if st == 1 or st == 4:
			icol = Color(0.45, 0.45, 0.45)
		elif st == 2:
			icol = Color(0.55, 0.6, 0.9)
		elif st == 3:
			icol = Color(1, 0.4, 0.4)
		_icon(id, c, r, icol)
		var cdv := 0.0
		var cdmax := 1.0
		if id == "potion":
			cdv = main.cds.potion
			cdmax = 20.0
		elif id == "attack":
			cdv = main.player.swing_t
			cdmax = 0.28
		elif Data.SKILLS[id].cd > 0.0 and main.cds[id] > 0.0:
			cdv = main.cds[id]
			cdmax = Data.SKILLS[id].cd
		elif id != "charge" and main.gcd > 0.0:
			cdv = main.gcd
			cdmax = 1.0
		if cdv > 0.0:
			U.pie(self, c, r, cdv / cdmax, Color(0, 0, 0, 0.6))
			if cdmax > 1.5:
				U.text(self, c + Vector2(0, 8), str(int(ceil(cdv))), 22, Color.WHITE, 4, 1)
		if st == 1 and id != "attack":
			draw_circle(c, r, Color(0, 0, 0, 0.45))
			U.text(self, c + Vector2(0, 6), "Lv%d" % Data.SKILLS[id].lv, 16, Color("ffd34d"), 3, 1)
		var ring := GOLD if st == 0 else Color("6a5a40")
		draw_arc(c, r, 0, TAU, 40, ring, 2.5, true)
		var name: String = {"potion": "물약", "attack": "평타"}.get(id, "")
		if name == "":
			name = Data.SKILLS[id].name
		if main.kb():
			U.text(self, c + Vector2(r - 2, -r + 14), KEYS[id], 13, Color("ffffff"), 3, 2)
		U.text(self, c + Vector2(0, r + 15), name, 12, Color("f0e6d2"), 3, 1)
		if id == "potion":
			U.text(self, c + Vector2(r - 2, r - 2), str(main.potions), 15, Color.WHITE, 4, 2)
		if id == "strike" or id == "whirl":
			U.text(self, c + Vector2(-r + 4, -r + 12), str(Data.SKILLS[id].rage), 11, Color("ff8a7a"), 3, 0)


func _icon(id: String, c: Vector2, r: float, col: Color) -> void:
	var k := r / 31.0
	match id:
		"attack":
			var d0 := Vector2(1, -1).normalized()
			draw_line(c - d0 * 20 * k, c + d0 * 18 * k, col, 6 * k)
			draw_line(c - d0 * 10 * k + d0.orthogonal() * 9 * k, c - d0 * 10 * k - d0.orthogonal() * 9 * k, col, 4 * k)
			draw_line(c - d0 * 20 * k, c - d0 * 26 * k, col.darkened(0.3), 5 * k)
		"strike":
			var d := Vector2(1, -1).normalized()
			draw_line(c - d * 20 * k, c + d * 18 * k, col, 6 * k)
			draw_line(c - d * 10 * k + d.orthogonal() * 9 * k, c - d * 10 * k - d.orthogonal() * 9 * k, col, 4 * k)
			draw_line(c - d * 20 * k, c - d * 26 * k, col.darkened(0.3), 5 * k)
			for a in [0.2, 0.9, 1.6]:
				var o := c + Vector2(8, -8) * k
				draw_line(o + Vector2(cos(a), sin(a)) * 8 * k, o + Vector2(cos(a), sin(a)) * 16 * k, Color(1, 0.75, 0.2), 3 * k)
		"charge":
			for i in 2:
				var x := (i * 10 - 8) * k
				draw_polyline(PackedVector2Array([c + Vector2(x - 6 * k, -12 * k), c + Vector2(x + 6 * k, 0), c + Vector2(x - 6 * k, 12 * k)]), col, 4.5 * k)
			draw_line(c + Vector2(-20, 0) * k, c + Vector2(-10, 0) * k, col, 3 * k)
		"whirl":
			draw_arc(c, 15 * k, 0.3, TAU - 0.6, 28, col, 4 * k, true)
			var tip := c + Vector2(cos(0.3), sin(0.3)) * 15 * k
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -2) * k, tip + Vector2(5, -6) * k, tip + Vector2(2, 7) * k]), col)
			draw_circle(c, 4 * k, col)
		"rally":
			draw_circle(c + Vector2(-6, 0) * k, 7 * k, col)
			for i in 3:
				draw_arc(c + Vector2(-6, 0) * k, (12 + i * 6) * k, -0.7, 0.7, 10, col, 2.5 * k, true)
		"potion":
			draw_circle(c + Vector2(0, 4) * k, 13 * k, Color("d23a3a") if col.r > 0.5 else Color(0.4, 0.3, 0.3))
			draw_rect(Rect2(c + Vector2(-4, -16) * k, Vector2(8, 10) * k), Color("b8c4d0"))
			draw_rect(Rect2(c + Vector2(-5, -19) * k, Vector2(10, 4) * k), Color("8a5a3c"))
			draw_circle(c + Vector2(-4, 0) * k, 3 * k, Color(1, 1, 1, 0.5))


func _xp() -> void:
	var s := vs()
	var r := Rect2(10, s.y - 16, s.x - 20, 9)
	var need: int = main.xp_need()
	var frac := 1.0 if need == 0 else float(main.xp) / need
	U.bar(self, r, frac, Color("9b59d0"), Color(0.1, 0.05, 0.15, 0.8))
	for i in range(1, 10):
		var x := r.position.x + r.size.x * i / 10.0
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.5), 1.0)
	var t := "최대 레벨" if need == 0 else "경험치 %d / %d" % [main.xp, need]
	U.text(self, Vector2(s.x / 2.0, s.y - 21), t, 11, Color(1, 1, 1, 0.85), 3, 1)


func _messages() -> void:
	var s := vs()
	if main.zone_t > 0.0:
		var a := clampf(main.zone_t, 0.0, 1.0)
		U.text(self, Vector2(s.x / 2.0, 200), main.zone, 30, Color(1, 0.9, 0.6, a), 6, 1)
	if main.big.t > 0.0:
		var a2 := clampf(main.big.t * 1.5, 0.0, 1.0)
		var col: Color = main.big.color
		col.a = a2
		U.text(self, Vector2(s.x / 2.0, 260), main.big.text, 30, col, 6, 1)
		U.text(self, Vector2(s.x / 2.0, 290), main.big.sub, 18, Color(1, 1, 1, a2), 4, 1)
	if main.msg.t > 0.0:
		var col2: Color = main.msg.color
		col2.a = clampf(main.msg.t * 2.0, 0.0, 1.0)
		var lines := _wrap(main.msg.text, 17, s.x - 40)
		for i in lines.size():
			U.text(self, Vector2(s.x / 2.0, 160 + i * 22), lines[i], 17, col2, 4, 1)
	var y := s.y * 0.52
	for i in range(main.toasts.size() - 1, -1, -1):
		var t: Dictionary = main.toasts[i]
		var c: Color = t.color
		c.a = clampf((3.5 - t.t) * 1.5, 0.0, 1.0)
		U.text(self, Vector2(12, y), t.text, 14, c, 3, 0)
		y -= 20.0


func _wrap(t: String, size: int, maxw: float) -> Array:
	if U.text_w(t, size) <= maxw:
		return [t]
	var words := t.split(" ")
	var out: Array = []
	var cur := ""
	for w in words:
		var nxt := w if cur == "" else cur + " " + w
		if U.text_w(nxt, size) > maxw and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = nxt
	if cur != "":
		out.append(cur)
	return out
