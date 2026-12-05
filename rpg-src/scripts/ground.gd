extends Node2D
## 땅: 지역별 색, 길, 마을 광장, 동굴 투기장 (한 번만 그리고 캐시됨)

var main

const KEYS := [
	[0.0, Color("3f3b37")], [660.0, Color("4a4540")], [780.0, Color("8a7a50")], [1270.0, Color("857650")],
	[1400.0, Color("8c9b4f")], [1820.0, Color("7f9a4c")], [1950.0, Color("4a7a3a")], [2320.0, Color("4f7f3c")],
	[2440.0, Color("6ea54b")], [3000.0, Color("72a84d")],
]


func _ready() -> void:
	z_index = -10


func col_at(y: float) -> Color:
	for i in KEYS.size() - 1:
		if y <= KEYS[i + 1][0]:
			var t := inverse_lerp(KEYS[i][0], KEYS[i + 1][0], y)
			return (KEYS[i][1] as Color).lerp(KEYS[i + 1][1], t)
	return KEYS[KEYS.size() - 1][1]


func _draw() -> void:
	var w: Rect2 = main.WORLD
	var r := RandomNumberGenerator.new()
	r.seed = 99
	# 바깥 (월드 밖)
	draw_rect(Rect2(-600, -600, w.size.x + 1200, w.size.y + 1200), Color("1d2a1a"))
	var y := 0.0
	while y < w.size.y:
		draw_rect(Rect2(0, y, w.size.x, 17), col_at(y + 8))
		y += 16.0
	# 얼룩 무늬
	for i in 900:
		var p := Vector2(r.randf_range(0, w.size.x), r.randf_range(0, w.size.y))
		var c := col_at(p.y)
		c = c.lightened(0.08) if r.randf() < 0.5 else c.darkened(0.1)
		c.a = 0.5
		U.ellipse(self, p, r.randf_range(20, 70), r.randf_range(8, 26), c)
	# 풀
	for i in 1500:
		var p2 := Vector2(r.randf_range(0, w.size.x), r.randf_range(720, w.size.y))
		var gc := col_at(p2.y).darkened(0.22)
		draw_line(p2, p2 + Vector2(-3, -6), gc, 1.5)
		draw_line(p2, p2 + Vector2(3, -7), gc, 1.5)
	# 꽃 (마을, 숲)
	var flowers := [Color("ffe36b"), Color("ff8ab5"), Color("ffffff"), Color("9ecbff")]
	for i in 220:
		var p3 := Vector2(r.randf_range(0, w.size.x), r.randf_range(1900, w.size.y))
		draw_circle(p3, 2.4, flowers[r.randi() % 4])
	# 동굴 바닥 금과 자갈
	for i in 160:
		var p4 := Vector2(r.randf_range(0, w.size.x), r.randf_range(0, 700))
		draw_line(p4, p4 + Vector2(r.randf_range(-20, 20), r.randf_range(-10, 10)), Color(0, 0, 0, 0.25), 1.5)
		draw_circle(p4 + Vector2(8, 5), r.randf_range(1.5, 3.5), Color("6a645c"))
	# 고블린 야영지 흙
	for c2 in [Vector2(800, 1030), Vector2(600, 1000), Vector2(1000, 1050)]:
		U.ellipse(self, c2, 190, 110, Color("8f7a52", 0.55))
	# 길
	var pts := PackedVector2Array()
	var yy := 2960.0
	while yy > 600.0:
		pts.append(Vector2(main.road_x(yy), yy))
		yy -= 30.0
	draw_polyline(pts, Color("8a6f48"), 56, true)
	draw_polyline(pts, Color("b99d6c"), 46, true)
	for i in 260:
		var t := r.randf_range(620, 2950)
		var p5 := Vector2(main.road_x(t) + r.randf_range(-18, 18), t)
		draw_circle(p5, r.randf_range(1.5, 3), Color("9c835a"))
	# 마을 광장
	draw_circle(Vector2(800, 2580), 128, Color("8f8068"))
	draw_circle(Vector2(800, 2580), 120, Color("bdb093"))
	for i in 140:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 110.0
		var p6 := Vector2(800, 2580) + Vector2(cos(a), sin(a)) * d
		draw_arc(p6, 7, 0, TAU, 10, Color("a39579"), 1.5)
	# 마을 울타리 흔적 (풀 경계)
	for i in 60:
		var x := 120.0 + i * 23.0
		if absf(x - main.road_x(2400)) < 50:
			continue
		draw_rect(Rect2(x, 2380, 4, 16), Color("7a5a36"))
		draw_line(Vector2(x, 2385), Vector2(x + 23, 2385), Color("8a6a46"), 2.0)
	# 투기장
	draw_circle(main.ARENA, 315, Color("2f2b28"))
	draw_circle(main.ARENA, 300, Color("3d3833"))
	for i in 40:
		var a2 := r.randf() * TAU
		var p7: Vector2 = main.ARENA + Vector2(cos(a2), sin(a2)) * r.randf_range(60, 280)
		var ang := r.randf() * PI
		draw_line(p7, p7 + Vector2(cos(ang), sin(ang)) * 10, Color("d8d0bc", 0.8), 2.5)
	# 동굴 입구 표지
	draw_line(Vector2(main.road_x(700) - 50, 700), Vector2(main.road_x(700) - 50, 660), Color("5a3a20"), 4)
	draw_line(Vector2(main.road_x(700) + 50, 700), Vector2(main.road_x(700) + 50, 660), Color("5a3a20"), 4)
	draw_circle(Vector2(main.road_x(700) - 50, 656), 6, Color("ffb040"))
	draw_circle(Vector2(main.road_x(700) + 50, 656), 6, Color("ffb040"))
	# 가장자리 어둡게
	for i in 6:
		var a3 := 0.12 - i * 0.02
		draw_rect(Rect2(0, 0, 14 + i * 10, w.size.y), Color(0, 0, 0, a3))
		draw_rect(Rect2(w.size.x - 14 - i * 10, 0, 14 + i * 10, w.size.y), Color(0, 0, 0, a3))
