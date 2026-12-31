extends RefCounted

## Strict 90-Degree Orthogonal Robotic NPC Controller & Theatrical 3-Archetype Bot AI
## for Factory Impostor (冒牌工人):
## - NPC Dummies: 100% STRICT cardinal-axis (N/S/E/W) robot locomotion at WALK_SPEED (3.2 m/s),
##   zero diagonal cuts, crisp 90-deg turns, 1.4-2.9s rhythmic station pauses, and INSTANT
##   synchronized salute-freeze facing the camera during Boss Inspection!
## - ARCH_ACTOR    (老戏骨影帝): walks cleanly like an NPC, nails Boss Inspections, sneaks
##   clock-ins, and swiftly hunts down anyone flashing a red siren or sparking a clock.
## - ARCH_PARANOID (疑神疑鬼保安): aggressively patrols active punch clocks; jumps on diagonal
##   movers & clock sparkers (and occasionally panics and punches a nearby dummy -> comic siren!).
## - ARCH_RUSHER   (打卡狂魔): greedily cuts diagonally toward active punch clocks (readable human
##   tell!), sometimes brakes slightly late on Boss Inspection, and dives into NPC crowds to escape.
## Zero cheating: Bots deduce strictly from observable cues (red sirens, clock sparks/alerts,
## diagonal walking, punches) and only know own teammates' actor_ids in team mode.

const ARCH_ACTOR := 0
const ARCH_PARANOID := 1
const ARCH_RUSHER := 2

var _brains: Dictionary = {} # nid -> Dictionary
var _suspicion: Dictionary = {} # actor_id -> float
var _last_dirs: Dictionary = {} # actor_id -> Vector2
var _rng := RandomNumberGenerator.new()


func reset_match(players: Dictionary, seed_val: int) -> void:
	_brains.clear()
	_suspicion.clear()
	_last_dirs.clear()
	_rng.seed = int(seed_val) ^ 0x51F04C
	var nids: Array = players.keys()
	nids.sort()
	for i in range(nids.size()):
		var nid: int = int(nids[i])
		var arch: int = i % 3
		_brains[nid] = {
			"archetype": arch,
			"mode": "clock" if arch == ARCH_RUSHER else "patrol",
			"target_wp": -1,
			"target_clock": -1,
			"hunt_actor": 0,
			"pause_timer": _rng.randf_range(0.25, 0.95),
			"decision_timer": _rng.randf_range(0.10, 0.35),
			"insp_react_delay": 0.0,
			"insp_rolled_for_cycle": -1,
		}


func get_archetype(nid: int) -> int:
	if _brains.has(nid):
		return int((_brains[nid] as Dictionary).get("archetype", ARCH_ACTOR))
	return ARCH_ACTOR


func init_npc_brain(_actor_id: int, waypoints: Array, rng: RandomNumberGenerator) -> Dictionary:
	var wp_idx: int = rng.randi_range(0, maxi(0, waypoints.size() - 1))
	var card_yaw: float = float(rng.randi_range(0, 3)) * (PI * 0.5)
	return {
		"target_wp": wp_idx,
		"pause_timer": rng.randf_range(0.35, 1.80),
		"l_mid": Vector3.ZERO,
		"use_l_mid": false,
		"look_yaw": card_yaw,
		"stuck_timer": 0.0,
	}


static func _snap_cardinal_yaw(dx: float, dz: float) -> float:
	if absf(dx) >= absf(dz):
		return (PI * 0.5) if dx >= 0.0 else (-PI * 0.5)
	return 0.0 if dz >= 0.0 else PI


