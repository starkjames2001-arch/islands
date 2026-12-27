extends SceneTree
## Measures the last battle of whole wars that the computer plays on both sides. One row for each war, then the medians.
## godot --headless --path . --script tests/duel.gd -- <level> <first seed> <count> [folder] [from]
## With a folder it stores each war at the moment when the shield falls. With "from" it starts there: much faster, to try numbers.
## fight: seconds from the first hit between the carriers without the shield to the end. lead: how often the lead in hull changes
## (in brackets: only leads of 3% or more). hull: what the winner has left. rounds: how often the enemy ran away, and 1.


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rows: Array[Dictionary] = []
	for k in range(int(a[1]), int(a[1]) + int(a[2])):
		var row := _war(a[0], k, a[3] if a.size() > 3 else "", a.size() > 4)
		rows.append(row)
		print("%s %d %s" % [a[0], k, JSON.stringify(row)])
	var duels := rows.filter(func(r: Dictionary) -> bool: return r.fight >= 0.0)
	print("%s: %d of %d won, %d without an end, longest %.1f min, %d duels: fight %d s (%d to %d), lead changes in %d (%d), rounds %s" % [
		a[0], rows.filter(func(r: Dictionary) -> bool: return r.win == 1).size(), rows.size(), rows.filter(func(r: Dictionary) -> bool: return r.win < 0).size(),
		_list(rows, "min").back(), duels.size(), _middle(duels), _list(duels, "fight").front() if not duels.is_empty() else 0, _list(duels, "fight").back() if not duels.is_empty() else 0,
		duels.filter(func(r: Dictionary) -> bool: return r.lead > 0).size(), duels.filter(func(r: Dictionary) -> bool: return r.lead3 > 0).size(), _list(duels, "rounds")])
	quit()


func _list(rows: Array, key: String) -> Array:
	var out := rows.map(func(r: Dictionary) -> float: return r[key])
	out.sort()
	return out


func _middle(rows: Array) -> float:
	return _list(rows, "fight")[rows.size() / 2] if not rows.is_empty() else -1.0


func _war(level: String, k: int, folder: String, from: bool) -> Dictionary:
	var file := "%s/%s_%d.war" % [folder, level, k]
	var s: Sim = null
	var stored := false
	if from and FileAccess.file_exists(file):
		s = Save.unpack(FileAccess.open(file, FileAccess.READ).get_var())
		stored = true
	if s == null:
		s = Sim.new(level, k * 77, true)
	var me := s.carrier(0)
	var foe := s.carrier(1)
	var row := {"win": -1, "min": 0.0, "open": -1.0, "fight": -1.0, "lead": 0, "lead3": 0, "rounds": 1, "left": 0, "own": [], "hull": [], "ev": []}
	var first := -1.0
	var was := 0
	var was3 := 0
	while s.over == null and s.t < 4500.0:
		s.step()
		if row.open < 0.0 and not s.shielded(foe):
			row.open = snappedf(s.t, 0.1)
			row.own = [WarLog.held(s), s.islands.filter(func(i: Island) -> bool: return i.owner == 1).size()]
			if folder != "" and not stored:
				FileAccess.open(file, FileAccess.WRITE).store_var(Save.pack(s))
		for e in s.events:
			if first >= 0.0 and (e.type == "flee" or e.type == "say" and "carrier" in e.text):
				row.ev.append("%d %s" % [s.t - first, "FLEE" if e.type == "flee" else e.text.left(40)])
			if e.type == "flee":
				row.rounds += 1
		s.events.clear()
		for c: Ent in [me, foe]:
			if s.shielded(foe) and first >= 0.0 and s.t - s.duel.get("open", s.t) > 60.0: # Kettle is hers again: only the last battle counts
				first = -1.0
				row.merge({"lead": 0, "lead3": 0, "rounds": 1, "hull": [], "ev": []}, true)
				was = 0
				was3 = 0
			if not s.shielded(foe) and first < 0.0 and s.t - c.hurt < 0.05 and s.ent(c.from_id) in [me, foe]:
				first = s.t
		if first >= 0.0:
			var gap := me.hp / me.hp_max - foe.hp / foe.hp_max
			if s.t - maxf(me.hurt, foe.hurt) < 0.05 and gap != 0.0:
				var now := 1 if gap > 0.0 else -1
				row.lead += int(was != 0 and now != was)
				was = now
			if absf(gap) >= 0.03:
				var now := 1 if gap > 0.0 else -1
				row.lead3 += int(was3 != 0 and now != was3)
				was3 = now
			if roundi((s.t - first) * 10.0) % 200 == 0:
				row.hull.append("%d/%d" % [roundi(100.0 * me.hp / me.hp_max), roundi(100.0 * foe.hp / foe.hp_max)])
	row.min = snappedf(s.t / 60.0, 0.1)
	if s.over != null:
		row.win = int(s.over.win)
		row.left = roundi(100.0 * maxf(me.hp / me.hp_max, foe.hp / foe.hp_max))
	if first >= 0.0:
		row.fight = roundf(s.t - first)
	row.hull = " ".join(row.hull)
	return row
