class_name Data
extends RefCounted
## 게임 데이터: 아이템, 몬스터, 퀘스트, 기술, NPC

const MAX_LEVEL := 5
const XP_NEED := [0, 100, 220, 360, 520]   # 레벨 n → n+1 에 필요한 경험치 (index = 현재 레벨)
const BAG_SIZE := 16

const RARITY_COLORS := [Color("9d9d9d"), Color("ffffff"), Color("3ee03e"), Color("4aa3ff"), Color("c06bff")]
const RARITY_NAMES := ["잡동사니", "일반", "고급", "희귀", "영웅"]
const SLOT_NAMES := {"weapon": "무기", "armor": "갑옷", "trinket": "장신구"}

const ITEMS := {
	"fang": {"name": "늑대 송곳니", "slot": "", "rarity": 0, "price": 2},
	"tusk": {"name": "부러진 엄니", "slot": "", "rarity": 0, "price": 3},
	"ear": {"name": "고블린 귀걸이", "slot": "", "rarity": 0, "price": 4},
	"hide": {"name": "질긴 멧돼지 가죽", "slot": "", "rarity": 1, "price": 0, "quest": "q2"},
	"sword0": {"name": "낡은 훈련용 검", "slot": "weapon", "rarity": 1, "dmg": 6},
	"vest0": {"name": "누빈 조끼", "slot": "armor", "rarity": 1, "arm": 2},
	"sword_g": {"name": "숲지기의 칼", "slot": "weapon", "rarity": 2, "dmg": 9, "str": 1},
	"axe_g": {"name": "나무꾼의 손도끼", "slot": "weapon", "rarity": 2, "dmg": 10},
	"leather_g": {"name": "늑대가죽 갑옷", "slot": "armor", "rarity": 2, "arm": 4, "sta": 2},
	"cloak_g": {"name": "이끼 망토", "slot": "armor", "rarity": 2, "arm": 3, "sta": 3},
	"ring_g": {"name": "은빛개울 반지", "slot": "trinket", "rarity": 2, "str": 2},
	"mace_b": {"name": "순례자의 철퇴", "slot": "weapon", "rarity": 3, "dmg": 13, "str": 2},
	"scale_b": {"name": "비늘 갑옷", "slot": "armor", "rarity": 3, "arm": 8, "sta": 4},
	"band_b": {"name": "별빛 띠고리", "slot": "trinket", "rarity": 3, "str": 3, "sta": 2},
	"mail_g": {"name": "사슬 조끼", "slot": "armor", "rarity": 2, "arm": 5, "sta": 2},
	"charm_g": {"name": "사냥꾼의 부적", "slot": "trinket", "rarity": 2, "str": 2, "sta": 2},
	"blade_b": {"name": "수비대 장검", "slot": "weapon", "rarity": 3, "dmg": 14, "str": 2},
	"plate_b": {"name": "무쇠 흉갑", "slot": "armor", "rarity": 3, "arm": 10, "sta": 5},
	"amulet_b": {"name": "동굴 수정 목걸이", "slot": "trinket", "rarity": 3, "str": 4, "sta": 3},
	"gorg_axe": {"name": "무쇠턱 분쇄자", "slot": "weapon", "rarity": 4, "dmg": 20, "str": 5, "sta": 4},
}
const GREEN_DROPS := ["sword_g", "axe_g", "leather_g", "cloak_g", "ring_g"]
const BLUE_DROPS := ["mace_b", "scale_b", "band_b"]

# hp, dmg 는 최저 레벨 기준. 레벨이 하나 오를 때마다 hp +20%, dmg +15%
const MOBS := {
	"wolf": {"name": "숲늑대", "lv": [1, 2], "hp": 40, "dmg": 6, "spd": 105, "r": 16, "atk": 1.8, "aggro": 95,
		"loot": [["fang", 0.55]], "gold": [1, 3]},
	"boar": {"name": "가시멧돼지", "lv": [2, 3], "hp": 58, "dmg": 7, "spd": 95, "r": 18, "atk": 2.0, "aggro": 90,
		"loot": [["hide", 0.6], ["tusk", 0.35]], "gold": [2, 4]},
	"goblin": {"name": "고블린 약탈자", "lv": [3, 4], "hp": 80, "dmg": 9, "spd": 100, "r": 16, "atk": 1.7, "aggro": 125,
		"loot": [["ear", 0.5]], "gold": [3, 7]},
	"boss": {"name": "무쇠턱 고르그", "lv": [5, 5], "hp": 1800, "dmg": 19, "spd": 85, "r": 32, "atk": 2.4, "aggro": 210,
		"loot": [["plate_b", 1.0], ["amulet_b", 1.0]], "gold": [30, 40], "elite": true},
}

const SKILLS := {
	"strike": {"name": "강타", "lv": 1, "rage": 15, "cd": 0.0, "desc": "무기로 강하게 내려칩니다."},
	"charge": {"name": "돌진", "lv": 1, "rage": 0, "cd": 12.0, "desc": "멀리 있는 적에게 돌진해 기절시키고 분노를 얻습니다."},
	"whirl": {"name": "회오리", "lv": 2, "rage": 25, "cd": 6.0, "desc": "주변의 모든 적을 벱니다."},
	"rally": {"name": "함성", "lv": 3, "rage": 0, "cd": 30.0, "desc": "생명력을 30% 회복합니다."},
}

