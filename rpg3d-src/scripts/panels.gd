extends CanvasLayer
## 대화창·가방·퀘스트 목록 같은 창 (열려 있는 동안 게임 조작은 멈춘다)

var main
var root: Control
var dim: ColorRect
var box: PanelContainer
var title: Label
var scroll: ScrollContainer
var body: VBoxContainer
var footer: VBoxContainer
var inner_w := 340.0
var kind := ""

const TEXT := Color("f0e6d2")
const YELLOW := Color("ffd34d")
const DIM := Color("a89f8e")


func _ready() -> void:
	layer = 20
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(cc)
	box = PanelContainer.new()
	cc.add_child(box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", YELLOW)
	vb.add_child(title)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	footer = VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	vb.add_child(footer)
	visible = false


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = U.FONT
	t.default_font_size = 18
	var p := StyleBoxFlat.new()
	p.bg_color = Color("1a1c24f7")
	p.border_color = Color("c9a45c")
	p.set_border_width_all(2)
	p.set_corner_radius_all(14)
	p.set_content_margin_all(16)
	t.set_stylebox("panel", "PanelContainer", p)
	var n := StyleBoxFlat.new()
	n.bg_color = Color("2e2b36")
	n.border_color = Color("7d6438")
	n.set_border_width_all(2)
	n.set_corner_radius_all(10)
	n.content_margin_left = 14
	n.content_margin_right = 14
	n.content_margin_top = 10
	n.content_margin_bottom = 10
	var pr := n.duplicate()
	pr.bg_color = Color("4d4459")
	var dis := n.duplicate()
	dis.bg_color = Color("24222a")
	dis.border_color = Color("4a4030")
	t.set_stylebox("normal", "Button", n)
	t.set_stylebox("hover", "Button", n)
	t.set_stylebox("pressed", "Button", pr)
	t.set_stylebox("hover_pressed", "Button", pr)
	t.set_stylebox("disabled", "Button", dis)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("6e6658"))
	t.set_color("font_color", "Label", TEXT)
	return t


# ───────────────────────── 기본 틀 ─────────────────────────

func _open(t: String, k: String) -> void:
	kind = k
	title.text = t
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	for c in footer.get_children():
		footer.remove_child(c)
		c.queue_free()
	var vsz := get_viewport().get_visible_rect().size
	var w := minf(vsz.x - 20.0, 400.0)
	box.custom_minimum_size = Vector2(w, 0)
	inner_w = w - 36.0
	scroll.custom_minimum_size = Vector2(inner_w, 0)
	visible = true
	main.joy_index = -1
	main.joy_vec = Vector2.ZERO


func _fit() -> void:
	var vsz := get_viewport().get_visible_rect().size
	var need := body.get_combined_minimum_size().y
	var foot := footer.get_combined_minimum_size().y
	var maxh := vsz.y - 150.0 - foot
	scroll.custom_minimum_size.y = minf(need, maxf(160.0, maxh))
	scroll.scroll_vertical = 0


func close() -> void:
	visible = false
	kind = ""


func lbl(t: String, col := TEXT, size := 18, center := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = inner_w
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", size)
	body.add_child(l)
	return l


func sep() -> void:
	var s := HSeparator.new()
	s.add_theme_constant_override("separation", 6)
	body.add_child(s)


func btn(t: String, cb: Callable, col := TEXT, in_body := false, left := false) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if left:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, col)
	b.pressed.connect(cb)
	(body if in_body else footer).add_child(b)
	return b


# ───────────────────────── 창들 ─────────────────────────

func show_intro() -> void:
	_open("룬베일", "intro")
	lbl("은빛개울 마을의 젊은 검사여,\n마을 밖에 어둠이 드리우고 있습니다.", TEXT, 19, true)
	sep()
	_controls()
	lbl("머리 위에 ! 가 있는 사람에게 말을 걸어 보세요.", YELLOW, 16, true)
	btn("모험 시작", Callable(main, "start_game"), YELLOW)
	_fit()


func _controls() -> void:
	if not main.kb():
		lbl("왼쪽 아래를 끌면 이동합니다.\n땅을 누르면 그곳으로 걸어갑니다.", DIM, 16, true)
		lbl("적을 누르면 다가가서 자동으로 공격합니다.\n평타는 언제든, 기술은 분노를 써서 씁니다.", DIM, 16, true)
	else:
		lbl("WASD·방향키: 이동   ·   클릭: 이동 / 공격 / 대화", DIM, 16, true)
		lbl("1 평타(언제든)  2 강타  3 돌진  4 회오리  5 함성  R 물약", DIM, 16, true)
		lbl("Tab 대상 바꾸기  ·  B 가방  ·  L 퀘스트  ·  휠 확대  ·  Esc 메뉴", DIM, 16, true)


