extends RefCounted
class_name LanternUI

const D = preload("res://scripts/data.gd")
## Shared palette, typography and vector art for Lantern Depths.

const C_BG := Color("#071018")
const C_DEEP := Color("#0c1a26")
const C_SLATE := Color("#122838")
const C_FOG := Color("#1d3a4d")
const C_IVORY := Color("#f2ead8")
const C_BONE := Color("#d8cfb6")
const C_MUTED := Color("#9ab0bc")
const C_GOLD := Color("#ffc857")
const C_AMBER := Color("#e0a83e")
const C_CORAL := Color("#ff6b6b")
const C_TEAL := Color("#4fd1c5")
const C_VIOLET := Color("#c084fc")
const C_BLUE := Color("#6ea8fe")
const C_DARK := Color("#04090f")
const C_SHADOW := Color("#02060a")

static var _fonts: Dictionary = {}
static var _sb_cache: Dictionary = {}
static var large_text := false


static func col(hex: Variant, alpha: float = 1.0) -> Color:
	if typeof(hex) == TYPE_COLOR:
		var cc: Color = hex
		cc.a *= alpha
		return cc
	var c := Color(String(hex))
	c.a *= alpha
	return c


static func font(kind: String = "regular") -> FontFile:
	if _fonts.has(kind):
		return _fonts[kind]
	var file := "Lato-Regular.ttf"
	match kind:
		"bold":
			file = "Lato-Bold.ttf"
		"semibold":
			file = "Lato-Semibold.ttf"
		_:
			file = "Lato-Regular.ttf"
	if not ResourceLoader.exists("res://assets/fonts/" + file):
		file = "Lato-Regular.ttf"
	var f: FontFile = load("res://assets/fonts/" + file)
	_fonts[kind] = f
	return f


