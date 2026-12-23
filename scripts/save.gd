extends RefCounted
class_name LanternSave
## Local-only progress, settings and daily streak persistence.

const D = preload("res://scripts/data.gd")
const SAVE_VERSION := 1

var path := "user://lanterndepths_save.json"
var data: Dictionary = {}


func _init(override_path: String = "") -> void:
	if override_path != "":
		path = override_path
	data = _default_data()


func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"sparks": 0,
		"charms": {},
		"unlocked_gamblers": ["mira"],
		"achievements": {},
		"best": {"score": 0, "act_reached": 0, "victories": 0, "vaults": 0},
		"best_by_gambler": {},
		"daily": {"last_date": "", "streak": 0, "best": 0, "best_date": "", "plays": 0},
		"totals": {"runs": 0, "victories": 0, "vaults": 0, "flawless": 0, "hits": 0},
		"seen_help": false,
		"tutorial_done": false,
		"last_gambler": "mira",
		"settings": {"music": true, "sfx": true, "reduce_motion": false, "high_contrast": false, "larger_text": false},
		"compendium": {"relics": []},
	}


func load_save() -> void:
	if not FileAccess.file_exists(path):
		data = _default_data()
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		data = _default_data()
		return
	var txt := f.get_as_text()
	f.close()
	var jp := JSON.new()
	if jp.parse(txt) != OK:
		data = _default_data()
		return
	var parsed = jp.data
	if typeof(parsed) != TYPE_DICTIONARY:
		data = _default_data()
		return
	data = _merge_defaults(_default_data(), parsed)
	if int(data.get("version", 0)) < SAVE_VERSION:
		data["version"] = SAVE_VERSION


func _merge_defaults(base: Dictionary, loaded: Dictionary) -> Dictionary:
	## JSON turns every number into a float; normalize numeric leaves back to the default's type.
	for k in base.keys():
		var bt := typeof(base[k])
		if not loaded.has(k):
			loaded[k] = base[k]
			continue
		var lt := typeof(loaded[k])
		if bt == TYPE_DICTIONARY:
			if lt == TYPE_DICTIONARY:
				loaded[k] = _merge_defaults(base[k], loaded[k])
			else:
				loaded[k] = base[k]
		elif bt == TYPE_ARRAY:
			if lt != TYPE_ARRAY:
				loaded[k] = base[k]
		elif bt == TYPE_INT:
			if lt == TYPE_FLOAT or lt == TYPE_INT:
				loaded[k] = int(loaded[k])
			else:
				loaded[k] = base[k]
		elif bt == TYPE_FLOAT:
			if lt == TYPE_FLOAT or lt == TYPE_INT:
				loaded[k] = float(loaded[k])
			else:
				loaded[k] = base[k]
		elif lt != bt:
			loaded[k] = base[k]
	return loaded


func save() -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func get_setting(key: String, fallback: bool = false) -> bool:
	var s: Dictionary = data.get("settings", {})
	return bool(s.get(key, fallback))


func set_setting(key: String, val: bool) -> void:
	data["settings"][key] = val
	save()


func charm_level(id: String) -> int:
	return clampi(int(data.get("charms", {}).get(id, 0)), 0, D.charm_max_rank(id))


func meta_dict() -> Dictionary:
	var out := {}
	for id in D.CHARM_ORDER:
		out[id] = charm_level(id)
	return out


func charm_cost(id: String) -> int:
	var lv := charm_level(id)
	if lv >= D.charm_max_rank(id):
		return -1
	return int(D.charm(id)["costs"][lv])


func buy_charm(id: String) -> bool:
	if not D.CHARMS.has(id):
		return false
	var cost := charm_cost(id)
	if cost < 0 or int(data.get("sparks", 0)) < cost:
		return false
	data["sparks"] = int(data["sparks"]) - cost
	data["charms"][id] = charm_level(id) + 1
	save()
	return true


func gambler_unlocked(id: String) -> bool:
	var g: Dictionary = D.delver(id)
	var req := String(g.get("unlock", ""))
	if req == "":
		return true
	if bool(data.get("achievements", {}).get(req, false)):
		return true
	if req == "reach_act2":
		return int(data.get("best", {}).get("act_reached", 0)) >= 2
	if req == "win_run":
		return int(data.get("best", {}).get("victories", 0)) >= 1
	return bool(data.get("unlocked_gamblers", []).has(id))


func unlock_requirement_text(id: String) -> String:
	var g: Dictionary = D.delver(id)
	match String(g.get("unlock", "")):
		"reach_act2":
			return "Reach Act II"
		"win_run":
			return "Win a run"
		_:
			return ""


