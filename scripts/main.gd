extends Control
## Lantern Depths — screens, input, flow and presentation.

const D = preload("res://scripts/data.gd")
const U = preload("res://scripts/ui_kit.gd")

var save: LanternSave
var engine: LanternEngine
var audio: BoneAudio

var screen := "title"
var selected_gambler := "mira"
var mode := "wager"
var input_mode := "dig"  # dig | flag

var buttons: Array = []
var stage_x := 0.0
var screen_oy := 0.0
var ui_time := 0.0
var toast_text := ""
var toast_t := 0.0

var daily_date := ""
var daily_yesterday := ""
var daily_status: Dictionary = {}

var help_page := 0
var help_return := "title"
var codex_tab := "relics"
var settings_reset_confirm := false
var settings_reset_t := 0.0

var pause_modal := false
var tutorial_active := false
var result_summary: Dictionary = {}
var result_new: Dictionary = {}
var result_new_best := false
var result_t := -1.0
var reward_t := -1.0

var debug_seed := 0
var capture_mode := false
var save_path_override := ""
var _last_press_ms := -1
var _bg: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	capture_mode = OS.get_cmdline_user_args().has("--capture")
	_bg = ColorRect.new()
	_bg.color = U.C_DARK
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.z_index = -1
	add_child(_bg)
	audio = BoneAudio.new()
	audio.enabled = not capture_mode
	add_child(audio)
	if save_path_override != "":
		save = LanternSave.new(save_path_override)
	else:
		save = LanternSave.new()
	save.load_save()
	var last := String(save.data.get("last_gambler", "mira"))
	if save.gambler_unlocked(last):
		selected_gambler = last
	_apply_audio()
	refresh_daily()
	screen = "title"
	audio.set_track("menu")


func _apply_audio() -> void:
	if audio != null:
		audio.apply_settings(save.get_setting("music", true), save.get_setting("sfx", true))


func refresh_daily() -> void:
	var now: Dictionary = Time.get_datetime_dict_from_system()
	daily_date = "%04d-%02d-%02d" % [int(now["year"]), int(now["month"]), int(now["day"])]
	var unix_now: int = int(Time.get_unix_time_from_datetime_dict(now))
	var y: Dictionary = Time.get_datetime_dict_from_unix_time(unix_now - 86400)
	daily_yesterday = "%04d-%02d-%02d" % [int(y["year"]), int(y["month"]), int(y["day"])]
	daily_status = save.daily_status(daily_date, daily_yesterday)


func _process(delta: float) -> void:
	ui_time += delta
	if toast_t > 0.0:
		toast_t = maxf(0.0, toast_t - delta)
	if result_t >= 0.0:
		result_t += delta
	if reward_t >= 0.0:
		reward_t += delta
	if settings_reset_t > 0.0:
		settings_reset_t -= delta
		if settings_reset_t <= 0.0:
			settings_reset_confirm = false
	queue_redraw()


func toast(txt: String) -> void:
	toast_text = txt
	toast_t = 2.0


func P(x: float, y: float) -> Vector2:
	return Vector2(stage_x + x, screen_oy + y)


func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(stage_x + x, screen_oy + y, w, h)


func _btn(id: String, rect: Rect2, label: String = "", style: String = "ghost", fs: int = 12) -> void:
	buttons.append({"id": id, "rect": rect, "label": label, "style": style, "fs": fs})


func _motion() -> float:
	if save != null and save.get_setting("reduce_motion", false):
		return 0.0
	return ui_time


func _draw() -> void:
	buttons.clear()
	stage_x = maxf(0.0, (size.x - 360.0) * 0.5)
	screen_oy = maxf(0.0, (size.y - 640.0) * 0.5)
	U.large_text = save.get_setting("larger_text", false)
	var accent := U.C_GOLD
	match screen:
		"run":
			accent = Color(String(D.act(engine.act)["color"])) if engine != null else U.C_GOLD
		"prepare":
			accent = Color(String(D.delver(selected_gambler)["palette"]))
		"reward":
			accent = U.C_GOLD
		"result":
			accent = U.C_GOLD if bool(result_summary.get("victory", false)) else U.C_CORAL
		"bench":
			accent = U.C_GOLD
		"codex":
			accent = U.C_VIOLET
		"daily":
			accent = U.C_TEAL
		"help":
			accent = U.C_TEAL
	if screen == "reward" and engine != null:
		accent = Color(String(D.act(engine.last_clear.get("act", engine.act) if engine.last_clear.size() > 0 else engine.act)["color"]))
	U.draw_backdrop(self, size, _motion(), accent, screen == "result" and not bool(result_summary.get("victory", false)))
	draw_line(P(0.5, -8), P(0.5, 648), U.col(accent, 0.16), 1.0)
	draw_line(P(359.5, -8), P(359.5, 648), U.col(accent, 0.16), 1.0)
	if save.get_setting("high_contrast", false):
		draw_rect(Rect2(0, 0, size.x, size.y), U.col("#000000", 0.12))
	match screen:
		"title":
			_draw_title()
		"prepare":
			_draw_prepare()
		"run":
			_draw_run()
		"reward":
			_draw_reward()
		"result":
			_draw_result()
		"bench":
			_draw_bench()
		"codex":
			_draw_codex()
		"daily":
			_draw_daily()
		"help":
			_draw_help()
		"settings":
			_draw_settings()
	if pause_modal:
		_draw_pause_modal()
	if toast_t > 0.0:
		_draw_toast()


