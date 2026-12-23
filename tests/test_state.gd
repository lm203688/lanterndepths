extends SceneTree
## Save, progression and economy tests for Lantern Depths.

const D = preload("res://scripts/data.gd")
const S = preload("res://scripts/save.gd")
const E = preload("res://scripts/engine.gd")

var checks := 0
var fails := 0
const PATH := "/tmp/lantern_state_test.json"


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _fresh() -> LanternSave:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	var sv = S.new(PATH)
	sv.load_save()
	return sv


func _initialize() -> void:
	_test_defaults_and_roundtrip()
	_test_charms()
	_test_unlocks()
	_test_daily()
	_test_summary()
	_test_reset()
	print("STATE checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _test_defaults_and_roundtrip() -> void:
	var sv = _fresh()
	_check(int(sv.data["sparks"]) == 0 and typeof(sv.data["sparks"]) == TYPE_INT, "fresh sparks int 0")
	_check(sv.gambler_unlocked("mira") and not sv.gambler_unlocked("bram") and not sv.gambler_unlocked("ysolde"), "only Mira unlocked at start")
	sv.data["sparks"] = 321
	sv.data["charms"]["wick"] = 2
	sv.data["totals"]["runs"] = 7
	sv.data["best"]["score"] = 1777
	sv.data["settings"]["larger_text"] = true
	sv.save()
	# Reload raw JSON: every number becomes float until normalization.
	var raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_check(typeof(raw["sparks"]) == TYPE_FLOAT, "raw json stores numbers as float")
	var sv2 = S.new(PATH)
	sv2.load_save()
	_check(typeof(sv2.data["sparks"]) == TYPE_INT and int(sv2.data["sparks"]) == 321, "sparks normalized to int after load")
	_check(sv2.charm_level("wick") == 2, "charm level survives roundtrip")
	_check(int(sv2.data["totals"]["runs"]) == 7 and typeof(sv2.data["totals"]["runs"]) == TYPE_INT, "nested int normalized")
	_check(int(sv2.data["best"]["score"]) == 1777, "best score survives roundtrip")
	_check(sv2.get_setting("larger_text", false), "settings survive roundtrip")
	# Corrupt and missing files fall back to defaults safely.
	FileAccess.open(PATH, FileAccess.WRITE).store_string("{broken")
	var sv3 = S.new(PATH)
	sv3.load_save()
	_check(int(sv3.data["sparks"]) == 0 and sv3.charm_level("wick") == 0, "corrupt save falls back to defaults")
	var sv4 = S.new("/tmp/lantern_missing_file_xyz.json")
	sv4.load_save()
	_check(int(sv4.data["sparks"]) == 0, "missing save uses defaults")
	# String fields keep working when booleans inside settings are type-checked.
	sv2.data["settings"]["music"] = false
	sv2.save()
	var sv5 = S.new(PATH)
	sv5.load_save()
	_check(not sv5.get_setting("music", true), "false bool survives normalization")


func _test_charms() -> void:
	var sv = _fresh()
	var total := 0
	for cid in D.CHARM_ORDER:
		var c: Dictionary = D.charm(cid)
		total += int(c["costs"][0])
		_check(sv.charm_cost(cid) == int(c["costs"][0]), "initial cost " + cid)
		_check(sv.charm_level(cid) == 0, "initial rank zero " + cid)
	sv.data["sparks"] = 10
	_check(not sv.buy_charm("wax"), "cannot buy without enough Sparks")
	sv.data["sparks"] = 10000
	for cid in D.CHARM_ORDER:
		_check(sv.buy_charm(cid), "can buy first rank " + cid)
		_check(sv.charm_level(cid) == 1, "rank increments " + cid)
	while sv.buy_charm("wax"):
		pass
	_check(sv.charm_level("wax") == 1, "wax has one rank only")
	_check(sv.charm_cost("wax") == -1 and not sv.buy_charm("wax"), "maxed charm refuses purchase")
	_check(sv.charm_cost("wick") == 1080, "wick second rank cost")
	_check(int(sv.data["sparks"]) < 10000, "Sparks spent on charms")
	var meta: Dictionary = sv.meta_dict()
	_check(meta.size() == 6 and int(meta["wick"]) == 1, "meta dict exposes ranks")
	# Buy out everything and check total sink.
	sv.data["sparks"] = 99999
	for cid in D.CHARM_ORDER:
		for k in range(10):
			sv.buy_charm(cid)
	_check(sv.charm_level("wick") == 4 and sv.charm_level("echo") == 2 and sv.charm_level("ward") == 1, "all charms reach their caps")
	_check(sv.next_charm_goal().contains("mastered"), "goal line when everything is mastered")
	var sv_goal = _fresh()
	_check(sv_goal.next_charm_goal().contains("Sparks to"), "goal line names the cheapest next charm")


func _test_unlocks() -> void:
	var sv = _fresh()
	_check(sv.unlock_requirement_text("bram") == "Reach Act II", "Bram unlock text")
	_check(sv.unlock_requirement_text("ysolde") == "Win a run", "Ysolde unlock text")
	_check(sv.unlock_requirement_text("mira") == "", "Mira has no lock")
	var newly: Dictionary = sv.apply_summary({"victory": false, "sparks": 50, "vaults_cleared": 4, "score": 400, "act_reached": 2, "gambler": "mira", "relics": ["echo_reed"]})
	_check(sv.gambler_unlocked("bram") and not sv.gambler_unlocked("ysolde"), "reaching Act II unlocks Bram")
	_check(newly["gamblers"].has("bram"), "newly reports Bram unlock")
	_check(sv.data["unlocked_gamblers"].has("bram"), "unlocked list stores Bram")
	_check(newly["achievements"].has("first_light"), "first cleared vault grants First Light")
	_check(sv.data["compendium"]["relics"].has("echo_reed"), "compendium records relic")
	var newly2: Dictionary = sv.apply_summary({"victory": true, "sparks": 120, "vaults_cleared": 9, "score": 1800, "act_reached": 3, "gambler": "bram", "relics": ["echo_reed", "warden_nail", "tide_bell", "gilded_pick", "brass_compass"], "quiet_hands": true})
	_check(sv.gambler_unlocked("ysolde") and newly2["gamblers"].has("ysolde"), "winning unlocks Ysolde")
	_check(newly2["achievements"].has("vaultbreaker") and newly2["achievements"].has("relic_keeper") and newly2["achievements"].has("quiet_hands"), "victory grants achievements")
	_check(int(sv.data["best"]["victories"]) == 1 and int(sv.data["best"]["score"]) == 1800, "best stats update")
	_check(bool(sv.data["best_by_gambler"]["bram"]["victory"]), "best-by-delver updates")
	_check(int(sv.data["sparks"]) == 170, "Sparks banked")
	var newly3: Dictionary = sv.apply_summary({"victory": false, "sparks": 10, "vaults_cleared": 0, "score": 10, "act_reached": 1, "gambler": "mira", "relics": []})
	_check(newly3["achievements"].is_empty(), "achievements are not granted twice")


func _test_daily() -> void:
	var sv = _fresh()
	_check(not sv.daily_status("2026-12-23", "2026-12-22")["played_today"], "daily starts unplayed")
	sv.apply_summary({"mode": "daily", "date": "2026-12-23", "score": 900, "sparks": 60, "victory": false, "vaults_cleared": 5, "act_reached": 2, "gambler": "mira", "relics": []})
	var st: Dictionary = sv.daily_status("2026-12-23", "2026-12-22")
	_check(bool(st["played_today"]) and int(st["streak"]) == 1 and int(st["best"]) == 900, "first daily banks result")
	sv.apply_summary({"mode": "daily", "date": "2026-12-23", "score": 800, "sparks": 40, "victory": false, "vaults_cleared": 4, "act_reached": 2, "gambler": "mira", "relics": []})
	st = sv.daily_status("2026-12-23", "2026-12-22")
	_check(int(st["streak"]) == 1 and int(st["best"]) == 900 and int(st["plays"]) == 2, "same-day replay does not extend streak")
	sv.apply_summary({"mode": "daily", "date": "2026-12-24", "score": 1000, "sparks": 50, "victory": false, "vaults_cleared": 5, "act_reached": 2, "gambler": "mira", "relics": []})
	st = sv.daily_status("2026-12-24", "2026-12-23")
	_check(int(st["streak"]) == 2 and int(st["best"]) == 1000 and String(st["best_date"]) == "2026-12-24", "next-day win extends streak")
	st = sv.daily_status("2026-12-26", "2026-12-25")
	_check(int(st["streak"]) == 0 and not bool(st["played_today"]), "missed day resets displayed streak")
	sv.apply_summary({"mode": "daily", "date": "2026-12-26", "score": 700, "sparks": 30, "victory": false, "vaults_cleared": 3, "act_reached": 1, "gambler": "mira", "relics": []})
	_check(int(sv.daily_status("2026-12-26", "2026-12-25")["streak"]) == 1, "gap restarts streak at one")
	# Daily does not unlock standard achievements.
	var sv2 = _fresh()
	sv2.apply_summary({"mode": "daily", "date": "2026-12-23", "score": 100, "sparks": 10, "victory": false, "vaults_cleared": 1, "act_reached": 1, "gambler": "mira", "relics": ["echo_reed"], "quiet_hands": true})
	_check(sv2.data["achievements"].is_empty(), "daily never grants standard achievements")


func _test_summary() -> void:
	var e = E.new()
	var sum: Dictionary = e.auto_run("mira", 9301, {}, 0.0)
	_check(bool(sum["victory"]), "engine auto run wins for summary test")
	var sv = _fresh()
	var before := int(sv.data["sparks"])
	sv.apply_summary(sum)
	_check(int(sv.data["sparks"]) == before + int(sum["sparks"]), "apply_summary banks exact Sparks")
	_check(int(sv.data["totals"]["vaults"]) == 9 and int(sv.data["totals"]["flawless"]) == 9, "apply_summary banks vault totals")
	_check(int(sv.data["best"]["vaults"]) == 9 and int(sv.data["best"]["act_reached"]) == 3, "apply_summary updates best")
	# Gilded Pick multiplies Sparks in the summary, not in base Sparks.
	var e2 = E.new()
	e2.start_run("mira", "wager", 9301, {"wick": 4}, "")
	_check(absf(e2.spark_multiplier() - 1.4) < 0.001, "Long Wick rank 4 gives +40% Sparks")
	e2.relics = ["gilded_pick"]
	_check(absf(e2.spark_multiplier() - 1.65) < 0.001, "Long Wick and Gilded Pick multiply additively")


func _test_reset() -> void:
	var sv = _fresh()
	sv.data["sparks"] = 500
	sv.buy_charm("wick")
	sv.data["achievements"]["first_light"] = true
	sv.data["unlocked_gamblers"] = ["mira", "bram"]
	sv.data["settings"]["high_contrast"] = true
	sv.data["settings"]["music"] = false
	sv.data["best"]["score"] = 1234
	sv.save()
	sv.reset_progress()
	_check(int(sv.data["sparks"]) == 0 and sv.charm_level("wick") == 0, "reset clears Sparks and charms")
	_check(not sv.data["achievements"].get("first_light", false), "reset clears achievements")
	_check(sv.data["unlocked_gamblers"] == ["mira"], "reset relocks delvers")
	_check(int(sv.data["best"]["score"]) == 0, "reset clears best score")
	_check(sv.get_setting("high_contrast", false) and not sv.get_setting("music", true), "reset keeps settings")
	# Persist the reset.
	var sv2 = S.new(PATH)
	sv2.load_save()
	_check(int(sv2.data["sparks"]) == 0 and sv2.get_setting("high_contrast", false), "reset persisted")