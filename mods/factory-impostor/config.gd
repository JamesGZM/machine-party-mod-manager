extends RefCounted

## Shared gameplay constants, adaptive 14x10 / 18x12 industrial workshop geometry,
## fixed 55-degree overhead single-screen camera framing, workstation & punch-clock layout,
## Boss Inspection Freeze timings, payout table, and deterministic circle-vs-obstacle collision
## for Factory Impostor (冒牌工人).

const PREP_DURATION := 2.5
const PLAY_DURATION := 57.5 # 2.5s prep + 42.5s regular + 15.0s blackout overtime = 60.0s match
const OVERTIME_THRESHOLD := 15.0
const ENDED_DURATION := 3.0

const SNAPSHOT_INTERVAL := 0.05
const WALK_SPEED := 3.2
const ACTOR_RADIUS := 0.34
const SEPARATION_RADIUS := 0.62

const CLOCK_COUNT := 3
const CLOCK_ROTATE_INTERVAL := 12.0
const CLOCK_INTERACT_RADIUS := 1.65
const CLOCK_STAND_SPEED_MAX := 0.95
const CLOCK_HOLD_DURATION := 1.20
const CLOCK_ALERT_DURATION := 2.00
const CLOCK_GRAB_PAUSE := 0.35

const PUNCH_COOLDOWN := 1.65
const PUNCH_RANGE := 1.65
const PUNCH_HALF_ANGLE_DEG := 50.0 # 100-degree forward sector
const PUNCH_COS_THRESHOLD := 0.6427876 # cos(50 deg)
const PUNCH_ANIM_DURATION := 0.30
const PUNCH_LUNGE_DIST := 0.42
const PUNCH_HITSTOP := 0.065
const BOING_DURATION := 0.75

const ALARM_DURATION := 3.00
const INSPECTION_ALARM_DURATION := 2.20
const RESPAWN_DURATION := 2.50
const OPENING_YOU_DURATION := 4.00
const RESPAWN_YOU_DURATION := 2.00
const PING_DURATION := 0.85
const PING_COOLDOWN := 6.00

# Boss Inspection ("厂长查岗! 全体立正!"): periodic synchronized NPC freeze
const INSPECTION_INTERVAL := 15.5
const INSPECTION_FIRST_DELAY := 11.5
const INSPECTION_WARN_DURATION := 1.45
const INSPECTION_FREEZE_DURATION := 2.20
const INSPECTION_GRACE_SEC := 0.28
const INSPECTION_MOVE_SPEED_LIMIT := 0.70

const INSP_NONE := 0
const INSP_WARN := 1
const INSP_FREEZE := 2

const NPC_PAUSE_MIN := 1.40
const NPC_PAUSE_MAX := 2.90

const CLOCK_PAYOUT := 45
const CLOCK_PAYOUT_OVERTIME := 90
const CATCH_PAYOUT := 80
const CATCH_PAYOUT_OVERTIME := 160

const CLOCK_STATE_IDLE := 0
const CLOCK_STATE_ACTIVE := 1
const CLOCK_STATE_ALERT := 2

const ACTOR_NORMAL := 0
const ACTOR_PUNCHING := 1
const ACTOR_KNOCKED_OUT := 2
const ACTOR_BOING := 3

const DISGUISE_GRAY := Color(0.56, 0.59, 0.63, 1.0)

const TEAM_COLORS := {
	1: Color(1.0, 0.30, 0.28, 1.0),
	2: Color(0.26, 0.68, 1.0, 1.0),
	3: Color(0.28, 0.92, 0.48, 1.0),
	4: Color(1.0, 0.84, 0.24, 1.0),
}

const FALLBACK_PLAYER_COLORS := [
	Color(0.95, 0.32, 0.26, 1.0),
	Color(0.24, 0.66, 0.98, 1.0),
	Color(0.28, 0.90, 0.46, 1.0),
	Color(0.98, 0.80, 0.22, 1.0),
	Color(0.96, 0.52, 0.18, 1.0),
	Color(0.22, 0.88, 0.86, 1.0),
	Color(0.84, 0.38, 0.96, 1.0),
	Color(0.76, 0.92, 0.28, 1.0),
]


static func is_large_room(player_count: int) -> bool:
	return player_count >= 5


static func arena_size_for_players(player_count: int) -> Vector2:
	return Vector2(18.0, 12.0) if is_large_room(player_count) else Vector2(14.0, 10.0)


static func npc_count_for_players(player_count: int) -> int:
	return 18 if is_large_room(player_count) else 14


static func active_clock_count(player_count: int, overtime: bool) -> int:
	if is_large_room(player_count):
		return 3 if overtime else 2
	return 2 if overtime else 1


static func clock_payout(overtime: bool) -> int:
	return CLOCK_PAYOUT_OVERTIME if overtime else CLOCK_PAYOUT


