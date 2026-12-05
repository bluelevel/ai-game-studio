class_name U
extends RefCounted
## 그리기 도우미

const FONT: Font = preload("res://fonts/kr.ttf")


static func text_w(s: String, size: int) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## align: 0 왼쪽, 1 가운데, 2 오른쪽. pos.y 는 글자 기준선
static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, outline := 4, align := 0) -> void:
	var p := pos
	if align != 0:
		p.x -= text_w(s, size) * (0.5 if align == 1 else 1.0)
	if outline > 0:
		ci.draw_string_outline(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, col.a * 0.85))
	ci.draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func bar(ci: CanvasItem, r: Rect2, frac: float, col: Color, bg := Color(0, 0, 0, 0.55)) -> void:
	ci.draw_rect(r.grow(1.5), Color(0, 0, 0, 0.9))
	ci.draw_rect(r, bg)
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.0:
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), col)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y * 0.4)), Color(1, 1, 1, 0.18))


static func ellipse_pts(c: Vector2, rx: float, ry: float, n := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_colored_polygon(ellipse_pts(c, rx, ry), col)


static func ellipse_line(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, w := 2.0) -> void:
	var pts := ellipse_pts(c, rx, ry, 36)
	pts.append(pts[0])
	ci.draw_polyline(pts, col, w, true)


## 12시 방향에서 시계 방향으로 frac 만큼 채운 부채꼴
static func pie(ci: CanvasItem, c: Vector2, r: float, frac: float, col: Color) -> void:
	if frac <= 0.001:
		return
	var pts := PackedVector2Array([c])
	var steps := maxi(3, int(40 * frac))
	for i in steps + 1:
		var a := -PI / 2.0 + TAU * frac * i / float(steps)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, col)


static func rounded(ci: CanvasItem, r: Rect2, col: Color, rad := 8.0, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	if bw > 0.0:
		sb.border_color = border
		sb.set_border_width_all(int(bw))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)
