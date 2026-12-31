extends RefCounted

## Shared gameplay constants, adaptive 3x3 / 4x4 grid math, 52-degree overhead
## industrial test-pit camera framing, 5-round escalating reward table, and
## multi-occupancy sub-offsets for Mortar Roulette (迫擊砲點名).

const TOTAL_ROUNDS := 5
const DOUBLE_VAULT_ROUND_IDX := 3
const CROSS_MORTAR_ROUND_IDX := 4
const CRATER_START_ROUND_IDX := 1

const PREP_DURATION := 2.5
const CHOOSE_DURATION := 5.0
const CHOOSE_FAST_FORWARD := 0.45
const DASH_DURATION := 0.80
const INCOMING_DURATION := 0.80
const IMPACT_DURATION := 1.80
const ENDED_DURATION := 3.00

const SNAPSHOT_INTERVAL := 0.05

# Per-round payout tables (R1-R3 standard, R4 double vault, R5 cross finale)
const SURVIVE_BONUS_BY_ROUND := [30, 30, 30, 50, 60]
const GOLD_BONUS_BY_ROUND := [40, 40, 40, 80, 100]
const KILL_BONUS_BY_ROUND := [50, 50, 50, 80, 100]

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


static func grid_size_for_players(player_count: int) -> int:
	return 4 if player_count >= 6 else 3


static func gold_pallet_count_for_players(player_count: int) -> int:
	return 2 if player_count >= 6 else 1


static func pre_crater_count_for_players(player_count: int) -> int:
	return 1 if player_count <= 3 else 0


static func min_intact_cells_for_grid(grid_size: int) -> int:
	return 6 if grid_size >= 4 else 4


static func tile_size_for_grid(grid_size: int) -> float:
	return 1.78 if grid_size >= 4 else 2.08


static func survive_bonus(round_idx: int) -> int:
	var idx: int = clampi(round_idx, 0, SURVIVE_BONUS_BY_ROUND.size() - 1)
	return int(SURVIVE_BONUS_BY_ROUND[idx])


static func gold_bonus(round_idx: int) -> int:
	var idx: int = clampi(round_idx, 0, GOLD_BONUS_BY_ROUND.size() - 1)
	return int(GOLD_BONUS_BY_ROUND[idx])


static func kill_bonus(round_idx: int) -> int:
	var idx: int = clampi(round_idx, 0, KILL_BONUS_BY_ROUND.size() - 1)
	return int(KILL_BONUS_BY_ROUND[idx])


static func is_cross_round(round_idx: int) -> bool:
	return round_idx >= CROSS_MORTAR_ROUND_IDX


static func is_double_vault_round(round_idx: int) -> bool:
	return round_idx == DOUBLE_VAULT_ROUND_IDX


static func is_valid_cell(cell: Vector2i, grid_size: int) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size and cell.y < grid_size


static func cell_to_world(cell: Vector2i, grid_size: int) -> Vector3:
	var ts: float = tile_size_for_grid(grid_size)
	var half: float = (float(grid_size) - 1.0) * 0.5
	return Vector3((float(cell.x) - half) * ts, 0.0, (float(cell.y) - half) * ts)


static func world_to_cell(world_pos: Vector3, grid_size: int) -> Vector2i:
	var ts: float = tile_size_for_grid(grid_size)
	var half: float = (float(grid_size) - 1.0) * 0.5
	var gx: int = int(floor((world_pos.x / ts) + half + 0.5))
	var gy: int = int(floor((world_pos.z / ts) + half + 0.5))
	if not is_valid_cell(Vector2i(gx, gy), grid_size):
		return Vector2i(-1, -1)
	return Vector2i(gx, gy)


static func cross_cells(center: Vector2i, grid_size: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var offsets: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]
	for off in offsets:
		var c: Vector2i = center + off
		if is_valid_cell(c, grid_size):
			out.append(c)
	return out


static func blast_cells_for_round(center: Vector2i, grid_size: int, round_idx: int) -> Array[Vector2i]:
	if not is_valid_cell(center, grid_size):
		var empty: Array[Vector2i] = []
		return empty
	if is_cross_round(round_idx):
		return cross_cells(center, grid_size)
	var single: Array[Vector2i] = [center]
	return single


static func corner_cells(grid_size: int) -> Array[Vector2i]:
	var last: int = grid_size - 1
	var corners: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(last, 0),
		Vector2i(0, last),
		Vector2i(last, last),
	]
	return corners


static func cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


static func occupant_sub_offset(slot_in_cell: int, total_in_cell: int, grid_size: int) -> Vector3:
	if total_in_cell <= 1:
		return Vector3.ZERO
	var ts: float = tile_size_for_grid(grid_size)
	var radius: float = ts * (0.24 if total_in_cell <= 2 else (0.27 if total_in_cell <= 4 else 0.30))
	var angle: float = float(slot_in_cell) * (TAU / float(total_in_cell)) + 0.45
	return Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


static func camera_pose_for_grid(grid_size: int) -> Dictionary:
	# 52-degree overhead industrial test-pit camera pitch looking cleanly down at the grid
	if grid_size >= 4:
		return {
			"pos": Vector3(0.0, 10.65, 8.35),
			"look_at": Vector3(0.0, 0.15, 0.35),
			"fov": 45.0,
		}
	return {
		"pos": Vector3(0.0, 9.05, 7.10),
		"look_at": Vector3(0.0, 0.15, 0.30),
		"fov": 44.0,
	}


static func team_color(team_id: int) -> Color:
	return TEAM_COLORS.get(team_id, Color.WHITE) as Color


static func player_fallback_color(slot_index: int) -> Color:
	var idx: int = posmod(slot_index, FALLBACK_PLAYER_COLORS.size())
	return FALLBACK_PLAYER_COLORS[idx] as Color
