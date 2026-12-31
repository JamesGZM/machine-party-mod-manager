extends RefCounted

## Continuous WASD + Directional Power-Shove Bot AI for Catwalk Shove (脆皮钢桥):
## - ARCH_COWARD (缩头老六): feints at unknown row border and lines up Space shoves to push rivals onto fake plates or into holes.
## - ARCH_DAREDEVIL (莽夫先锋): charges straight across unknown plates at full 4.6 m/s for +$30 trailblazer & +$120 #1.
## - ARCH_OPPORTUNIST (跟风复仇者): weaves safely around broken holes and tracks/retaliates against the rival who last shoved it.
## Never cheats on unrevealed rows, never shoves teammates, and flees back-row collapse warnings immediately.

const ARCH_COWARD := 0
const ARCH_DAREDEVIL := 1
const ARCH_OPPORTUNIST := 2

var _brains: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func reset_match(players: Dictionary, seed_val: int) -> void:
	_brains.clear()
	_rng.seed = int(seed_val) ^ 0xCA7B07
	var nids: Array = players.keys()
	nids.sort()
	for idx in range(nids.size()):
		var nid: int = int(nids[idx])
		var arch: int = (idx + _rng.randi_range(0, 2)) % 3
		_brains[nid] = {
			"archetype": arch,
			"grudge_nid": 0,
			"preferred_side": _rng.randi_range(0, 1),
			"guess_row": -1,
			"hesitate_timer": 0.0,
			"feint_phase": _rng.randf_range(0.0, TAU),
			"lane_bias_x": _rng.randf_range(-0.42, 0.42),
		}


func get_archetype(nid: int) -> int:
	if not _brains.has(nid):
		return ARCH_DAREDEVIL
	return int((_brains[nid] as Dictionary).get("archetype", ARCH_DAREDEVIL))


func record_shoved(victim_nid: int, attacker_nid: int) -> void:
	if not _brains.has(victim_nid) or attacker_nid <= 0 or attacker_nid == victim_nid:
		return
	var b: Dictionary = _brains[victim_nid] as Dictionary
	b["grudge_nid"] = attacker_nid


func _find_best_enemy_to_shove(
	nid: int,
	my_pos: Vector3,
	my_fwd: Vector3,
	players: Dictionary,
	team_active: bool,
	grudge_nid: int,
	max_dist: float
) -> Dictionary:
	var me: Dictionary = players[nid] as Dictionary
	var my_team: int = int(me.get("team_id", 0))
	var best_id: int = 0
	var best_score: float = -9999.0
	var best_vec := Vector3.ZERO
	var in_cone: bool = false

	for raw_oid in players.keys():
		var oid: int = int(raw_oid)
		if oid == nid:
			continue
		var op: Dictionary = players[raw_oid] as Dictionary
		if not bool(op.get("connected", true)):
			continue
		var ost: int = int(op.get("state", 0))
		if ost != 0: # ST_RUN only
			continue
		if float(op.get("spawn_shield", 0.0)) > 0.0:
			continue
		if team_active and my_team > 0 and int(op.get("team_id", 0)) == my_team:
			continue
		var op_pos: Vector3 = op.get("pos", Vector3.ZERO) as Vector3
		var diff := Vector3(op_pos.x - my_pos.x, 0.0, op_pos.z - my_pos.z)
		var dist: float = diff.length()
		if dist > max_dist or dist < 0.01:
			continue
		var dir_n: Vector3 = diff / dist
		var dot_f: float = my_fwd.dot(dir_n)
		var score: float = (max_dist - dist) * 2.5
		if oid == grudge_nid:
			score += 4.5
		# Bonus if enemy is closer to front edge (-Z) so we can shove them onto next row!
		if op_pos.z <= my_pos.z + 0.35:
			score += 1.8
		if dot_f >= 0.58 and dist <= 1.50:
			score += 3.0
		if score > best_score:
			best_score = score
			best_id = oid
			best_vec = dir_n
			in_cone = (dist <= 1.48 and (dot_f >= 0.58 or dist <= 0.48))

	return {"nid": best_id, "dir": best_vec, "in_cone": in_cone}


