extends RefCounted

## Shared gameplay constants, flush continuous 6/7-row twin-plate geometry,
## WASD movement & directional power-shove physics, scoring table, and
## trilingual helpers for Catwalk Shove (脆皮钢桥).

const SIDE_LEFT := 0
const SIDE_RIGHT := 1

const PH_PREP := 0
const PH_RACE := 1
const PH_ENDED := 2

const ST_RUN := 0
const ST_STUNNED := 1
const ST_FALLING := 2
const ST_FINISHED := 3

const ROW_INTACT := 0
const ROW_WARNING := 1
const ROW_COLLAPSED := 2

# Match pacing constants
const PREP_DURATION := 2.5
const COLLAPSE_FIRST_WARN := 5.0
const COLLAPSE_INTERVAL := 5.0
const COLLAPSE_WARN_DURATION := 1.5
const FINISH_COUNTDOWN_DURATION := 8.0
const FINAL_COLLAPSE_GRACE := 0.85
const ENDED_CELEBRATION_DURATION := 3.0

# Continuous WASD movement & vanilla-style power shove physics
const MOVE_SPEED := 4.6
const TEAM_BOOST_MULT := 1.15
const MOVE_ACCEL := 28.0
const MOVE_DECEL := 24.0
const PLAYER_RADIUS := 0.34
const FOOT_SUPPORT_RADIUS := 0.32
const PLATE_TRIGGER_INSET := 0.08
const OUTER_EDGE_GUARD_X := 2.26
const OUTER_EDGE_WALK_CLAMP_X := 2.48
const OUTER_EDGE_GUARD_DAMP := 0.16

const SHOVE_COOLDOWN := 1.2
const SHOVE_RANGE := 1.55
const SHOVE_CONE_HALF_DEG := 55.0 # 110-degree forward cone
const SHOVE_CONE_COS := 0.57357644 # cos(55 deg)
const SHOVE_IMPULSE_SPEED := 7.8
const SHOVE_STUN_DURATION := 0.55
const SHOVE_DECAY := 15.0
const SHOVE_ATTRIB_WINDOW := 2.5
const SHOVE_ANIM_DURATION := 0.32

const FAKE_PLATE_FUSE_DURATION := 0.15
const FALL_DROP_DURATION := 0.88
const RESPAWN_TOTAL_DURATION := 1.60
const SPAWN_SHIELD_DURATION := 0.80

# Scoring table (clear & flat)
const SCORE_TRAILBLAZER := 30
const SCORE_MEATSHIELD := 40
const FINISH_BONUSES := [120, 90, 65, 45]

# Flush continuous twin-plate bridge geometry (advances along -Z: Left = -X, Right = +X)
const PLATE_WIDTH := 2.60
const PLATE_DEPTH := 2.20
const PLATE_THICKNESS := 0.22
const LANE_HALF_X := 1.30 # Left plate [-2.6, 0.0], Right plate [0.0, +2.6] (flush touching!)
const ROW_STEP_Z := 2.20 # Seamless row-to-row continuity (zero tripping gaps!)
const START_WIDTH := 5.40
const START_DEPTH := 2.80
const START_FRONT_Z := -1.40
const FINISH_WIDTH := 6.00
const FINISH_DEPTH := 3.40
const FURNACE_FLOOR_Y := -8.40
const MAX_SAFE_STREAK := 4

# Network snapshot cadence (20 Hz)
const SNAPSHOT_INTERVAL := 0.05

# 8 staggered spawn/respawn slots inside a 2.6m x 2.2m plate (min pairwise dist >= 0.62m)
const PLATE_SLOT_OFFSETS := [
	Vector3(0.00, 0.0, -0.66),
	Vector3(-0.80, 0.0, -0.62),
	Vector3(0.80, 0.0, -0.62),
	Vector3(-0.82, 0.0, 0.02),
	Vector3(0.00, 0.0, 0.00),
	Vector3(0.82, 0.0, 0.02),
	Vector3(-0.46, 0.0, 0.66),
	Vector3(0.46, 0.0, 0.66),
]

# 8 generous spawn/finish slots on Start & Finish decks
const DECK_SLOT_OFFSETS := [
	Vector3(-1.68, 0.0, -0.58),
	Vector3(-0.56, 0.0, -0.58),
	Vector3(0.56, 0.0, -0.58),
	Vector3(1.68, 0.0, -0.58),
	Vector3(-1.68, 0.0, 0.54),
	Vector3(-0.56, 0.0, 0.54),
	Vector3(0.56, 0.0, 0.54),
	Vector3(1.68, 0.0, 0.54),
]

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


static func bridge_rows_for_count(player_count: int) -> int:
	return 6 if player_count <= 3 else 7


static func finish_row_index(bridge_rows: int) -> int:
	return bridge_rows + 1


static func finish_bonus_for_rank(finish_rank_1based: int) -> int:
	var idx: int = clampi(finish_rank_1based - 1, 0, FINISH_BONUSES.size() - 1)
	return int(FINISH_BONUSES[idx])


static func row_z_max(row_idx: int, bridge_rows: int) -> float:
	if row_idx <= 0:
		return START_FRONT_Z + START_DEPTH
	if row_idx > bridge_rows:
		return START_FRONT_Z - float(bridge_rows) * ROW_STEP_Z
	return START_FRONT_Z - float(row_idx - 1) * ROW_STEP_Z