static func text(ci: CanvasItem, kind: String, pos: Vector2, txt: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f := font(kind)
	var sz: int = size + (2 if large_text else 0)
	ci.draw_string(f, Vector2(pos.x, pos.y + f.get_ascent(sz)), txt, align, width, sz, color)


static func text_shadow(ci: CanvasItem, kind: String, pos: Vector2, txt: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	text(ci, kind, pos + Vector2(0, 1.5), txt, size, col("#02060a", 0.8), align, width)
	text(ci, kind, pos, txt, size, color, align, width)


static func text_w(kind: String, txt: String, size: int) -> float:
	return font(kind).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func wrap_lines(fkind: String, txt: String, size: int, max_width: float) -> Array:
	var f := font(fkind)
	var sz: int = size + (2 if large_text else 0)
	var lines: Array = []
	for para_txt in txt.split("\n"):
		if para_txt.strip_edges() == "":
			lines.append("")
			continue
		var words := para_txt.split(" ")
		var cur := ""
		for w in words:
			var trial := w if cur == "" else cur + " " + w
			var tw: float = f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			if tw <= max_width or cur == "":
				cur = trial
			else:
				lines.append(cur)
				cur = w
		if cur != "":
			lines.append(cur)
	return lines


static func para(ci: CanvasItem, kind: String, pos: Vector2, txt: String, size: int, color: Color, width: float, line_h: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT, max_lines: int = -1) -> float:
	var lines: Array = wrap_lines(kind, txt, size, width)
	var lh: float = line_h if line_h > 0.0 else float(size) * 1.35
	var yy: float = pos.y
	var n: int = 0
	for line in lines:
		if max_lines > 0 and n >= max_lines:
			break
		text(ci, kind, Vector2(pos.x, yy), String(line), size, color, align, width)
		yy += lh
		n += 1
	return yy - pos.y


static func _sb(bg: Color, radius: int, border: Color, bw: int, shadow: bool = false) -> StyleBoxFlat:
	var key := "%s|%d|%s|%d|%s" % [bg.to_html(), radius, border.to_html(), bw, str(shadow)]
	if _sb_cache.has(key):
		return _sb_cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow:
		sb.shadow_color = col("#000000", 0.45)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	_sb_cache[key] = sb
	return sb


static func panel(ci: CanvasItem, rect: Rect2, bg: Color, radius: int = 10, border: Color = Color(0, 0, 0, 0), bw: int = 0, shadow: bool = false) -> void:
	ci.draw_style_box(_sb(bg, radius, border, bw, shadow), rect)


static func pill(ci: CanvasItem, rect: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> void:
	panel(ci, rect, bg, int(rect.size.y * 0.5), border, bw)


static func glow(ci: CanvasItem, center: Vector2, radius: float, color: Color, strength: float = 0.16, layers: int = 5) -> void:
	for i in range(layers):
		var k: float = float(i + 1) / float(layers)
		var a: float = strength * (1.0 - k + 0.18) / float(layers) * 1.7
		ci.draw_circle(center, radius * k, col(color, a))


static func diamond(ci: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, color)


static func star(ci: CanvasItem, center: Vector2, r: float, points: int, inner: float, color: Color, rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(points * 2):
		var rr: float = r if i % 2 == 0 else r * inner
		var a: float = rot + float(i) * PI / float(points)
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, color)


static func flame(ci: CanvasItem, base: Vector2, h: float, w: float, outer: Color, inner: Color, sway: float = 0.0) -> void:
	var pts := PackedVector2Array([
		base + Vector2(0, -h),
		base + Vector2(w * 0.52 + sway * w, -h * 0.42),
		base + Vector2(w * 0.36, -h * 0.08),
		base + Vector2(0, 0),
		base + Vector2(-w * 0.36, -h * 0.08),
		base + Vector2(-w * 0.52 + sway * w, -h * 0.42),
	])
	ci.draw_colored_polygon(pts, outer)
	var pts2 := PackedVector2Array([
		base + Vector2(0, -h * 0.62),
		base + Vector2(w * 0.26 + sway * w * 0.6, -h * 0.28),
		base + Vector2(0, -h * 0.04),
		base + Vector2(-w * 0.26 + sway * w * 0.6, -h * 0.28),
	])
	ci.draw_colored_polygon(pts2, inner)


static func candle(ci: CanvasItem, center: Vector2, s: float, color: Color, lit: bool = true) -> void:
	# Vigil pip: a stubby wax candle with a flame.
	var body := Rect2(center + Vector2(-3.2, -1.0) * s, Vector2(6.4, 10.0) * s)
	ci.draw_rect(body, col("#e8dcc0", 0.95 if lit else 0.28), true)
	ci.draw_rect(Rect2(center + Vector2(-4.2, 8.4) * s, Vector2(8.4, 2.2) * s), col("#7a6f5e", 0.75 if lit else 0.25), true)
	if lit:
		glow(ci, center + Vector2(0, -5.0) * s, 11.0 * s, C_GOLD, 0.35, 3)
		flame(ci, center + Vector2(0, -2.0) * s, 8.6 * s, 5.6 * s, color, col("#fff3c4"))
	else:
		ci.draw_line(center + Vector2(0, -2.0) * s, center + Vector2(0, -5.5) * s, col("#6c7c88"), maxf(1.0, 1.3 * s))


static func sonar_icon(ci: CanvasItem, center: Vector2, s: float, color: Color) -> void:
	ci.draw_circle(center + Vector2(0, 4.0) * s, 2.2 * s, color)
	for k in range(3):
		var r: float = (5.0 + float(k) * 4.4) * s
		ci.draw_arc(center + Vector2(0, 4.0) * s, r, -PI * 0.82, -PI * 0.18, 12, col(color, 0.9 - 0.22 * float(k)), maxf(1.0, 1.5 * s), true)


static func spark_icon(ci: CanvasItem, center: Vector2, s: float, color: Color = Color("#ffc857")) -> void:
	star(ci, center, 8.0 * s, 4, 0.42, color, 0.0)


static func emblem(ci: CanvasItem, center: Vector2, s: float, accent: Color, t: float = 0.0) -> void:
	glow(ci, center, 88.0 * s, accent, 0.32, 7)
	ci.draw_arc(center, 66.0 * s, 0, TAU, 56, col(accent, 0.26), maxf(1.0, 1.2 * s), true)
	ci.draw_arc(center, 60.0 * s, -0.6, 1.2, 26, col(accent, 0.62), maxf(1.0, 1.7 * s), true)
	ci.draw_arc(center, 60.0 * s, PI - 0.6, PI + 1.2, 26, col(accent, 0.42), maxf(1.0, 1.5 * s), true)
	for k in range(12):
		var a: float = float(k) / 12.0 * TAU + 0.13
		diamond(ci, center + Vector2.from_angle(a) * 66.0 * s, 2.4 * s, col(accent, 0.8 if k % 3 == 0 else 0.34))
	# Lantern body
	var top := center + Vector2(0, -34.0 * s)
	ci.draw_arc(top + Vector2(0, 10.0) * s, 11.0 * s, PI, TAU, 18, col(accent, 0.95), maxf(1.5, 2.4 * s), true)
	ci.draw_line(top + Vector2(0, -1.0) * s, center + Vector2(0, -24.0) * s, col(accent, 0.9), maxf(1.5, 2.2 * s))
	var body := Rect2(center + Vector2(-20, -22) * s, Vector2(40, 48) * s)
	panel(ci, body, col("#0a1722", 0.94), int(7 * s), col(accent, 0.9), maxi(1, int(2.0 * s)), true)
	glow(ci, center + Vector2(0, 2.0) * s, 24.0 * s, C_GOLD, 0.55, 5)
	var sway: float = sin(t * 3.1) * 0.12
	flame(ci, center + Vector2(0, 18.0) * s, 30.0 * s, 17.0 * s, C_GOLD, col("#fff6d8"), sway)
	ci.draw_line(center + Vector2(-23, -14) * s, center + Vector2(23, -14) * s, col(accent, 0.85), maxf(1.5, 2.2 * s))
	ci.draw_line(center + Vector2(-24, 20) * s, center + Vector2(24, 20) * s, col(accent, 0.85), maxf(1.5, 2.2 * s))
	ci.draw_line(center + Vector2(-12, 26) * s, center + Vector2(12, 26) * s, col(accent, 0.6), maxf(1.2, 1.8 * s))
	ci.draw_line(center + Vector2(-8, 31) * s, center + Vector2(8, 31) * s, col(accent, 0.42), maxf(1.2, 1.6 * s))


static func relic_icon(ci: CanvasItem, center: Vector2, r: float, kind: String, color: Color) -> void:
	glow(ci, center, r * 1.45, color, 0.22, 3)
	ci.draw_arc(center, r, 0, TAU, 28, col(color, 0.55), maxf(1.0, r * 0.09), true)
	var s: float = r / 16.0
	match kind:
		"compass":
			ci.draw_arc(center, 10.0 * s, 0, TAU, 28, col(color, 0.95), maxf(1.2, 1.8 * s), true)
			diamond(ci, center + Vector2(0, -3.5) * s, 4.0 * s, col("#f2ead8"))
			diamond(ci, center + Vector2(0, 4.0) * s, 4.0 * s, col(color, 0.8))
		"reed":
			for k in range(3):
				var x: float = (-5.0 + float(k) * 5.0) * s
				ci.draw_line(center + Vector2(x, 10.0) * s, center + Vector2(x * 0.6, -10.0) * s, color, maxf(1.4, 2.2 * s))
				ci.draw_circle(center + Vector2(x * 0.6, -6.0) * s, 2.2 * s, col("#f2ead8"))
			ci.draw_arc(center + Vector2(0, 4.0) * s, 11.0 * s, -PI * 0.8, -PI * 0.2, 14, col(color, 0.6), maxf(1.0, 1.4 * s), true)
		"spool":
			ci.draw_rect(Rect2(center + Vector2(-7, -8) * s, Vector2(14, 16) * s), col(color, 0.85), true)
			ci.draw_line(center + Vector2(-10, -9) * s, center + Vector2(10, -9) * s, color, maxf(1.5, 2.4 * s))
			ci.draw_line(center + Vector2(-10, 9) * s, center + Vector2(10, 9) * s, color, maxf(1.5, 2.4 * s))
			for k in range(3):
				ci.draw_line(center + Vector2(-7, (-4.0 + float(k) * 4.0) * s) + Vector2(14, 0) * s, center + Vector2(-7, (-1.0 + float(k) * 4.0) * s), col("#f2ead8", 0.55), maxf(1.0, 1.2 * s))
		"nail":
			ci.draw_line(center + Vector2(-7, 8) * s, center + Vector2(7, -8) * s, color, maxf(2.0, 3.0 * s))
			ci.draw_circle(center + Vector2(7, -8) * s, 3.2 * s, col("#f2ead8"))
			ci.draw_line(center + Vector2(-9, 3) * s, center + Vector2(-3, 9) * s, col(color, 0.8), maxf(1.5, 2.2 * s))
		"pick":
			ci.draw_line(center + Vector2(-7, 9) * s, center + Vector2(6, -7) * s, col("#8a6a3a"), maxf(1.8, 2.8 * s))
			ci.draw_arc(center + Vector2(4, -6) * s, 10.0 * s, -PI * 0.05, PI * 0.95, 16, color, maxf(1.8, 2.6 * s), true)
		"candle":
			candle(ci, center + Vector2(0, 1.0) * s, s, color, true)
		"sundial":
			ci.draw_arc(center + Vector2(0, 4) * s, 10.0 * s, PI, TAU, 18, color, maxf(1.5, 2.4 * s), true)
			ci.draw_line(center + Vector2(-11, 4) * s, center + Vector2(11, 4) * s, col(color, 0.8), maxf(1.3, 2.0 * s))
			ci.draw_line(center + Vector2(0, 4) * s, center + Vector2(5, -6) * s, col("#f2ead8"), maxf(1.4, 2.0 * s))
		"chisel":
			ci.draw_line(center + Vector2(-8, 8) * s, center + Vector2(4, -4) * s, col("#8a6a3a"), maxf(2.0, 3.0 * s))
			diamond(ci, center + Vector2(7, -7) * s, 4.6 * s, col("#f2ead8"))
		"cord":
			ci.draw_arc(center + Vector2(-4, 0) * s, 6.5 * s, 0, TAU, 18, color, maxf(1.5, 2.2 * s), true)
			ci.draw_arc(center + Vector2(4, 0) * s, 6.5 * s, 0, TAU, 18, col("#f2ead8", 0.9), maxf(1.5, 2.2 * s), true)
		"bell":
			ci.draw_arc(center + Vector2(0, 2) * s, 9.0 * s, PI, TAU, 16, color, maxf(1.6, 2.6 * s), true)
			ci.draw_line(center + Vector2(-9, 2) * s, center + Vector2(-11, 8) * s, color, maxf(1.5, 2.2 * s))
			ci.draw_line(center + Vector2(9, 2) * s, center + Vector2(11, 8) * s, color, maxf(1.5, 2.2 * s))
			ci.draw_circle(center + Vector2(0, 10) * s, 2.2 * s, col("#f2ead8"))
		_:
			diamond(ci, center, 8.0 * s, color)


static func delver_portrait(ci: CanvasItem, center: Vector2, s: float, gid: String, locked: bool = false, t: float = 0.0) -> void:
	var pal: Color = Color(String(D.delver(gid)["palette"]))
	var dimc: Color = col("#5c707c") if locked else pal
	glow(ci, center, 44.0 * s, dimc, 0.28 if not locked else 0.08, 4)
	ci.draw_circle(center + Vector2(0, 2.0) * s, 34.0 * s, col("#0b1a26", 0.92))
	ci.draw_arc(center + Vector2(0, 2.0) * s, 34.0 * s, 0, TAU, 36, col(dimc, 0.7), maxf(1.2, 1.8 * s), true)
	# shoulders / cloak
	var cloak := PackedVector2Array([
		center + Vector2(-26, 34) * s, center + Vector2(-20, 10) * s, center + Vector2(-9, 2) * s,
		center + Vector2(9, 2) * s, center + Vector2(20, 10) * s, center + Vector2(26, 34) * s,
	])
	ci.draw_colored_polygon(cloak, col("#15303f", 0.96))
	ci.draw_line(center + Vector2(-13, 14) * s, center + Vector2(0, 32) * s, col(dimc, 0.55), maxf(1.2, 1.8 * s))
	ci.draw_line(center + Vector2(13, 14) * s, center + Vector2(0, 32) * s, col(dimc, 0.55), maxf(1.2, 1.8 * s))
	# head + hood
	ci.draw_circle(center + Vector2(0, -10) * s, 15.0 * s, col("#e6c9a8") if not locked else col("#7b8a92"))
	if gid == "mira":
		ci.draw_arc(center + Vector2(0, -10) * s, 16.0 * s, PI * 0.95, PI * 2.05, 20, col(dimc, 0.95), maxf(2.0, 4.0 * s), true)
		ci.draw_line(center + Vector2(-13, -14) * s, center + Vector2(-10, -27) * s, col(dimc), maxf(1.5, 2.2 * s))
		ci.draw_line(center + Vector2(13, -14) * s, center + Vector2(10, -27) * s, col(dimc), maxf(1.5, 2.2 * s))
	elif gid == "bram":
		ci.draw_arc(center + Vector2(0, -13) * s, 17.0 * s, PI * 1.05, PI * 1.95, 18, col(dimc, 0.95), maxf(2.0, 4.4 * s), true)
		ci.draw_circle(center + Vector2(-14, -10) * s, 4.0 * s, col(dimc, 0.85))
		ci.draw_circle(center + Vector2(14, -10) * s, 4.0 * s, col(dimc, 0.85))
	else:
		ci.draw_arc(center + Vector2(0, -8) * s, 17.0 * s, PI, TAU, 22, col(dimc, 0.95), maxf(2.2, 4.6 * s), true)
		ci.draw_line(center + Vector2(0, -25) * s, center + Vector2(0, -31) * s, col(dimc), maxf(1.5, 2.0 * s))
		ci.draw_line(center + Vector2(-16, -1) * s, center + Vector2(-21, 9) * s, col(C_CORAL, 0.9), maxf(1.4, 2.0 * s))
		ci.draw_line(center + Vector2(16, -1) * s, center + Vector2(21, 9) * s, col(C_CORAL, 0.9), maxf(1.4, 2.0 * s))
	if not locked:
		var eye := 1.8 * s
		ci.draw_circle(center + Vector2(-5.5, -10) * s, eye, col("#13202a"))
		ci.draw_circle(center + Vector2(5.5, -10) * s, eye, col("#13202a"))
		ci.draw_arc(center + Vector2(0, -2) * s, 5.0 * s, 0.25, PI - 0.25, 10, col("#8a5a4a", 0.75), maxf(1.0, 1.4 * s), true)
		if gid == "ysolde":
			ci.draw_line(center + Vector2(-13, -22) * s, center + Vector2(-17, -27 + sin(t * 2.0) * 2.0) * s, col(dimc, 0.85), maxf(1.2, 1.8 * s))
	else:
		# padlock
		panel(ci, Rect2(center + Vector2(-8, -2) * s, Vector2(16, 13) * s), col("#0c1a26", 0.95), 3, col("#9ab0bc", 0.8), 1)
		ci.draw_arc(center + Vector2(0, -2) * s, 5.5 * s, PI, TAU, 12, col("#9ab0bc", 0.85), maxf(1.3, 2.0 * s), true)


static func draw_button(ci: CanvasItem, rect: Rect2, label: String, style: String = "ghost", pressed: bool = false, font_size: int = 13) -> void:
	var off := Vector2(0, 1.5) if pressed else Vector2.ZERO
	var rr := Rect2(rect.position + off, rect.size)
	var bg := col("#122838", 0.92)
	var border := col("#2c5368")
	var fg := C_IVORY
	match style:
		"primary":
			bg = C_GOLD
			border = col("#fff0bd", 0.85)
			fg = Color("#17120a")
		"teal":
			bg = C_TEAL
			border = col("#c9fffa", 0.8)
			fg = Color("#062226")
		"violet":
			bg = C_VIOLET
			border = col("#ecd4ff", 0.8)
			fg = Color("#1a0b26")
		"gold_outline":
			bg = col("#1a1a14", 0.92)
			border = C_GOLD
			fg = C_GOLD
		"danger":
			bg = col("#2a1014", 0.94)
			border = C_CORAL
			fg = col("#ffb3b3")
		"flat":
			bg = Color(0, 0, 0, 0)
			border = Color(0, 0, 0, 0)
			fg = C_MUTED
		_:
			pass
	if bg.a > 0.0:
		panel(ci, rr, bg, 9, border, 1 if style != "primary" and style != "teal" and style != "violet" else 0, style == "primary" or style == "teal" or style == "violet")
	var fk := "bold" if style == "primary" or style == "teal" or style == "violet" else "semibold"
	var tw: float = text_w(fk, label, font_size)
	if tw > rr.size.x - 10.0:
		font_size = maxi(8, int(float(font_size) * (rr.size.x - 10.0) / tw))
	Utext_centered(ci, fk, rr, label, font_size, fg)


static func Utext_centered(ci: CanvasItem, kind: String, rect: Rect2, label: String, size: int, color: Color) -> void:
	var f := font(kind)
	var sz: int = size + (2 if large_text else 0)
	var asc: float = f.get_ascent(sz)
	var desc: float = f.get_descent(sz)
	var ty: float = rect.position.y + (rect.size.y - (asc + desc)) * 0.5
	ci.draw_string(f, Vector2(rect.position.x, ty + asc), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, sz, color)


static func draw_backdrop(ci: CanvasItem, size: Vector2, t: float, accent: Color = Color("#ffc857"), dim: bool = false) -> void:
	ci.draw_rect(Rect2(0, 0, size.x, size.y), C_DARK)
	var top := Color("#0d2230")
	var bot := Color("#050b12")
	var bands := 14
	for i in range(bands):
		var k: float = float(i) / float(bands - 1)
		var c := top.lerp(bot, k)
		ci.draw_rect(Rect2(0, size.y * float(i) / float(bands), size.x, size.y / float(bands) + 1.0), c)
	glow(ci, Vector2(size.x * 0.5, 96.0), 240.0, accent, 0.16, 6)
	# slow water bands
	for w in range(5):
		var y0: float = 540.0 + float(w) * 22.0
		var pts := PackedVector2Array()
		for k in range(13):
			var x: float = float(k) / 12.0 * size.x
			var yy: float = y0 + sin(float(k) * 0.8 + t * 0.45 + float(w) * 1.3) * 4.5
			pts.append(Vector2(x, yy))
		ci.draw_polyline(pts, col(accent, 0.055 + 0.02 * float(4 - w)), 1.3, true)
	# drifting motes
	for i in range(26):
		var seed_x: float = fmod(float(i) * 97.3, size.x)
		var seed_y: float = fmod(float(i) * 53.7, size.y)
		var yy2: float = fposmod(seed_y - t * (6.0 + float(i % 4) * 2.0), size.y)
		var a: float = 0.10 + 0.12 * (0.5 + 0.5 * sin(t * 1.1 + float(i)))
		ci.draw_circle(Vector2(seed_x + sin(t * 0.5 + float(i)) * 5.0, yy2), 1.0 + float(i % 3) * 0.5, col(accent, a))
	if dim:
		ci.draw_rect(Rect2(0, 0, size.x, size.y), col("#02060a", 0.62))


static func header(ci: CanvasItem, stage_x: float, y: float, title: String, subtitle: String = "", accent: Color = Color("#ffc857")) -> void:
	text(ci, "bold", Vector2(stage_x + 18, y), title, 17, C_IVORY)
	if subtitle != "":
		text(ci, "regular", Vector2(stage_x + 18, y + 23), subtitle, 9, C_MUTED)
	ci.draw_line(Vector2(stage_x + 18, y + 41), Vector2(stage_x + 342, y + 41), col(accent, 0.32), 1.0)


static func top_bar(ci: CanvasItem, stage_x: float, y: float, title: String, right_txt: String = "", accent: Color = Color("#ffc857")) -> void:
	text(ci, "bold", Vector2(stage_x + 16, y), title, 13, C_IVORY)
	if right_txt != "":
		text(ci, "semibold", Vector2(stage_x + 16, y + 1), right_txt, 10, accent, HORIZONTAL_ALIGNMENT_RIGHT, 328)
	ci.draw_line(Vector2(stage_x + 16, y + 21), Vector2(stage_x + 344, y + 21), col(accent, 0.24), 1.0)