func _draw_toast() -> void:
	var a: float = clampf(toast_t / 0.25, 0.0, 1.0)
	var w := 292.0
	var lines: Array = U.wrap_lines("semibold", toast_text, 11, w - 28)
	var h: float = 20.0 + lines.size() * 15.0
	var rect := R(180.0 - w * 0.5, 548.0 - h, w, h)
	U.panel(self, rect, U.col("#0c1a26", 0.97 * a), 10, U.col("#ffc857", 0.6 * a), 1, true)
	var yy := rect.position.y + 9.0
	for line in lines:
		U.text(self, "semibold", Vector2(rect.position.x, yy), String(line), 11, U.col(U.C_IVORY, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		yy += 15.0


# ---------------------------------------------------------------------------
# Title
# ---------------------------------------------------------------------------

func _draw_title() -> void:
	U.emblem(self, P(180, 88), 0.94, U.C_GOLD, _motion())
	U.text_shadow(self, "bold", P(30, 158), "LANTERN DEPTHS", 32, U.C_IVORY, HORIZONTAL_ALIGNMENT_CENTER, 300)
	U.text(self, "bold", P(30, 198), "N O - G U E S S   V A U L T   R O G U E L I T E", 9, U.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 300)
	U.text(self, "regular", P(30, 216), "Dig by logic. Light the dark.", 11, U.col("#cfe0e6"), HORIZONTAL_ALIGNMENT_CENTER, 300)
	var best: Dictionary = save.data["best"]
	var rec := "BEST %d   ·   %d WINS   ·   %d SPARKS" % [int(best.get("score", 0)), int(best.get("victories", 0)), int(save.data.get("sparks", 0))]
	U.pill(self, R(34, 240, 292, 24), U.col("#0c1a26", 0.9), U.col(U.C_GOLD, 0.34), 1)
	U.text(self, "semibold", P(34, 246), rec, 9, U.col("#e6ecde"), HORIZONTAL_ALIGNMENT_CENTER, 292)
	_btn("title_begin", R(30, 282, 300, 48), "BEGIN DESCENT", "primary", 14)
	U.draw_button(self, R(30, 282, 300, 48), "BEGIN DESCENT", "primary", false, 14)
	_btn("title_daily", R(30, 340, 300, 42), "DAILY DESCENT", "teal", 12)
	U.draw_button(self, R(30, 340, 300, 42), "DAILY DESCENT", "teal", false, 12)
	_btn("title_bench", R(30, 392, 145, 40), "LANTERN BENCH", "ghost", 10)
	U.draw_button(self, R(30, 392, 145, 40), "LANTERN BENCH", "ghost", false, 10)
	_btn("title_codex", R(185, 392, 145, 40), "CODEX", "ghost", 10)
	U.draw_button(self, R(185, 392, 145, 40), "CODEX", "ghost", false, 10)
	_btn("title_help", R(30, 442, 145, 40), "HOW TO PLAY", "ghost", 10)
	U.draw_button(self, R(30, 442, 145, 40), "HOW TO PLAY", "ghost", false, 10)
	_btn("title_settings", R(185, 442, 145, 40), "SETTINGS", "ghost", 10)
	U.draw_button(self, R(185, 442, 145, 40), "SETTINGS", "ghost", false, 10)
	# bottom flavor strip
	var unlock_txt := "3 Delvers  ·  10 Relics  ·  6 Charms  ·  9 Vaults"
	U.text(self, "semibold", P(30, 528), unlock_txt, 9, U.col(U.C_MUTED), HORIZONTAL_ALIGNMENT_CENTER, 300)
	U.text(self, "regular", P(30, 548), "Every vault is certified solvable without guessing.", 9, U.col("#7f97a4"), HORIZONTAL_ALIGNMENT_CENTER, 300)
	U.text(self, "regular", P(30, 584), "v%s  ·  Offline  ·  No ads  ·  No IAP" % D.VERSION, 8, U.col("#647c88"), HORIZONTAL_ALIGNMENT_CENTER, 300)


# ---------------------------------------------------------------------------
# Prepare (delver select)
# ---------------------------------------------------------------------------

func _draw_prepare() -> void:
	var pal: Color = Color(String(D.delver(selected_gambler)["palette"]))
	U.header(self, stage_x, screen_oy + 16, "CHOOSE YOUR DELVER", "Three lantern-bearers. Three ways to read the dark.", pal)
	for i in range(D.DELVER_ORDER.size()):
		var gid := String(D.DELVER_ORDER[i])
		var d: Dictionary = D.delver(gid)
		var locked: bool = not save.gambler_unlocked(gid)
		var y := 70.0 + float(i) * 104.0
		var rect := R(18, y, 324, 94)
		var pc: Color = Color(String(d["palette"]))
		var sel: bool = gid == selected_gambler
		U.panel(self, rect, U.col("#0c1c28" if not sel else "#102a38", 0.96), 12, U.col(pc, 0.95 if sel else 0.28), 2 if sel else 1, sel)
		U.delver_portrait(self, P(56, y + 47), 0.86, gid, locked, _motion())
		U.text(self, "bold", P(98, y + 10), String(d["name"]) + "  ·  " + String(d["epithet"]), 13, U.C_IVORY if not locked else U.col("#93a6b1"))
		U.para(self, "regular", P(98, y + 30), String(d["trait"]), 9, U.col(pc, 0.95) if not locked else U.col("#8a9da8"), 232, 12, HORIZONTAL_ALIGNMENT_LEFT, 2)
		if locked:
			U.text(self, "bold", P(98, y + 68), "LOCKED  ·  " + save.unlock_requirement_text(gid), 9, U.C_CORAL)
		else:
			U.text(self, "semibold", P(98, y + 68), "3 Vigil" + ("  ·  Selected" if sel else "  ·  Tap to choose"), 9, U.col(pc if sel else "#9ab0bc"))
		_btn("delver:" + gid, rect)
	# detail panel
	var dd: Dictionary = D.delver(selected_gambler)
	U.panel(self, R(18, 390, 324, 82), U.col("#091620", 0.94), 10, U.col(pal, 0.32), 1)
	U.text(self, "bold", P(30, 398), String(dd["name"]).to_upper() + "  ·  " + String(dd["epithet"]).to_upper(), 10, pal)
	U.para(self, "regular", P(30, 414), String(dd["desc"]), 10, U.col("#cfe0e6"), 300, 13, HORIZONTAL_ALIGNMENT_LEFT, 4)
	# spark + charm summary
	var sparks := int(save.data.get("sparks", 0))
	U.spark_icon(self, P(36, 486), 0.72, U.C_GOLD)
	U.text(self, "semibold", P(48, 480), "%d Sparks  ·  %s" % [sparks, save.next_charm_goal()], 9, U.col("#e6ecde"))
	_btn("prepare_start", R(18, 512, 324, 46), "DESCEND AS " + String(dd["name"]).to_upper(), "primary", 13)
	U.draw_button(self, R(18, 512, 324, 46), "DESCEND AS " + String(dd["name"]).to_upper(), "primary", false, 13)
	_btn("back_title", R(18, 570, 324, 36), "BACK", "ghost", 11)
	U.draw_button(self, R(18, 570, 324, 36), "BACK", "ghost", false, 11)


# ---------------------------------------------------------------------------
# Run
# ---------------------------------------------------------------------------

func _draw_run() -> void:
	if engine == null:
		return
	var accent: Color = Color(String(D.act(engine.act)["color"]))
	U.text(self, "bold", P(16, 14), "ACT %s  ·  %s" % [String(D.act(engine.act)["numeral"]), String(D.act(engine.act)["name"]).to_upper()], 13, U.C_IVORY)
	U.text(self, "semibold", P(196, 15), "VAULT %d / %d" % [engine.vault_index + 1, D.TOTAL_VAULTS], 10, accent, HORIZONTAL_ALIGNMENT_RIGHT, 110)
	draw_line(P(16, 35), P(344, 35), U.col(accent, 0.24), 1.0)
	_btn("pause_open", R(314, 10, 30, 22), "II", "ghost", 9)
	U.draw_button(self, R(314, 10, 30, 22), "II", "ghost", false, 9)
	# HUD row
	U.text(self, "bold", P(18, 44), "VIGIL", 8, U.col(U.C_MUTED))
	var vmax: int = maxi(1, engine.max_hp)
	var spacing: float = minf(15.0, 96.0 / float(vmax))
	for i in range(vmax):
		U.candle(self, P(74 + float(i) * spacing, 52), 0.92, U.C_GOLD if i < engine.hp else U.col("#7a8a96"), i < engine.hp)
	U.text(self, "semibold", P(182, 44), "RENOWN  %d" % engine.score, 10, U.C_IVORY)
	U.spark_icon(self, P(308, 51), 0.62, U.C_GOLD)
	U.text(self, "semibold", P(182, 59), "SPARKS  +%d" % int(round(float(engine.sparks_base) * engine.spark_multiplier())), 9, U.col(U.C_GOLD))
	# action row
	var sonar_rect := R(18, 74, 140, 32)
	var sonar_style := "teal" if engine.sonar_left > 0 else "ghost"
	U.draw_button(self, sonar_rect, "SONAR  x%d" % engine.sonar_left, sonar_style, false, 11)
	_btn("action:sonar", sonar_rect)
	U.sonar_icon(self, P(35, 91), 0.52, U.col("#062226") if engine.sonar_left > 0 else U.C_MUTED)
	var dig_rect := R(166, 74, 82, 32)
	var flag_rect := R(252, 74, 90, 32)
	var dig_sel: bool = input_mode == "dig"
	U.draw_button(self, dig_rect, "DIG", "primary" if dig_sel else "ghost", false, 10)
	_btn("action:dig", dig_rect)
	U.draw_button(self, flag_rect, "FLAG", "gold_outline" if not dig_sel else "ghost", false, 10)
	_btn("action:flag", flag_rect)
	# board frame
	var n: int = engine.grid_n
	var cell: float = 42.0 if n == 7 else 37.0
	var total: float = float(n) * cell
	var bx: float = 18.0 + (324.0 - total) * 0.5
	var by: float = 136.0
	U.panel(self, R(18, 118, 324, 328), U.col("#07131d", 0.93), 12, U.col(accent, 0.36), 1, true)
	for i in range(engine.grid_cells):
		var r: int = i / n
		var c: int = i % n
		var x: float = bx + float(c) * cell
		var y: float = by + float(r) * cell
		_draw_tile(i, R(x + 1.5, y + 1.5, cell - 3.0, cell - 3.0), accent, cell)
		_btn("tile:%d" % i, R(x + 1.0, y + 1.0, cell - 2.0, cell - 2.0))
	# vault name and counters
	U.panel(self, R(18, 456, 324, 50), U.col("#0a1722", 0.94), 10, U.col(accent, 0.26), 1)
	var vname: String = D.vault_name(engine.act, engine.step)
	U.text(self, "bold", P(30, 463), vname, 12, U.C_IVORY)
	U.text(self, "semibold", P(190, 465), "GLOOM %d / %d" % [engine.gloom_left, engine.vault_mines], 10, U.col(U.C_CORAL) if engine.gloom_left > 0 else U.col(U.C_TEAL), HORIZONTAL_ALIGNMENT_RIGHT, 140)
	U.text(self, "regular", P(30, 483), String(D.act(engine.act)["tagline"]) + "  ·  " + ("Flawless so far" if engine.vault_hits == 0 else "%d gloom hit%s" % [engine.vault_hits, "" if engine.vault_hits == 1 else "s"]), 9, U.col(U.C_MUTED))
	# satchel
	U.text(self, "bold", P(20, 518), "SATCHEL", 8, U.col(U.C_MUTED))
	if engine.relics.is_empty():
		U.text(self, "regular", P(80, 516), "Empty. Clear a vault to claim a relic.", 9, U.col("#7f97a4"))
	else:
		var shown: int = mini(engine.relics.size(), 9)
		for i in range(shown):
			var rid := String(engine.relics[i])
			var rd: Dictionary = D.relic(rid)
			U.relic_icon(self, P(84 + float(i) * 28, 528), 12.0, String(rd["icon"]), Color(String(rd["palette"])))
		if engine.relics.size() > 9:
			U.text(self, "semibold", P(84 + 9 * 28, 523), "+%d" % (engine.relics.size() - 9), 9, U.C_GOLD)
	# hint line
	var hint := "Tap covered stone to dig. Numbers count touching gloom."
	if input_mode == "flag":
		hint = "FLAG mode: tap a covered tile to pin or unpin gloom."
	elif engine.sonar_left > 0:
		hint = "Stuck? SONAR opens a safe tile beside your open ground."
	U.text(self, "regular", P(20, 572), hint, 9, U.col("#86a0ad"), HORIZONTAL_ALIGNMENT_CENTER, 320)
	U.text(self, "regular", P(20, 596), "Every vault is certified no-guess.", 8, U.col("#5f7a88"), HORIZONTAL_ALIGNMENT_CENTER, 320)
	if tutorial_active:
		_draw_tutorial()


func _draw_tile(i: int, rect: Rect2, accent: Color, cell: float) -> void:
	if engine == null:
		return
	var is_rev: bool = bool(engine.revealed[i])
	var is_flag: bool = bool(engine.flagged[i])
	var is_hit: bool = bool(engine.hit[i])
	var is_mine: bool = bool(engine.mines[i])
	if is_rev and is_mine:
		U.panel(self, rect, U.col("#5a1620", 0.98), 5, U.col(U.C_CORAL, 0.9), 1)
		U.star(self, rect.get_center(), cell * 0.30, 8, 0.48, U.col("#ffd166"), 0.2)
		U.glow(self, rect.get_center(), cell * 0.52, U.C_CORAL, 0.4, 3)
		return
	if is_rev:
		U.panel(self, rect, U.col("#0b1823", 0.96), 5, U.col("#1e3a4c"), 1)
		var n: int = int(engine.adj[i])
		if n > 0:
			var nc := U.col("#4fd1c5")
			match n:
				1:
					nc = U.col("#4fd1c5")
				2:
					nc = U.col("#6ea8fe")
				3:
					nc = U.col("#c084fc")
				4:
					nc = U.col("#ff8a4c")
				5:
					nc = U.col("#ffc857")
				6:
					nc = U.col("#ff9f9f")
				_:
					nc = U.col("#e6ecde")
			_tile_text(rect, str(n), 18 if cell >= 40.0 else 16, nc)
		else:
			draw_circle(rect.get_center(), 2.0, U.col(accent, 0.35))
		return
	if is_flag:
		U.panel(self, rect, U.col("#341c26", 0.98), 5, U.col(U.C_CORAL, 0.85), 1)
		if engine.phase == "play" or engine.finished:
			_draw_pin(rect.get_center(), cell * 0.26, U.C_CORAL if engine.mine_at(i) or engine.phase != "play" else U.col("#ff9d9d"))
		return
	if engine.finished and not engine.victory and is_mine:
		U.panel(self, rect, U.col("#221018", 0.95), 5, U.col(U.C_CORAL, 0.45), 1)
		_draw_gloom_icon(rect.get_center(), cell * 0.28, U.col(U.C_CORAL, 0.75))
		return
	if engine.finished and not engine.victory and not is_mine:
		U.panel(self, rect, U.col("#081420", 0.9), 5, U.col("#17303f"), 1)
		return
	# covered tile
	var base := Color("#1c3d50") if (i + int(engine.step)) % 2 == 0 else Color("#193749")
	U.panel(self, rect, base, 5, U.col("#35647c", 0.85), 1)
	U.diamond(self, rect.get_center(), cell * 0.10, U.col("#8fc7d8", 0.22))
	draw_line(rect.position + Vector2(5, 4), rect.position + Vector2(rect.size.x - 5, 4), U.col("#a8dbe8", 0.10), 1.0)


func _tile_text(rect: Rect2, txt: String, fs: int, color: Color) -> void:
	var f: FontFile = U.font("bold")
	var asc: float = f.get_ascent(fs)
	var desc: float = f.get_descent(fs)
	var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + (rect.size.y - (asc + desc)) * 0.5 + asc), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw_pin(center: Vector2, s: float, color: Color) -> void:
	draw_line(center + Vector2(-s * 0.15, -s), center + Vector2(-s * 0.15, s), U.col("#e6ecde"), maxf(1.2, s * 0.18))
	var pts := PackedVector2Array([
		center + Vector2(-s * 0.15, -s),
		center + Vector2(s * 1.05, -s * 0.52),
		center + Vector2(-s * 0.15, -s * 0.05),
	])
	draw_colored_polygon(pts, color)
	draw_circle(center + Vector2(-s * 0.15, -s), s * 0.2, U.col("#ffd166"))


func _draw_gloom_icon(center: Vector2, s: float, color: Color) -> void:
	draw_circle(center, s, U.col(color, 0.35))
	U.star(self, center, s, 8, 0.5, color, 0.2)
	draw_circle(center, s * 0.34, U.col("#1a0810"))


func _draw_tutorial() -> void:
	U.panel(self, R(18, 466, 324, 100), U.col("#0c1c28", 0.98), 12, U.col(U.C_GOLD, 0.8), 2, true)
	U.text(self, "bold", P(32, 474), "READ THE STONES", 11, U.C_GOLD)
	U.para(self, "regular", P(32, 490), "Tap any covered tile to dig. A number counts the gloom tiles touching it. Pin certain gloom with FLAG. If counting stalls, tap SONAR.", 10, U.col("#d7e4e8"), 224, 12, HORIZONTAL_ALIGNMENT_LEFT, 4)
	_btn("tutorial_ok", R(258, 520, 72, 34), "GOT IT", "primary", 10)
	U.draw_button(self, R(258, 520, 72, 34), "GOT IT", "primary", false, 10)


# ---------------------------------------------------------------------------
# Reward
# ---------------------------------------------------------------------------

func _draw_reward() -> void:
	if engine == null:
		return
	var clear: Dictionary = engine.last_clear
	var act_idx: int = int(clear.get("act", engine.act))
	var accent: Color = Color(String(D.act(act_idx)["color"]))
	var vname: String = String(clear.get("vault", D.vault_name(engine.act, engine.step)))
	U.header(self, stage_x, screen_oy + 16, "VAULT CLEARED", "%s  ·  %s" % [String(D.act(act_idx)["name"]).to_upper(), vname], accent)
	var chip_y := 66.0
	U.pill(self, R(18, chip_y, 156, 24), U.col("#0c1c28", 0.92), U.col(accent, 0.4), 1)
	U.text(self, "semibold", P(18, chip_y + 6), "+%d RENOWN" % int(clear.get("clear_score", 0)), 10, U.C_IVORY, HORIZONTAL_ALIGNMENT_CENTER, 156)
	U.pill(self, R(186, chip_y, 156, 24), U.col("#0c1c28", 0.92), U.col(U.C_GOLD, 0.45), 1)
	U.spark_icon(self, P(206, chip_y + 12), 0.55, U.C_GOLD)
	U.text(self, "semibold", P(216, chip_y + 6), "+%d SPARKS%s" % [int(round(float(clear.get("spark_base", 0)) * engine.spark_multiplier())), "  ·  FLAWLESS" if bool(clear.get("flawless", false)) else ""], 9, U.col(U.C_GOLD), HORIZONTAL_ALIGNMENT_LEFT, 120)
	for i in range(engine.rewards.size()):
		var rid := String(engine.rewards[i])
		var r: Dictionary = D.relic(rid)
		var pc: Color = Color(String(r["palette"]))
		var y := 100.0 + float(i) * 132.0
		var rect := R(18, y, 324, 120)
		U.panel(self, rect, U.col("#0c1b27", 0.97), 12, U.col(pc, 0.62), 1, true)
		U.relic_icon(self, P(56, y + 48), 23.0, String(r["icon"]), pc)
		U.text(self, "bold", P(92, y + 12), String(r["name"]), 15, U.C_IVORY)
		U.pill(self, R(246, y + 14, 78, 20), U.col(pc, 0.16), U.col(pc, 0.7), 1)
		U.text(self, "bold", P(246, y + 18), String(r["tag"]), 8, pc, HORIZONTAL_ALIGNMENT_CENTER, 78)
		U.para(self, "regular", P(92, y + 42), String(r["desc"]), 10, U.col("#cfe0e6"), 234, 14, HORIZONTAL_ALIGNMENT_LEFT, 3)
		U.text(self, "bold", P(92, y + 92), "TAKE RELIC  →", 9, pc)
		_btn("reward:%d" % i, rect)
	U.text(self, "regular", P(18, 506), "Relics remain with you for the rest of this descent.", 9, U.col("#8aa4b1"), HORIZONTAL_ALIGNMENT_CENTER, 324)
	# satchel preview
	var sat_y := 530.0
	U.text(self, "bold", P(20, sat_y), "SATCHEL", 8, U.col(U.C_MUTED))
	if engine.relics.is_empty():
		U.text(self, "regular", P(80, sat_y - 1), "No relics yet.", 9, U.col("#7f97a4"))
	else:
		var shown: int = mini(engine.relics.size(), 9)
		for i in range(shown):
			var rid2 := String(engine.relics[i])
			var rd2: Dictionary = D.relic(rid2)
			U.relic_icon(self, P(88 + float(i) * 28, sat_y + 10), 12.0, String(rd2["icon"]), Color(String(rd2["palette"])))


# ---------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------

func _draw_result() -> void:
	if result_summary.is_empty():
		return
	var win: bool = bool(result_summary.get("victory", false))
	var accent: Color = U.C_GOLD if win else U.C_CORAL
	U.header(self, stage_x, screen_oy + 16, "DESCENT COMPLETE" if win else "LANTERN EXTINGUISHED", "%s  ·  %s" % [String(D.delver(String(result_summary.get("gambler", "mira")))["name"]).to_upper(), String(D.delver(String(result_summary.get("gambler", "mira")))["epithet"]).to_upper()], accent)
	# score panel
	U.panel(self, R(18, 80, 324, 76), U.col("#0b1a26", 0.96), 12, U.col(accent, 0.55), 1, true)
	U.text(self, "bold", P(32, 88), "RENOWN", 9, U.col(U.C_MUTED))
	U.text(self, "bold", P(32, 102), str(int(result_summary.get("score", 0))), 30, U.C_IVORY)
	U.text(self, "semibold", P(188, 104), "+%d SPARKS" % int(result_summary.get("sparks", 0)), 14, U.C_GOLD)
	var mult: float = float(result_summary.get("spark_mult", 1.0))
	if mult > 1.001:
		U.text(self, "regular", P(188, 124), "x%.2f Spark bonus" % mult, 9, U.col("#9ab0bc"))
	if result_new_best:
		U.pill(self, R(264, 88, 66, 20), U.col(U.C_GOLD, 0.2), U.C_GOLD, 1)
		U.text(self, "bold", P(264, 92), "NEW BEST", 8, U.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 66)
	# stats panel
	U.panel(self, R(18, 164, 324, 112), U.col("#0a1823", 0.94), 10, U.col("#284b5f", 0.8), 1)
	var stats := [
		["VAULTS CLEARED", "%d / %d" % [int(result_summary.get("vaults_cleared", 0)), D.TOTAL_VAULTS]],
		["FLAWLESS VAULTS", str(int(result_summary.get("flawless", 0)))],
		["GLOOM HITS", str(int(result_summary.get("hits_taken", 0)))],
		["ACT REACHED", "%d / 3" % int(result_summary.get("act_reached", 1))],
		["SONAR SPENT", str(int(result_summary.get("sonars_used", 0)))],
		["TILES REVEALED", str(int(result_summary.get("safe_revealed", 0)))],
	]
	for i in range(stats.size()):
		var col_i: int = i % 2
		var row_i: int = i / 2
		var x := 32.0 + float(col_i) * 156.0
		var y := 174.0 + float(row_i) * 32.0
		U.text(self, "bold", P(x, y), String(stats[i][0]), 8, U.col(U.C_MUTED))
		U.text(self, "bold", P(x + 80, y - 1), String(stats[i][1]), 12, U.C_IVORY)
	# newly unlocked / tip panel
	U.panel(self, R(18, 284, 324, 104), U.col("#0a1823", 0.94), 10, U.col("#284b5f", 0.8), 1)
	U.text(self, "bold", P(30, 292), "LANTERN NOTES", 9, U.col(U.C_GOLD))
	var note_y := 308.0
	var notes: Array = []
	for gid in result_new.get("gamblers", []):
		notes.append("Delver unlocked: %s" % String(D.delver(String(gid))["name"]))
	for aid in result_new.get("achievements", []):
		notes.append("Achievement: %s" % D.achievement_name(String(aid)))
	if notes.is_empty():
		var tip_idx: int = int(result_summary.get("score", 0)) % D.TIPS.size()
		U.para(self, "regular", P(30, note_y), String(D.TIPS[tip_idx]), 10, U.col("#cfe0e6"), 300, 13, HORIZONTAL_ALIGNMENT_LEFT, 3)
	else:
		for i in range(mini(notes.size(), 4)):
			U.text(self, "semibold", P(30, note_y + float(i) * 16.0), "•  " + String(notes[i]), 10, U.col("#ffe1a0") if String(notes[i]).begins_with("Delver") else U.col("#d7e4e8"))
	# satchel row
	U.text(self, "bold", P(20, 402), "RELICS CARRIED", 8, U.col(U.C_MUTED))
	var rel: Array = result_summary.get("relics", [])
	if rel.is_empty():
		U.text(self, "regular", P(126, 400), "None", 9, U.col("#7f97a4"))
	else:
		for i in range(mini(rel.size(), 9)):
			var rid := String(rel[i])
			var rd: Dictionary = D.relic(rid)
			U.relic_icon(self, P(50 + float(i) * 30, 426), 13.0, String(rd["icon"]), Color(String(rd["palette"])))
	_btn("result_again", R(18, 512, 324, 46), "DESCEND AGAIN", "primary", 13)
	U.draw_button(self, R(18, 512, 324, 46), "DESCEND AGAIN", "primary", false, 13)
	_btn("result_bench", R(18, 568, 156, 36), "LANTERN BENCH", "ghost", 10)
	U.draw_button(self, R(18, 568, 156, 36), "LANTERN BENCH", "ghost", false, 10)
	_btn("result_title", R(186, 568, 156, 36), "TITLE", "ghost", 10)
	U.draw_button(self, R(186, 568, 156, 36), "TITLE", "ghost", false, 10)


# ---------------------------------------------------------------------------
# Bench (charms)
# ---------------------------------------------------------------------------

func _draw_bench() -> void:
	U.header(self, stage_x, screen_oy + 16, "LANTERN BENCH", "Permanent Charms. Bought with Sparks. Kept across runs.", U.C_GOLD)
	var sparks := int(save.data.get("sparks", 0))
	U.pill(self, R(246, 16, 96, 26), U.col("#0c1c28", 0.95), U.col(U.C_GOLD, 0.5), 1)
	U.spark_icon(self, P(262, 29), 0.62, U.C_GOLD)
	U.text(self, "bold", P(274, 22), str(sparks), 11, U.C_GOLD)
	for i in range(D.CHARM_ORDER.size()):
		var cid := String(D.CHARM_ORDER[i])
		var c: Dictionary = D.charm(cid)
		var pc: Color = Color(String(c["palette"]))
		var rank: int = save.charm_level(cid)
		var max_rank: int = D.charm_max_rank(cid)
		var cost: int = save.charm_cost(cid)
		var y := 68.0 + float(i) * 76.0
		U.panel(self, R(18, y, 324, 68), U.col("#0b1a26", 0.96), 11, U.col(pc, 0.32 if rank > 0 else 0.18), 1)
		U.relic_icon(self, P(46, y + 34), 16.0, String(c["icon"]), pc)
		U.text(self, "bold", P(72, y + 8), String(c["name"]), 12, U.C_IVORY)
		U.para(self, "regular", P(72, y + 24), String(c["desc"]), 9, U.col("#b9ccd5"), 178, 11, HORIZONTAL_ALIGNMENT_LEFT, 2)
		for k in range(max_rank):
			var px := 72.0 + float(k) * 13.0
			U.diamond(self, P(px + 3, y + 55), 3.6, pc if k < rank else U.col("#2c4657"))
		var label := "MAXED" if cost < 0 else str(cost)
		var style := "ghost"
		if cost >= 0:
			style = "primary" if sparks >= cost else "ghost"
		var br := R(254, y + 17, 78, 34)
		U.draw_button(self, br, label, style, false, 10)
		_btn("charm:" + cid, br)
		_btn("charmrow:" + cid, R(18, y, 232, 68))
	var goal: String = save.next_charm_goal()
	U.text(self, "semibold", P(18, 536), goal, 9, U.col("#ffe1a0"), HORIZONTAL_ALIGNMENT_CENTER, 324)
	U.text(self, "regular", P(18, 552), "Charms apply to Wager runs. Daily runs stay bare.", 8, U.col("#7f97a4"), HORIZONTAL_ALIGNMENT_CENTER, 324)
	_btn("back_title", R(18, 578, 324, 36), "BACK", "ghost", 11)
	U.draw_button(self, R(18, 578, 324, 36), "BACK", "ghost", false, 11)


# ---------------------------------------------------------------------------
# Codex
# ---------------------------------------------------------------------------

func _draw_codex() -> void:
	U.header(self, stage_x, screen_oy + 16, "CODEX", "Everything the lantern remembers.", U.C_VIOLET)
	var tabs := [["relics", "RELICS"], ["delvers", "DELVERS"], ["records", "RECORDS"]]
	for i in range(tabs.size()):
		var tid := String(tabs[i][0])
		var rect := R(18.0 + float(i) * 108.0, 66, 104, 28)
		var sel: bool = codex_tab == tid
		U.draw_button(self, rect, String(tabs[i][1]), "violet" if sel else "ghost", false, 9)
		_btn("codex_tab:" + tid, rect)
	if codex_tab == "relics":
		var seen_list: Array = save.data.get("compendium", {}).get("relics", [])
		for i in range(D.RELIC_ORDER.size()):
			var rid := String(D.RELIC_ORDER[i])
			var r: Dictionary = D.relic(rid)
			var pc: Color = Color(String(r["palette"]))
			var seen: bool = seen_list.has(rid)
			var col_i: int = i % 2
			var row_i: int = i / 2
			var rect := R(18.0 + float(col_i) * 164.0, 104.0 + float(row_i) * 68.0, 156, 62)
			U.panel(self, rect, U.col("#0b1a26", 0.95), 10, U.col(pc, 0.32 if seen else 0.12), 1)
			U.relic_icon(self, P(rect.position.x - stage_x + 22, rect.position.y - screen_oy + 24), 13.0, String(r["icon"]), pc if seen else U.col("#556b78"))
			U.text(self, "bold", P(rect.position.x - stage_x + 42, rect.position.y - screen_oy + 8), String(r["name"]) if seen else "???", 9, U.C_IVORY if seen else U.col("#8096a2"))
			U.para(self, "regular", P(rect.position.x - stage_x + 42, rect.position.y - screen_oy + 21), String(r["desc"]) if seen else "Undiscovered. Take it from a reward.", 8, U.col("#b9ccd5") if seen else U.col("#6f8794"), 106, 10, HORIZONTAL_ALIGNMENT_LEFT, 3)
	elif codex_tab == "delvers":
		for i in range(D.DELVER_ORDER.size()):
			var gid := String(D.DELVER_ORDER[i])
			var d: Dictionary = D.delver(gid)
			var pc2: Color = Color(String(d["palette"]))
			var unlocked: bool = save.gambler_unlocked(gid)
			var y := 104.0 + float(i) * 150.0
			U.panel(self, R(18, y, 324, 140), U.col("#0b1a26", 0.95), 12, U.col(pc2, 0.35 if unlocked else 0.15), 1)
			U.delver_portrait(self, P(58, y + 58), 0.82, gid, not unlocked, _motion())
			U.text(self, "bold", P(104, y + 12), String(d["name"]) + "  ·  " + String(d["epithet"]), 12, U.C_IVORY if unlocked else U.col("#8fa3ae"))
			U.para(self, "regular", P(104, y + 30), String(d["trait"]), 9, U.col(pc2) if unlocked else U.col("#8096a2"), 226, 12, HORIZONTAL_ALIGNMENT_LEFT, 2)
			U.para(self, "regular", P(104, y + 58), String(d["desc"]), 9, U.col("#b9ccd5"), 226, 12, HORIZONTAL_ALIGNMENT_LEFT, 3)
			if unlocked:
				U.text(self, "semibold", P(104, y + 112), "UNLOCKED", 8, U.C_TEAL)
			else:
				U.text(self, "semibold", P(104, y + 112), "LOCKED  ·  " + save.unlock_requirement_text(gid), 8, U.C_CORAL)
	else:
		var t: Dictionary = save.data["totals"]
		var b: Dictionary = save.data["best"]
		var dstat: Dictionary = save.data["daily"]
		U.panel(self, R(18, 104, 324, 120), U.col("#0b1a26", 0.95), 12, U.col(U.C_VIOLET, 0.32), 1)
		var lines := [
			["Runs", str(int(t.get("runs", 0)))],
			["Victories", str(int(t.get("victories", 0)))],
			["Best Renown", str(int(b.get("score", 0)))],
			["Vaults cleared", str(int(t.get("vaults", 0)))],
			["Flawless vaults", str(int(t.get("flawless", 0)))],
			["Daily streak", str(int(dstat.get("streak", 0)))],
		]
		for i in range(lines.size()):
			var x := 32.0 + float(i % 2) * 152.0
			var y2 := 116.0 + float(i / 2) * 34.0
			U.text(self, "bold", P(x, y2), String(lines[i][0]).to_upper(), 8, U.col(U.C_MUTED))
			U.text(self, "bold", P(x + 82, y2 - 1), String(lines[i][1]), 12, U.C_IVORY)
		U.panel(self, R(18, 236, 324, 236), U.col("#0b1a26", 0.95), 12, U.col(U.C_VIOLET, 0.32), 1)
		U.text(self, "bold", P(32, 246), "ACHIEVEMENTS", 9, U.col(U.C_GOLD))
		for i in range(D.ACHIEVEMENTS.keys().size()):
			var aid := String(D.ACHIEVEMENTS.keys()[i])
			var ad: Dictionary = D.ACHIEVEMENTS[aid]
			var got: bool = bool(save.data["achievements"].get(aid, false))
			var y3 := 266.0 + float(i) * 48.0
			U.diamond(self, P(36, y3 + 11), 4.0, U.C_GOLD if got else U.col("#3a5364"))
			U.text(self, "bold", P(48, y3), String(ad["name"]), 11, U.C_IVORY if got else U.col("#8fa3ae"))
			U.text(self, "regular", P(48, y3 + 16), String(ad["desc"]), 9, U.col("#b9ccd5") if got else U.col("#718895"))
	_btn("back_title", R(18, 584, 324, 34), "BACK", "ghost", 11)
	U.draw_button(self, R(18, 584, 324, 34), "BACK", "ghost", false, 11)


# ---------------------------------------------------------------------------
# Daily
# ---------------------------------------------------------------------------

func _draw_daily() -> void:
	U.header(self, stage_x, screen_oy + 16, "DAILY DESCENT", "Same vaults for everyone. Charms off. One score a day.", U.C_TEAL)
	U.panel(self, R(18, 82, 324, 130), U.col("#0b1a26", 0.96), 12, U.col(U.C_TEAL, 0.4), 1, true)
	U.text(self, "bold", P(32, 92), daily_date, 12, U.C_TEAL)
	U.text(self, "regular", P(32, 110), "Today's descent is built from the date seed.", 9, U.col("#b9ccd5"))
	var st: Dictionary = daily_status
	var streak: int = int(st.get("streak", 0))
	var played: bool = bool(st.get("played_today", false))
	U.text(self, "bold", P(32, 138), "STREAK", 8, U.col(U.C_MUTED))
	U.text(self, "bold", P(32, 150), "%d day%s" % [streak, "" if streak == 1 else "s"], 20, U.C_GOLD)
	U.text(self, "bold", P(184, 138), "BEST DAILY", 8, U.col(U.C_MUTED))
	U.text(self, "bold", P(184, 154), str(int(save.data["daily"].get("best", 0))), 18, U.C_IVORY)
	if played:
		U.pill(self, R(32, 184, 128, 20), U.col(U.C_TEAL, 0.18), U.C_TEAL, 1)
		U.text(self, "bold", P(32, 188), "TODAY PLAYED", 8, U.C_TEAL, HORIZONTAL_ALIGNMENT_CENTER, 128)
	else:
		U.pill(self, R(32, 184, 128, 20), U.col("#ffc857", 0.14), U.col("#ffc857", 0.6), 1)
		U.text(self, "bold", P(32, 188), "NOT PLAYED YET", 8, U.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 128)
	U.panel(self, R(18, 226, 324, 150), U.col("#0a1823", 0.94), 10, U.col("#284b5f", 0.8), 1)
	U.text(self, "bold", P(32, 236), "DAILY RULES", 9, U.col(U.C_GOLD))
	var rules := [
		"All three Delvers play the same date-seeded vaults.",
		"Charms and relic unlocks are ignored; everyone starts bare.",
		"Score only counts Renown. Sparks are banked as usual.",
		"One streak day is banked the first time you finish a daily.",
	]
	for i in range(rules.size()):
		U.diamond(self, P(36, 262 + i * 26), 2.6, U.C_TEAL)
		U.text(self, "regular", P(46, 256 + i * 26), String(rules[i]), 9, U.col("#cfe0e6"))
	_btn("daily_start", R(18, 404, 324, 46), "START TODAY'S DESCENT", "teal", 12)
	U.draw_button(self, R(18, 404, 324, 46), "START TODAY'S DESCENT", "teal", false, 12)
	_btn("back_title", R(18, 466, 324, 38), "BACK", "ghost", 11)
	U.draw_button(self, R(18, 466, 324, 38), "BACK", "ghost", false, 11)


# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------

func _draw_help() -> void:
	U.header(self, stage_x, screen_oy + 16, "HOW TO PLAY", "Page %d of %d" % [help_page + 1, D.HELP_PAGES.size()], U.C_TEAL)
	var page: Dictionary = D.HELP_PAGES[clampi(help_page, 0, D.HELP_PAGES.size() - 1)]
	U.panel(self, R(18, 76, 324, 430), U.col("#0b1a26", 0.96), 14, U.col(U.C_TEAL, 0.4), 1, true)
	_draw_help_art(String(page["art"]), P(180, 160))
	U.text(self, "bold", P(34, 248), String(page["title"]), 19, U.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 292)
	var lines: Array = page["lines"]
	var yy := 286.0
	for line in lines:
		U.diamond(self, P(40, yy + 7), 3.0, U.C_TEAL)
		var used: float = U.para(self, "regular", P(52, yy), String(line), 11, U.col("#d7e4e8"), 266, 15, HORIZONTAL_ALIGNMENT_LEFT)
		yy += used + 12.0
	# page dots
	for i in range(D.HELP_PAGES.size()):
		U.diamond(self, P(180.0 + (float(i) - 1.5) * 16.0, 524), 4.2, U.C_GOLD if i == help_page else U.col("#3a5364"))
	_btn("help_prev", R(18, 566, 96, 38), "PREV", "ghost", 10)
	U.draw_button(self, R(18, 566, 96, 38), "PREV", "ghost", false, 10)
	_btn("help_next", R(246, 566, 96, 38), "NEXT", "teal", 10)
	U.draw_button(self, R(246, 566, 96, 38), "NEXT", "teal", false, 10)
	_btn("help_back", R(122, 566, 116, 38), "BACK", "ghost", 10)
	U.draw_button(self, R(122, 566, 116, 38), "BACK", "ghost", false, 10)


func _draw_help_art(kind: String, center: Vector2) -> void:
	U.glow(self, center, 92.0, U.C_GOLD, 0.16, 4)
	if kind == "dig":
		for r in range(2):
			for c in range(3):
				var rect := Rect2(center + Vector2(-66 + c * 45, -44 + r * 45), Vector2(40, 40))
				if r == 0 and c == 1:
					U.panel(self, rect, U.col("#0b1823"), 6, U.col("#2a5368"), 1)
					_tile_text(rect, "2", 18, U.C_BLUE)
				elif r == 1 and c == 0:
					U.panel(self, rect, U.col("#5a1620"), 6, U.C_CORAL, 1)
					_draw_gloom_icon(rect.get_center(), 11.0, U.C_CORAL)
				else:
					U.panel(self, rect, U.col("#1c3d50"), 6, U.col("#35647c"), 1)
					U.diamond(self, rect.get_center(), 4.0, U.col("#8fc7d8", 0.3))
	elif kind == "flag":
		var rect2 := Rect2(center + Vector2(-80, -30), Vector2(64, 64))
		U.panel(self, rect2, U.col("#341c26"), 8, U.C_CORAL, 1)
		_draw_pin(rect2.get_center(), 17.0, U.C_CORAL)
		U.text(self, "bold", center + Vector2(0, -8), "FLAG", 11, U.C_GOLD)
		U.text(self, "regular", center + Vector2(0, 8), "pin gloom", 10, U.col("#b9ccd5"))
	elif kind == "fair":
		U.sonar_icon(self, center + Vector2(-26, -4), 2.0, U.C_TEAL)
		U.relic_icon(self, center + Vector2(42, 0), 26.0, "compass", U.C_GOLD)
		U.text(self, "bold", center + Vector2(-84, 58), "NO GUESS  ·  ALWAYS SOLVABLE", 10, U.C_GOLD)
	else:
		for i in range(3):
			var x := center.x + (float(i) - 1.0) * 74.0
			U.panel(self, Rect2(Vector2(x - 28, center.y - 34), Vector2(56, 68)), U.col("#102a38" if i == 0 else ("#16283e" if i == 1 else "#221a38")), 8, U.col(String(D.act(i)["color"]), 0.7), 1)
			U.text(self, "bold", Vector2(x - 28, center.y - 24), String(D.act(i)["numeral"]), 14, Color(String(D.act(i)["color"])), HORIZONTAL_ALIGNMENT_CENTER, 56)
			for k in range(3):
				U.diamond(self, Vector2(x - 12 + k * 12, center.y + 20), 3.2, U.col(String(D.act(i)["color"]), 0.7 if k <= i else 0.25))


# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

func _draw_settings() -> void:
	U.header(self, stage_x, screen_oy + 16, "SETTINGS", "Audio, motion and readability. Saved on this device.", U.C_GOLD)
	var rows := [
		["music", "Music", "Ambient loops"],
		["sfx", "Sound Effects", "Digs, flags and Sonar"],
		["reduce_motion", "Reduce Motion", "Still backdrop and emblem"],
		["high_contrast", "High Contrast", "Deeper blacks, brighter ink"],
		["larger_text", "Larger Text", "Fixes small type"],
	]
	for i in range(rows.size()):
		var key := String(rows[i][0])
		var on: bool = save.get_setting(key, key == "music")
		var y := 70.0 + float(i) * 56.0
		U.panel(self, R(18, y, 324, 46), U.col("#0b1a26", 0.95), 10, U.col("#284b5f", 0.8), 1)
		U.text(self, "bold", P(32, y + 8), String(rows[i][1]), 12, U.C_IVORY)
		U.text(self, "regular", P(32, y + 25), String(rows[i][2]), 9, U.col(U.C_MUTED))
		var pill_rect := R(260, y + 11, 68, 24)
		U.pill(self, pill_rect, U.col(U.C_TEAL, 0.9) if on else U.col("#223b4c"), U.col(U.C_TEAL, 0.8) if on else U.col("#3e5c6e"), 1)
		U.text(self, "bold", P(260, y + 17), "ON" if on else "OFF", 9, U.col("#062226") if on else U.col("#b9ccd5"), HORIZONTAL_ALIGNMENT_CENTER, 68)
		_btn("settings_toggle:" + key, R(18, y, 324, 46))
	# reset
	var reset_label := "TAP AGAIN TO ERASE PROGRESS" if settings_reset_confirm else "RESET PROGRESS"
	var reset_rect := R(18, 372, 324, 44)
	U.draw_button(self, reset_rect, reset_label, "danger", false, 11)
	_btn("settings_reset", reset_rect)
	U.text(self, "regular", P(18, 426), "Erases Sparks, Charms, unlocks and records. Keeps these settings.", 8, U.col("#8aa4b1"), HORIZONTAL_ALIGNMENT_CENTER, 324)
	# about
	U.panel(self, R(18, 456, 324, 96), U.col("#0a1823", 0.94), 10, U.col("#284b5f", 0.8), 1)
	U.text(self, "bold", P(32, 466), "LANTERN DEPTHS  v%s" % D.VERSION, 10, U.C_GOLD)
	U.para(self, "regular", P(32, 484), "Premium offline puzzle roguelite. No ads, no in-app purchases, no accounts, no tracking. Every board is certified solvable without guessing.", 9, U.col("#b9ccd5"), 296, 12, HORIZONTAL_ALIGNMENT_LEFT, 4)
	_btn("back_title", R(18, 578, 324, 36), "BACK", "ghost", 11)
	U.draw_button(self, R(18, 578, 324, 36), "BACK", "ghost", false, 11)


func _draw_pause_modal() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), U.col("#02060a", 0.55))
	U.panel(self, R(40, 186, 280, 280), U.col("#0c1c28", 0.99), 14, U.col(U.C_GOLD, 0.65), 2, true)
	U.text(self, "bold", P(40, 202), "PAUSED", 18, U.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 280)
	U.text(self, "regular", P(40, 228), "The lantern waits. Relics and Vigil are kept.", 9, U.col("#b9ccd5"), HORIZONTAL_ALIGNMENT_CENTER, 280)
	var items := [
		["pause_resume", "RESUME", "primary", 272.0],
		["pause_help", "HOW TO PLAY", "ghost", 326.0],
		["pause_abandon", "ABANDON RUN", "danger", 380.0],
	]
	for it in items:
		var rect := R(66, float(it[3]), 228, 42)
		U.draw_button(self, rect, String(it[1]), String(it[2]), false, 11)
		_btn(String(it[0]), rect)
	U.text(self, "regular", P(40, 434), "Abandoning ends this descent with no score.", 8, U.col("#8aa4b1"), HORIZONTAL_ALIGNMENT_CENTER, 280)