static func catch_payout(overtime: bool) -> int:
	return CATCH_PAYOUT_OVERTIME if overtime else CATCH_PAYOUT


static func camera_pose_for_players(player_count: int) -> Dictionary:
	# Fixed 55-degree overhead single-screen panorama framing all workers + all 3 punch clocks + brick walls
	var large: bool = is_large_room(player_count)
	var look_at := Vector3(0.0, 0.30, -0.45 if not large else -0.50)
	var dist: float = 13.8 if not large else 17.4
	var elev_rad: float = deg_to_rad(55.0)
	var dy: float = dist * sin(elev_rad)
	var dz: float = dist * cos(elev_rad)
	return {
		"pos": Vector3(0.0, look_at.y + dy, look_at.z + dz),
		"look_at": look_at,
		"fov": 46.0 if large else 45.0,
	}


static func build_layout(player_count: int) -> Dictionary:
	var sz: Vector2 = arena_size_for_players(player_count)
	var hx: float = sz.x * 0.5
	var hz: float = sz.y * 0.5

	# 3 Industrial Punch-In Clocks arranged in a crisp readable triangle
	var clocks: Array = [
		{
			"id": 0,
			"label": "A",
			"pos": Vector3(-hx * 0.56, 0.0, -hz * 0.44),
			"yaw": 0.22,
			"half_ext": Vector2(0.42, 0.42),
		},
		{
			"id": 1,
			"label": "B",
			"pos": Vector3(hx * 0.56, 0.0, -hz * 0.44),
			"yaw": -0.22,
			"half_ext": Vector2(0.42, 0.42),
		},
		{
			"id": 2,
			"label": "C",
			"pos": Vector3(0.0, 0.0, hz * 0.44),
			"yaw": 0.0,
			"half_ext": Vector2(0.42, 0.42),
		},
	]

	# 5 Industrial Inspection Workstations (low-profile pallets, barrels, trolley, crate stacks)
	var stations: Array = [
		{
			"kind": "trolley",
			"pos": Vector3(0.0, 0.0, -hz * 0.62),
			"yaw": 0.0,
			"half_ext": Vector2(0.85, 0.52),
		},
		{
			"kind": "pallet_crates",
			"pos": Vector3(-hx * 0.62, 0.0, hz * 0.42),
			"yaw": 0.08,
			"half_ext": Vector2(0.72, 0.62),
		},
		{
			"kind": "barrels",
			"pos": Vector3(hx * 0.64, 0.0, hz * 0.40),
			"yaw": -0.20,
			"half_ext": Vector2(0.68, 0.58),
		},
		{
			"kind": "pallet_low",
			"pos": Vector3(-hx * 0.26, 0.0, 0.06),
			"yaw": 0.0,
			"half_ext": Vector2(0.62, 0.52),
		},
		{
			"kind": "electrical_crate",
			"pos": Vector3(hx * 0.26, 0.0, 0.06),
			"yaw": 0.0,
			"half_ext": Vector2(0.62, 0.52),
		},
	]

	var obstacles: Array = []
	for raw_c in clocks:
		var cd: Dictionary = raw_c as Dictionary
		var cp: Vector3 = cd["pos"] as Vector3
		var he: Vector2 = cd["half_ext"] as Vector2
		obstacles.append({"x": cp.x, "z": cp.z, "hx": he.x, "hz": he.y})
	for raw_s in stations:
		var sd: Dictionary = raw_s as Dictionary
		var sp: Vector3 = sd["pos"] as Vector3
		var she: Vector2 = sd["half_ext"] as Vector2
		obstacles.append({"x": sp.x, "z": sp.z, "hx": she.x, "hz": she.y})

	var waypoints: Array = []
	for raw_c in clocks:
		var cd: Dictionary = raw_c as Dictionary
		var cp: Vector3 = cd["pos"] as Vector3
		var cid: int = int(cd["id"])
		waypoints.append({"pos": cp + Vector3(0.0, 0.0, 1.05), "look_at": cp, "clock_id": cid})
		var side_sign: float = 1.0 if cp.x <= 0.0 else -1.0
		waypoints.append({"pos": cp + Vector3(side_sign * 1.05, 0.0, 0.22), "look_at": cp, "clock_id": cid})

	for raw_s in stations:
		var sd: Dictionary = raw_s as Dictionary
		var sp: Vector3 = sd["pos"] as Vector3
		var she: Vector2 = sd["half_ext"] as Vector2
		waypoints.append({"pos": sp + Vector3(0.0, 0.0, she.y + 0.68), "look_at": sp, "clock_id": -1})
		waypoints.append({"pos": sp + Vector3(0.0, 0.0, -(she.y + 0.68)), "look_at": sp, "clock_id": -1})

	for extra_raw in [
		[Vector3(-hx * 0.78, 0.0, -0.15), Vector3(-hx, 0.0, -0.15)],
		[Vector3(hx * 0.78, 0.0, -0.15), Vector3(hx, 0.0, -0.15)],
		[Vector3(0.0, 0.0, -0.85), Vector3(0.0, 0.0, -hz)],
		[Vector3(-hx * 0.36, 0.0, hz * 0.72), Vector3(-hx * 0.36, 0.0, hz)],
		[Vector3(hx * 0.36, 0.0, hz * 0.72), Vector3(hx * 0.36, 0.0, hz)],
		[Vector3(-hx * 0.32, 0.0, -hz * 0.74), Vector3(-hx * 0.32, 0.0, -hz)],
		[Vector3(hx * 0.32, 0.0, -hz * 0.74), Vector3(hx * 0.32, 0.0, -hz)],
	]:
		var ea: Array = extra_raw as Array
		var wp: Vector3 = resolve_actor_pos(ea[0] as Vector3, hx, hz, obstacles, ACTOR_RADIUS + 0.12)
		waypoints.append({"pos": wp, "look_at": ea[1] as Vector3, "clock_id": -1})

	for wi in range(waypoints.size()):
		var wd: Dictionary = waypoints[wi] as Dictionary
		wd["pos"] = resolve_actor_pos(wd["pos"] as Vector3, hx, hz, obstacles, ACTOR_RADIUS + 0.10)

	var door_entries: Array = [
		Vector3(-hx + 0.65, 0.0, -hz * 0.12),
		Vector3(hx - 0.65, 0.0, -hz * 0.12),
		Vector3(-hx * 0.32, 0.0, -hz + 0.68),
		Vector3(hx * 0.32, 0.0, -hz + 0.68),
	]

	return {
		"size": sz,
		"half_x": hx,
		"half_z": hz,
		"clocks": clocks,
		"stations": stations,
		"obstacles": obstacles,
		"waypoints": waypoints,
		"door_entries": door_entries,
	}