func apply_summary(summary: Dictionary) -> Dictionary:
	## Adds rewards and returns newly earned unlocks/achievements for result UI.
	var newly: Dictionary = {"gamblers": [], "achievements": []}
	data["sparks"] = int(data.get("sparks", 0)) + int(summary.get("sparks", 0))
	var t: Dictionary = data["totals"]
	t["runs"] = int(t.get("runs", 0)) + 1
	t["vaults"] = int(t.get("vaults", 0)) + int(summary.get("vaults_cleared", 0))
	t["flawless"] = int(t.get("flawless", 0)) + int(summary.get("flawless", 0))
	t["hits"] = int(t.get("hits", 0)) + int(summary.get("hits_taken", 0))
	if bool(summary.get("victory", false)):
		t["victories"] = int(t.get("victories", 0)) + 1
	var best: Dictionary = data["best"]
	if int(summary.get("score", 0)) > int(best.get("score", 0)):
		best["score"] = int(summary.get("score", 0))
	best["act_reached"] = maxi(int(best.get("act_reached", 0)), int(summary.get("act_reached", 1)))
	best["vaults"] = maxi(int(best.get("vaults", 0)), int(summary.get("vaults_cleared", 0)))
	if bool(summary.get("victory", false)):
		best["victories"] = int(best.get("victories", 0)) + 1
	var gid := String(summary.get("gambler", "mira"))
	var bg: Dictionary = data["best_by_gambler"].get(gid, {"score": 0, "victory": false})
	bg["score"] = maxi(int(bg.get("score", 0)), int(summary.get("score", 0)))
	bg["victory"] = bool(bg.get("victory", false)) or bool(summary.get("victory", false))
	data["best_by_gambler"][gid] = bg
	if String(summary.get("mode", "wager")) == "daily":
		var d: Dictionary = data["daily"]
		var dstr := String(summary.get("date", ""))
		var prev := String(d.get("last_date", ""))
		if prev != dstr:
			if _is_yesterday(prev, dstr):
				d["streak"] = int(d.get("streak", 0)) + 1
			else:
				d["streak"] = 1
			d["last_date"] = dstr
		elif int(d.get("streak", 0)) == 0:
			d["streak"] = 1
		d["plays"] = int(d.get("plays", 0)) + 1
		if int(summary.get("score", 0)) > int(d.get("best", 0)):
			d["best"] = int(summary.get("score", 0))
			d["best_date"] = dstr
	else:
		if int(summary.get("vaults_cleared", 0)) >= 1:
			_grant_ach("first_light", newly)
		if bool(summary.get("victory", false)):
			_grant_ach("vaultbreaker", newly)
		if bool(summary.get("quiet_hands", false)):
			_grant_ach("quiet_hands", newly)
		if int(summary.get("relics", []).size()) >= 5:
			_grant_ach("relic_keeper", newly)
	# Compendium remembers every relic seen.
	for rid in summary.get("relics", []):
		if not data["compendium"]["relics"].has(rid):
			data["compendium"]["relics"].append(rid)
	# Unlock check after achievements update.
	for gid2 in D.DELVER_ORDER:
		if gambler_unlocked(gid2) and not data["unlocked_gamblers"].has(gid2):
			data["unlocked_gamblers"].append(gid2)
			newly["gamblers"].append(gid2)
	save()
	return newly


func _grant_ach(id: String, newly: Dictionary) -> void:
	if not bool(data["achievements"].get(id, false)):
		data["achievements"][id] = true
		newly["achievements"].append(id)


func _is_yesterday(prev: String, today: String) -> bool:
	if prev == "":
		return false
	var pd = _parse_date(prev)
	var td = _parse_date(today)
	if pd.is_empty() or td.is_empty():
		return false
	var pu: int = int(Time.get_unix_time_from_datetime_dict(pd))
	var tu: int = int(Time.get_unix_time_from_datetime_dict(td))
	return tu - pu == 86400


func _parse_date(s: String) -> Dictionary:
	var parts := s.split("-")
	if parts.size() != 3:
		return {}
	return {"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": 0, "minute": 0, "second": 0}


func daily_status(today: String, yesterday: String) -> Dictionary:
	var d: Dictionary = data["daily"]
	var last := String(d.get("last_date", ""))
	var played := last == today
	var streak := int(d.get("streak", 0))
	if not played and last != yesterday:
		streak = 0
	return {"played_today": played, "streak": streak, "best": int(d.get("best", 0)), "best_date": String(d.get("best_date", "")), "plays": int(d.get("plays", 0))}


func next_charm_goal() -> String:
	var best_id := ""
	var best_cost: int = 999999
	for id in D.CHARM_ORDER:
		var c := charm_cost(id)
		if c >= 0 and c < best_cost:
			best_cost = c
			best_id = id
	if best_id == "":
		return "All Charms mastered. Chase a higher Renown score."
	var need: int = maxi(0, best_cost - int(data.get("sparks", 0)))
	if need == 0:
		return "%s is ready on the Bench." % String(D.charm(best_id)["name"])
	return "%d Sparks to %s." % [need, String(D.charm(best_id)["name"])]


func reset_progress() -> void:
	var keep_settings: Dictionary = data.get("settings", {}).duplicate(true)
	data = _default_data()
	data["settings"] = keep_settings
	save()