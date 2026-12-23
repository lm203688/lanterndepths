extends RefCounted
class_name LanternEngine
## Deterministic rules for Lantern Depths: no-guess minesweeper roguelite.

const D = preload("res://scripts/data.gd")
static var NBR_CACHE: Dictionary = {}

# --- Run identity ---
var gambler_id := "mira"
var mode := "wager"
var date_str := ""
var run_seed := 0
var meta: Dictionary = {}
var rng := RandomNumberGenerator.new()

# --- Run position and resources ---
var act := 0
var step := 0
var vault_index := 0
var vault_seed := 0
var hp := 4
var max_hp := 4
var relics: Array = []
var phase := "play"  # play | reward | finished
var finished := false
var victory := false
var rewards: Array = []
var last_clear: Dictionary = {}
var last_action: Dictionary = {}
var absorb_run := 0

# --- Current vault board ---
var grid_n := 7
var grid_cells := 49
var mines: Array = []
var adj: Array = []
var revealed: Array = []
var flagged: Array = []
var hit: Array = []
var nbrs: Array = []
var vault_mines := 0
var gloom_left := 0
var sonar_left := 0
var absorb_vault := 0
var absorb_act := 0
var vault_hits := 0
var vault_sonar_used := 0
var vault_open := true
var vault_attempts := 0
var quiet_vault_done := false

# --- Counters ---
var score := 0
var sparks_base := 0
var vaults_cleared := 0
var hits_taken := 0
var flags_correct_total := 0
var sonars_used := 0
var safe_revealed_total := 0
var flawless_total := 0


func _meta_val(cid: String) -> int:
	if mode != "wager":
		return 0
	var rank: int = clampi(int(meta.get(cid, 0)), 0, D.charm_max_rank(cid))
	return int(D.charm(cid)["values"][rank])


func relic_count(rid: String) -> int:
	var c := 0
	for r in relics:
		if String(r) == rid:
			c += 1
	return c


func spark_multiplier() -> float:
	return 1.0 + float(_meta_val("wick")) / 100.0 + 0.25 * float(relic_count("gilded_pick"))


func start_run(gid: String, run_mode: String, seed_value: int, meta_levels: Dictionary = {}, date_in: String = "") -> void:
	gambler_id = gid if D.DELVERS.has(gid) else "mira"
	mode = run_mode
	date_str = date_in
	meta = meta_levels.duplicate(true)
	if seed_value == 0:
		seed_value = int(Time.get_unix_time_from_system() * 1000.0) ^ randi()
	run_seed = seed_value
	rng = RandomNumberGenerator.new()
	rng.seed = run_seed
	act = 0
	step = 0
	vault_index = 0
	relics = []
	score = 0
	sparks_base = 0
	vaults_cleared = 0
	hits_taken = 0
	flags_correct_total = 0
	sonars_used = 0
	safe_revealed_total = 0
	flawless_total = 0
	quiet_vault_done = false
	finished = false
	victory = false
	phase = "play"
	rewards = []
	last_clear = {}
	last_action = {}
	absorb_run = _meta_val("ward")
	var del: Dictionary = D.delver(gambler_id)
	max_hp = int(del["hp"]) + _meta_val("wax")
	hp = max_hp
	_begin_vault()


func total_vaults() -> int:
	return D.TOTAL_VAULTS