func show_menu() -> void:
	_open("메뉴", "menu")
	btn("계속하기", close, YELLOW, true)
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	btn("전체 화면: " + ("켜짐" if full else "꺼짐"), _toggle_full, TEXT, true)
	btn("그림자: " + ("켜짐" if main.opts.shadows else "꺼짐"), _toggle_shadows, TEXT, true)
	sep()
	lbl("조작", DIM, 15)
	_controls()
	sep()
	btn("처음부터 다시 하기", show_reset, Color("ff8a7a"), true)
	if not OS.has_feature("web"):
		btn("게임 종료", _quit, TEXT, true)
	_fit()


func _toggle_full() -> void:
	main.toggle_fullscreen()
	show_menu()


func _toggle_shadows() -> void:
	main.set_shadows(not main.opts.shadows)
	show_menu()


func _quit() -> void:
	main.save_game()
	get_tree().quit()


func show_npc(npc_id: String) -> void:
	var def: Dictionary = Data.NPCS[npc_id]
	_open(def.name, "npc")
	lbl(def.hello, TEXT, 18)
	var any := false
	for id in Data.QUEST_ORDER:
		var q: Dictionary = Data.QUESTS[id]
		if q.giver != npc_id:
			continue
		var st: int = main.qs(id)
		if st == 2:
			btn("?  " + q.title + " (완료)", show_quest.bind(id), YELLOW, true, true)
			any = true
		elif st == 1:
			btn("?  " + q.title + " (진행 중)", show_quest.bind(id), DIM, true, true)
			any = true
		elif main.q_available(id):
			btn("!  " + q.title, show_quest.bind(id), YELLOW, true, true)
			any = true
		else:
			var why: String = main.q_locked_reason(id)
			if why != "":
				lbl("다음 부탁은 좀 더 강해지면 하겠네. (%s)" % why, DIM, 15)
	if def.get("vendor", false):
		btn("물건 사고팔기", show_vendor, TEXT, true)
		any = true
	if not any and npc_id == "baren" and main.won:
		lbl("룬베일의 영웅이여, 언제든 마을에 들러 주게.", YELLOW, 16)
	btn("닫기", close)
	_fit()


func show_quest(id: String) -> void:
	var q: Dictionary = Data.QUESTS[id]
	var st: int = main.qs(id)
	_open(q.title, "quest")
	if st == 0:
		lbl(q.text, TEXT, 18)
	elif st == 1:
		lbl(q.wait, TEXT, 18)
	else:
		lbl(q.done, TEXT, 18)
	sep()
	var goal := ""
	if q.kind == "kill":
		goal = "%s 처치  %d/%d" % [Data.MOBS[q.target].name, main.qc(id), q.need]
	else:
		goal = "%s 모으기  %d/%d" % [Data.item(q.item_id).name, main.qc(id), q.need]
	lbl("목표: " + goal, YELLOW, 16)
	var rw := "보상: "
	if int(q.xp) > 0:
		rw += "경험치 %d · " % q.xp
	rw += "%d골드" % q.gold
	lbl(rw, TEXT, 16)
	lbl("[%s]  %s" % [Data.item(q.item).name, Data.item_desc(q.item)], Data.item_color(q.item), 16)
	if st == 0:
		btn("수락", _accept.bind(id), YELLOW)
	elif st == 2:
		btn("완료", _complete.bind(id), YELLOW)
	btn("닫기", close)
	_fit()


func show_vendor() -> void:
	_open("상인 토마", "vendor")
	lbl("골드: %d   ·   치유 물약: %d개" % [main.gold, main.potions], YELLOW, 18)
	lbl("치유 물약은 생명력을 45% 회복합니다.", DIM, 15)
	btn("치유 물약 사기 (12골드)", _buy, TEXT, true)
	var jv: int = main.junk_value()
	var bj := btn("잡동사니 모두 팔기 (+%d골드)" % jv, _sell_junk, TEXT, true)
	bj.disabled = jv == 0
	var any := false
	for i in main.bag.size():
		var id: String = main.bag[i]
		var it := Data.item(id)
		if it.get("slot", "") == "" :
			continue
		if not any:
			sep()
			lbl("장비 팔기", DIM, 15)
			any = true
		btn("%s  (+%d골드)" % [it.name, Data.sell_price(id)], _sell.bind(i), Data.item_color(id), true, true)
	btn("닫기", close)
	_fit()