static func resolve_actor_pos(pos: Vector3, half_x: float, half_z: float, obstacles: Array, radius: float = ACTOR_RADIUS) -> Vector3:
	var x: float = clampf(pos.x, -half_x + radius + 0.18, half_x - radius - 0.18)
	var z: float = clampf(pos.z, -half_z + radius + 0.18, half_z - radius - 0.18)
	for _pass in range(2):
		for raw_obs in obstacles:
			var obs: Dictionary = raw_obs as Dictionary
			var ox: float = float(obs["x"])
			var oz: float = float(obs["z"])
			var ohx: float = float(obs["hx"])
			var ohz: float = float(obs["hz"])
			var cx: float = clampf(x, ox - ohx, ox + ohx)
			var cz: float = clampf(z, oz - ohz, oz + ohz)
			var dx: float = x - cx
			var dz: float = z - cz
			var dist_sq: float = dx * dx + dz * dz
			if dist_sq < radius * radius:
				if dist_sq > 0.00001:
					var d: float = sqrt(dist_sq)
					var push: float = radius - d
					x += (dx / d) * push
					z += (dz / d) * push
				else:
					var pen_x: float = (ohx + radius) - absf(x - ox)
					var pen_z: float = (ohz + radius) - absf(z - oz)
					if pen_x < pen_z:
						x += pen_x if x >= ox else -pen_x
					else:
						z += pen_z if z >= oz else -pen_z
		x = clampf(x, -half_x + radius + 0.18, half_x - radius - 0.18)
		z = clampf(z, -half_z + radius + 0.18, half_z - radius - 0.18)
	return Vector3(x, 0.0, z)


static func is_in_punch_cone(attacker_pos: Vector3, attacker_yaw: float, target_pos: Vector3) -> bool:
	var dx: float = target_pos.x - attacker_pos.x
	var dz: float = target_pos.z - attacker_pos.z
	var dist_sq: float = dx * dx + dz * dz
	if dist_sq > PUNCH_RANGE * PUNCH_RANGE:
		return false
	if dist_sq < 0.0025:
		return true
	var d: float = sqrt(dist_sq)
	var fwd_x: float = sin(attacker_yaw)
	var fwd_z: float = cos(attacker_yaw)
	var dot_val: float = (dx * fwd_x + dz * fwd_z) / d
	return dot_val >= PUNCH_COS_THRESHOLD


static func team_color(team_id: int) -> Color:
	return TEAM_COLORS.get(team_id, Color.WHITE) as Color


static func player_fallback_color(slot_index: int) -> Color:
	var idx: int = posmod(slot_index, FALLBACK_PLAYER_COLORS.size())
	return FALLBACK_PLAYER_COLORS[idx] as Color