# ---------------------------------------------------------------------------
# Input and flow
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_on_press(st.position)
			accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_press(mb.position)
			accept_event()


func _on_press(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_press_ms < 45:
		return
	_last_press_ms = now
	for i in range(buttons.size() - 1, -1, -1):
		var b: Dictionary = buttons[i]
		var rect: Rect2 = b["rect"]
		if rect.has_point(pos):
			_handle_button(String(b["id"]))
			return


func _dismiss_tutorial() -> void:
	if tutorial_active:
		tutorial_active = false
		if not bool(save.data.get("tutorial_done", false)):
			save.data["tutorial_done"] = true
			save.save()


func _handle_button(id: String) -> void:
	if pause_modal and not id.begins_with("pause_"):
		return
	if id.begins_with("delver:"):
		var gid := id.substr(7)
		if save.gambler_unlocked(gid):
			selected_gambler = gid
			save.data["last_gambler"] = gid
			save.save()
			audio.play("select")
		else:
			toast("%s  ·  %s" % [String(D.delver(gid)["name"]), save.unlock_requirement_text(gid)])
			audio.play("deny")
		return
	if id.begins_with("tile:"):
		_on_tile(int(id.substr(5)))
		return
	if id.begins_with("reward:"):
		var ri := int(id.substr(7))
		if engine != null and engine.phase == "reward" and engine.choose_reward(ri):
			_dismiss_tutorial()
			input_mode = "dig"
			audio.play("buy")
			reward_t = 0.0
			screen = "run"
			audio.set_track("run")
			if engine.step == D.STEPS_PER_ACT - 1:
				audio.play("boss")
			else:
				audio.play("select")
		return
	if id.begins_with("charm:"):
		var cid := id.substr(6)
		var cost := save.charm_cost(cid)
		if cost < 0:
			toast("That Charm is already mastered.")
			audio.play("deny")
		elif save.buy_charm(cid):
			audio.play("buy")
			toast("%s raised to rank %d." % [String(D.charm(cid)["name"]), save.charm_level(cid)])
		else:
			audio.play("deny")
			toast("Need %d more Sparks." % maxi(0, cost - int(save.data.get("sparks", 0))))
		return
	if id.begins_with("charmrow:"):
		var cid2 := id.substr(9)
		var c: Dictionary = D.charm(cid2)
		var rank: int = save.charm_level(cid2)
		toast("%s: %s (%d/%d)" % [String(c["name"]), String(c["desc"]), rank, D.charm_max_rank(cid2)])
		audio.play("click")
		return
	if id.begins_with("codex_tab:"):
		codex_tab = id.substr(10)
		audio.play("click")
		return
	if id.begins_with("settings_toggle:"):
		var key := id.substr(16)
		var cur := save.get_setting(key, key == "music")
		save.set_setting(key, not cur)
		save.save()
		if key == "music" or key == "sfx":
			_apply_audio()
		audio.play("select" if not cur else "click")
		return
	if id.begins_with("action:"):
		var act_id := id.substr(7)
		if act_id == "sonar":
			_on_sonar()
		elif act_id == "dig":
			input_mode = "dig"
			audio.play("click")
		elif act_id == "flag":
			input_mode = "flag"
			audio.play("click")
		return
	match id:
		"title_begin":
			mode = "wager"
			_goto("prepare")
		"title_daily":
			_goto("daily")
		"title_bench":
			_goto("bench")
		"title_codex":
			codex_tab = "relics"
			_goto("codex")
		"title_help":
			help_return = "title"
			help_page = 0
			_goto("help")
		"title_settings":
			settings_reset_confirm = false
			_goto("settings")
		"prepare_start":
			_start_run(selected_gambler, "wager")
		"tutorial_ok":
			_dismiss_tutorial()
			audio.play("click")
		"back_title", "result_title", "settings_back", "codex_back":
			audio.play("click")
			_goto("title")
		"result_bench":
			audio.play("click")
			_goto("bench")
		"result_again":
			if String(result_summary.get("mode", "wager")) == "daily":
				_start_run(selected_gambler, "daily")
			else:
				_start_run(selected_gambler, "wager")
		"pause_open":
			pause_modal = true
			audio.play("click")
		"pause_resume":
			pause_modal = false
			audio.play("click")
		"pause_help":
			pause_modal = false
			help_return = "run"
			help_page = 0
			_goto("help")
		"pause_abandon":
			pause_modal = false
			engine = null
			audio.play("deny")
			_goto("title")
		"daily_start":
			_start_run(selected_gambler, "daily")
		"help_next":
			help_page = (help_page + 1) % D.HELP_PAGES.size()
			audio.play("click")
		"help_prev":
			help_page = (help_page - 1 + D.HELP_PAGES.size()) % D.HELP_PAGES.size()
			audio.play("click")
		"help_back":
			audio.play("click")
			if help_return == "run":
				_goto("run")
			else:
				_goto("title")
		"settings_reset":
			if settings_reset_confirm:
				save.reset_progress()
				selected_gambler = "mira"
				settings_reset_confirm = false
				refresh_daily()
				_apply_audio()
				toast("Progress erased. Settings kept.")
				audio.play("deny")
			else:
				settings_reset_confirm = true
				settings_reset_t = 3.0
				audio.play("click")
		_:
			pass


func _goto(target: String) -> void:
	screen = target
	pause_modal = false
	if target == "title" or target == "daily":
		refresh_daily()
	if target == "run":
		audio.set_track("run")
	elif target != "help":
		audio.set_track("menu")
	queue_redraw()


func _start_run(gid: String, run_mode: String) -> void:
	mode = run_mode
	selected_gambler = gid if save.gambler_unlocked(gid) else "mira"
	engine = LanternEngine.new()
	var seed_value := debug_seed
	if seed_value == 0:
		if run_mode == "daily":
			seed_value = D.date_seed(daily_date)
		else:
			seed_value = 0
	var meta_levels: Dictionary = save.meta_dict() if run_mode != "daily" else {}
	engine.start_run(selected_gambler, run_mode, seed_value, meta_levels, daily_date if run_mode == "daily" else "")
	input_mode = "dig"
	tutorial_active = run_mode == "wager" and not bool(save.data.get("tutorial_done", false)) and not capture_mode
	pause_modal = false
	result_t = -1.0
	reward_t = -1.0
	screen = "run"
	audio.set_track("run")
	audio.play("boss" if engine.step == D.STEPS_PER_ACT - 1 else "select")
	queue_redraw()


func _on_tile(i: int) -> void:
	if engine == null or engine.phase != "play" or engine.finished:
		return
	_dismiss_tutorial()
	if input_mode == "flag":
		if engine.toggle_flag(i):
			audio.play("click", 1.1)
			if engine.phase == "reward":
				_after_vault_clear()
		return
	var r: Dictionary = engine.reveal(i)
	var action := String(r.get("action", "none"))
	if action == "safe":
		var opened: int = int(r.get("opened", 1))
		audio.play("select", 0.9 + minf(0.35, float(opened) * 0.02))
		if bool(r.get("cleared", false)):
			_after_vault_clear()
		else:
			_check_finished()
	elif action == "hit":
		var absorbed := String(r.get("absorbed", "none"))
		if absorbed == "candle":
			toast("Candle Stub absorbs the gloom hit.")
			audio.play("heal")
		elif absorbed == "ward":
			toast("Ward Polish absorbs the gloom hit.")
			audio.play("heal")
		else:
			toast("-1 Vigil.  %d remaining." % maxi(0, engine.hp))
			audio.play("hurt")
		_check_finished()
	else:
		audio.play("deny")


func _on_sonar() -> void:
	if engine == null or engine.phase != "play" or engine.finished:
		return
	if engine.sonar_left <= 0:
		toast("No Sonar charges left in this vault.")
		audio.play("deny")
		return
	if engine.use_sonar():
		_dismiss_tutorial()
		audio.play("pickup")
		var opened: int = int(engine.last_action.get("opened", 1))
		toast("Sonar opens %d safe tile%s." % [opened, "" if opened == 1 else "s"])
		if bool(engine.last_action.get("cleared", false)) or engine.phase == "reward":
			_after_vault_clear()
		else:
			_check_finished()


func _check_finished() -> void:
	if engine != null and engine.finished:
		_finish_current_run()


func _after_vault_clear() -> void:
	if engine == null:
		return
	if engine.finished:
		_finish_current_run()
	elif engine.phase == "reward":
		reward_t = 0.0
		screen = "reward"
		audio.play("chest")
		input_mode = "dig"
		queue_redraw()


func _finish_current_run() -> void:
	if engine == null:
		return
	result_summary = engine.summary()
	var prev_best: int = int(save.data["best"].get("score", 0))
	result_new_best = int(result_summary.get("score", 0)) > prev_best
	result_new = save.apply_summary(result_summary)
	result_t = 0.0
	debug_seed = 0
	tutorial_active = false
	screen = "result"
	audio.set_track("end")
	audio.play("victory" if bool(result_summary.get("victory", false)) else "defeat")
	refresh_daily()
	queue_redraw()