func step_npc_dummy(
	actor: Dictionary,
	dt: float,
	waypoints: Array,
	half_x: float,
	half_z: float,
	obstacles: Array,
	inspection_state: int,
	cfg_script,
	rng: RandomNumberGenerator
) -> void:
	## 100% STRICT cardinal-axis (N/S/E/W) robot patrol + instant Boss Inspection freeze!
	var brain: Dictionary = actor["npc_brain"] as Dictionary
	if waypoints.is_empty():
		actor["moving"] = false
		return

	# During Boss Inspection FREEZE: EVERY NPC dummy snaps instantly to crisp attention facing camera!
	if inspection_state == int(cfg_script.INSP_FREEZE):
		actor["moving"] = false
		actor["vel"] = Vector3.ZERO
		actor["yaw"] = lerp_angle(float(actor["yaw"]), 0.0, clampf(dt * 18.0, 0.0, 1.0))
		return

	var pos: Vector3 = actor["pos"] as Vector3
	var pause_t: float = float(brain.get("pause_timer", 0.0))
	if pause_t > 0.0:
		pause_t = maxf(0.0, pause_t - dt)
		brain["pause_timer"] = pause_t
		actor["moving"] = false
		actor["vel"] = Vector3.ZERO
		var want_yaw: float = float(brain.get("look_yaw", float(actor["yaw"])))
		actor["yaw"] = lerp_angle(float(actor["yaw"]), want_yaw, clampf(dt * 10.0, 0.0, 1.0))
		actor["nod"] = float(actor["nod"]) + dt * 3.4
		if pause_t <= 0.0:
			var next_wp: int = rng.randi_range(0, waypoints.size() - 1)
			if waypoints.size() > 1 and next_wp == int(brain.get("target_wp", -1)):
				next_wp = (next_wp + 1 + rng.randi_range(0, waypoints.size() - 2)) % waypoints.size()
			brain["target_wp"] = next_wp
			var dst: Vector3 = (waypoints[next_wp] as Dictionary)["pos"] as Vector3
			# 100% STRICT orthogonal L-path: ALWAYS move along X first or Z first — NEVER diagonally!
			if absf(dst.x - pos.x) > 0.16 and absf(dst.z - pos.z) > 0.16:
				brain["use_l_mid"] = true
				brain["l_mid"] = Vector3(dst.x, 0.0, pos.z) if rng.randf() < 0.5 else Vector3(pos.x, 0.0, dst.z)
			else:
				brain["use_l_mid"] = false
			brain["stuck_timer"] = 0.0
		return

	var wp_idx: int = clampi(int(brain.get("target_wp", 0)), 0, waypoints.size() - 1)
	var wp: Dictionary = waypoints[wp_idx] as Dictionary
	var final_dst: Vector3 = wp["pos"] as Vector3
	var goal: Vector3 = (brain["l_mid"] as Vector3) if bool(brain.get("use_l_mid", false)) else final_dst

	var dx: float = goal.x - pos.x
	var dz: float = goal.z - pos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	if dist <= 0.22:
		if bool(brain.get("use_l_mid", false)):
			brain["use_l_mid"] = false
			return
		brain["pause_timer"] = rng.randf_range(float(cfg_script.NPC_PAUSE_MIN), float(cfg_script.NPC_PAUSE_MAX))
		var look_pt: Vector3 = wp.get("look_at", final_dst + Vector3(0.0, 0.0, 1.0)) as Vector3
		brain["look_yaw"] = _snap_cardinal_yaw(look_pt.x - pos.x, look_pt.z - pos.z)
		actor["moving"] = false
		actor["vel"] = Vector3.ZERO
		return

	# Enforce PURE cardinal axis step (no diagonal drift even after obstacle sliding!)
	var step_dir := Vector3.ZERO
	if absf(dx) >= absf(dz):
		step_dir = Vector3(signf(dx), 0.0, 0.0)
	else:
		step_dir = Vector3(0.0, 0.0, signf(dz))

	var step_len: float = minf(dist, float(cfg_script.WALK_SPEED) * dt)
	var new_pos: Vector3 = cfg_script.resolve_actor_pos(pos + step_dir * step_len, half_x, half_z, obstacles)
	var moved: float = new_pos.distance_to(pos)
	actor["pos"] = new_pos
	actor["vel"] = (new_pos - pos) / maxf(0.001, dt)
	actor["moving"] = moved > 0.005
	actor["yaw"] = lerp_angle(float(actor["yaw"]), atan2(step_dir.x, step_dir.z), clampf(dt * 16.0, 0.0, 1.0))

	var stuck_t: float = float(brain.get("stuck_timer", 0.0))
	if moved < float(cfg_script.WALK_SPEED) * dt * 0.24:
		stuck_t += dt
		if stuck_t > 0.55:
			brain["use_l_mid"] = false
			brain["target_wp"] = rng.randi_range(0, waypoints.size() - 1)
			var next_d: Vector3 = (waypoints[int(brain["target_wp"])] as Dictionary)["pos"] as Vector3
			brain["l_mid"] = Vector3(pos.x, 0.0, next_d.z)
			brain["use_l_mid"] = true
			stuck_t = 0.0
	else:
		stuck_t = maxf(0.0, stuck_t - dt)
	brain["stuck_timer"] = stuck_t


