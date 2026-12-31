extends RefCounted

## 3-Archetype Tactical AI Controller for Mortar Roulette (迫擊砲點名):
## - ARCH_GREEDY (贪金赌徒): loves diving onto Gold Pallets & bombing score-leader hot zones
## - ARCH_HUNTER (记仇老六): remembers who blasted them & targets their / score leader's likely cells
## - ARCH_GHOST  (苟命专家): hides in quiet edge/corner tiles while bombing Gold Pallets to harvest greed
## Supports 2-step timing (locks Step 1 dodge early so teammates see dodge arrows, then locks Step 2 mortar)
## and full team-party coordination (avoids bombing teammate dodge tiles).

const ARCH_GREEDY := 0
const ARCH_HUNTER := 1
const ARCH_GHOST := 2

var _brains: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func reset_match(players: Dictionary, seed_val: int) -> void:
	_brains.clear()
	_rng.seed = int(seed_val) ^ 0xA47013
	var nids: Array = players.keys()
	nids.sort()
	for idx in range(nids.size()):
		var nid: int = int(nids[idx])
		_brains[nid] = {
			"archetype": idx % 3,
			"grudge_nid": 0,
			"step1_at": 0.65,
			"step2_at": 1.35,
			"step1_done": false,
			"step2_done": false,
		}


func reset_round(round_idx: int, players: Dictionary, seed_val: int) -> void:
	_rng.seed = int(seed_val) + round_idx * 7919 + 331
	var nids: Array = players.keys()
	nids.sort()
	for raw_nid in nids:
		var nid: int = int(raw_nid)
		if not _brains.has(nid):
			_brains[nid] = {"archetype": _rng.randi_range(0, 2), "grudge_nid": 0}
		var b: Dictionary = _brains[nid] as Dictionary
		var t1: float = _rng.randf_range(0.35, 1.15)
		b["step1_at"] = t1
		b["step2_at"] = t1 + _rng.randf_range(0.35, 1.15)
		b["step1_done"] = false
		b["step2_done"] = false


func get_archetype(nid: int) -> int:
	if not _brains.has(nid):
		return ARCH_GREEDY
	return int((_brains[nid] as Dictionary).get("archetype", ARCH_GREEDY))


func record_grudge(victim_nid: int, attacker_nid: int) -> void:
	if victim_nid == attacker_nid or attacker_nid == 0:
		return
	if _brains.has(victim_nid):
		(_brains[victim_nid] as Dictionary)["grudge_nid"] = attacker_nid