func compute_control(
	nid: int,
	dt: float,
	race_elapsed: float,
	players: Dictionary,
	rows_state: Array,
	bridge_rows: int,
	team_active: bool,
	cfg
) -> Dictionary:
	if not players.has(nid):
		return {"move_dir": Vector2.ZERO, "shove": false}
	var me: Dictionary = players[nid] as Dictionary
	if int(me.get("state", 0)) != int(cfg.ST_RUN) or not bool(me.get("connected", true)):
		return {"move_dir": Vector2.ZERO, "shove": false}

	if not _brains.has(nid):
		_brains[nid] = {
			"archetype": ARCH_DAREDEVIL,
			"grudge_nid": 0,
			"preferred_side": _rng.randi_range(0, 1),
			"guess_row": -1,
			"hesitate_timer": 0.0,
			"feint_phase": 0.0,
			"lane_bias_x": 0.0,
		}
	var b: Dictionary = _brains[nid] as Dictionary
	var arch: int = int(b["archetype"])
	var grudge_nid: int = int(b["grudge_nid"])
	var my_pos: Vector3 = me.get("pos", Vector3.ZERO) as Vector3
	var my_yaw: float = float(me.get("yaw", 0.0))
	var my_fwd := Vector3(-sin(my_yaw), 0.0, -cos(my_yaw))
	var cur_row: int = int(cfg.row_index_for_z(my_pos.z, bridge_rows))
	var finish_row: int = int(cfg.finish_row_index(bridge_rows))
	var can_shove: bool = float(me.get("shove_cd", 0.0)) <= 0.0

	# Current row collapse urgency check
	var cur_warn: bool = (cur_row >= 0 and cur_row < rows_state.size() and int((rows_state[cur_row] as Dictionary).get("warn_state", 0)) == int(cfg.ROW_WARNING))
	var next_row: int = cur_row + 1
	var next_unknown: bool = (next_row >= 1 and next_row <= bridge_rows and int((rows_state[next_row] as Dictionary).get("revealed_safe", -1)) < 0)

	# 1. Opportunistic / predatory shove check (aligned with Space cone!)
	var hunt_range: float = 2.35 if (arch == ARCH_COWARD or (arch == ARCH_OPPORTUNIST and grudge_nid > 0)) else 1.55
	var rival_info: Dictionary = _find_best_enemy_to_shove(nid, my_pos, my_fwd, players, team_active, grudge_nid, hunt_range)
	var rival_id: int = int(rival_info["nid"])
	var rival_in_cone: bool = bool(rival_info["in_cone"])
	var rival_dir: Vector3 = rival_info["dir"] as Vector3

	if can_shove and rival_id > 0 and rival_in_cone:
		var want_shove: bool = false
		if next_unknown:
			want_shove = (arch == ARCH_COWARD) or (arch == ARCH_OPPORTUNIST) or (_rng.randf() < 0.35)
		else:
			want_shove = (rival_id == grudge_nid) or (arch == ARCH_COWARD and not cur_warn) or (_rng.randf() < 0.18)
		if want_shove:
			return {"move_dir": Vector2(rival_dir.x, rival_dir.z), "shove": true}

	# 2. Target waypoint selection along the flush twin-plate bridge
	var target_x: float = float(b["lane_bias_x"])
	var target_z: float = float(cfg.finish_line_z(bridge_rows)) - 0.8

	if cur_row >= bridge_rows:
		# Straight sprint across the Golden Finish Gate!
		target_x = clampf(my_pos.x, -1.8, 1.8)
		target_z = float(cfg.finish_line_z(bridge_rows)) - 0.9
	else:
		var next_info: Dictionary = rows_state[next_row] as Dictionary
		var rev_safe: int = int(next_info.get("revealed_safe", -1))

		# Stay safely inside current row's solid side before crossing into next row (prevents walking into adjacent broken holes!)
		var cur_safe_x: float = my_pos.x
		if cur_row >= 1 and cur_row <= bridge_rows:
			var c_info: Dictionary = rows_state[cur_row] as Dictionary
			var c_rev: int = int(c_info.get("revealed_safe", -1))
			if c_rev >= 0:
				cur_safe_x = (-float(cfg.LANE_HALF_X) if c_rev == int(cfg.SIDE_LEFT) else float(cfg.LANE_HALF_X)) + float(b["lane_bias_x"]) * 0.65

		if rev_safe >= 0:
			# Next row is KNOWN SAFE: weave cleanly toward its safe lane center (diagonals use generous 0.32m support!)
			b["hesitate_timer"] = 0.0
			var next_x: float = (-float(cfg.LANE_HALF_X) if rev_safe == int(cfg.SIDE_LEFT) else float(cfg.LANE_HALF_X)) + float(b["lane_bias_x"]) * 0.55
			var border_z: float = float(cfg.row_z_min(cur_row, bridge_rows))
			# If switching lanes across a broken plate, aim right through the shared diagonal corner (x=0, border_z)!
			var need_cross: bool = (cur_row >= 1 and signf(cur_safe_x) != signf(next_x))
			if need_cross and my_pos.z > border_z + 0.18:
				target_x = 0.0
				target_z = border_z - 0.08
			else:
				target_x = next_x
				target_z = float(cfg.row_center_z(next_row, bridge_rows)) - 0.55
		else:
			# Next row is UNKNOWN!
			if int(b["guess_row"]) != next_row:
				b["guess_row"] = next_row
				b["preferred_side"] = _rng.randi_range(0, 1)
				b["hesitate_timer"] = 0.0
			var b_left: bool = bool(next_info.get("broken_left", false))
			var b_right: bool = bool(next_info.get("broken_right", false))
			var pick_side: int = int(b["preferred_side"])
			if b_left and not b_right:
				pick_side = int(cfg.SIDE_RIGHT)
			elif b_right and not b_left:
				pick_side = int(cfg.SIDE_LEFT)

			var front_edge_z: float = float(cfg.row_z_min(cur_row, bridge_rows)) + 0.45
			var wait_limit: float = 0.0
			if arch == ARCH_COWARD:
				wait_limit = 2.4 if rival_id > 0 else 1.15
			elif arch == ARCH_OPPORTUNIST:
				wait_limit = 0.85
			else:
				wait_limit = 0.05

			if not cur_warn and float(b["hesitate_timer"]) < wait_limit and my_pos.z <= front_edge_z + 0.45:
				b["hesitate_timer"] = float(b["hesitate_timer"]) + dt
				# Coward actively stalks nearby rival to line up a Space shove!
				if can_shove and rival_id > 0 and (arch == ARCH_COWARD or (arch == ARCH_OPPORTUNIST and rival_id == grudge_nid)):
					return {"move_dir": Vector2(rival_dir.x, rival_dir.z), "shove": false}
				# Edge stop-and-go feint right in front of the unknown border!
				var feint_w: float = sin(race_elapsed * 4.5 + float(b["feint_phase"]))
				target_x = clampf(cur_safe_x + feint_w * 0.45, -2.1, 2.1)
				target_z = front_edge_z + (0.18 if feint_w > 0.0 else -0.04)
			else:
				# Commit onto the chosen unknown steel plate!
				var commit_x: float = -float(cfg.LANE_HALF_X) if pick_side == int(cfg.SIDE_LEFT) else float(cfg.LANE_HALF_X)
				var need_diag: bool = (cur_row >= 1 and signf(cur_safe_x) != signf(commit_x))
				var border_u: float = float(cfg.row_z_min(cur_row, bridge_rows))
				if need_diag and my_pos.z > border_u + 0.22:
					target_x = 0.0
					target_z = border_u - 0.05
				else:
					target_x = commit_x
					target_z = float(cfg.row_center_z(next_row, bridge_rows)) - 0.25

	var to_t := Vector2(target_x - my_pos.x, target_z - my_pos.z)
	if to_t.length_squared() < 0.04:
		return {"move_dir": Vector2.ZERO, "shove": false}
	return {"move_dir": to_t.normalized(), "shove": false}
