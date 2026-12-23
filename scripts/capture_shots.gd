extends SceneTree
## Deterministic screenshot driver for Lantern Depths.
## Run under xvfb at 360x640: LANTERN_SHOT_DIR=... godot --path . --resolution 360x640 --script scripts/capture_shots.gd -- --capture

const D = preload("res://scripts/data.gd")
const E = preload("res://scripts/engine.gd")

var main: Control
var out_dir := ""
var shot_count := 0
var pose_checks := 0
var pose_fails := 0
var image_fails := 0
var save_path := "/tmp/lantern_capture_save.json"
const FULL := {"wax": 1, "wick": 4, "survey": 3, "echo": 2, "ward": 1, "purse": 3}


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _pose_check(cond: bool, label: String) -> void:
	pose_checks += 1
	if not cond:
		pose_fails += 1
		print("POSE_FAIL: ", label)


func _image_stats(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var seen: Dictionary = {}
	var sum := 0.0
	var sum2 := 0.0
	var n := 0
	for y in range(0, h, 8):
		for x in range(0, w, 8):
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum += l
			sum2 += l * l
			n += 1
			seen["%d_%d_%d" % [int(c.r * 12.0), int(c.g * 12.0), int(c.b * 12.0)]] = true
	var mean: float = sum / float(maxi(1, n))
	var variance: float = maxf(0.0, sum2 / float(maxi(1, n)) - mean * mean)
	return {"mean": mean, "stdev": sqrt(variance), "colors": seen.size()}


func _shot(filename: String) -> void:
	if filename != "05_run_sonar.png":
		main.toast_t = 0.0
		main.queue_redraw()
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_root().get_texture().get_image()
	if img.get_width() != 360 or img.get_height() != 640:
		image_fails += 1
		print("IMAGE_FAIL %s wrong size %dx%d" % [filename, img.get_width(), img.get_height()])
	var st: Dictionary = _image_stats(img)
	if float(st["stdev"]) < 0.025 or int(st["colors"]) < 24 or float(st["mean"]) < 0.02 or float(st["mean"]) > 0.85:
		image_fails += 1
		print("IMAGE_FAIL %s looks blank/flat: %s" % [filename, str(st)])
	var path: String = out_dir.path_join(filename)
	var err: int = img.save_png(path)
	if err != OK:
		push_error("failed to save " + path)
	else:
		shot_count += 1
		print("shot ", filename, " ", img.get_width(), "x", img.get_height(), " colors=", int(st["colors"]))


func _seed_fixture() -> void:
	var sv = main.save
	sv.data["sparks"] = 640
	sv.data["charms"] = {"wax": 1, "wick": 2, "survey": 1, "echo": 1, "ward": 0, "purse": 1}
	sv.data["unlocked_gamblers"] = ["mira", "ysolde"]
	sv.data["achievements"] = {"first_light": true, "quiet_hands": true, "vaultbreaker": false, "relic_keeper": false}
	sv.data["best"] = {"score": 1480, "act_reached": 2, "victories": 0, "vaults": 6}
	sv.data["best_by_gambler"] = {
		"mira": {"score": 1480, "victory": false},
		"bram": {"score": 0, "victory": false},
		"ysolde": {"score": 980, "victory": false},
	}
	sv.data["daily"] = {"last_date": main.daily_yesterday, "streak": 4, "best": 1640, "best_date": main.daily_yesterday, "plays": 9}
	sv.data["totals"] = {"runs": 14, "victories": 0, "vaults": 61, "flawless": 27, "hits": 11}
	sv.data["tutorial_done"] = true
	sv.data["settings"] = {"music": true, "sfx": true, "reduce_motion": false, "high_contrast": false, "larger_text": false}
	sv.data["compendium"] = {"relics": ["brass_compass", "echo_reed", "thread_spool", "warden_nail", "gilded_pick", "candle_stub", "tide_bell"]}
	sv.save()
	main.refresh_daily()


func _start(gid: String, seed_v: int, meta: Dictionary, mode: String = "wager") -> void:
	main.save.data["charms"] = meta.duplicate(true)
	main.debug_seed = seed_v
	main._start_run(gid, mode)
	main.tutorial_active = false
	main.input_mode = "dig"
	main.screen = "run"


func _partial(e, steps: int) -> void:
	for i in range(steps):
		if e.phase != "play" or e.finished:
			return
		var before: int = e.safe_revealed_total
		e.deduce_step()
		if e.phase != "play":
			return
		if e.safe_revealed_total == before and e._flag_count() == 0:
			return


func _advance_to(act_t: int, step_t: int, max_vaults: int = 30) -> bool:
	var e = main.engine
	var guard := 0
	while not e.finished and guard < max_vaults:
		guard += 1
		if e.act == act_t and e.step == step_t and e.phase == "play":
			return true
		if e.phase == "play":
			e.auto_solve_vault()
		elif e.phase == "reward":
			e.choose_reward(e.auto_choose_reward())
	return false


func _pose_run(gid: String, seed_v: int, meta: Dictionary, act_t: int, step_t: int, steps: int) -> bool:
	for attempt in range(8):
		_start(gid, seed_v + attempt * 17, meta)
		if not _advance_to(act_t, step_t, 24):
			continue
		var e = main.engine
		_partial(e, steps)
		if e.phase == "play" and not e.finished and e.revealed.count(true) < e.grid_cells - e.vault_mines:
			main.screen = "run"
			main.queue_redraw()
			return true
	return false


func _run() -> void:
	out_dir = OS.get_environment("LANTERN_SHOT_DIR")
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var scene: PackedScene = load("res://scenes/LanternDepths.tscn")
	main = scene.instantiate()
	main.save_path_override = save_path
	root.add_child(main)
	await _frames(4)
	_seed_fixture()

	main.selected_gambler = "mira"
	main._goto("title")
	await _shot("01_title.png")

	main.selected_gambler = "mira"
	main._goto("prepare")
	await _shot("02_prepare.png")

	# 03 Early vault
	var ok3 := _pose_run("mira", 7200, {}, 0, 0, 3)
	_pose_check(ok3 and main.engine != null and main.engine.grid_n == 7, "03 Act I 7x7 vault with partial progress")
	_pose_check(main.engine.revealed.count(true) >= 5 and main.engine.phase == "play", "03 board shows revealed numbers and covered stone")
	await _shot("03_run_first_vault.png")

	# 04 Flag mode with pins on real gloom
	var ok4 := _pose_run("mira", 7204, {}, 0, 0, 4)
	var e4 = main.engine
	if ok4:
		var pinned := 0
		for i in range(e4.grid_cells):
			if e4.mines[i] and not e4.revealed[i] and not e4.flagged[i]:
				e4.toggle_flag(i)
				pinned += 1
				if pinned >= 2:
					break
		_partial(e4, 3)
		if e4.phase != "play":
			ok4 = false
		main.input_mode = "flag"
		main.screen = "run"
	_pose_check(ok4 and main.engine.flagged.count(true) >= 2 and main.input_mode == "flag" and main.engine.phase == "play", "04 flag mode with pinned gloom")
	await _shot("04_run_flag_mode.png")

	# 05 Sonar reveal
	var ok5 := false
	for attempt in range(12):
		_start("mira", 7210 + attempt * 13, FULL)
		var e5 = main.engine
		_partial(e5, 2)
		if e5.phase != "play" or e5.sonar_left <= 0:
			continue
		var before_sonar: int = e5.sonars_used
		main._on_sonar()
		if e5.sonars_used == before_sonar + 1 and e5.phase == "play" and not e5.finished and e5.sonar_left >= 0:
			ok5 = true
			break
	_pose_check(ok5 and main.engine.sonars_used >= 1 and String(main.toast_text).begins_with("Sonar opens"), "05 sonar spent and safe tiles opened")
	await _shot("05_run_sonar.png")

	# 06 Act II (Bram unlocked for shot)
	main.save.data["unlocked_gamblers"] = ["mira", "bram", "ysolde"]
	var ok6 := _pose_run("bram", 7230, FULL, 1, 0, 10)
	_pose_check(ok6 and main.engine.act == 1 and main.engine.grid_n == 8 and main.engine.gambler_id == "bram" and main.engine.sonar_left >= 2, "06 Act II 8x8 vault with Bram and sonar charges")
	await _shot("06_run_act2.png")

	# 07 Act III
	main.save.data["best"]["victories"] = 1
	var ok7 := _pose_run("ysolde", 7240, FULL, 2, 1, 10)
	_pose_check(ok7 and main.engine.act == 2 and main.engine.grid_n == 8 and main.engine.gambler_id == "ysolde", "07 Act III 8x8 vault with Ysolde")
	await _shot("07_run_act3.png")

	# 08 Reward screen
	var ok8 := false
	for attempt in range(10):
		_start("mira", 7260 + attempt * 11, {"wax": 1, "wick": 2, "survey": 1, "echo": 1, "ward": 1, "purse": 1})
		var e8 = main.engine
		e8.auto_solve_vault()
		if e8.phase == "reward":
			main.reward_t = 0.0
			main.screen = "reward"
			main._goto("reward")
			main.reward_t = 0.0
			ok8 = true
			break
	_pose_check(ok8 and main.screen == "reward" and main.engine.rewards.size() == 3, "08 reward screen with three relic offers")
	await _shot("08_reward.png")

	# 09 Run with satchel mid-Act II
	var ok9 := false
	for attempt in range(8):
		_start("mira", 7280 + attempt * 19, FULL)
		if not _advance_to(1, 1, 24):
			continue
		var e9 = main.engine
		_partial(e9, 8)
		if e9.phase == "play" and not e9.finished and e9.relics.size() >= 3:
			main.screen = "run"
			ok9 = true
			break
	_pose_check(ok9 and main.engine.relics.size() >= 3 and main.engine.act == 1, "09 mid-run with satchel relics and extra HUD floors")
	await _shot("09_run_satchel.png")

	# 10 Victory result
	var ev = E.new()
	var sum_v: Dictionary = ev.auto_run("mira", 7300, FULL, 0.0)
	main.engine = ev
	main._finish_current_run()
	_pose_check(bool(sum_v["victory"]) and main.screen == "result" and main.result_new_best, "10 victory result with new best")
	_pose_check(not main.result_new.get("achievements", []).is_empty(), "10 victory result lists new achievements")
	await _shot("10_result_victory.png")

	# 11 Defeat result
	var ok11 := false
	for attempt in range(60):
		var ed = E.new()
		var sum_d: Dictionary = ed.auto_run("bram", 7320 + attempt * 23, {}, 0.22)
		if not bool(sum_d["victory"]) and int(sum_d["vaults_cleared"]) >= 1:
			main.engine = ed
			main._finish_current_run()
			ok11 = true
			break
	_pose_check(ok11 and main.screen == "result" and not bool(main.result_summary.get("victory", true)), "11 defeat result with partial progress")
	await _shot("11_result_defeat.png")

	# 12 Bench
	main.save.data["sparks"] = 640
	main.save.data["charms"] = {"wax": 1, "wick": 2, "survey": 1, "echo": 1, "ward": 0, "purse": 1}
	main.save.save()
	main._goto("bench")
	await _shot("12_bench.png")

	# 13-15 Codex
	main.codex_tab = "relics"
	main._goto("codex")
	await _shot("13_codex_relics.png")
	main.codex_tab = "delvers"
	main._goto("codex")
	await _shot("14_codex_delvers.png")
	main.save.data["achievements"] = {"first_light": true, "quiet_hands": true, "vaultbreaker": false, "relic_keeper": true}
	main.save.data["best"] = {"score": 2480, "act_reached": 3, "victories": 1, "vaults": 12}
	main.save.data["totals"] = {"runs": 21, "victories": 1, "vaults": 92, "flawless": 41, "hits": 17}
	main.codex_tab = "records"
	main._goto("codex")
	await _shot("15_codex_records.png")

	# 16 Daily
	main._goto("daily")
	await _shot("16_daily.png")

	# 17-20 Help pages
	main.help_return = "title"
	for hp in range(4):
		main.help_page = hp
		main._goto("help")
		_pose_check(main.help_page == hp, "help page %d pose" % hp)
		await _shot("%02d_help_%s.png" % [17 + hp, ["dig", "flag", "fair", "acts"][hp]])

	# 21 Settings
	main._goto("settings")
	await _shot("21_settings.png")

	# 22 Pause modal
	_pose_run("mira", 7200, {}, 0, 0, 3)
	main.pause_modal = true
	main.queue_redraw()
	_pose_check(main.pause_modal and main.engine != null, "22 pause modal over a live vault")
	await _shot("22_pause.png")

	# 23 Tutorial overlay
	main.pause_modal = false
	main.save.data["tutorial_done"] = false
	_start("mira", 7202, {})
	main.tutorial_active = true
	main.queue_redraw()
	_pose_check(main.tutorial_active and not bool(main.save.data.get("tutorial_done", true)), "23 tutorial overlay shown on first run")
	await _shot("23_tutorial.png")

	print("POSE_CHECKS checks=%d fails=%d" % [pose_checks, pose_fails])
	print("IMAGE_FAILS=%d" % image_fails)
	print("CAPTURE_DONE shots=", shot_count)
	quit(1 if pose_fails > 0 or image_fails > 0 else 0)