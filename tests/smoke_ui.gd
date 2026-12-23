extends SceneTree
## End-to-end UI flow smoke test for Lantern Depths.
## Run under xvfb at 360x640: xvfb-run -a godot --path . --resolution 360x640 --script tests/smoke_ui.gd

const D = preload("res://scripts/data.gd")

var main: Control
var checks := 0
var fails := 0
var save_path := "/tmp/lantern_smoke_save.json"


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


func _has_button(id: String) -> bool:
	for b in main.buttons:
		if String(b["id"]) == id:
			return true
	return false


func _press(id: String) -> void:
	_check(_has_button(id), "button present: " + id)
	main._handle_button(id)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var scene: PackedScene = load("res://scenes/LanternDepths.tscn")
	main = scene.instantiate()
	main.save_path_override = save_path
	main.capture_mode = true
	root.add_child(main)
	await _frames(4)
	_check(main.screen == "title", "boots to title")
	_check(main.save != null and main.audio != null, "save and audio wired")
	main.queue_redraw()
	await _frames(2)
	for bid in ["title_begin", "title_daily", "title_bench", "title_codex", "title_help", "title_settings"]:
		_check(_has_button(bid), "title button " + bid)

	# Prepare screen and locked delver handling
	_press("title_begin")
	await _frames(2)
	_check(main.screen == "prepare", "title_begin -> prepare")
	for bid in ["delver:mira", "delver:bram", "delver:ysolde", "prepare_start", "back_title"]:
		_check(_has_button(bid), "prepare button " + bid)
	_press("delver:ysolde")
	_check(main.selected_gambler == "mira" and main.toast_t > 0.0, "locked Ysolde stays on Mira with toast")
	_press("delver:bram")
	_check(main.selected_gambler == "mira", "locked Bram stays on Mira")
	main.debug_seed = 7200
	_press("prepare_start")
	await _frames(2)
	_check(main.screen == "run" and main.engine != null, "prepare_start -> run")
	_check(main.engine.max_hp == 3 and main.engine.hp == 3, "fresh run starts with 3 Vigil")
	_check(main.tutorial_active, "first wager run shows tutorial")
	for bid in ["action:sonar", "action:dig", "action:flag", "pause_open", "tile:0", "tutorial_ok"]:
		_check(_has_button(bid), "run button " + bid)
	_press("tutorial_ok")
	_check(not main.tutorial_active and bool(main.save.data["tutorial_done"]), "tutorial_ok completes tutorial")

	# Flag mode real tap on a hidden gloom
	var e = main.engine
	_press("action:flag")
	_check(main.input_mode == "flag", "action:flag sets flag mode")
	var mine_i := -1
	for i in range(e.grid_cells):
		if e.mines[i] and not e.revealed[i] and not e.flagged[i]:
			mine_i = i
			break
	_press("tile:%d" % mine_i)
	_check(bool(e.flagged[mine_i]) and e.gloom_left == e.vault_mines - 1, "flag tap pins gloom and lowers counter")
	_press("tile:%d" % mine_i)
	_check(not bool(e.flagged[mine_i]) and e.gloom_left == e.vault_mines, "second flag tap unpins gloom")
	_press("action:dig")
	_check(main.input_mode == "dig", "action:dig restores dig mode")

	# Spend one Sonar through the real button
	var sonars0: int = e.sonars_used
	_press("action:sonar")
	await _frames(1)
	_check(e.sonars_used == sonars0 + 1 or main.screen == "reward", "sonar button spends a charge")
	if main.screen == "run" and e.phase == "reward":
		main._after_vault_clear()
		await _frames(2)

	# Drive the rest of the run through real tile / reward buttons.
	var saw_reward := false
	var saw_result := false
	var guard := 0
	while not saw_result and guard < 2500:
		guard += 1
		if main.screen == "reward":
			saw_reward = true
			_check(_has_button("reward:0") and _has_button("reward:1") and _has_button("reward:2"), "reward buttons exist")
			var before: int = e.relics.size()
			_press("reward:%d" % e.auto_choose_reward())
			await _frames(2)
			_check(main.screen == "run" and e.relics.size() == before + 1, "reward claimed and next vault opens")
			continue
		if main.screen == "result":
			saw_result = true
			break
		if e.finished:
			break
		var mv: Dictionary = e.deduce_step()
		match String(mv["type"]):
			"reveal":
				var idx: int = int(mv["index"])
				if not _has_button("tile:%d" % idx):
					main.queue_redraw()
					await _frames(1)
				_press("tile:%d" % idx)
			"flag":
				if main.input_mode != "flag":
					if not _has_button("action:flag"):
						main.queue_redraw()
						await _frames(1)
					_press("action:flag")
				var idx2: int = int(mv["index"])
				if not _has_button("tile:%d" % idx2):
					main.queue_redraw()
					await _frames(1)
				_press("tile:%d" % idx2)
				if main.input_mode == "flag" and main.screen == "run":
					if not _has_button("action:dig"):
						main.queue_redraw()
						await _frames(1)
					_press("action:dig")
			_:
				if e.sonar_left > 0:
					if not _has_button("action:sonar"):
						main.queue_redraw()
						await _frames(1)
					_press("action:sonar")
				else:
					_check(false, "solver stalled without sonar")
					break
		await _frames(1)
	_check(saw_reward, "run passes through reward screens")
	_check(saw_result and main.screen == "result", "run finishes to result screen")
	_check(main.result_summary.get("victory", false), "fresh Mira seed 7200 wins via UI")
	_check(main.engine.vaults_cleared == 9 and main.engine.hits_taken == 0, "UI run clears nine vaults flawlessly")
	main.queue_redraw()
	await _frames(2)
	for bid in ["result_again", "result_bench", "result_title"]:
		_check(_has_button(bid), "result button " + bid)

	# Bench: buy a charm and reject an unaffordable one
	_press("result_bench")
	await _frames(2)
	_check(main.screen == "bench", "result_bench -> bench")
	for bid in ["charm:wax", "charm:wick", "back_title"]:
		_check(_has_button(bid), "bench button " + bid)
	main.save.data["sparks"] = 500
	_press("charm:wick")
	_check(main.save.charm_level("wick") == 1 and int(main.save.data["sparks"]) == 140, "bench purchase spends Sparks and raises rank")
	_press("charm:wax")
	_check(main.save.charm_level("wax") == 0 and int(main.save.data["sparks"]) == 140, "unaffordable charm is rejected")
	_press("back_title")
	await _frames(2)
	_check(main.screen == "title", "bench back -> title")

	# Codex tabs
	_press("title_codex")
	await _frames(2)
	for bid in ["codex_tab:relics", "codex_tab:delvers", "codex_tab:records", "back_title"]:
		_check(_has_button(bid), "codex button " + bid)
	_press("codex_tab:delvers")
	_check(main.codex_tab == "delvers", "codex tab switch")
	_press("codex_tab:records")
	_check(main.codex_tab == "records", "codex records tab")
	_press("codex_tab:relics")
	_press("back_title")
	await _frames(2)

	# Daily screen and bare daily run
	_press("title_daily")
	await _frames(2)
	_check(main.screen == "daily" and main.daily_date != "", "title_daily -> daily")
	_press("daily_start")
	await _frames(2)
	_check(main.screen == "run" and main.engine.mode == "daily", "daily_start launches daily run")
	_check(main.engine.max_hp == 3 and main.engine.meta.is_empty(), "daily ignores charm levels")
	_press("pause_open")
	await _frames(2)
	_check(main.pause_modal, "pause_open shows modal")
	for bid in ["pause_resume", "pause_help", "pause_abandon"]:
		_check(_has_button(bid), "pause button " + bid)
	_press("pause_resume")
	_check(not main.pause_modal and main.screen == "run", "pause_resume closes modal")
	_press("pause_open")
	await _frames(2)
	_press("pause_help")
	await _frames(2)
	_check(main.screen == "help" and not main.pause_modal, "pause_help opens help")
	_press("help_back")
	await _frames(2)
	_check(main.screen == "run" and main.engine != null, "help_back returns to run")
	_press("pause_open")
	await _frames(2)
	_press("pause_abandon")
	await _frames(2)
	_check(main.screen == "title" and main.engine == null, "pause_abandon returns to title")

	# Help pages
	_press("title_help")
	await _frames(2)
	for bid in ["help_prev", "help_next", "help_back"]:
		_check(_has_button(bid), "help button " + bid)
	_press("help_next")
	_check(main.help_page == 1, "help_next advances page")
	_press("help_prev")
	_check(main.help_page == 0, "help_prev returns page")
	_press("help_back")
	await _frames(2)

	# Settings toggles and reset flow
	_press("title_settings")
	await _frames(2)
	for bid in ["settings_toggle:music", "settings_toggle:sfx", "settings_toggle:reduce_motion", "settings_toggle:high_contrast", "settings_toggle:larger_text", "settings_reset", "back_title"]:
		_check(_has_button(bid), "settings button " + bid)
	_press("settings_toggle:high_contrast")
	_check(main.save.get_setting("high_contrast", false), "high contrast toggle persists")
	_press("settings_toggle:larger_text")
	_check(main.save.get_setting("larger_text", false), "larger text toggle persists")
	_press("settings_toggle:music")
	_check(not main.save.get_setting("music", true), "music toggle persists")
	_press("settings_reset")
	_check(main.settings_reset_confirm and main.save.charm_level("wick") == 1, "first reset tap arms confirmation")
	_press("settings_reset")
	_check(main.save.charm_level("wick") == 0 and main.save.get_setting("high_contrast", false), "second reset tap erases progress but keeps settings")
	_press("back_title")
	await _frames(2)

	# Result again path
	main.save.data["charms"] = {}
	main.debug_seed = 7201
	_press("title_begin")
	await _frames(2)
	_press("prepare_start")
	await _frames(2)
	main._dismiss_tutorial()
	e = main.engine
	e.auto_solve_vault()
	if e.phase == "reward":
		# Keep solving directly through engine to reach result quickly, then sync UI.
		while not e.finished:
			if e.phase == "play":
				e.auto_solve_vault()
			elif e.phase == "reward":
				e.choose_reward(e.auto_choose_reward())
		main._finish_current_run()
		await _frames(2)
		_check(main.screen == "result", "fast-forward run reaches result")
		_press("result_again")
		await _frames(2)
		_check(main.screen == "run" and main.engine != null and not main.engine.finished, "result_again starts a new run")
		_press("pause_open")
		await _frames(2)
		_press("pause_abandon")
		await _frames(2)
		_check(main.screen == "title", "abandon after result_again returns to title")

	print("SMOKE checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)