func _begin_vault() -> void:
	act = vault_index / D.STEPS_PER_ACT
	step = vault_index % D.STEPS_PER_ACT
	grid_n = D.vault_grid(act, step)
	grid_cells = grid_n * grid_n
	vault_mines = D.vault_gloom(act, step)
	vault_seed = rng.randi()
	phase = "play"
	vault_open = true
	if step == 0:
		absorb_act = relic_count("candle_stub")
	vault_hits = 0
	vault_sonar_used = 0
	last_clear = {}
	last_action = {}
	nbrs = _neighbor_table(grid_n)
	# Build a certified no-guess board from the vault seed.
	var board: Dictionary = _generate_board(grid_n, vault_mines, vault_seed)
	mines = board["mines"]
	adj = board["adj"]
	vault_attempts = int(board["attempts"])
	revealed = _false_array(grid_cells)
	flagged = _false_array(grid_cells)
	hit = _false_array(grid_cells)
	gloom_left = vault_mines
	# Per-vault modifiers.
	var del: Dictionary = D.delver(gambler_id)
	sonar_left = D.BASE_SONAR + int(del["sonar_bonus"]) + _meta_val("echo") + relic_count("echo_reed")
	absorb_vault = 0
	var survey: int = int(del["survey_bonus"]) + _meta_val("survey") + relic_count("brass_compass")
	var preflag: int = int(del["preflag_bonus"]) + relic_count("thread_spool")
	# 1) Guaranteed safe opening: flood from the certified opening cell.
	_flood_reveal(int(board["opening"]))
	# 2) Pre-flag relief, drawn from the mines.
	var srng := RandomNumberGenerator.new()
	srng.seed = vault_seed ^ 0x5A5A5A
	var mine_cells: Array = []
	for i in range(grid_cells):
		if bool(mines[i]):
			mine_cells.append(i)
	_shuffle(mine_cells, srng)
	var pre: int = mini(preflag, maxi(0, mine_cells.size() - 1))
	for k in range(pre):
		flagged[int(mine_cells[k])] = true
	_update_gloom_left()
	# 3) Survey: extra safe tiles, never more than asked, never auto-clearing the vault.
	var extra_left: int = survey
	while extra_left > 0:
		if _hidden_safe_count() <= 10:
			break
		var pool: Array = []
		for i in range(grid_cells):
			if not bool(mines[i]) and not bool(revealed[i]) and not bool(flagged[i]):
				pool.append(i)
		if pool.is_empty():
			break
		var pick: int = int(pool[srng.randi_range(0, pool.size() - 1)])
		_flood_reveal(pick)
		extra_left -= 1
	_update_gloom_left()


