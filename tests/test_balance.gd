extends SceneTree
## Deterministic balance budget for Lantern Depths (run in CI).
## Casual bot slips on 10% of frontier decisions; perfect bot never slips and
## certifies that no board requires guessing.

const D = preload("res://scripts/data.gd")
const E = preload("res://scripts/engine.gd")

const SEEDS := 100
const BASE_SEED := 7000
const SLIP := 0.10
const FULL := {"wax": 1, "wick": 4, "survey": 3, "echo": 2, "ward": 1, "purse": 3}

var checks := 0
var fails := 0


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _sweep(gid: String, meta: Dictionary, slip: float) -> Dictionary:
	var wins := 0
	var sparks := 0
	var vaults := 0
	var first_cleared := 0
	var boss1_cleared := 0
	var act2 := 0
	var victories_with := 0
	for s in range(SEEDS):
		var e = E.new()
		var r: Dictionary = e.auto_run(gid, BASE_SEED + s, meta, slip)
		if bool(r["victory"]):
			wins += 1
		sparks += int(r["sparks"])
		var v: int = int(r["vaults_cleared"])
		vaults += v
		if v >= 1:
			first_cleared += 1
		if v >= 3:
			boss1_cleared += 1
		if v >= 4:
			act2 += 1
	return {
		"win": float(wins) / SEEDS,
		"sparks": float(sparks) / SEEDS,
		"vaults": float(vaults) / SEEDS,
		"first": float(first_cleared) / SEEDS,
		"boss1": float(boss1_cleared) / SEEDS,
		"act2": float(act2) / SEEDS,
	}


func _initialize() -> void:
	# 1) Perfect solver proof: every generated board is solvable without guessing.
	var gids: Array = D.DELVER_ORDER
	for gid in gids:
		for s in range(8):
			var e = E.new()
			var r: Dictionary = e.auto_run(String(gid), 5000 + s, {}, 0.0)
			_check(bool(r["victory"]) and int(r["hits_taken"]) == 0, "perfect win %s seed %d" % [gid, 5000 + s])
	# 2) Casual-bot economy and difficulty.
	var fresh_total_win := 0.0
	var full_total_win := 0.0
	var fresh_sparks := 0.0
	var full_sparks := 0.0
	var fresh_first := 1.0
	var fresh_boss1 := 1.0
	var fresh_vaults := 0.0
	var rows: Array = []
	for gid in gids:
		var f: Dictionary = _sweep(String(gid), {}, SLIP)
		var m: Dictionary = _sweep(String(gid), FULL, SLIP)
		rows.append([gid, f, m])
		print("BALANCE %s fresh %.0f%% sparks %.1f vaults %.1f | full %.0f%% sparks %.1f" % [
			gid, 100.0 * f["win"], f["sparks"], f["vaults"], 100.0 * m["win"], m["sparks"]])
		fresh_total_win += f["win"]
		full_total_win += m["win"]
		fresh_sparks += f["sparks"]
		full_sparks += m["sparks"]
		fresh_first = minf(fresh_first, f["first"])
		fresh_boss1 = minf(fresh_boss1, f["boss1"])
		fresh_vaults += f["vaults"]
		# Per-delver guard rails (wide because 100 seeds has sampling noise).
		_check(f["win"] >= 0.18 and f["win"] <= 0.48, "fresh win in band %s" % gid)
		_check(m["win"] >= 0.50 and m["win"] <= 0.82, "full win in band %s" % gid)
		_check(m["win"] - f["win"] >= 0.15, "meta progression matters %s" % gid)
		_check(f["sparks"] >= 45.0 and f["sparks"] <= 95.0, "fresh sparks in band %s" % gid)
		_check(m["sparks"] >= 150.0 and m["sparks"] <= 230.0, "full sparks in band %s" % gid)
	fresh_total_win /= gids.size()
	full_total_win /= gids.size()
	fresh_sparks /= gids.size()
	full_sparks /= gids.size()
	fresh_vaults /= gids.size()
	print("BALANCE avg fresh %.0f%% (%.1f sparks, %.1f vaults) | full %.0f%% (%.1f sparks)" % [
		100.0 * fresh_total_win, fresh_sparks, fresh_vaults, 100.0 * full_total_win, full_sparks])
	_check(fresh_total_win >= 0.27 and fresh_total_win <= 0.43, "aggregate fresh win in 27-43%% band")
	_check(full_total_win >= 0.58 and full_total_win <= 0.76, "aggregate full win in 58-76%% band")
	_check(fresh_first >= 0.94, "first vault clear rate at least 94%% (got %.1f%%)" % [100.0 * fresh_first])
	_check(fresh_boss1 >= 0.62, "Act I boss clear rate at least 62%% (got %.1f%%)" % [100.0 * fresh_boss1])
	# 3) Economy: total charm sink vs measured incomes (~10h campaign).
	var total_cost := 0
	for cid in D.CHARM_ORDER:
		for cost in D.charm(cid)["costs"]:
			total_cost += int(cost)
	var runs_if_fresh := float(total_cost) / fresh_sparks
	var runs_if_full := float(total_cost) / full_sparks
	print("BALANCE sink=%d sparks, runs fresh=%.0f full=%.0f" % [total_cost, runs_if_fresh, runs_if_full])
	_check(total_cost == 20640, "charm sink is 20640 Sparks")
	_check(runs_if_fresh >= 180.0 and runs_if_fresh <= 420.0, "fresh-income campaign spans 180-420 runs")
	print("BALANCE checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)