func _intact_cells(grid_size: int, craters: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for gy in range(grid_size):
		for gx in range(grid_size):
			var c := Vector2i(gx, gy)
			if not craters.has(c):
				out.append(c)
	return out


func _pick_weighted_cell(scored: Array) -> Vector2i:
	if scored.is_empty():
		return Vector2i(0, 0)
	var total: float = 0.0
	for raw in scored:
		total += maxf(0.05, float((raw as Dictionary)["w"]))
	var roll: float = _rng.randf() * total
	var acc: float = 0.0
	for raw in scored:
		var d: Dictionary = raw as Dictionary
		acc += maxf(0.05, float(d["w"]))
		if roll <= acc:
			return d["cell"] as Vector2i
	return (scored[0] as Dictionary)["cell"] as Vector2i


func _is_corner_or_edge(c: Vector2i, grid_size: int) -> bool:
	return c.x == 0 or c.y == 0 or c.x == grid_size - 1 or c.y == grid_size - 1


func _choose_dodge_cell(
	nid: int,
	arch: int,
	grid_size: int,
	craters: Dictionary,
	gold_cells: Array,
	players: Dictionary,
	team_active: bool
) -> Vector2i:
	var intact: Array[Vector2i] = _intact_cells(grid_size, craters)
	if intact.is_empty():
		return Vector2i(0, 0)
	var me: Dictionary = players[nid] as Dictionary
	var my_cell: Vector2i = me.get("cell", Vector2i(0, 0)) as Vector2i
	var my_team: int = int(me.get("team_id", 0))

	# Track already-claimed teammate dodge tiles to spread out nicely
	var mate_cells: Dictionary = {}
	if team_active and my_team > 0:
		for raw_oid in players.keys():
			var oid: int = int(raw_oid)
			if oid == nid:
				continue
			var op: Dictionary = players[raw_oid] as Dictionary
			if bool(op.get("alive", true)) and int(op.get("team_id", 0)) == my_team and bool(op.get("step1_locked", false)):
				var mc: Vector2i = op.get("move_cell", Vector2i(-1, -1)) as Vector2i
				if mc.x >= 0:
					mate_cells[mc] = true

	var scored: Array = []
	for c in intact:
		var is_gold: bool = gold_cells.has(c)
		var is_edge: bool = _is_corner_or_edge(c, grid_size)
		var w: float = 1.0
		if arch == ARCH_GREEDY:
			w = 4.2 if is_gold else (1.1 if not is_edge else 0.75)
		elif arch == ARCH_HUNTER:
			w = 1.6 if is_gold else (1.3 if is_edge else 1.1)
		else: # ARCH_GHOST
			w = 0.45 if is_gold else (2.8 if is_edge else 0.9)
		if c == my_cell:
			w *= 0.85
		if mate_cells.has(c) and not is_gold:
			w *= 0.55
		w += _rng.randf_range(0.0, 0.55)
		scored.append({"cell": c, "w": w})
	return _pick_weighted_cell(scored)


func _choose_bomb_cell(
	nid: int,
	arch: int,
	move_cell: Vector2i,
	grid_size: int,
	craters: Dictionary,
	gold_cells: Array,
	players: Dictionary,
	team_active: bool,
	is_cross: bool,
	cfg_script
) -> Vector2i:
	var intact: Array[Vector2i] = _intact_cells(grid_size, craters)
	var candidates: Array[Vector2i] = []
	for c in intact:
		if c != move_cell:
			candidates.append(c)
	if candidates.is_empty():
		return intact[0] if not intact.is_empty() else Vector2i(0, 0)

	var me: Dictionary = players[nid] as Dictionary
	var my_team: int = int(me.get("team_id", 0))
	var grudge_nid: int = int((_brains.get(nid, {}) as Dictionary).get("grudge_nid", 0))

	# Identify current score leader among enemies + known teammate dodge cells
	var leader_nid: int = 0
	var leader_gold: int = -1
	var mate_dodge_cells: Dictionary = {}
	var enemy_prev_cells: Dictionary = {}
	for raw_oid in players.keys():
		var oid: int = int(raw_oid)
		if oid == nid:
			continue
		var op: Dictionary = players[raw_oid] as Dictionary
		if not bool(op.get("alive", true)):
			continue
		var oteam: int = int(op.get("team_id", 0))
		if team_active and my_team > 0 and oteam == my_team:
			var mc: Vector2i = op.get("move_cell", Vector2i(-1, -1)) as Vector2i
			if bool(op.get("step1_locked", false)) and mc.x >= 0:
				mate_dodge_cells[mc] = true
			continue
		var ec: Vector2i = op.get("cell", Vector2i(-1, -1)) as Vector2i
		if ec.x >= 0:
			enemy_prev_cells[ec] = int(enemy_prev_cells.get(ec, 0)) + 1
		var og: int = int(op.get("total_gold", 0))
		if og > leader_gold:
			leader_gold = og
			leader_nid = oid

	var focus_nid: int = grudge_nid if (arch == ARCH_HUNTER and grudge_nid != 0 and players.has(grudge_nid) and bool((players[grudge_nid] as Dictionary).get("alive", false)) and not (team_active and my_team > 0 and int((players[grudge_nid] as Dictionary).get("team_id", 0)) == my_team)) else leader_nid
	var focus_cell: Vector2i = (players[focus_nid] as Dictionary).get("cell", Vector2i(-1, -1)) as Vector2i if (focus_nid != 0 and players.has(focus_nid)) else Vector2i(-1, -1)

	var scored: Array = []
	for c in candidates:
		var blast_area: Array = cfg_script.cross_cells(c, grid_size) if is_cross else [c]
		var w: float = 1.0
		var hits_self_arm: bool = is_cross and blast_area.has(move_cell)
		var hits_mate: bool = false
		var gold_hits: int = 0
		var focus_near: bool = false
		var prev_enemy_hits: int = 0

		for raw_bc in blast_area:
			var bc: Vector2i = raw_bc as Vector2i
			if gold_cells.has(bc):
				gold_hits += 1
			if mate_dodge_cells.has(bc):
				hits_mate = true
			if enemy_prev_cells.has(bc):
				prev_enemy_hits += int(enemy_prev_cells[bc])
			if focus_cell.x >= 0 and (bc == focus_cell or absi(bc.x - focus_cell.x) + absi(bc.y - focus_cell.y) <= 1):
				focus_near = true

		if arch == ARCH_GHOST:
			w += float(gold_hits) * 4.4
			w += float(prev_enemy_hits) * 0.7
		elif arch == ARCH_HUNTER:
			w += float(gold_hits) * 2.0
			if focus_near:
				w += 3.6
			w += float(prev_enemy_hits) * 1.1
		else: # ARCH_GREEDY
			w += float(gold_hits) * 2.8
			if focus_near:
				w += 2.0
			w += float(prev_enemy_hits) * 0.9

		if is_cross:
			# Reward central cross placements that cover more intact tiles
			var intact_cov: int = 0
			for raw_bc2 in blast_area:
				if not craters.has(raw_bc2 as Vector2i):
					intact_cov += 1
			w += float(intact_cov) * 0.75
		if hits_self_arm:
			w *= 0.08
		if hits_mate:
			w *= 0.20

		w += _rng.randf_range(0.0, 0.85)
		scored.append({"cell": c, "w": w})

	return _pick_weighted_cell(scored)


func compute_choose_step(
	nid: int,
	phase_elapsed: float,
	grid_size: int,
	craters: Dictionary,
	gold_cells: Array,
	players: Dictionary,
	team_active: bool,
	is_cross: bool,
	cfg_script
) -> Dictionary:
	if not players.has(nid):
		return {}
	var me: Dictionary = players[nid] as Dictionary
	if not bool(me.get("alive", true)) or bool(me.get("locked_in", false)):
		return {}
	if not _brains.has(nid):
		_brains[nid] = {
			"archetype": ARCH_GREEDY,
			"grudge_nid": 0,
			"step1_at": 0.65,
			"step2_at": 1.35,
			"step1_done": false,
			"step2_done": false,
		}
	var b: Dictionary = _brains[nid] as Dictionary
	var arch: int = int(b.get("archetype", ARCH_GREEDY))

	if not bool(b.get("step1_done", false)) and phase_elapsed >= float(b.get("step1_at", 0.65)):
		var m_cell: Vector2i = _choose_dodge_cell(nid, arch, grid_size, craters, gold_cells, players, team_active)
		b["step1_done"] = true
		return {
			"kind": "step1",
			"move_cell": m_cell,
		}

	if bool(b.get("step1_done", false)) and not bool(b.get("step2_done", false)) and phase_elapsed >= float(b.get("step2_at", 1.35)):
		var cur_move: Vector2i = me.get("move_cell", Vector2i(-1, -1)) as Vector2i
		if cur_move.x < 0 or craters.has(cur_move):
			cur_move = _choose_dodge_cell(nid, arch, grid_size, craters, gold_cells, players, team_active)
		var b_cell: Vector2i = _choose_bomb_cell(nid, arch, cur_move, grid_size, craters, gold_cells, players, team_active, is_cross, cfg_script)
		b["step2_done"] = true
		return {
			"kind": "lock",
			"move_cell": cur_move,
			"bomb_cell": b_cell,
		}

	return {}