const NPCS := {
	"baren": {"name": "촌장 바렌", "sub": "<은빛개울 촌장>", "color": Color("3d5a99"), "pos": Vector2(800, 2515),
		"hello": "은빛개울 마을에 온 걸 환영하네, 젊은 검사여. 요즘 마을 밖이 영 뒤숭숭하다네."},
	"lina": {"name": "사냥꾼 리나", "sub": "<사냥꾼>", "color": Color("4f7a3a"), "pos": Vector2(955, 2600),
		"hello": "숲은 아름답지만 방심하면 안 돼. 늑대 무리는 혼자 다니지 않거든."},
	"toma": {"name": "상인 토마", "sub": "<잡화 상인>", "color": Color("9a6a2a"), "pos": Vector2(645, 2605), "vendor": true,
		"hello": "어서 오세요! 물약 있습니다, 물약! 쓸모없는 잡동사니도 사 드려요."},
}

const QUEST_ORDER := ["q1", "q2", "q3", "q4"]
const QUESTS := {
	"q1": {"title": "늑대 소탕", "giver": "baren", "kind": "kill", "target": "wolf", "need": 6, "req": "", "minlv": 1,
		"xp": 150, "gold": 8, "item": "mail_g", "area": Vector2(800, 2120),
		"text": "요즘 속삭이는 숲의 늑대들이 마을 가축을 물어 가고 있네. 마을 북쪽 숲으로 가서 숲늑대 6마리를 처치해 주겠나?",
		"wait": "늑대들은 아직도 숲을 어슬렁거리고 있나? 조심하게. 놈들은 무리를 지어 다닌다네.",
		"done": "고맙네! 이제 양치기들이 발 뻗고 자겠군. 대장간에서 갓 나온 이 조끼를 받게."},
	"q2": {"title": "질긴 가죽", "giver": "lina", "kind": "collect", "item_id": "hide", "need": 5, "req": "", "minlv": 2,
		"xp": 250, "gold": 12, "item": "charm_g", "area": Vector2(1000, 1600),
		"text": "숲 너머 언덕의 가시멧돼지 가죽은 질겨서 화살통 만들기에 딱이야. 가죽 5장만 구해다 줄래? 멧돼지를 잡으면 쓸 만한 가죽이 나올 거야.",
		"wait": "가죽은 구했어? 멧돼지 엄니는 조심해. 생각보다 아프거든.",
		"done": "완벽해! 답례로 내가 아끼던 부적을 줄게. 사냥 운이 따를 거야."},
	"q3": {"title": "약탈자 퇴치", "giver": "baren", "kind": "kill", "target": "goblin", "need": 6, "req": "q1", "minlv": 3,
		"xp": 350, "gold": 20, "item": "blade_b", "area": Vector2(800, 1020),
		"text": "정찰병 말로는 언덕 너머에 고블린 약탈자들이 야영지를 차렸다는군. 놈들이 마을 창고를 털기 전에 6마리를 쓰러뜨려 주게.",
		"wait": "고블린들은 여럿이 한꺼번에 덤빈다네. 한 놈씩 끌어내서 상대하게.",
		"done": "자네 덕분에 마을이 한시름 놓았네. 수비대장이 쓰던 장검이네. 이제 자네에게 더 어울리겠지."},
	"q4": {"title": "무쇠턱 고르그", "giver": "baren", "kind": "kill", "target": "boss", "need": 1, "req": "q3", "minlv": 4,
		"xp": 0, "gold": 60, "item": "gorg_axe", "area": Vector2(800, 420),
		"text": "고블린들이 섬기는 우두머리가 북쪽 동굴에 있다네. 무쇠 턱을 가진 거대한 오우거, 고르그. 놈이 땅을 내려찍거나 바위를 던지기 전에 바닥의 붉은 원에서 벗어나야 하네. 준비가 되면 가서 끝장을 내 주게.",
		"wait": "고르그는 아직 살아 있나? 물약을 넉넉히 챙겨 가게. 토마에게서 살 수 있다네.",
		"done": "고르그를 쓰러뜨렸다고? 자네야말로 룬베일의 영웅일세! 놈의 무기는 이제 자네 것이네."},
}


static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func item_color(id: String) -> Color:
	return RARITY_COLORS[int(item(id).get("rarity", 1))]


static func item_desc(id: String) -> String:
	var it := item(id)
	var parts: Array[String] = []
	if it.get("slot", "") != "":
		parts.append(SLOT_NAMES[it.slot])
	if it.has("dmg"):
		parts.append("공격력 %d" % it.dmg)
	if it.has("arm"):
		parts.append("방어도 %d" % it.arm)
	if it.has("str"):
		parts.append("힘 +%d" % it.str)
	if it.has("sta"):
		parts.append("체력 +%d" % it.sta)
	if it.get("slot", "") == "":
		parts.append("퀘스트 물품" if it.has("quest") else RARITY_NAMES[int(it.get("rarity", 0))])
	return " · ".join(parts)


static func item_score(id: String) -> float:
	if id == "":
		return 0.0
	var it := item(id)
	return it.get("dmg", 0) * 2.0 + it.get("str", 0) * 1.0 + it.get("sta", 0) * 1.2 + it.get("arm", 0) * 0.6


static func sell_price(id: String) -> int:
	var it := item(id)
	if it.has("price"):
		return int(it.price)
	return int(it.get("rarity", 1)) * 6 + 2