func show_bag() -> void:
	_open("가방", "bag")
	lbl("레벨 %d 검사  ·  골드 %d" % [main.level, main.gold], YELLOW, 17)
	lbl("생명력 %d  ·  힘 %d  ·  방어도 %d  ·  무기 공격력 %d" % [int(main.max_hp()), int(main.strength()), int(main.armor()), int(main.stat("dmg"))], DIM, 15)
	sep()
	lbl("착용 중", DIM, 15)
	for slot in ["weapon", "armor", "trinket"]:
		var id: String = main.equip[slot]
		if id == "":
			lbl("%s: (없음)" % Data.SLOT_NAMES[slot], Color("6e6658"), 16)
		else:
			lbl("[%s]  %s" % [Data.item(id).name, Data.item_desc(id)], Data.item_color(id), 16)
	sep()
	lbl("가방 %d/%d  ·  치유 물약 %d개" % [main.bag.size(), Data.BAG_SIZE, main.potions], DIM, 15)
	if main.bag.is_empty():
		lbl("비어 있습니다.", Color("6e6658"), 16)
	for i in main.bag.size():
		var id2: String = main.bag[i]
		var it := Data.item(id2)
		var slot2: String = it.get("slot", "")
		if slot2 == "":
			lbl("%s  ·  %s" % [it.name, Data.item_desc(id2)], Data.item_color(id2), 16)
			continue
		var better := Data.item_score(id2) > Data.item_score(main.equip[slot2])
		var t := ("▲ " if better else "") + "%s\n%s  ·  눌러서 착용" % [it.name, Data.item_desc(id2)]
		btn(t, _equip.bind(i), Data.item_color(id2), true, true)
	btn("닫기", close)
	_fit()


func show_log() -> void:
	_open("퀘스트", "log")
	var any := false
	for id in Data.QUEST_ORDER:
		var st: int = main.qs(id)
		if st != 1 and st != 2:
			continue
		any = true
		var q: Dictionary = Data.QUESTS[id]
		lbl(q.title + (" (완료)" if st == 2 else ""), YELLOW, 18)
		lbl(q.text, DIM, 15)
		if st == 2:
			lbl("→ %s에게 돌아가세요" % Data.NPCS[q.giver].name, Color("7dff8a"), 15)
		elif q.kind == "kill":
			lbl("%s 처치  %d/%d" % [Data.MOBS[q.target].name, main.qc(id), q.need], TEXT, 15)
		else:
			lbl("%s 모으기  %d/%d" % [Data.item(q.item_id).name, main.qc(id), q.need], TEXT, 15)
		sep()
	if not any:
		lbl("진행 중인 퀘스트가 없습니다.\n머리 위에 ! 가 있는 사람을 찾아보세요.", DIM, 16)
	var done := 0
	for id in Data.QUEST_ORDER:
		if main.qs(id) == 3:
			done += 1
	lbl("완료한 퀘스트: %d/%d" % [done, Data.QUEST_ORDER.size()], DIM, 14)
	btn("처음부터 다시 하기", show_reset, Color("ff8a7a"))
	btn("닫기", close)
	_fit()


func show_reset() -> void:
	_open("처음부터 다시", "reset")
	lbl("레벨, 장비, 퀘스트 기록이 모두 지워집니다. 정말 처음부터 할까요?", TEXT, 18)
	btn("네, 처음부터", Callable(main, "reset_game"), Color("ff8a7a"))
	btn("아니요", show_menu)
	_fit()


func show_death() -> void:
	_open("쓰러졌습니다", "death")
	lbl("정신을 차려 보니 은빛개울 마을입니다.\n물약을 챙기고, 적을 한 마리씩 상대해 보세요.", TEXT, 18, true)
	btn("마을에서 부활", Callable(main, "revive"), YELLOW)
	_fit()


func show_victory() -> void:
	_open("룬베일의 영웅", "win")
	lbl("무쇠턱 고르그가 쓰러지고 은빛개울 마을에 평화가 찾아왔습니다.", TEXT, 19, true)
	lbl("[%s]를 얻었습니다." % Data.item("gorg_axe").name, Data.item_color("gorg_axe"), 17, true)
	lbl("가방에서 착용해 보세요. 모험은 계속됩니다!", DIM, 16, true)
	btn("계속 모험하기", close, YELLOW)
	_fit()


# ───────────────────────── 버튼 동작 ─────────────────────────

func _accept(id: String) -> void:
	main.accept_quest(id)
	close()


func _complete(id: String) -> void:
	close()
	main.turn_in(id)


func _buy() -> void:
	if main.buy_potion():
		show_vendor()


func _sell_junk() -> void:
	main.sell_junk()
	show_vendor()


func _sell(i: int) -> void:
	main.sell_item(i)
	show_vendor()


func _equip(i: int) -> void:
	main.equip_item(i)
	show_bag()
