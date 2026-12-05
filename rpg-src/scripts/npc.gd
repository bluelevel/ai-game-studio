extends Node2D
## 마을 사람 (퀘스트 제공자, 상인)

var main
var id := ""
var def: Dictionary = {}
var anim := 0.0


func setup(m, npc_id: String) -> void:
	main = m
	id = npc_id
	def = Data.NPCS[npc_id]
	position = def.pos
	anim = randf() * 5.0


func _process(dt: float) -> void:
	anim += dt
	queue_redraw()


func _draw() -> void:
	U.ellipse(self, Vector2(0, 2), 14, 6, Color(0, 0, 0, 0.28))
	var bob := sin(anim * 2.0) * 0.8
	var robe: Color = def.color
	draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(12, 0), Vector2(8, -26 + bob), Vector2(-8, -26 + bob)]), robe)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(2, -24 + bob), Vector2(-2, -24 + bob)]), robe.lightened(0.25))
	draw_circle(Vector2(-10, -18 + bob), 4.5, robe.darkened(0.2))
	draw_circle(Vector2(10, -18 + bob), 4.5, robe.darkened(0.2))
	draw_circle(Vector2(0, -33 + bob), 10, Color("f1c58f"))
	draw_circle(Vector2(-3.5, -32 + bob), 1.5, Color("2a1a10"))
	draw_circle(Vector2(3.5, -32 + bob), 1.5, Color("2a1a10"))
	match id:
		"baren":
			# 흰 수염과 지팡이
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -30 + bob), Vector2(8, -30 + bob), Vector2(0, -16 + bob)]), Color("eeeeee"))
			draw_arc(Vector2(0, -35 + bob), 10, PI, TAU, 16, Color("dddddd"), 4.0)
			draw_line(Vector2(15, 0), Vector2(15, -44), Color("7a4e2a"), 3.0)
			draw_circle(Vector2(15, -46), 4, Color("7fd3ff"))
		"lina":
			# 두건과 활
			draw_arc(Vector2(0, -34 + bob), 11, PI * 0.9, TAU + 0.1, 16, Color("2f5a2a"), 6.0)
			draw_arc(Vector2(-14, -20), 16, -1.2, 1.2, 16, Color("7a4e2a"), 3.0)
			draw_line(Vector2(-14 + cos(-1.2) * 16, -20 + sin(-1.2) * 16), Vector2(-14 + cos(1.2) * 16, -20 + sin(1.2) * 16), Color("dddddd"), 1.0)
		"toma":
			# 모자와 짐 보따리
			draw_rect(Rect2(-11, -45 + bob, 22, 4), Color("5a3a1e"))
			draw_rect(Rect2(-7, -52 + bob, 14, 8), Color("5a3a1e"))
			draw_circle(Vector2(-16, -10), 8, Color("c8a46a"))
			draw_line(Vector2(-20, -16), Vector2(-12, -16), Color("7a4e2a"), 2.0)
