extends SceneTree
## 자동 플레이 점검: godot --headless -s tests/smoke.gd

var m
var frame := 0

func _initialize() -> void:
	if FileAccess.file_exists("user://save.json"):
		DirAccess.remove_absolute("user://save.json")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	m = scene

func step(n: int) -> void:
	for i in n:
		await physics_frame

func fight(kind: String, count: int) -> void:
	var done := 0
	var guard := 0
	while done < count and guard < 200:
		guard += 1
		var best = null
		for e in m.enemies:
			if e.kind == kind and e.state == "idle" and (best == null or e.position.distance_to(m.player.position) < best.position.distance_to(m.player.position)):
				best = e
		if best == null:
			await step(30)
			continue
		m.player.position = best.position + Vector2(0, 60)
		m.target = best
		m.chase = true
		m.auto_attack = true
		var t := 0
		while best.state != "dead" and t < 3000:
			t += 1
			if m.dead:
				print("  died vs ", kind, " lv", m.level, " -> revive")
				m.revive()
				break
			for s in ["charge", "strike", "whirl", "rally", "attack"]:
				if m.skill_state(s) == 0:
					m.use_skill(s)
			if m.hp < m.max_hp() * 0.35:
				m.use_skill("potion")
			await physics_frame
		if best.state == "dead":
			done += 1
		m.hp = m.max_hp()

func _process(_d: float) -> bool:
	frame += 1
	if frame == 5:
		run()
	return false

func run() -> void:
	await step(10)
	m.start_game()
	m.panels.show_npc("baren")
	m.accept_quest("q1")
	m.panels.show_quest("q1")
	m.panels.show_bag()
	m.panels.show_log()
	m.panels.show_vendor()
	m.panels.close()
	await fight("wolf", 6)
	print("q1 state=", m.qs("q1"), " lv=", m.level, " xp=", m.xp, " bag=", m.bag.size(), " gold=", m.gold)
	m.turn_in("q1")
	print("after q1 lv=", m.level, " equip=", m.equip)
	if m.q_available("q2"):
		m.accept_quest("q2")
	var g := 0
	while m.qs("q2") == 1 and g < 40:
		g += 1
		await fight("boar", 1)
	print("q2 state=", m.qs("q2"), " c=", m.qc("q2"), " lv=", m.level)
	m.turn_in("q2")
	m.panels.show_bag()
	for i in m.bag.size():
		if Data.item(m.bag[i]).get("slot", "") != "" and Data.item_score(m.bag[i]) > Data.item_score(m.equip[Data.item(m.bag[i]).slot]):
			m.equip_item(i)
			break
	if m.level < 3:
		await fight("boar", 4)
	print("q3 avail=", m.q_available("q3"), " lv=", m.level)
	m.accept_quest("q3")
	await fight("goblin", 6)
	m.turn_in("q3")
	for i in range(m.bag.size() - 1, -1, -1):
		var id = m.bag[i]
		var sl = Data.item(id).get("slot", "")
		if sl != "" and Data.item_score(id) > Data.item_score(m.equip[sl]):
			m.equip_item(i)
	print("after q3 lv=", m.level, " hp=", m.max_hp(), " equip=", m.equip, " potions=", m.potions)
	m.panels.show_vendor()
	m.sell_junk()
	while m.gold >= 12 and m.potions < 6:
		m.buy_potion()
	m.panels.close()
	if m.q_available("q4"):
		m.accept_quest("q4")
	# 보스: 붉은 원은 피한다
	var boss = null
	for e in m.enemies:
		if e.kind == "boss":
			boss = e
	m.player.position = Vector2(800, 520)
	m.target = boss
	m.chase = true
	m.auto_attack = true
	var t := 0
	var dodges := 0
	var start_hp_potions = m.potions
	while boss.state != "dead" and t < 6000 and not m.dead:
		t += 1
		var danger := false
		for tg in m.telegraphs:
			if m.player.position.distance_to(tg.pos) < tg.r + 20:
				danger = true
				var away = (m.player.position - tg.pos).normalized()
				if away.length() < 0.1:
					away = Vector2(0, 1)
				m.joy_vec = (away + (Vector2(800, 330) - m.player.position).normalized() * 0.9).normalized()
		if danger:
			dodges += 1
		else:
			if m.joy_vec != Vector2.ZERO:
				m.joy_vec = Vector2.ZERO
				m.chase = true
			for s in ["charge", "strike", "whirl", "rally", "attack"]:
				if m.skill_state(s) == 0:
					m.use_skill(s)
		if m.hp < m.max_hp() * 0.4:
			m.use_skill("potion")
		if t % 300 == 0:
			print("  t=", t/60, " boss hp=", boss.hp, "/", boss.max_hp, " state=", boss.state, " dist=", int(m.player.position.distance_to(boss.position)), " ppos=", m.player.position, " target=", m.target != null, " rage=", int(m.rage))
		await physics_frame
	print("boss result: dead=", boss.state == "dead", " player_dead=", m.dead, " time=", t / 60.0, "s hp=", int(m.hp), "/", int(m.max_hp()), " potions used=", start_hp_potions - m.potions, " q4=", m.qs("q4"))
	m.joy_vec = Vector2.ZERO
	if m.qs("q4") == 2:
		m.turn_in("q4")
	await step(5)
	print("won=", m.won, " panel=", m.panels.kind)
	m.save_game()
	print("save ok=", FileAccess.file_exists("user://save.json"))
	quit()
