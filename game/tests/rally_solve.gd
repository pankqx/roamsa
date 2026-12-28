extends Node
## Learns to drive rally levels, to prove that they can be finished and to see how hard they are.
##   godot --headless --path game --fixed-fps 60 res://tests/rally_solve.tscn -- all|first_gear,other_level [rounds] [write]
## With "write" the best drive is stored in data/rally.json, where the tests replay it.

const CROWD := 28

var lab: RallyLab


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	lab = RallyLab.new()
	add_child(lab)
	await get_tree().physics_frame
	seed(5)
	var rounds := int(args[1]) if args.size() > 1 else 25
	var found := {}
	for level: Dictionary in Rally.levels():
		if args[0] != "all" and String(level["id"]) not in args[0].split(","):
			continue
		var best := await _solve(level, rounds)
		if not best.is_empty():
			found[level["id"]] = best
	if "write" in args:
		_write(found)
	get_tree().quit()


func _solve(level: Dictionary, rounds: int) -> Array:
	var pool: Array = [{"drive": [[1, 60.0]], "score": -1e9, "at": 0.0}]
	if level.has("drive"):
		pool.append({"drive": level["drive"], "score": -1e9, "at": 0.0})
	var winners: Array = []
	var why := {}
	for round_number in rounds:
		var drives: Array = []
		if round_number == 0:
			for old: Dictionary in pool:
				drives.append(old["drive"])
		while drives.size() < CROWD:
			drives.append(_child(pool[mini(int(absf(randfn(0.0, 2.2))), pool.size() - 1)]))
		var results := await lab.run(level, drives)
		for i in results.size():
			var r: Dictionary = results[i]
			if not r["done"]:
				why[r["why"]] = int(why.get(r["why"], 0)) + 1
			pool.append({"drive": drives[i], "score": 1000.0 - r["time"] if r["done"] else r["best"], "at": r["time"] if r["done"] else r["at"], "done": r["done"]})
			if r["done"]:
				winners.append({"drive": _until(drives[i], r["time"]), "time": r["time"]})
		pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
		pool = pool.slice(0, 7)
		if winners.size() >= 12:
			break
	if winners.is_empty():
		print("%-16s NOT SOLVED  furthest %.1f of %.1f  %s" % [level["id"], pool[0]["score"], level["finish"][0], why])
		print("    best drive ", pool[0]["drive"].slice(0, 12))
		return []
	# The most forgiving drive wins, not the fastest.
	var best := {}
	winners.shuffle()
	for winner: Dictionary in winners.slice(0, 6):
		var tries: Array = []
		for i in 20:
			tries.append(RallyLab.shaky(winner["drive"]))
		var again := await lab.run(level, tries)
		winner["rate"] = again.filter(func(r: Dictionary) -> bool: return r["done"]).size() / 20.0
		if best.is_empty() or winner["rate"] > best["rate"]:
			best = winner
	print("%-16s solved  %.1f s  forgiving %d%%  parts %d  crashes %s" % [level["id"], best["time"], roundi(best["rate"] * 100), best["drive"].size(), why])
	return best["drive"]


func _child(parent: Dictionary) -> Array:
	if not parent.has("done") and randf() < 0.5:
		return _tail([], 6.0)
	if parent.get("done", false) and randf() < 0.6:
		return RallyLab.shaky(parent["drive"], 0.12)
	var keep := maxf(0.0, float(parent["at"]) - randf_range(0.1, 3.2))
	return _tail(_until(parent["drive"], keep), 5.0)


func _until(drive: Array, seconds: float) -> Array:
	var out: Array = []
	var left := seconds
	for part: Array in drive:
		if left <= 0.02:
			break
		out.append([part[0], snappedf(minf(float(part[1]), left), 0.01)])
		left -= float(part[1])
	return out


func _tail(drive: Array, seconds: float) -> Array:
	var left := seconds
	while left > 0.0:
		var roll := randf()
		if randf() < 0.13:
			# Stop and wait for something.
			drive.append_array([[-1, snappedf(randf_range(0.15, 0.7), 0.01)], [0, snappedf(randf_range(0.6, 5.0), 0.01)]])
			left -= 1.0
		var part := [1 if roll < 0.62 else (0 if roll < 0.80 else -1), snappedf(randf_range(0.08, 1.3) if randf() < 0.75 else randf_range(1.3, 3.5), 0.01)]
		if not drive.is_empty() and drive[drive.size() - 1][0] == part[0]:
			drive[drive.size() - 1][1] = float(drive[drive.size() - 1][1]) + part[1]
		else:
			drive.append(part)
		left -= part[1]
	if drive[drive.size() - 1][0] != 1:
		drive.append([1, 6.0])
	return drive


## Change only the "drive" line of each level, so the file stays readable.
func _write(found: Dictionary) -> void:
	var file := "res://data/rally.json"
	var lines := FileAccess.get_file_as_string(file).split("\n")
	var out: PackedStringArray = []
	var id := ""
	for line in lines:
		var at := line.find("{\"id\": \"")
		if at >= 0:
			id = line.substr(at + 8).get_slice("\"", 0)
		if line.strip_edges().begins_with("\"drive\"") and found.has(id):
			continue
		if line.strip_edges().begins_with("\"pieces\"") and found.has(id):
			out.append("      \"drive\": %s," % JSON.stringify(found[id]))
		out.append(line)
	var writer := FileAccess.open(file, FileAccess.WRITE)
	writer.store_string("\n".join(out))