func observe_clock_alert(clock_pos: Vector3, actors: Dictionary) -> void:
	for raw_aid in actors.keys():
		var aid: int = int(raw_aid)
		var a: Dictionary = actors[raw_aid] as Dictionary
		if int(a["state"]) == 2:
			continue
		var d: float = (a["pos"] as Vector3).distance_to(clock_pos)
		if d <= 2.65:
			var boost: float = lerpf(6.5, 1.8, clampf(d / 2.65, 0.0, 1.0))
			_suspicion[aid] = clampf(float(_suspicion.get(aid, 0.0)) + boost, 0.0, 12.0)


func observe_clock_spark(clock_pos: Vector3, actors: Dictionary, dt: float) -> void:
	## Observable cue: while a clock is sparking (someone is clocking in!), nearby stationary workers grow suspicious!
	for raw_aid in actors.keys():
		var aid: int = int(raw_aid)
		var a: Dictionary = actors[raw_aid] as Dictionary
		if int(a["state"]) == 2 or bool(a["moving"]):
			continue
		var d: float = (a["pos"] as Vector3).distance_to(clock_pos)
		if d <= 1.85:
			_suspicion[aid] = clampf(float(_suspicion.get(aid, 0.0)) + dt * 3.8, 0.0, 12.0)


func observe_punch_event(attacker_aid: int, hit_real: bool) -> void:
	_suspicion[attacker_aid] = 11.5 if not hit_real else 9.5


func decay_observations(dt: float, actors: Dictionary) -> void:
	for raw_aid in actors.keys():
		var aid: int = int(raw_aid)
		var a: Dictionary = actors[raw_aid] as Dictionary
		var cur_s: float = maxf(0.0, float(_suspicion.get(aid, 0.0)) - dt * 0.35)

		if float(a.get("alarm_timer", 0.0)) > 0.0:
			cur_s = maxf(cur_s, 11.5)
		elif int(a.get("state", 0)) == 2:
			cur_s = 0.0
		elif bool(a.get("moving", false)):
			var vel: Vector3 = a.get("vel", Vector3.ZERO) as Vector3
			var v2 := Vector2(vel.x, vel.z)
			if v2.length_squared() > 0.25:
				v2 = v2.normalized()
				# Because NPCs are now 100% cardinal-axis, diagonal movement is a TRUE detective tell!
				var diag_score: float = minf(absf(v2.x), absf(v2.y))
				if diag_score > 0.28:
					cur_s += dt * 2.40
				if _last_dirs.has(aid):
					var prev: Vector2 = _last_dirs[aid] as Vector2
					if prev.dot(v2) < 0.20:
						cur_s += 0.90
				_last_dirs[aid] = v2

		_suspicion[aid] = clampf(cur_s, 0.0, 12.0)