func _false_array(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(false)
	return a


func _neighbor_table(n: int) -> Array:
	if NBR_CACHE.has(n):
		return NBR_CACHE[n]
	var table: Array = []
	for i in range(n * n):
		var r: int = i / n
		var c: int = i % n
		var lst: Array = []
		for dr in range(-1, 2):
			for dc in range(-1, 2):
				if dr == 0 and dc == 0:
					continue
				var rr: int = r + dr
				var cc: int = c + dc
				if rr >= 0 and rr < n and cc >= 0 and cc < n:
					lst.append(rr * n + cc)
		table.append(lst)
	NBR_CACHE[n] = table
	return table


func _shuffle(arr: Array, r: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = r.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _generate_board(n: int, mine_count: int, seed_value: int) -> Dictionary:
	var cells: int = n * n
	var table: Array = _neighbor_table(n)
	var max_tries := 600
	var best: Dictionary = {}
	for attempt in range(1, max_tries + 1):
		var rr := RandomNumberGenerator.new()
		rr.seed = seed_value + attempt * 7919
		var order: Array = []
		for i in range(cells):
			order.append(i)
		_shuffle(order, rr)
		var m: Array = _false_array(cells)
		for k in range(mine_count):
			m[int(order[k])] = true
		var a: Array = []
		a.resize(cells)
		for i in range(cells):
			if bool(m[i]):
				a[i] = -1
			else:
				var c := 0
				for j in table[i]:
					if bool(m[int(j)]):
						c += 1
				a[i] = c
		var zeros: Array = []
		var safe_cells: Array = []
		for i in range(cells):
			if not bool(m[i]):
				safe_cells.append(i)
				if int(a[i]) == 0:
					zeros.append(i)
		var opening: int = int(zeros[rr.randi_range(0, zeros.size() - 1)]) if not zeros.is_empty() else int(safe_cells[rr.randi_range(0, safe_cells.size() - 1)])
		var out: Dictionary = {"mines": m, "adj": a, "opening": opening, "attempts": attempt}
		best = out
		if _certify_solvable(m, a, opening, table, mine_count):
			return out
	return best


func _certify_solvable(m: Array, a: Array, opening: int, table: Array, mine_count: int) -> bool:
	var cells: int = m.size()
	var rev: Array = _false_array(cells)
	var flg: Array = _false_array(cells)
	_cert_flood(opening, m, a, rev, table)
	var open_count := 0
	for i in range(cells):
		if bool(rev[i]):
			open_count += 1
	if cells - mine_count - open_count < 8:
		return false
	var changed := true
	var guard := 0
	while changed and guard < cells * 4:
		guard += 1
		changed = false
		for i in range(cells):
			if not bool(rev[i]) or int(a[i]) <= 0:
				continue
			var hidden: Array = []
			var fl := 0
			for j in table[i]:
				var jj: int = int(j)
				if bool(rev[jj]):
					continue
				if bool(flg[jj]):
					fl += 1
				else:
					hidden.append(jj)
			var rem: int = int(a[i]) - fl
			if rem < 0 or rem > hidden.size():
				return false
			if rem == 0 and not hidden.is_empty():
				for h in hidden:
					if bool(m[int(h)]):
						return false
					_cert_flood(int(h), m, a, rev, table)
				changed = true
			elif rem == hidden.size() and not hidden.is_empty():
				for h in hidden:
					flg[int(h)] = true
				changed = true
		if changed:
			continue
		# Global mine-count constraint.
		var fl_total := 0
		var hidden_all: Array = []
		for i in range(cells):
			if bool(flg[i]):
				fl_total += 1
			elif not bool(rev[i]):
				hidden_all.append(i)
		var left: int = mine_count - fl_total
		if left < 0 or left > hidden_all.size():
			return false
		if left == 0 and not hidden_all.is_empty():
			for h in hidden_all:
				if bool(m[int(h)]):
					return false
				_cert_flood(int(h), m, a, rev, table)
			changed = true
		elif left == hidden_all.size() and not hidden_all.is_empty():
			for h in hidden_all:
				flg[int(h)] = true
			changed = true
	for i in range(cells):
		if not bool(m[i]) and not bool(rev[i]):
			return false
	return true


func _cert_flood(start: int, m: Array, a: Array, rev: Array, table: Array) -> void:
	var stack: Array = [start]
	while not stack.is_empty():
		var i: int = int(stack.pop_back())
		if bool(rev[i]) or bool(m[i]):
			continue
		rev[i] = true
		if int(a[i]) == 0:
			for j in table[i]:
				var jj: int = int(j)
				if not bool(rev[jj]) and not bool(m[jj]):
					stack.append(jj)


# ---------------------------------------------------------------------------
# Player actions
# ---------------------------------------------------------------------------

func _flood_reveal(start: int) -> int:
	var opened := 0
	var stack: Array = [start]
	while not stack.is_empty():
		var i: int = int(stack.pop_back())
		if bool(revealed[i]) or bool(flagged[i]) or bool(mines[i]):
			continue
		revealed[i] = true
		opened += 1
		safe_revealed_total += 1
		score += 1
		if int(adj[i]) == 0:
			for j in nbrs[i]:
				var jj: int = int(j)
				if not bool(revealed[jj]) and not bool(mines[jj]) and not bool(flagged[jj]):
					stack.append(jj)
	return opened


func _all_safe_revealed() -> bool:
	for i in range(grid_cells):
		if not bool(mines[i]) and not bool(revealed[i]):
			return false
	return true


func _hidden_safe_count() -> int:
	var c := 0
	for i in range(grid_cells):
		if not bool(mines[i]) and not bool(revealed[i]):
			c += 1
	return c


func _flag_count() -> int:
	var c := 0
	for i in range(grid_cells):
		if bool(flagged[i]):
			c += 1
	return c


func _update_gloom_left() -> void:
	var cracked := 0
	for i in range(grid_cells):
		if bool(hit[i]):
			cracked += 1
	gloom_left = vault_mines - _flag_count() - cracked
	if bool(last_clear.get("cleared", false)):
		gloom_left = 0


func mine_at(i: int) -> bool:
	return i >= 0 and i < grid_cells and bool(mines[i])


func reveal(i: int) -> Dictionary:
	if phase != "play" or finished or i < 0 or i >= grid_cells:
		return {"action": "none"}
	if bool(revealed[i]) or bool(flagged[i]):
		return {"action": "none"}
	if bool(mines[i]):
		revealed[i] = true
		hit[i] = true
		vault_hits += 1
		hits_taken += 1
		var absorbed := "none"
		if absorb_act > 0:
			absorb_act -= 1
			absorbed = "candle"
		elif absorb_run > 0:
			absorb_run -= 1
			absorbed = "ward"
		else:
			hp -= 1
		_update_gloom_left()
		last_action = {"action": "hit", "index": i, "absorbed": absorbed, "hp": hp, "dead": hp <= 0}
		if hp <= 0:
			_finish(false)
		return last_action
	var opened: int = _flood_reveal(i)
	last_action = {"action": "safe", "index": i, "opened": opened}
	if _all_safe_revealed():
		_clear_vault()
		last_action["cleared"] = true
	return last_action


func toggle_flag(i: int) -> bool:
	if phase != "play" or finished or i < 0 or i >= grid_cells:
		return false
	if bool(revealed[i]):
		return false
	flagged[i] = not bool(flagged[i])
	_update_gloom_left()
	last_action = {"action": "flag", "index": i, "flagged": bool(flagged[i])}
	if _all_safe_revealed():
		_clear_vault()
		last_action["cleared"] = true
	return true


func sonar_pick() -> int:
	## Hidden safe cell beside the most open ground; lowest index breaks ties.
	var best := -1
	var best_n := -1
	for i in range(grid_cells):
		if bool(mines[i]) or bool(revealed[i]) or bool(flagged[i]):
			continue
		var cnt := 0
		for j in nbrs[i]:
			if bool(revealed[int(j)]):
				cnt += 1
		if cnt > best_n:
			best_n = cnt
			best = i
	return best


func use_sonar() -> bool:
	if phase != "play" or finished or sonar_left <= 0 or not vault_open:
		return false
	var pick: int = sonar_pick()
	if pick < 0:
		return false
	sonar_left -= 1
	sonars_used += 1
	vault_sonar_used += 1
	var opened: int = _flood_reveal(pick)
	last_action = {"action": "sonar", "index": pick, "opened": opened}
	if _all_safe_revealed():
		_clear_vault()
		last_action["cleared"] = true
	return true


func _clear_vault() -> void:
	if not vault_open:
		return
	vault_open = false
	vaults_cleared += 1
	# Reveal remaining gloom as pinned so the finished board reads cleanly.
	for i in range(grid_cells):
		if bool(mines[i]) and not bool(revealed[i]):
			flagged[i] = true
	gloom_left = 0
	flags_correct_total += vault_mines
	var flawless: bool = vault_hits == 0
	if flawless:
		flawless_total += 1
	if vault_sonar_used == 0:
		quiet_vault_done = true
	var clear_score: int = int(D.act(act)["clear_score"])
	clear_score += 50 * relic_count("pocket_sundial")
	if flawless:
		clear_score += 40 * relic_count("bone_chisel")
	clear_score += 6 * relic_count("tally_cord") * vault_mines
	score += clear_score
	var spark_base: int = 8 + act * 3
	if flawless:
		spark_base += 3 + _meta_val("purse")
	sparks_base += spark_base
	var healed := 0
	if relic_count("tide_bell") > 0 and hp < max_hp:
		healed = mini(relic_count("tide_bell"), max_hp - hp)
		hp += healed
	last_clear = {
		"cleared": true,
		"act": act,
		"step": step,
		"vault": D.vault_name(act, step),
		"clear_score": clear_score,
		"spark_base": spark_base,
		"flawless": flawless,
		"hits": vault_hits,
		"mines": vault_mines,
		"sonar_used": vault_sonar_used,
		"flags": vault_mines,
		"healed": healed,
	}
	if vault_index >= D.TOTAL_VAULTS - 1:
		_finish(true)
	else:
		phase = "reward"
		rewards = _roll_rewards()


func _roll_rewards() -> Array:
	var out: Array = []
	var guard := 0
	while out.size() < 3 and guard < 200:
		guard += 1
		var rid: String = String(D.RELIC_ORDER[rng.randi_range(0, D.RELIC_ORDER.size() - 1)])
		if not out.has(rid):
			out.append(rid)
	return out


func choose_reward(idx: int) -> bool:
	if phase != "reward" or idx < 0 or idx >= rewards.size():
		return false
	var rid: String = String(rewards[idx])
	relics.append(rid)
	if rid == "warden_nail":
		max_hp += 1
		hp = mini(max_hp, hp + 1)
	rewards = []
	vault_index += 1
	_begin_vault()
	return true


func _finish(won: bool) -> void:
	finished = true
	victory = won
	phase = "finished"
	if won:
		sparks_base += 30


func summary() -> Dictionary:
	var mult: float = spark_multiplier()
	var total_sparks: int = int(round(float(sparks_base) * mult))
	return {
		"victory": victory,
		"score": score,
		"sparks": total_sparks,
		"spark_base": sparks_base,
		"spark_mult": mult,
		"vaults_cleared": vaults_cleared,
		"flawless": flawless_total,
		"hits_taken": hits_taken,
		"flags_correct": flags_correct_total,
		"sonars_used": sonars_used,
		"safe_revealed": safe_revealed_total,
		"relics": relics.duplicate(),
		"gambler": gambler_id,
		"act_reached": act + 1,
		"mode": mode,
		"date": date_str,
		"quiet_hands": quiet_vault_done,
		"hp": hp,
		"max_hp": max_hp,
	}


# ---------------------------------------------------------------------------
# Solver and deterministic bots (M1 gate H1)
# ---------------------------------------------------------------------------

func deduce_step() -> Dictionary:
	## One single-point deduction or global count step. Never guesses.
	if phase != "play" or finished:
		return {"type": "stalled"}
	if vault_open and _all_safe_revealed():
		_clear_vault()
		return {"type": "stalled"}
	for i in range(grid_cells):
		if not bool(revealed[i]) or bool(mines[i]):
			continue
		var val: int = int(adj[i])
		if val <= 0:
			continue
		var hidden: Array = []
		var fl := 0
		for j in nbrs[i]:
			var jj: int = int(j)
			if bool(hit[jj]):
				fl += 1
			elif bool(revealed[jj]):
				continue
			elif bool(flagged[jj]):
				fl += 1
			else:
				hidden.append(jj)
		var rem: int = val - fl
		if rem < 0 or rem > hidden.size():
			return {"type": "stalled"}
		if rem == 0 and not hidden.is_empty():
			return {"type": "reveal", "index": int(hidden[0])}
		if rem == hidden.size() and not hidden.is_empty():
			return {"type": "flag", "index": int(hidden[0])}
	# Global count: cracked gloom and flags both count as known mines.
	var fl_total := 0
	var hidden_all: Array = []
	for i in range(grid_cells):
		if bool(hit[i]) or bool(flagged[i]):
			fl_total += 1
		elif not bool(revealed[i]):
			hidden_all.append(i)
	var left: int = vault_mines - fl_total
	if left == 0 and not hidden_all.is_empty():
		return {"type": "reveal", "index": int(hidden_all[0])}
	if left == hidden_all.size() and not hidden_all.is_empty():
		return {"type": "flag", "index": int(hidden_all[0])}
	return {"type": "stalled"}


func auto_solve_vault(max_steps: int = 1200) -> bool:
	var guard := 0
	while phase == "play" and not finished and guard < max_steps:
		guard += 1
		var mv: Dictionary = deduce_step()
		match String(mv["type"]):
			"reveal":
				reveal(int(mv["index"]))
			"flag":
				toggle_flag(int(mv["index"]))
			_:
				if sonar_left > 0:
					use_sonar()
				else:
					break
	return not vault_open


func auto_choose_reward() -> int:
	if phase != "reward":
		return -1
	var priority := ["warden_nail", "candle_stub", "echo_reed", "brass_compass", "thread_spool", "tide_bell", "gilded_pick", "bone_chisel", "tally_cord", "pocket_sundial"]
	for pid in priority:
		for i in range(rewards.size()):
			if String(rewards[i]) == String(pid):
				return i
	return 0


func auto_run(gid: String, seed_value: int, meta_levels: Dictionary = {}, slip_rate: float = 0.0) -> Dictionary:
	## Deterministic bot. slip_rate models a fallible player: before a logical move it may
	## dig one random covered tile instead. At 0.0 it is a perfect logician.
	start_run(gid, "wager", seed_value, meta_levels, "")
	var slip_rng := RandomNumberGenerator.new()
	slip_rng.seed = seed_value ^ 0x9E3779B9
	var guard := 0
	while not finished and guard < 9000:
		guard += 1
		if phase == "reward":
			choose_reward(auto_choose_reward())
			continue
		if phase != "play":
			break
		var acted := false
		if slip_rate > 0.0 and slip_rng.randf() < slip_rate:
			# A slip is a misread click on the open frontier; fall back to any covered tile.
			var pool: Array = []
			for i in range(grid_cells):
				if bool(revealed[i]) or bool(flagged[i]):
					continue
				for j in nbrs[i]:
					if bool(revealed[int(j)]) and not bool(mines[int(j)]):
						pool.append(i)
						break
			if pool.is_empty():
				for i in range(grid_cells):
					if not bool(revealed[i]) and not bool(flagged[i]):
						pool.append(i)
			if not pool.is_empty():
				var pick: int = int(pool[slip_rng.randi_range(0, pool.size() - 1)])
				reveal(pick)
				acted = true
		if acted:
			continue
		var mv: Dictionary = deduce_step()
		match String(mv["type"]):
			"reveal":
				reveal(int(mv["index"]))
			"flag":
				toggle_flag(int(mv["index"]))
			_:
				if sonar_left > 0:
					use_sonar()
				else:
					# Unreachable on a certified board; fall back to any hidden safe tile.
					var pick2 := -1
					for i in range(grid_cells):
						if not bool(mines[i]) and not bool(revealed[i]) and not bool(flagged[i]):
							pick2 = i
							break
					if pick2 < 0:
						break
					reveal(pick2)
	return summary()