extends SceneTree
## Rules and content integrity tests for Lantern Depths.

const D = preload("res://scripts/data.gd")
const E = preload("res://scripts/engine.gd")

var checks := 0
var fails := 0


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)


func _first(e: LanternEngine, want_mine: bool, uncovered_only: bool = true) -> int:
	for i in range(e.grid_cells):
		if bool(e.mines[i]) == want_mine:
			if uncovered_only and (bool(e.revealed[i]) or bool(e.flagged[i])):
				continue
			return i
	return -1


func _initialize() -> void:
	_test_data()
	_test_board_and_actions()
	_test_no_guess_certification()
	_test_modifiers()
	_test_relics()
	_test_flow()
	_test_daily_and_delvers()
	print("RULES checks=%d fails=%d" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _test_data() -> void:
	_check(D.DELVER_ORDER.size() == 3, "three delvers")
	_check(D.RELIC_ORDER.size() == 10, "ten relics")
	_check(D.CHARM_ORDER.size() == 6, "six charms")
	_check(D.HELP_PAGES.size() == 4, "four help pages")
	_check(D.TOTAL_VAULTS == 9, "nine vaults")
	for gid in D.DELVER_ORDER:
		_check(D.DELVERS.has(gid), "delver exists " + gid)
		_check(int(D.delver(gid)["hp"]) == 3, "base vigil 3 for " + gid)
	for rid in D.RELIC_ORDER:
		_check(D.RELICS.has(rid), "relic exists " + rid)
		_check(String(D.relic(rid)["desc"]) != "", "relic desc " + rid)
	var total_cost := 0
	for cid in D.CHARM_ORDER:
		var c: Dictionary = D.charm(cid)
		var costs: Array = c["costs"]
		var vals: Array = c["values"]
		_check(vals.size() == costs.size() + 1, "charm values/costs aligned " + cid)
		var prev := 0
		for cost in costs:
			_check(int(cost) > prev, "charm costs ascending " + cid)
			prev = int(cost)
			total_cost += int(cost)
	_check(total_cost == 20640, "total charm cost is 20640, got %d" % total_cost)
	for a in range(3):
		var ad: Dictionary = D.act(a)
		_check((ad["vaults"] as Array).size() == 3, "three vault names act %d" % a)
		_check(int(ad["grid"]) == (7 if a == 0 else 8), "grid size act %d" % a)
		for s in range(3):
			_check(D.vault_name(a, s) != "", "vault name %d/%d" % [a, s])
	_check(D.date_seed("2026-12-23") == D.date_seed("2026-12-23"), "date seed deterministic")
	_check(D.date_seed("2026-12-23") != D.date_seed("2026-12-24"), "date seed varies")


func _test_board_and_actions() -> void:
	var e = E.new()
	e.start_run("mira", "wager", 4242, {}, "")
	_check(e.act == 0 and e.step == 0 and e.vault_index == 0, "starts at act 1 vault 1")
	_check(e.grid_n == 7 and e.grid_cells == 49, "act I is 7x7")
	_check(e.mines.count(true) == 7, "act I vault 1 has 7 gloom")
	var adj_ok := true
	for i in range(e.grid_cells):
		if bool(e.mines[i]):
			continue
		var c := 0
		for j in e.nbrs[i]:
			if bool(e.mines[int(j)]):
				c += 1
		if int(e.adj[i]) != c:
			adj_ok = false
	_check(adj_ok, "adjacency counts match mines")
	_check(e.revealed.count(true) >= 1, "vault opens with safe tiles revealed")
	_check(e._hidden_safe_count() >= 8, "opening leaves at least eight safe tiles hidden")
	_check(e.sonar_left == 1, "mira starts with one sonar")
	_check(e.gloom_left == 7 - e._flag_count(), "gloom counter starts correct")
	# Flag toggling
	var safe_i := _first(e, false)
	_check(safe_i >= 0, "finds a covered safe tile")
	if safe_i >= 0:
		e.toggle_flag(safe_i)
		_check(bool(e.flagged[safe_i]) and e.gloom_left == 6, "flag pins tile and lowers counter")
		_check(e.reveal(safe_i)["action"] == "none", "cannot dig a flagged tile")
		e.toggle_flag(safe_i)
		_check(not bool(e.flagged[safe_i]) and e.gloom_left == 7, "unflag restores counter")
		var r: Dictionary = e.reveal(safe_i)
		_check(String(r["action"]) == "safe" and bool(e.revealed[safe_i]), "dig safe tile reveals it")
		_check(int(r["opened"]) >= 1, "safe dig opens at least one tile")
	# Sonar opens safe tile and spends a charge
	var before_hidden: int = e._hidden_safe_count()
	var before_sonar: int = e.sonar_left
	if before_sonar > 0:
		_check(e.use_sonar(), "sonar can be spent")
		_check(e.sonar_left == before_sonar - 1 and e.sonars_used == 1, "sonar charge spent")
		_check(e._hidden_safe_count() < before_hidden, "sonar opens safe ground")
		_check(e.hits_taken == 0, "sonar never hits gloom")
	# Hit handling
	var mine_i := _first(e, true)
	_check(mine_i >= 0, "finds a covered gloom tile")
	if mine_i >= 0:
		var hp0: int = e.hp
		var r2: Dictionary = e.reveal(mine_i)
		_check(String(r2["action"]) == "hit" and bool(e.hit[mine_i]), "digging gloom records a hit")
		_check(e.hp == hp0 - 1 and e.hits_taken == 1, "gloom hit costs one Vigil")
		_check(e.gloom_left == 6, "cracked gloom lowers the counter")
		var mv: Dictionary = e.deduce_step()
		_check(String(mv["type"]) != "stalled" or e.vault_open, "solver copes with a cracked gloom")
	# Third hit ends the run when no absorbs are left
	e.hp = 3
	e.absorb_act = 0
	e.absorb_run = 0
	e.vault_hits = 0
	e.revealed[mine_i] = false
	e.hit[mine_i] = false
	e.reveal(mine_i)
	var mine2 := _first(e, true)
	e.reveal(mine2)
	var mine3 := _first(e, true)
	e.reveal(mine3)
	_check(e.finished and not e.victory and e.phase == "finished", "third unabsorbed hit ends the run")
	_check(e.vaults_cleared == 0, "defeat records no cleared vault")


func _test_no_guess_certification() -> void:
	for gid in D.DELVER_ORDER:
		for seed_v in [101, 202, 303, 404, 505, 606]:
			var e = E.new()
			var sum: Dictionary = e.auto_run(gid, seed_v, {}, 0.0)
			_check(bool(sum["victory"]) and int(sum["vaults_cleared"]) == 9, "perfect solver wins %s seed %d" % [gid, seed_v])
			_check(int(sum["hits_taken"]) == 0, "perfect solver takes no hits %s seed %d" % [gid, seed_v])
			_check(int(sum["flawless"]) == 9, "perfect solver has nine flawless vaults %s %d" % [gid, seed_v])
	# Every certified board solves without guessing and never marks a safe tile.
	var boards := 0
	for seed_v in range(7100, 7112):
		var e = E.new()
		e.start_run("bram", "wager", seed_v, {}, "")
		while e.phase != "finished":
			if e.phase == "reward":
				e.choose_reward(e.auto_choose_reward())
				continue
			var opened_before: int = e.safe_revealed_total
			_check(e.auto_solve_vault(), "board certified seed %d" % seed_v)
			boards += 1
			_check(e.safe_revealed_total > opened_before or e.vault_open, "board made progress")
	_check(boards >= 100, "certified over one hundred boards, got %d" % boards)


func _new_vault_with(relics_in: Array, gid: String = "mira", meta_in: Dictionary = {}) -> LanternEngine:
	var e = E.new()
	e.start_run(gid, "wager", 9090, meta_in, "")
	e.relics = relics_in.duplicate()
	e._begin_vault()
	return e


func _test_modifiers() -> void:
	# Base fresh vs Bram sonar vs Ysolde preflag.
	var base = E.new()
	base.start_run("mira", "wager", 5150, {}, "")
	_check(base.max_hp == 3 and base.sonar_left == 1, "fresh Mira has 3 Vigil and 1 Sonar")
	var bram = E.new()
	bram.start_run("bram", "wager", 5150, {}, "")
	_check(bram.sonar_left == 2, "Bram starts with an extra Sonar")
	var ysolde = E.new()
	ysolde.start_run("ysolde", "wager", 5150, {}, "")
	_check(ysolde.flagged.count(true) == 1, "Ysolde opens with one pinned gloom")
	_check(ysolde.mine_at(ysolde.flagged.find(true)), "Ysolde's free pin is a real gloom")
	# Mira survey opens more safe tiles than Bram on the same seed and board.
	_check(base.revealed.count(true) > bram.revealed.count(true), "Mira survey opens extra safe tiles")
	_check(base.mines == bram.mines, "same seed produces the same board")
	# Meta charms.
	var wax = E.new()
	wax.start_run("mira", "wager", 5150, {"wax": 1}, "")
	_check(wax.max_hp == 4 and wax.hp == 4, "Thick Wax adds one max Vigil")
	var survey = _new_vault_with([], "mira", {"survey": 3})
	_check(survey.revealed.count(true) >= base.revealed.count(true), "Survey Kit is additive with Mira")
	var echo = _new_vault_with([], "mira", {"echo": 1})
	_check(echo.sonar_left == 2, "Echo Horn adds one Sonar per rank")
	var ward = E.new()
	ward.start_run("mira", "wager", 5150, {"ward": 1}, "")
	var ward_mine := _first(ward, true)
	var hp_w: int = ward.hp
	ward.reveal(ward_mine)
	_check(ward.hp == hp_w and ward.absorb_run == 0, "Ward Polish absorbs the first hit")
	var mine_w2 := _first(ward, true)
	ward.reveal(mine_w2)
	_check(ward.hp == hp_w - 1, "Ward Polish only absorbs one hit")
	# Relics.
	var gilded = _new_vault_with(["gilded_pick", "gilded_pick"])
	_check(absf(gilded.spark_multiplier() - 1.5) < 0.001, "Gilded Pick stacks +25% Sparks")
	_check(gilded.sonar_left == 1, "gilded pick does not change Sonar")
	var reed = _new_vault_with(["echo_reed"])
	_check(reed.sonar_left == 2, "Echo Reed adds one Sonar")
	var spool = _new_vault_with(["thread_spool"])
	_check(spool.flagged.count(true) == 1, "Thread Spool pre-flags one gloom")
	var compass = _new_vault_with(["brass_compass"])
	_check(compass.revealed.count(true) >= base.revealed.count(true), "Brass Compass opens extra ground")
	# Candle Stub: first hit of each Act absorbed, resets next Act.
	var candle = _new_vault_with(["candle_stub"])
	_check(candle.absorb_act == 1, "Candle Stub arms in Act I")
	var c_hp: int = candle.hp
	candle.reveal(_first(candle, true))
	_check(candle.hp == c_hp and candle.absorb_act == 0, "Candle Stub absorbs first Act I hit")
	candle.reveal(_first(candle, true))
	_check(candle.hp == c_hp - 1, "Candle Stub absorbs only once per Act")
	candle.vault_index = 3
	candle._begin_vault()
	_check(candle.absorb_act == 1, "Candle Stub rearms in Act II")


func _test_relics() -> void:
	# Clear scoring per relic.
	for case in [["", 100], ["pocket_sundial", 150], ["bone_chisel", 140], ["tally_cord", 142]]:
		var e = E.new()
		e.start_run("mira", "wager", 6060, {}, "")
		e.relics = [] if String(case[0]) == "" else [String(case[0])]
		e.vault_open = true
		e.vault_hits = 0
		var s0: int = e.score
		e._clear_vault()
		var delta: int = e.score - s0
		_check(delta == int(case[1]), "clear score %s expected %d got %d" % [String(case[0]), int(case[1]), delta])
	# Warden's Nail and Tide Bell and choose_reward.
	var e2 = E.new()
	e2.start_run("mira", "wager", 6061, {}, "")
	e2.phase = "reward"
	e2.rewards = ["warden_nail"]
	e2.hp = 2
	var mh: int = e2.max_hp
	_check(e2.choose_reward(0), "can choose a reward")
	_check(e2.max_hp == mh + 1 and e2.hp == 3, "Warden's Nail raises max Vigil and heals one")
	_check(e2.relics.has("warden_nail") and e2.vault_index == 1 and e2.phase == "play", "reward advances vault")
	var e3 = _new_vault_with(["tide_bell"])
	e3.hp = e3.max_hp - 1
	e3.vault_open = true
	e3._clear_vault()
	_check(e3.hp == e3.max_hp, "Tide Bell heals one on clear")


func _test_flow() -> void:
	var e = E.new()
	e.start_run("mira", "wager", 8181, {}, "")
	e.auto_solve_vault()
	_check(e.phase == "reward", "clearing the first vault opens the reward phase")
	_check(e.rewards.size() == 3, "reward offers three relics")
	var uniq: Dictionary = {}
	for rid in e.rewards:
		uniq[rid] = true
	_check(uniq.size() == 3, "reward offers are distinct")
	_check(e.choose_reward(e.auto_choose_reward()), "reward can be taken")
	_check(e.phase == "play" and e.vault_index == 1, "reward advances to the next vault")
	var guard := 0
	# Fresh full run via auto_run checks act and reward transitions.
	var e2 = E.new()
	e2.start_run("mira", "wager", 8282, {}, "")
	var seen_acts: Dictionary = {}
	var last_vault := 0
	while not e2.finished and guard < 4000:
		guard += 1
		if e2.phase == "reward":
			seen_acts[e2.act] = true
			last_vault = e2.vault_index
			e2.choose_reward(e2.auto_choose_reward())
		elif e2.phase == "play":
			e2.auto_solve_vault()
	_check(e2.finished and e2.victory, "controlled run finishes in victory")
	_check(e2.vaults_cleared == 9, "victory clears nine vaults")
	_check(seen_acts.has(0) and seen_acts.has(1), "rewards offered in Acts I and II")
	_check(last_vault == 7, "no reward screen after final vault")
	var sum: Dictionary = e2.summary()
	for key in ["victory", "score", "sparks", "vaults_cleared", "flawless", "hits_taken", "relics", "gambler", "act_reached", "mode"]:
		_check(sum.has(key), "summary has " + key)
	_check(int(sum["act_reached"]) == 3, "victory reaches Act III")
	_check(bool(sum["quiet_hands"]), "flawless logical run qualifies for Quiet Hands")
	_check(int(sum["sparks"]) == int(round(float(e2.sparks_base) * e2.spark_multiplier())), "summary sparks matches multiplier")


func _test_daily_and_delvers() -> void:
	var d1 = E.new()
	var d2 = E.new()
	d1.start_run("mira", "daily", D.date_seed("2026-12-23"), {"wax": 1, "wick": 4}, "2026-12-23")
	d2.start_run("mira", "daily", D.date_seed("2026-12-23"), {"wax": 1, "wick": 4}, "2026-12-23")
	_check(d1.mines == d2.mines, "daily seed gives identical first board")
	_check(d1.max_hp == 3, "daily ignores charms")
	_check(d1.spark_multiplier() == 1.0, "daily has no spark multiplier")
	var d3 = E.new()
	d3.start_run("mira", "daily", D.date_seed("2026-12-24"), {}, "2026-12-24")
	_check(d3.mines != d1.mines, "different daily dates differ")
	var sum: Dictionary = d1.auto_run("mira", D.date_seed("2026-12-23"), {}, 0.0)
	_check(bool(sum["victory"]), "daily is completable")
	var dd = E.new()
	var dsum: Dictionary = dd.auto_run("mira", D.date_seed("2026-12-23"), {}, 0.0)
	_check(int(dsum["score"]) == int(sum["score"]), "daily score deterministic")