func compute_bot_input(
	nid: int,
	dt: float,
	players: Dictionary,
	actors: Dictionary,
	clocks: Array,
	waypoints: Array,
	team_active: bool,
	overtime: bool,
	inspection_state: int,
	inspection_elapsed: float,
	inspection_cycle: int,
	cfg_script
) -> Dictionary:
	var out := {"dir": Vector2.ZERO, "punch": false}
	if not players.has(nid):
		return out
	var p: Dictionary = players[nid] as Dictionary
	if not bool(p.get("alive", false)):
		return out
	var my_aid: int = int(p.get("actor_id", 0))
	if my_aid <= 0 or not actors.has(my_aid):
		return out
	var my_actor: Dictionary = actors[my_aid] as Dictionary
	if int(my_actor.get("state", 0)) == int(cfg_script.ACTOR_KNOCKED_OUT):
		return out

	if not _brains.has(nid):
		_brains[nid] = {
			"archetype": ARCH_ACTOR,
			"mode": "patrol",
			"target_wp": -1,
			"target_clock": -1,
			"hunt_actor": 0,
			"pause_timer": 0.4,
			"decision_timer": 0.2,
			"insp_react_delay": 0.0,
			"insp_rolled_for_cycle": -1,
		}
	var b: Dictionary = _brains[nid] as Dictionary
	var arch: int = int(b.get("archetype", ARCH_ACTOR))

	# Boss Inspection Freeze reaction: Actors stop perfectly; Rushers/Paranoids sometimes brake a beat late -> comedy!
	if inspection_state == int(cfg_script.INSP_WARN) or inspection_state == int(cfg_script.INSP_FREEZE):
		if int(b.get("insp_rolled_for_cycle", -1)) != inspection_cycle:
			b["insp_rolled_for_cycle"] = inspection_cycle
			if arch == ARCH_ACTOR:
				b["insp_react_delay"] = 0.0
			elif arch == ARCH_PARANOID:
				b["insp_react_delay"] = 0.42 if _rng.randf() < 0.26 else 0.0
			else: # ARCH_RUSHER gets greedy and sometimes slips up!
				b["insp_react_delay"] = 0.50 if _rng.randf() < 0.38 else 0.0
		if inspection_state == int(cfg_script.INSP_FREEZE):
			var delay: float = float(b.get("insp_react_delay", 0.0))
			if inspection_elapsed >= delay:
				# Frozen at attention cleanly!
				return out

	var my_pos: Vector3 = my_actor["pos"] as Vector3
	var my_yaw: float = float(my_actor["yaw"])
	var my_team: int = int(p.get("team_id", 0))
	var punch_ready: bool = float(p.get("punch_cd", 0.0)) <= 0.0
	var my_alarm: bool = float(my_actor.get("alarm_timer", 0.0)) > 0.0

	var teammate_aids: Dictionary = {}
	if team_active and my_team > 0:
		for raw_oid in players.keys():
			var oid: int = int(raw_oid)
			if oid == nid:
				continue
			var op: Dictionary = players[raw_oid] as Dictionary
			if bool(op.get("alive", false)) and int(op.get("team_id", 0)) == my_team:
				teammate_aids[int(op.get("actor_id", 0))] = true

	# 1. Opportunistic punch on high-suspicion targets or red-siren clowns!
	var best_target_aid: int = 0
	var best_target_score: float = 0.0
	var punch_threshold: float = 3.2 if arch == ARCH_PARANOID else (4.6 if arch == ARCH_ACTOR else 5.8)
	if overtime:
		punch_threshold *= 0.78

	for raw_aid in actors.keys():
		var aid: int = int(raw_aid)
		if aid == my_aid or teammate_aids.has(aid):
			continue
		var a: Dictionary = actors[raw_aid] as Dictionary
		if int(a.get("state", 0)) == int(cfg_script.ACTOR_KNOCKED_OUT):
			continue
		var susp: float = float(_suspicion.get(aid, 0.0))
		var is_siren: bool = float(a.get("alarm_timer", 0.0)) > 0.0
		if not is_siren and susp < punch_threshold * 0.65:
			continue
		var apos: Vector3 = a["pos"] as Vector3
		var d: float = my_pos.distance_to(apos)
		var score: float = (20.0 if is_siren else susp) - d * 0.75
		if score > best_target_score:
			best_target_score = score
			best_target_aid = aid

		if punch_ready and (is_siren or susp >= punch_threshold) and bool(cfg_script.is_in_punch_cone(my_pos, my_yaw, apos)):
			out["punch"] = true
			return out

	# 2. Hold still while clocking in (unless exposed by siren)
	var clock_prog: float = float(p.get("clock_progress", 0.0))
	if clock_prog > 0.10 and not my_alarm:
		var danger_close: bool = false
		if best_target_aid > 0 and actors.has(best_target_aid):
			if my_pos.distance_to((actors[best_target_aid] as Dictionary)["pos"] as Vector3) < 1.55:
				danger_close = true
		if not danger_close or clock_prog > 0.65:
			return out

	# 3. Intent selection (livelier pacing so workshop stays packed with clock contests & chases!)
	var dec_t: float = float(b.get("decision_timer", 0.0)) - dt
	b["decision_timer"] = dec_t
	if dec_t <= 0.0:
		b["decision_timer"] = _rng.randf_range(0.28, 0.60)

		var best_clock_idx: int = -1
		var best_clock_dist: float = 999.0
		for ci in range(clocks.size()):
			var cl: Dictionary = clocks[ci] as Dictionary
			if int(cl["state"]) == int(cfg_script.CLOCK_STATE_ACTIVE):
				var cd: float = my_pos.distance_to(cl["pos"] as Vector3)
				if cd < best_clock_dist:
					best_clock_dist = cd
					best_clock_idx = ci

		if my_alarm:
			b["mode"] = "evade"
		elif best_target_aid > 0 and punch_ready and best_target_score >= (3.4 if arch == ARCH_PARANOID else 5.2):
			b["mode"] = "hunt"
			b["hunt_actor"] = best_target_aid
		elif best_clock_idx >= 0 and (arch == ARCH_RUSHER or overtime or _rng.randf() < (0.76 if arch == ARCH_ACTOR else 0.58)):
			b["mode"] = "clock"
			b["target_clock"] = best_clock_idx
		else:
			b["mode"] = "patrol"
			if int(b.get("target_wp", -1)) < 0 and not waypoints.is_empty():
				b["target_wp"] = _rng.randi_range(0, waypoints.size() - 1)

	var mode: String = str(b.get("mode", "patrol"))

	if mode == "evade":
		var flee_vec := Vector2.ZERO
		for raw_aid in actors.keys():
			var aid: int = int(raw_aid)
			if aid == my_aid or teammate_aids.has(aid):
				continue
			var a: Dictionary = actors[raw_aid] as Dictionary
			var apos: Vector3 = a["pos"] as Vector3
			var d: float = my_pos.distance_to(apos)
			if d < 4.2 and float(_suspicion.get(aid, 0.0)) > 1.8:
				var away := Vector2(my_pos.x - apos.x, my_pos.z - apos.z)
				if away.length_squared() > 0.01:
					flee_vec += away.normalized() / maxf(0.45, d)
		if flee_vec.length_squared() > 0.01:
			out["dir"] = flee_vec.normalized()
			return out

	if mode == "hunt":
		var tid: int = int(b.get("hunt_actor", 0))
		if tid > 0 and actors.has(tid) and not teammate_aids.has(tid):
			var ta: Dictionary = actors[tid] as Dictionary
			if int(ta.get("state", 0)) != int(cfg_script.ACTOR_KNOCKED_OUT):
				var tpos: Vector3 = ta["pos"] as Vector3
				var to_t := Vector2(tpos.x - my_pos.x, tpos.z - my_pos.z)
				var d: float = to_t.length()
				if d > 0.05:
					out["dir"] = to_t / d
				if punch_ready and d <= float(cfg_script.PUNCH_RANGE) * 0.94 and bool(cfg_script.is_in_punch_cone(my_pos, my_yaw, tpos)):
					out["punch"] = true
				return out
		b["mode"] = "patrol"

	if mode == "clock":
		var cidx: int = int(b.get("target_clock", -1))
		if cidx >= 0 and cidx < clocks.size():
			var cl: Dictionary = clocks[cidx] as Dictionary
			if int(cl["state"]) == int(cfg_script.CLOCK_STATE_ACTIVE):
				var cpos: Vector3 = cl["pos"] as Vector3
				var stand_pt: Vector3 = cpos + Vector3(0.0, 0.0, 1.08)
				var d_clock: float = my_pos.distance_to(cpos)
				if d_clock <= float(cfg_script.CLOCK_INTERACT_RADIUS) - 0.20:
					out["dir"] = Vector2.ZERO
					return out
				var to_s := Vector2(stand_pt.x - my_pos.x, stand_pt.z - my_pos.z)
				# Actor mimics strict orthogonal walking; Rusher greedily cuts diagonally (readable detective tell!)
				if arch == ARCH_ACTOR and absf(to_s.x) > 0.40 and absf(to_s.y) > 0.40:
					out["dir"] = Vector2(signf(to_s.x), 0.0) if absf(to_s.x) > absf(to_s.y) else Vector2(0.0, signf(to_s.y))
				elif to_s.length_squared() > 0.01:
					out["dir"] = to_s.normalized()
				return out
		b["mode"] = "patrol"

	var pt: float = float(b.get("pause_timer", 0.0))
	if pt > 0.0:
		b["pause_timer"] = maxf(0.0, pt - dt)
		return out
	if waypoints.is_empty():
		return out
	var wp_i: int = int(b.get("target_wp", -1))
	if wp_i < 0 or wp_i >= waypoints.size():
		wp_i = _rng.randi_range(0, waypoints.size() - 1)
		b["target_wp"] = wp_i
	var dst: Vector3 = (waypoints[wp_i] as Dictionary)["pos"] as Vector3
	var to_w := Vector2(dst.x - my_pos.x, dst.z - my_pos.z)
	if to_w.length() <= 0.30:
		b["pause_timer"] = _rng.randf_range(0.8, 1.9) if arch == ARCH_ACTOR else _rng.randf_range(0.35, 0.95)
		b["target_wp"] = _rng.randi_range(0, waypoints.size() - 1)
		return out
	if arch == ARCH_ACTOR and absf(to_w.x) > 0.45 and absf(to_w.y) > 0.45:
		out["dir"] = Vector2(signf(to_w.x), 0.0) if absf(to_w.x) >= absf(to_w.y) else Vector2(0.0, signf(to_w.y))
	else:
		out["dir"] = to_w.normalized()
	return out