static func row_z_min(row_idx: int, bridge_rows: int) -> float:
	if row_idx <= 0:
		return START_FRONT_Z
	if row_idx > bridge_rows:
		return row_z_max(row_idx, bridge_rows) - FINISH_DEPTH
	return START_FRONT_Z - float(row_idx) * ROW_STEP_Z


static func row_center_z(row_idx: int, bridge_rows: int) -> float:
	return (row_z_min(row_idx, bridge_rows) + row_z_max(row_idx, bridge_rows)) * 0.5


static func finish_line_z(bridge_rows: int) -> float:
	return row_z_max(bridge_rows + 1, bridge_rows) - 0.35


static func plate_center(row_idx: int, side: int, bridge_rows: int) -> Vector3:
	var z: float = row_center_z(row_idx, bridge_rows)
	if row_idx <= 0 or row_idx > bridge_rows:
		return Vector3(0.0, 0.0, z)
	var x: float = -LANE_HALF_X if side == SIDE_LEFT else LANE_HALF_X
	return Vector3(x, 0.0, z)


static func plate_bounds(row_idx: int, side: int, bridge_rows: int) -> Dictionary:
	var z0: float = row_z_min(row_idx, bridge_rows)
	var z1: float = row_z_max(row_idx, bridge_rows)
	if row_idx <= 0:
		return {"x_min": -START_WIDTH * 0.5, "x_max": START_WIDTH * 0.5, "z_min": z0, "z_max": z1}
	if row_idx > bridge_rows:
		return {"x_min": -FINISH_WIDTH * 0.5, "x_max": FINISH_WIDTH * 0.5, "z_min": z0, "z_max": z1}
	if side == SIDE_LEFT:
		return {"x_min": -PLATE_WIDTH, "x_max": 0.0, "z_min": z0, "z_max": z1}
	return {"x_min": 0.0, "x_max": PLATE_WIDTH, "z_min": z0, "z_max": z1}


static func point_to_bounds_dist_sq(px: float, pz: float, b: Dictionary) -> float:
	var cx: float = clampf(px, float(b["x_min"]), float(b["x_max"]))
	var cz: float = clampf(pz, float(b["z_min"]), float(b["z_max"]))
	var dx: float = px - cx
	var dz: float = pz - cz
	return dx * dx + dz * dz


static func row_index_for_z(z: float, bridge_rows: int) -> int:
	if z >= START_FRONT_Z:
		return 0
	var fin_edge: float = START_FRONT_Z - float(bridge_rows) * ROW_STEP_Z
	if z <= fin_edge:
		return bridge_rows + 1
	var r: int = int(floor((START_FRONT_Z - z) / ROW_STEP_Z)) + 1
	return clampi(r, 1, bridge_rows)


static func slot_world_pos(row_idx: int, side: int, plate_slot: int, bridge_rows: int) -> Vector3:
	var base: Vector3 = plate_center(row_idx, side, bridge_rows)
	if row_idx <= 0 or row_idx > bridge_rows:
		var didx: int = posmod(plate_slot, DECK_SLOT_OFFSETS.size())
		return base + (DECK_SLOT_OFFSETS[didx] as Vector3)
	var pidx: int = posmod(plate_slot, PLATE_SLOT_OFFSETS.size())
	return base + (PLATE_SLOT_OFFSETS[pidx] as Vector3)


static func generate_safe_sides(bridge_rows: int, rng: RandomNumberGenerator) -> Array:
	var sides: Array = []
	var last_side: int = -1
	var streak: int = 0
	for _r in range(bridge_rows):
		var pick: int = rng.randi_range(0, 1)
		if pick == last_side and streak >= MAX_SAFE_STREAK:
			pick = 1 - pick
		if pick == last_side:
			streak += 1
		else:
			last_side = pick
			streak = 1
		sides.append(pick)
	return sides


static func row_warn_start_time(row_idx: int) -> float:
	return COLLAPSE_FIRST_WARN + float(row_idx) * COLLAPSE_INTERVAL


static func row_collapse_time(row_idx: int) -> float:
	return row_warn_start_time(row_idx) + COLLAPSE_WARN_DURATION


static func camera_pose_for_focus_z(focus_z: float, bridge_rows: int) -> Dictionary:
	# Elevated ~34 deg oblique chase camera keeping 2.5+ rows ahead & molten abyss in frame
	var finish_z: float = row_center_z(bridge_rows + 1, bridge_rows)
	var clamped_z: float = clampf(focus_z, finish_z + 2.8, 0.4)
	var cam_pos := Vector3(0.0, 6.45, clamped_z + 6.10)
	var look_at := Vector3(0.0, -0.35, clamped_z - 3.95)
	return {
		"pos": cam_pos,
		"look_at": look_at,
		"fov": 49.0,
	}


static func team_color(team_id: int) -> Color:
	return TEAM_COLORS.get(team_id, Color.WHITE) as Color


static func player_fallback_color(slot_index: int) -> Color:
	var idx: int = posmod(slot_index, FALLBACK_PLAYER_COLORS.size())
	return FALLBACK_PLAYER_COLORS[idx] as Color


static func pick_loc(en: String, cn: String, tw: String) -> String:
	var low: String = TranslationServer.get_locale().to_lower()
	if low == "zht" or low.contains("tw") or low.contains("hk") or low.contains("hant") or low.contains("mo"):
		return tw
	if low.begins_with("zh") or low == "zhs":
		return cn
	return en
