extends SceneTree
const E = preload("res://scripts/engine.gd")

func _initialize() -> void:
	var full := {"wax": 1, "wick": 4, "survey": 3, "echo": 2, "ward": 1, "purse": 3}
	var partial := {"wax": 1, "wick": 2, "survey": 1, "echo": 1, "ward": 1, "purse": 1}
	for label in ["fresh", "partial", "full"]:
		var meta: Dictionary = {} if label == "fresh" else (partial if label == "partial" else full)
		for gid in ["mira", "bram", "ysolde"]:
			for slip in [0.0, 0.10, 0.13]:
				var wins := 0
				var total_score := 0
				var total_sparks := 0
				var vaults := 0
				for i in range(100):
					var e = E.new()
					var sum: Dictionary = e.auto_run(gid, 8000 + i, meta, slip)
					if bool(sum["victory"]):
						wins += 1
					total_score += int(sum["score"])
					total_sparks += int(sum["sparks"])
					vaults += int(sum["vaults_cleared"])
				print("%s %s slip=%.2f win=%d/100 (%.0f%%) score=%d sparks=%d vaults=%.1f" % [label, gid, slip, wins, float(wins), total_score / 100, total_sparks / 100, float(vaults) / 100.0])
	quit(0)
