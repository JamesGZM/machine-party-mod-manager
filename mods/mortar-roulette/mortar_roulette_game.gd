extends Node3D

## ============================================================================
## Mortar Roulette / 迫擊砲點名 — 5-Round Simultaneous Artillery Mind-Game
## ============================================================================
## - Adaptive steel pit: 3x3 (2-3P w/ 1 pre-crater; 4-5P full) or 4x4 (6-8+P w/ 2 gold pallets)
## - Pure mouse 2-step picking: Click 1 = Dodge tile -> Click 2 = Mortar target (RMB / Chips to undo)
## - Strict anti-cheat sync: PH_CHOOSE hides all choices (teammate dodge hints via directed team RPC);
##   PH_DASH reveals moves; PH_INCOMING reveals owner-colored/tagged shells; PH_IMPACT resolves blasts & craters
## - R2+ multi-shell crater collapse (forced 1 crater in R2 if none stacked), R4 double vault, R5 '+' cross mortar

signal round_finished(scores: Dictionary)

const CONFIG_RES := "res://mods_mortar_roulette/config.gd"
const MESHES_RES := "res://mods_mortar_roulette/arena_meshes.gd"
const FX_POOL_RES := "res://mods_mortar_roulette/fx_pool.gd"
const HUD_RES := "res://mods_mortar_roulette/hud_ui.gd"
const AI_RES := "res://mods_mortar_roulette/ai_controller.gd"
const SELF_TEST_RES := "res://mods_mortar_roulette/self_test.gd"

const PH_PREP := 0
const PH_CHOOSE := 1
const PH_DASH := 2
const PH_INCOMING := 3
const PH_IMPACT := 4
const PH_ENDED := 5

const CURSOR_META_KEY := &"_mr_cursor_state"

var C = null
var M = null
var _team = null
var _fx_pool = null
var _hud = null
var _ai_ctrl = null
var _self_test_runner = null

var _standalone_mode: bool = false
var _is_self_test: bool = false
var _screenshot_path: String = ""
var _cli_players: int = 4
var _cli_teams: int = 2
var _cli_per_team: int = 2
var _cli_use_teams: bool = false
var _cli_stage_round: int = -1
var _cli_stage_phase: String = ""
var _is_server_sim: bool = true
var _match_started: bool = false
var _standalone_team_active: bool = false
var _local_net_id: int = 1
var _pck_mounted: bool = false

var _phase: int = PH_PREP
var _round_idx: int = 0
var _grid_size: int = 3
var _srv_time: float = 0.0
var _vis_time: float = 0.0
var _phase_timer: float = 2.5
var _phase_elapsed: float = 0.0
var _choose_deadline_timer: float = 5.0
var _choose_fast_forwarded: bool = false
var _client_choose_fast_forwarded: bool = false
var _client_choose_snap_timer: float = 5.0
var _last_countdown_sec: int = 4
var _last_ekg_beat: int = 99
var _you_marker_timer: float = 0.0
var _map_seed: int = 20261231
var _sync_accum: float = 0.0
var _fx_warmed_up: bool = false
var _client_round_end_locked: bool = false
var _round_all_wiped: bool = false
var _incoming_fx_played_round: int = -1
var _impact_fx_played_round: int = -1
var _mortar_recoil: float = 0.0
var _rng := RandomNumberGenerator.new()

var _banner_timer: float = 0.0
var _banner_text: String = ""
var _banner_color: Color = Color.WHITE

var _players: Dictionary = {}
var _player_order: Array = []
var _player_rigs: Dictionary = {}
var _craters: Dictionary = {} # Vector2i -> true
var _gold_cells: Array[Vector2i] = []
var _new_craters_this_round: Array[Vector2i] = []
var _last_impact_events: Array = []
var _final_scores: Dictionary = {}
var _summary_rows: Array = []
var _summary_awards: String = ""

# Local-only 2-step mouse selection state during PH_CHOOSE
var _local_step: int = 1
var _local_move_cell: Vector2i = Vector2i(-1, -1)
var _local_bomb_cell: Vector2i = Vector2i(-1, -1)
var _local_locked: bool = false
var _local_submit_seq: int = 0
var _hovered_cell: Vector2i = Vector2i(-1, -1)
var _teammate_move_hints: Dictionary = {} # teammate_nid -> Vector2i
var _pending_teammate_hints: Dictionary = {} # round_idx -> Dictionary[teammate_nid -> Vector2i]
var _pending_choice_acks: Dictionary = {}
var _pending_impact_bundles: Dictionary = {}
var _last_sent_teammate_hints: Array = [] # test hook for verifying directed team RPCs

var _arena_root: Node3D = null
var _players_root: Node3D = null
var _fx_root: Node3D = null
var _shader_layer: CanvasLayer = null
var _camera: Camera3D = null
var _cam_base_pos: Vector3 = Vector3.ZERO
var _cam_look_at: Vector3 = Vector3.ZERO
var _cam_shake: float = 0.0

var _stage_handles: Dictionary = {}
var _tile_nodes: Dictionary = {}
var _lava_mat: StandardMaterial3D = null
var _lamp_sway: Node3D = null
var _fans: Array = []
var _mortar_pivots: Array = []

var _pending_mouse_clicks: Array = []
var _last_mouse_pos: Vector2 = Vector2(-9999.0, -9999.0)
var _hover_chip: int = -1
var _cur_cursor_alias: String = ""
var _owns_cursor: bool = false
var _cursor_acquire_pending: bool = false
var _allow_headless_cursor_for_test: bool = false

var _sfx_boom: AudioStreamPlayer = null
var _sfx_explosion: AudioStreamPlayer = null
var _sfx_scream: AudioStreamPlayer = null
var _sfx_ding: AudioStreamPlayer = null
var _sfx_ekg: AudioStreamPlayer = null
var _sfx_horn: AudioStreamPlayer = null
var _sfx_click: AudioStreamPlayer = null


static func _pick_loc(en: String, cn: String, tw: String) -> String:
	var low: String = TranslationServer.get_locale().to_lower()
	if low == "zht" or low.contains("tw") or low.contains("hk") or low.contains("hant") or low.contains("mo"):
		return tw
	if low.begins_with("zh") or low == "zhs":
		return cn
	return en


func _load_script_res(reg_path: String, local_file: String):
	if ResourceLoader.exists(reg_path):
		var res = ResourceLoader.load(reg_path)
		if res != null:
			return res
	var fallback_path: String = "res://" + local_file
	if ResourceLoader.exists(fallback_path):
		return ResourceLoader.load(fallback_path)
	return null


func _acquire_team_support():
	if Engine.has_meta(&"mpm_core"):
		var core = Engine.get_meta(&"mpm_core")
		if core is Dictionary:
			var factory = (core as Dictionary).get("create_team_support", Callable())
			if factory is Callable and (factory as Callable).is_valid():
				return (factory as Callable).call()
			var ts_script = (core as Dictionary).get("team_support_script", null)
			if ts_script is GDScript:
				return (ts_script as GDScript).new()
	if ResourceLoader.exists("res://mods_mpm_core/team_support.gd"):
		var ts_res = ResourceLoader.load("res://mods_mpm_core/team_support.gd")
		if ts_res is GDScript:
			return (ts_res as GDScript).new()
	return null


func _load_helpers() -> void:
	if _team == null:
		_team = _acquire_team_support()
	if C != null:
		return
	C = _load_script_res(CONFIG_RES, "config.gd")
	M = _load_script_res(MESHES_RES, "arena_meshes.gd")
	var fx_cls = _load_script_res(FX_POOL_RES, "fx_pool.gd")
	if fx_cls != null:
		_fx_pool = fx_cls.new()
	var hud_cls = _load_script_res(HUD_RES, "hud_ui.gd")
	if hud_cls != null:
		_hud = hud_cls.new()
	var ai_cls = _load_script_res(AI_RES, "ai_controller.gd")
	if ai_cls != null:
		_ai_ctrl = ai_cls.new()


func _ready() -> void:
	_load_helpers()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var smoke_test: bool = false
	for arg in args:
		if arg == "--self-test":
			_is_self_test = true
			var st_cls = _load_script_res(SELF_TEST_RES, "self_test.gd")
			if st_cls != null:
				_self_test_runner = st_cls.new()
				_self_test_runner.run_self_tests.call_deferred(self)
			return
		elif arg == "--smoke-test":
			smoke_test = true
		elif arg.begins_with("--screenshot="):
			_screenshot_path = arg.substr("--screenshot=".length())
		elif arg.begins_with("--capture-screenshot="):
			_screenshot_path = arg.substr("--capture-screenshot=".length())
		elif arg.begins_with("--players="):
			_cli_players = clampi(int(arg.substr("--players=".length())), 2, 12)
			_cli_use_teams = false
		elif arg.begins_with("--teams="):
			_cli_teams = clampi(int(arg.substr("--teams=".length())), 2, 4)
			_cli_use_teams = true
		elif arg.begins_with("--per-team="):
			_cli_per_team = clampi(int(arg.substr("--per-team=".length())), 1, 4)
			_cli_use_teams = true
		elif arg.begins_with("--round="):
			_cli_stage_round = clampi(int(arg.substr("--round=".length())) - 1, 0, 4)
		elif arg.begins_with("--phase="):
			_cli_stage_phase = arg.substr("--phase=".length()).strip_edges().to_lower()

	if smoke_test:
		_is_self_test = true
		_standalone_mode = true
		_is_server_sim = true
		var smoke_roster: Array = _build_standalone_roster(true)
		_setup_match_local(0, _map_seed, smoke_roster, true)
		for _i in range(360):
			step_simulation(1.0 / 60.0)
		print("SMOKE_TEST_PASSED players=%d grid=%dx%d teams=%s" % [smoke_roster.size(), _grid_size, _grid_size, str(_cli_use_teams)])
		get_tree().quit(0)
		return

	if not _screenshot_path.is_empty():
		_standalone_mode = true
		_is_server_sim = true
		_mount_preview_pck()
		var demo_roster: Array = _build_screenshot_roster()
		_setup_match_local(0, _map_seed, demo_roster, false)
		stage_screenshot_scene(_cli_use_teams, _cli_stage_round, _cli_stage_phase)
		call_deferred("_capture_and_quit")
		return

	if get_parent() == get_tree().root:
		_standalone_mode = true
		_is_server_sim = true
		_mount_preview_pck()
		var roster: Array = _build_standalone_roster(false)
		_setup_match_local(0, _map_seed, roster, false)


func _mount_preview_pck() -> void:
	if _pck_mounted or _is_self_test:
		return
	_pck_mounted = true
	if ResourceLoader.exists("res://shaders/vignette.gdshader"):
		return
	var pck_path: String = OS.get_environment("MP_PCK_PATH")
	if not pck_path.is_empty() and FileAccess.file_exists(pck_path):
		ProjectSettings.load_resource_pack(pck_path, false)


func _unhandled_input(event: InputEvent) -> void:
	if _is_self_test or not _screenshot_path.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and _phase == PH_CHOOSE and not _is_pause_menu_open() and _players.has(_local_net_id):
			var lp_ev: Dictionary = _players[_local_net_id] as Dictionary
			if not bool(lp_ev["is_ai"]) and bool(lp_ev["alive"]):
				if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
					_pending_mouse_clicks.append({"btn": int(mb.button_index), "pos": mb.position})
					var vp_ev: Viewport = get_viewport()
					if vp_ev != null:
						vp_ev.set_input_as_handled()
		return
	if not _standalone_mode:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_R:
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F2:
			_cli_use_teams = false
			_cli_players = 4
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F3:
			_cli_use_teams = true
			_cli_teams = 2
			_cli_per_team = 2
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F4:
			_cli_use_teams = false
			_cli_players = 8
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_ESCAPE:
			get_tree().quit(0)


func _capture_and_quit() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_animate_visuals(0.02)
	if _fx_pool != null:
		_fx_pool.tick(0.03)
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		var dir_path: String = _screenshot_path.get_base_dir()
		if not dir_path.is_empty():
			DirAccess.make_dir_recursive_absolute(dir_path)
		img.save_png(_screenshot_path)
		print("SCREENSHOT_SAVED:" + _screenshot_path)
	get_tree().quit(0)


func _build_standalone_roster(all_ai: bool) -> Array:
	var roster: Array = []
	if not _cli_use_teams:
		var n: int = clampi(_cli_players, 2, 12)
		for i in range(n):
			var nid: int = i + 1
			roster.append({
				"id": i,
				"network_id": nid,
				"nickname": "Player %d" % nid if (i == 0 and not all_ai) else "Bot %d" % i,
				"team_id": 0,
				"is_ai": true if all_ai else (i > 0),
				"customization": [],
			})
		return roster

	var teams: int = clampi(_cli_teams, 2, 4)
	var per_team: int = clampi(_cli_per_team, 1, 4)
	var idx: int = 0
	for tid in range(1, teams + 1):
		for slot in range(per_team):
			var nid: int = idx + 1
			roster.append({
				"id": idx,
				"network_id": nid,
				"nickname": "Player %d" % nid if (idx == 0 and not all_ai) else "T%d-Bot%d" % [tid, slot + 1],
				"team_id": tid,
				"is_ai": true if all_ai else (idx > 0),
				"customization": [],
			})
			idx += 1
	return roster


func _build_screenshot_roster() -> Array:
	var roster: Array = _build_standalone_roster(true)
	if not roster.is_empty():
		(roster[0] as Dictionary)["is_ai"] = false
		(roster[0] as Dictionary)["nickname"] = "YOU"
	return roster


## ============================================================================
## Headless / Test API & Screenshot Staging
## ============================================================================

func setup_headless_match(roster: Array, _team_mode: bool = false, seed_val: int = 20261231, all_ai: bool = false) -> void:
	_is_self_test = true
	_standalone_mode = true
	_is_server_sim = true
	_local_net_id = 1
	_setup_match_local(0, seed_val, roster, all_ai)


func begin_round_for_test(round_idx: int = 0, duration_override: float = -1.0) -> void:
	_round_idx = clampi(round_idx, 0, int(C.TOTAL_ROUNDS) - 1)
	_begin_choose_phase()
	if duration_override > 0.0:
		_phase_timer = duration_override
		_choose_deadline_timer = duration_override
	_client_choose_fast_forwarded = false
	_client_choose_snap_timer = _phase_timer


func submit_step1_for_test(nid: int, move_cell: Vector2i) -> bool:
	return _apply_step1_choice(nid, move_cell, 0)


func submit_full_choice_for_test(nid: int, move_cell: Vector2i, bomb_cell: Vector2i, locked_in: bool = true) -> bool:
	return _apply_full_choice(nid, move_cell, bomb_cell, locked_in, 0)


func advance_to_dash_for_test() -> void:
	_enter_dash_phase()


func advance_to_incoming_for_test() -> void:
	_enter_incoming_phase()


func advance_to_impact_for_test() -> void:
	_enter_impact_phase()


func step_simulation(dt: float) -> void:
	if not _is_server_sim or _phase == PH_ENDED or not _match_started:
		return
	_srv_time += dt
	_phase_elapsed += dt
	_phase_timer = maxf(0.0, _phase_timer - dt)
	if _phase == PH_CHOOSE:
		_choose_deadline_timer = maxf(0.0, _choose_deadline_timer - dt)

	if _phase == PH_PREP:
		_step_prep()
	elif _phase == PH_CHOOSE:
		_step_choose()
	elif _phase == PH_DASH:
		_step_dash()
	elif _phase == PH_INCOMING:
		_step_incoming()
	elif _phase == PH_IMPACT:
		_step_impact()


func get_player_state(nid: int) -> Dictionary:
	if _players.has(nid):
		return (_players[nid] as Dictionary).duplicate(true)
	return {}


func get_network_snapshot_for_test() -> Dictionary:
	return _build_snapshot()


func stage_screenshot_scene(team_mode: bool = false, round_override: int = -1, phase_name: String = "") -> void:
	if _player_order.size() < 2:
		return
	_fx_warmed_up = true
	var target_round: int = round_override if round_override >= 0 else (4 if phase_name == "impact" else (1 if team_mode else 2))
	var target_phase: String = phase_name if not phase_name.is_empty() else ("choose" if team_mode else "incoming")

	_craters.clear()
	if target_round >= 2:
		_craters[Vector2i(0, 0)] = true
		if _grid_size >= 4:
			_craters[Vector2i(3, 0)] = true
			_craters[Vector2i(0, 3)] = true
		elif target_round >= 4:
			_craters[Vector2i(2, 2)] = true

	_round_idx = clampi(target_round, 0, int(C.TOTAL_ROUNDS) - 1)
	_begin_choose_phase()

	# Place crisp deterministic gold pallets for clean visual framing
	_gold_cells.clear()
	if _grid_size >= 4:
		_gold_cells.append(Vector2i(1, 1))
		_gold_cells.append(Vector2i(2, 2))
	else:
		_gold_cells.append(Vector2i(1, 1))

	# Give players realistic accumulated mid/late-game scores
	for i in range(_player_order.size()):
		var nid: int = int(_player_order[i])
		var p: Dictionary = _players[nid] as Dictionary
		p["total_gold"] = (target_round * 45) + ((i * 30) % 90)
		p["kills_total"] = i % 3

	var intact: Array[Vector2i] = _get_intact_cells()
	# Position characters cleanly across distinct intact cells with zero drop-in offset
	for i in range(_player_order.size()):
		var nid: int = int(_player_order[i])
		var p: Dictionary = _players[nid] as Dictionary
		var start_c: Vector2i = intact[i % intact.size()]
		p["cell"] = start_c
		p["prev_cell"] = start_c
		if _player_rigs.has(nid):
			(_player_rigs[nid] as Dictionary)["drop_in_timer"] = 0.0

	if target_phase == "choose":
		# Showcase 2-step pure-mouse UX + team dodge arrow synergy!
		var p0_move: Vector2i = Vector2i(1, 1) if not _craters.has(Vector2i(1, 1)) else intact[0]
		_apply_step1_choice(_local_net_id, p0_move, 1)
		_local_move_cell = p0_move
		_local_step = 2
		_local_locked = false
		_hovered_cell = Vector2i(2, 1) if not _craters.has(Vector2i(2, 1)) else intact[mini(1, intact.size() - 1)]
		if team_mode and _player_order.size() >= 2:
			var mate_nid: int = int(_player_order[1])
			var mate_dest: Vector2i = Vector2i(0, 2) if not _craters.has(Vector2i(0, 2)) else intact[mini(2, intact.size() - 1)]
			# Place T2-Bot2 on (2,2) so T1-Bot2's teammate dodge arrow to (0,2) crosses open floor cleanly!
			if _player_order.size() >= 4:
				var e2_nid: int = int(_player_order[3])
				(_players[e2_nid] as Dictionary)["cell"] = Vector2i(2, 2)
				(_players[e2_nid] as Dictionary)["prev_cell"] = Vector2i(2, 2)
			_apply_step1_choice(mate_nid, mate_dest, 1)
			_teammate_move_hints[mate_nid] = mate_dest
		_phase_elapsed = 2.2
		_phase_timer = 2.8
		_you_marker_timer = 0.0
		_set_banner_local(
			_pick_loc("ROUND %d/%d — STEP 2: PICK MORTAR TARGET!", "第 %d/%d 轮 — 第 2 步: 选格砸迫击炮!", "第 %d/%d 輪 — 第 2 步: 選格砸迫擊砲!") % [_round_idx + 1, int(C.TOTAL_ROUNDS)],
			Color(1.0, 0.84, 0.28),
			4.0
		)
		_animate_visuals(0.05)
		return

	# Assign dramatic converging moves & mortar targets for INCOMING / IMPACT showcase
	var gold_c: Vector2i = _gold_cells[0]
	for i in range(_player_order.size()):
		var nid: int = int(_player_order[i])
		var move_c: Vector2i = gold_c if (i == 1 or (i == 4 and _grid_size >= 4)) else intact[(i + 1) % intact.size()]
		var bomb_c: Vector2i = gold_c if (i == 0 or i == 2) else intact[(i + 2) % intact.size()]
		if _grid_size >= 4 and _gold_cells.size() >= 2:
			# Spread 8P players crisply across the 4x4 grid with 2 players contesting the two Gold Pallets
			if i == 0:
				move_c = Vector2i(2, 0)
				bomb_c = _gold_cells[0]
			elif i == 1:
				move_c = _gold_cells[0]
				bomb_c = Vector2i(3, 1)
			elif i == 2:
				move_c = _gold_cells[0]
				bomb_c = Vector2i(3, 1)
			elif i == 3:
				move_c = Vector2i(2, 1)
				bomb_c = _gold_cells[1]
			elif i == 4:
				move_c = _gold_cells[1]
				bomb_c = Vector2i(0, 2)
			elif i == 5:
				move_c = Vector2i(0, 2)
				bomb_c = Vector2i(1, 2)
			elif i == 6:
				move_c = Vector2i(1, 2)
				bomb_c = Vector2i(3, 2)
			else:
				move_c = Vector2i(3, 3)
				bomb_c = Vector2i(2, 3)
		elif bomb_c == move_c:
			bomb_c = intact[(i + 3) % intact.size()]
		if target_phase == "impact" and _round_idx == int(C.CROSS_MORTAR_ROUND_IDX):
			# Round 5 Cross Mortar finale: YOU stand safe at corner (0,2) cheering while YOUR '+' cross at (1,1) blasts all 3 rivals!
			if i == 0:
				move_c = Vector2i(0, 2)
				bomb_c = Vector2i(1, 1)
			elif i == 1:
				move_c = Vector2i(1, 1)
				bomb_c = Vector2i(2, 0)
			elif i == 2:
				move_c = Vector2i(1, 2)
				bomb_c = Vector2i(2, 0)
			else:
				move_c = Vector2i(2, 1)
				bomb_c = Vector2i(1, 0)
		_apply_full_choice(nid, move_c, bomb_c, true, 1)

	_enter_dash_phase()
	_enter_incoming_phase()

	if target_phase == "incoming":
		_phase_elapsed = 0.44
		_phase_timer = 0.36
		_you_marker_timer = 0.0
		_animate_visuals(0.02)
		if _fx_pool != null:
			_fx_pool.set_incoming_progress(0.56)
			_fx_pool.tick(0.01)
		_animate_visuals(0.02)
		return

	# IMPACT detonation frame (especially dramatic for Round 5 Cross Mortar!)
	_enter_impact_phase()
	_phase_elapsed = 0.28
	_phase_timer = 1.52
	_you_marker_timer = 0.0
	_animate_visuals(0.05)
	if _fx_pool != null:
		_fx_pool.tick(0.05)
	_animate_visuals(0.05)


## ============================================================================
## Match Setup & Official Minigame Entry
## ============================================================================

func _pick_match_seed(round_num: int) -> int:
	if _is_server_sim and not _is_self_test and not _standalone_mode:
		var priv_rng := RandomNumberGenerator.new()
		priv_rng.randomize()
		return priv_rng.randi_range(1, 0x7FFFFFFF)
	return 20261231 + round_num * 97


@rpc("authority", "call_local", "reliable")
func start_round(roster: Array) -> void:
	_load_helpers()
	_is_server_sim = multiplayer.is_server()
	_local_net_id = multiplayer.get_unique_id() if not _standalone_mode else 1
	var round_num: int = 0
	var match_seed: int = 0
	if not roster.is_empty() and roster[0] is Dictionary:
		var r0: Dictionary = roster[0] as Dictionary
		round_num = int(r0.get("round_number", 0))
		match_seed = int(r0.get("match_seed", 0))
	if match_seed <= 0:
		match_seed = _pick_match_seed(round_num)
	_setup_match_local(round_num, match_seed, roster, false)


func player_disconnected(network_id: int) -> void:
	if not _is_server_sim or not _players.has(network_id):
		return
	var p: Dictionary = _players[network_id] as Dictionary
	if _phase == PH_CHOOSE and (bool(p["step1_locked"]) or (p["move_cell"] as Vector2i).x >= 0):
		_notify_teammates_of_dodge(network_id, Vector2i(-1, -1))
	p["connected"] = false
	p["alive"] = false
	p["move_cell"] = Vector2i(-1, -1)
	p["bomb_cell"] = Vector2i(-1, -1)
	p["locked_in"] = true
	p["step1_locked"] = true
	_teammate_move_hints.erase(network_id)
	_sync_accum = float(C.SNAPSHOT_INTERVAL)


func _clear_scene_children() -> void:
	_match_started = false
	if _fx_pool != null and _fx_pool.has_method("clear_all"):
		_fx_pool.clear_all()
	for child_node in [_arena_root, _players_root, _fx_root]:
		if child_node != null and is_instance_valid(child_node):
			child_node.queue_free()
	_arena_root = null
	_players_root = null
	_fx_root = null
	_stage_handles.clear()
	_tile_nodes.clear()
	_player_rigs.clear()
	_lava_mat = null
	_lamp_sway = null
	_fans.clear()
	_mortar_pivots.clear()
	_hover_chip = -1
	_hovered_cell = Vector2i(-1, -1)
	_cur_cursor_alias = ""
	_cursor_acquire_pending = false


func _setup_match_local(round_idx: int, seed_val: int, roster: Array, all_ai: bool = false) -> void:
	_load_helpers()
	_clear_scene_children()
	_map_seed = seed_val + round_idx * 31
	_rng.seed = _map_seed

	if _team != null:
		_team.begin_match(self, roster)
	else:
		var distinct_t: Dictionary = {}
		for raw_r in roster:
			if raw_r is Dictionary:
				var rt_id: int = int((raw_r as Dictionary).get("team_id", 0))
				if rt_id > 0:
					distinct_t[rt_id] = true
		_standalone_team_active = distinct_t.size() >= 2

	var sorted_roster: Array = _prepare_sorted_roster(roster)
	_grid_size = int(C.grid_size_for_players(sorted_roster.size()))

	_phase = PH_PREP
	_round_idx = 0
	_srv_time = 0.0
	_vis_time = 0.0
	_phase_timer = float(C.PREP_DURATION)
	_phase_elapsed = 0.0
	_choose_deadline_timer = float(C.CHOOSE_DURATION)
	_choose_fast_forwarded = false
	_client_choose_fast_forwarded = false
	_client_choose_snap_timer = float(C.CHOOSE_DURATION)
	_last_countdown_sec = 4
	_last_ekg_beat = 99
	_you_marker_timer = float(C.PREP_DURATION)
	_sync_accum = 0.0
	_fx_warmed_up = false
	_client_round_end_locked = false
	_round_all_wiped = false
	_incoming_fx_played_round = -1
	_impact_fx_played_round = -1
	_mortar_recoil = 0.0
	_cam_shake = 0.0
	_banner_timer = 0.0
	_banner_text = ""

	_players.clear()
	_player_order.clear()
	_craters.clear()
	_gold_cells.clear()
	_new_craters_this_round.clear()
	_last_impact_events.clear()
	_final_scores.clear()
	_summary_rows.clear()
	_summary_awards = ""
	_teammate_move_hints.clear()
	_pending_teammate_hints.clear()
	_pending_choice_acks.clear()
	_pending_impact_bundles.clear()
	_last_sent_teammate_hints.clear()
	_pending_mouse_clicks.clear()

	# 2-3P pre-crater balance: randomly collapse 1 corner into a lava pit from match start!
	var pre_craters: int = int(C.pre_crater_count_for_players(sorted_roster.size()))
	if pre_craters > 0:
		var corners: Array[Vector2i] = C.corner_cells(_grid_size)
		var pick_c: Vector2i = corners[_rng.randi_range(0, corners.size() - 1)]
		_craters[pick_c] = true

	_arena_root = Node3D.new()
	_arena_root.name = "ArenaRoot"
	add_child(_arena_root)
	_players_root = Node3D.new()
	_players_root.name = "PlayersRoot"
	add_child(_players_root)
	_fx_root = Node3D.new()
	_fx_root.name = "FxRoot"
	add_child(_fx_root)

	if not _is_self_test and M != null and M.has_method("preload_stage_assets"):
		M.preload_stage_assets()

	if not _is_self_test:
		_ensure_environment_and_camera(_grid_size)
		_setup_post_fx()
		_init_audio()
		if M != null and M.has_method("build_stage"):
			_stage_handles = M.build_stage(_arena_root, C, _grid_size) as Dictionary
			var t_raw = _stage_handles.get("tiles", {})
			if t_raw is Dictionary:
				_tile_nodes = t_raw as Dictionary
			_lava_mat = _stage_handles.get("lava_mat", null) as StandardMaterial3D
			_lamp_sway = _stage_handles.get("lamp_sway", null) as Node3D
			var f_raw = _stage_handles.get("fans", [])
			if f_raw is Array:
				_fans = f_raw as Array
			var mp_raw = _stage_handles.get("mortar_pivots", [])
			if mp_raw is Array:
				_mortar_pivots = mp_raw as Array
		if _fx_pool != null and _fx_pool.has_method("setup"):
			var cjk_f: Font = M.load_cjk_terminal_font() as Font if M != null else null
			_fx_pool.setup(_fx_root, cjk_f, float(C.tile_size_for_grid(_grid_size)), false)
		if _hud != null and _hud.has_method("setup"):
			_hud.setup(self)
			_hud.show_summary("", [], "", false)
			_hud.set_banner("", Color.WHITE, false)
			_hud.set_countdown("", false)

	_spawn_players(sorted_roster, all_ai)
	_pick_round_gold_cells()

	if _ai_ctrl != null:
		_ai_ctrl.reset_match(_players, _map_seed)

	_reset_local_pick_state()
	_sync_crater_lights()
	_match_started = true
	if not _is_self_test:
		_set_cursor_visible(true)
		_animate_visuals(0.0)


func _is_team_mode_active() -> bool:
	if _team != null:
		return bool(_team.is_active())
	return _standalone_team_active


func _team_tag_for(tid: int) -> String:
	if tid <= 0:
		return ""
	if _team != null:
		return str(_team.team_tag(tid))
	match tid:
		1: return _pick_loc("[RED]", "[红]", "[紅]")
		2: return _pick_loc("[BLU]", "[蓝]", "[藍]")
		3: return _pick_loc("[GRN]", "[绿]", "[綠]")
		4: return _pick_loc("[YEL]", "[黄]", "[黃]")
		_: return ""


func _prepare_sorted_roster(roster: Array) -> Array:
	var team_active: bool = _is_team_mode_active()
	var list: Array = []
	for raw_r in roster:
		if raw_r is Dictionary:
			list.append((raw_r as Dictionary).duplicate(false))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if team_active:
			var ta: int = int(a.get("team_id", 0))
			if ta <= 0 and _team != null:
				ta = _team.player_team(int(a.get("network_id", 0)))
			var tb: int = int(b.get("team_id", 0))
			if tb <= 0 and _team != null:
				tb = _team.player_team(int(b.get("network_id", 0)))
			var ka: int = ta if ta > 0 else 999
			var kb: int = tb if tb > 0 else 999
			if ka != kb:
				return ka < kb
		return int(a.get("network_id", 0)) < int(b.get("network_id", 0))
	)
	return list


func _get_intact_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for gy in range(_grid_size):
		for gx in range(_grid_size):
			var c := Vector2i(gx, gy)
			if not _craters.has(c):
				out.append(c)
	return out


func _spawn_players(sorted_roster: Array, all_ai: bool) -> void:
	var team_active: bool = _is_team_mode_active()
	var intact: Array[Vector2i] = _get_intact_cells()
	# Order initial spawn cells cleanly around the outer perimeter before center
	var spawn_order: Array[Vector2i] = []
	for c in intact:
		if c.x == 0 or c.y == 0 or c.x == _grid_size - 1 or c.y == _grid_size - 1:
			spawn_order.append(c)
	for c in intact:
		if not spawn_order.has(c):
			spawn_order.append(c)

	for i in range(sorted_roster.size()):
		var r: Dictionary = sorted_roster[i] as Dictionary
		var nid: int = int(r.get("network_id", i + 1))
		var tid: int = int(r.get("team_id", 0))
		if tid <= 0 and _team != null:
			tid = _team.player_team(nid)
		if not team_active:
			tid = 0
		var is_ai: bool = all_ai or bool(r.get("is_ai", nid < 0))
		var nick: String = str(r.get("nickname", "P%d" % nid))
		var cust: Array = r.get("customization", []) as Array
		var cell: Vector2i = spawn_order[i % spawn_order.size()] if not spawn_order.is_empty() else Vector2i(0, 0)
		var accent: Color = C.team_color(tid) as Color if (team_active and tid > 0) else (C.player_fallback_color(i) as Color)
		var t_tag: String = _team_tag_for(tid) if (team_active and tid > 0) else ""
		var is_local: bool = (not is_ai) and (nid == _local_net_id)

		var wpos: Vector3 = C.cell_to_world(cell, _grid_size) as Vector3
		if not _is_self_test and M != null and M.has_method("build_player_rig") and _players_root != null:
			var rig: Dictionary = M.build_player_rig(_players_root, i, nid, wpos, accent, nick, cust, t_tag, is_local, sorted_roster.size()) as Dictionary
			_player_rigs[nid] = rig

		_player_order.append(nid)
		_players[nid] = {
			"network_id": nid,
			"slot_index": i,
			"nickname": nick,
			"team_id": tid,
			"team_tag": t_tag,
			"is_ai": is_ai,
			"connected": true,
			"alive": true,
			"cell": cell,
			"prev_cell": cell,
			"move_cell": Vector2i(-1, -1),
			"bomb_cell": Vector2i(-1, -1),
			"step1_locked": false,
			"locked_in": false,
			"submit_seq": 0,
			"total_gold": 0,
			"round_delta": 0,
			"kills_total": 0,
			"blasted_total": 0,
			"round_blasted": false,
			"round_shielded": false,
			"round_got_gold": false,
			"round_kills": 0,
			"round_kill_names": [],
			"outcome_tag": "",
			"blast_launch_dir": Vector3(0.0, 1.0, -1.0),
			"accent_color": accent,
		}


func _pick_round_gold_cells() -> void:
	_gold_cells.clear()
	var intact: Array[Vector2i] = _get_intact_cells()
	if intact.is_empty():
		return
	var want: int = mini(int(C.gold_pallet_count_for_players(_player_order.size())), intact.size())
	var pool: Array[Vector2i] = intact.duplicate()
	# Deterministic shuffle seeded by map_seed + round_idx
	var grng := RandomNumberGenerator.new()
	grng.seed = _map_seed + _round_idx * 4219 + 73
	for i in range(pool.size() - 1, 0, -1):
		var j: int = grng.randi_range(0, i)
		var tmp: Vector2i = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	# Prefer non-adjacent gold tiles when picking 2 pallets on 4x4
	for c in pool:
		if _gold_cells.size() >= want:
			break
		if _gold_cells.size() == 1:
			var first: Vector2i = _gold_cells[0]
			if absi(c.x - first.x) + absi(c.y - first.y) <= 1 and pool.size() > 3:
				continue
		_gold_cells.append(c)
	while _gold_cells.size() < want:
		for c in pool:
			if not _gold_cells.has(c):
				_gold_cells.append(c)
				break


func _ensure_environment_and_camera(grid_size: int) -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = Camera3D.new()
		_camera.name = "StageCamera"
		_camera.current = true
		add_child(_camera)

	var pose: Dictionary = C.camera_pose_for_grid(grid_size) as Dictionary
	_cam_base_pos = pose.get("pos", Vector3(0.0, 9.05, 7.10)) as Vector3
	_cam_look_at = pose.get("look_at", Vector3(0.0, 0.15, 0.30)) as Vector3
	_camera.fov = float(pose.get("fov", 44.0))
	_camera.position = _cam_base_pos
	_camera.look_at(_cam_look_at, Vector3.UP)

	if get_node_or_null("WorldEnv") == null:
		var env_node := WorldEnvironment.new()
		env_node.name = "WorldEnv"
		var env := Environment.new()
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.012, 0.010, 0.009)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.36, 0.30, 0.28)
		env.ambient_light_energy = 0.22
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.02
		env.adjustment_contrast = 1.14
		env.adjustment_saturation = 0.78
		env.glow_enabled = false
		env.ssao_enabled = true
		env.ssao_radius = 0.72
		env.ssao_intensity = 1.85
		env.ssao_power = 1.45
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(0.020, 0.016, 0.014)
		env.fog_depth_begin = 11.0
		env.fog_depth_end = 28.0
		env.fog_depth_curve = 1.25
		env_node.environment = env
		add_child(env_node)


func _setup_post_fx() -> void:
	if _shader_layer != null and is_instance_valid(_shader_layer):
		return
	var post_shader: Shader = null
	var vig_shader: Shader = null
	if ResourceLoader.exists("res://shaders/posterization.gdshader"):
		post_shader = ResourceLoader.load("res://shaders/posterization.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/vignette.gdshader"):
		vig_shader = ResourceLoader.load("res://shaders/vignette.gdshader") as Shader
	if post_shader == null and vig_shader == null:
		return

	_shader_layer = CanvasLayer.new()
	_shader_layer.name = "PostFXLayer"
	_shader_layer.layer = 1
	add_child(_shader_layer)

	var fx_root := Control.new()
	fx_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_layer.add_child(fx_root)

	if vig_shader != null:
		var vig_holder := Control.new()
		vig_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vig_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(vig_holder)
		var vig_copy := BackBufferCopy.new()
		vig_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		vig_holder.add_child(vig_copy)
		var vig_rect := ColorRect.new()
		vig_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vm := ShaderMaterial.new()
		vm.shader = vig_shader
		vm.set_shader_parameter("radius", 0.90)
		vm.set_shader_parameter("softness", 0.38)
		vm.set_shader_parameter("intensity", 2.15)
		vm.set_shader_parameter("contrast", 1.55)
		vm.set_shader_parameter("vignette_color", Color(0.0, 0.0, 0.0, 1.0))
		vig_rect.material = vm
		vig_holder.add_child(vig_rect)

	if post_shader != null:
		var post_holder := Control.new()
		post_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		post_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(post_holder)
		var post_copy := BackBufferCopy.new()
		post_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		post_holder.add_child(post_copy)
		var post_rect := ColorRect.new()
		post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = post_shader
		pm.set_shader_parameter("SCREEN_WIDTH", 320.0)
		pm.set_shader_parameter("RED_COMPONENT", 12.0)
		pm.set_shader_parameter("GREEN_COMPONENT", 12.0)
		pm.set_shader_parameter("BLUE_COMPONENT", 12.0)
		post_rect.material = pm
		post_holder.add_child(post_rect)


func _make_audio_player(res_path: String, vol_db: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(res_path):
		return null
	var st = ResourceLoader.load(res_path)
	if not (st is AudioStream):
		return null
	var ap := AudioStreamPlayer.new()
	ap.stream = st as AudioStream
	ap.volume_db = vol_db
	add_child(ap)
	return ap


func _init_audio() -> void:
	if _sfx_boom != null:
		return
	_sfx_boom = _make_audio_player("res://audio/sfx/countdown_boom.ogg", -4.0)
	_sfx_explosion = _make_audio_player("res://audio/sfx/bad_explosion.ogg", -4.0)
	_sfx_scream = _make_audio_player("res://audio/unique/disco dodge/dd fall scream impact.ogg", -3.0)
	_sfx_ding = _make_audio_player("res://audio/sfx/airplane ding.ogg", -4.0)
	_sfx_ekg = _make_audio_player("res://audio/sfx/ekg_beep.ogg", -6.0)
	_sfx_horn = _make_audio_player("res://audio/sfx/intermission/definitely_not_a_clown_horn.ogg", -3.0)
	_sfx_click = _make_audio_player("res://audio/sfx/click4.ogg", -5.0)


func _play_sfx(ap: AudioStreamPlayer) -> void:
	if ap != null and is_instance_valid(ap) and not _is_self_test and _screenshot_path.is_empty() and DisplayServer.get_name() != "headless":
		ap.play()


func _sync_crater_lights() -> void:
	if _fx_pool == null or not _fx_pool.has_method("set_crater_light_positions"):
		return
	var pos_list: Array = []
	var keys: Array = _craters.keys()
	for raw_c in keys:
		if pos_list.size() >= 2:
			break
		pos_list.append(C.cell_to_world(raw_c as Vector2i, _grid_size))
	_fx_pool.set_crater_light_positions(pos_list)


## ============================================================================
## Main Loop & 2-Step Pure-Mouse Input
## ============================================================================

func _reset_local_pick_state() -> void:
	_local_step = 1
	_local_move_cell = Vector2i(-1, -1)
	_local_bomb_cell = Vector2i(-1, -1)
	_local_locked = false
	_local_submit_seq = 0
	_hovered_cell = Vector2i(-1, -1)
	_teammate_move_hints.clear()
	_pending_mouse_clicks.clear()
	_hover_chip = -1
	_set_cursor_icon("point")
	if _hud != null and _hud.has_method("set_hover_chip"):
		_hud.set_hover_chip(-1)


func _process(delta: float) -> void:
	if _is_self_test or not _match_started:
		return
	var dt: float = minf(delta, 0.05)
	_vis_time += dt

	if not _fx_warmed_up and _phase == PH_PREP and _screenshot_path.is_empty() and _fx_pool != null and _fx_pool.has_method("warmup_in_frustum"):
		_fx_warmed_up = true
		_fx_pool.warmup_in_frustum(Vector3(0.0, 0.35, 0.0))

	if _you_marker_timer > 0.0:
		_you_marker_timer = maxf(0.0, _you_marker_timer - dt)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - dt)

	if _owns_cursor and not _is_pause_menu_open():
		if _cursor_acquire_pending:
			_complete_cursor_acquire()
		_enforce_pure_mouse_gm()

	_poll_local_input()

	if _is_server_sim:
		var prev_phase_srv: int = _phase
		var prev_round_srv: int = _round_idx
		step_simulation(dt)
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_sync_accum += dt
			var phase_switched: bool = (_phase != prev_phase_srv or _round_idx != prev_round_srv)
			if phase_switched or _sync_accum >= float(C.SNAPSHOT_INTERVAL):
				_sync_accum = 0.0
				_rpc_state_snapshot.rpc(_build_snapshot())
	else:
		_phase_elapsed += dt
		if _phase == PH_CHOOSE:
			var gap: float = _phase_timer - _client_choose_snap_timer
			if gap > 0.0:
				var catch_step: float = maxf(dt, gap * clampf(dt * 10.0, 0.0, 1.0))
				_phase_timer = maxf(_client_choose_snap_timer, _phase_timer - catch_step)
		else:
			_phase_timer = maxf(0.0, _phase_timer - dt)

	_animate_visuals(dt)


func _raycast_cell_from_screen(mpos: Vector2) -> Vector2i:
	if _camera == null or not is_instance_valid(_camera):
		return Vector2i(-1, -1)
	var ray_ori: Vector3 = _camera.project_ray_origin(mpos)
	var ray_dir: Vector3 = _camera.project_ray_normal(mpos)
	if absf(ray_dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t: float = -ray_ori.y / ray_dir.y
	if t <= 0.0:
		return Vector2i(-1, -1)
	var hit: Vector3 = ray_ori + ray_dir * t
	return C.world_to_cell(hit, _grid_size)


func _is_cell_intact(c: Vector2i) -> bool:
	return bool(C.is_valid_cell(c, _grid_size)) and not _craters.has(c)


func _is_valid_bomb_cell(move_cell: Vector2i, bomb_cell: Vector2i) -> bool:
	if not _is_cell_intact(bomb_cell):
		return false
	# Prevent accidental double-click self-bomb (including R5 cross center on own tile)
	if move_cell.x >= 0 and bomb_cell == move_cell:
		return false
	return true


func _is_r5_cross_side_arm_self_hit(move_cell: Vector2i, bomb_cell: Vector2i) -> bool:
	if not bool(C.is_cross_round(_round_idx)) or move_cell.x < 0 or bomb_cell.x < 0:
		return false
	if bomb_cell == move_cell:
		return false
	var cells: Array[Vector2i] = C.cross_cells(bomb_cell, _grid_size)
	return cells.has(move_cell)


func _send_local_step1(move_cell: Vector2i) -> void:
	_local_submit_seq += 1
	if _is_server_sim:
		_apply_step1_choice(_local_net_id, move_cell, _local_submit_seq)
	elif multiplayer.has_multiplayer_peer():
		_rpc_submit_step1.rpc_id(1, _round_idx, _local_submit_seq, move_cell)


func _send_local_full(move_cell: Vector2i, bomb_cell: Vector2i, locked_in: bool) -> void:
	_local_submit_seq += 1
	if _is_server_sim:
		_apply_full_choice(_local_net_id, move_cell, bomb_cell, locked_in, _local_submit_seq)
	elif multiplayer.has_multiplayer_peer():
		_rpc_submit_choice.rpc_id(1, _round_idx, _local_submit_seq, move_cell, bomb_cell, locked_in)


func _handle_local_undo_to_step(target_step: int) -> void:
	if target_step <= 1:
		if _local_step == 1 and _local_move_cell.x < 0 and _local_bomb_cell.x < 0 and not _local_locked:
			return
		_local_step = 1
		_local_move_cell = Vector2i(-1, -1)
		_local_bomb_cell = Vector2i(-1, -1)
		_local_locked = false
		_send_local_full(Vector2i(-1, -1), Vector2i(-1, -1), false)
	else:
		if _local_move_cell.x < 0:
			_local_step = 1
			return
		if _local_step == 2 and _local_bomb_cell.x < 0 and not _local_locked:
			return
		_local_step = 2
		_local_bomb_cell = Vector2i(-1, -1)
		_local_locked = false
		_send_local_full(_local_move_cell, Vector2i(-1, -1), false)
	_play_sfx(_sfx_click)


func _poll_local_input() -> void:
	if not _screenshot_path.is_empty():
		return
	var can_act: bool = (_phase == PH_CHOOSE and _players.has(_local_net_id) and not _is_pause_menu_open())
	if can_act:
		var lp: Dictionary = _players[_local_net_id] as Dictionary
		if bool(lp["is_ai"]) or not bool(lp["alive"]):
			can_act = false
	if not can_act:
		_pending_mouse_clicks.clear()
		if _hover_chip != -1:
			_hover_chip = -1
			if _hud != null and _hud.has_method("set_hover_chip"):
				_hud.set_hover_chip(-1)
		_hovered_cell = Vector2i(-1, -1)
		_set_cursor_icon("point")
		return

	var vp: Viewport = get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else _last_mouse_pos
	var cm_node: Node = get_tree().root.get_node_or_null("CursorManager") if (get_tree() != null and get_tree().root != null) else null
	if _owns_cursor and _cursor_api_enabled() and (_cursor_acquire_pending or (cm_node != null and (not bool(cm_node.get("active")) or not bool(cm_node.call("is_visible"))))):
		_complete_cursor_acquire()
	var cursor_ready: bool = true if cm_node == null else bool(cm_node.call("is_visible"))

	if cursor_ready:
		_last_mouse_pos = mpos
		var chip_hov: int = _hud.hit_test_chip(mpos) if (_hud != null and _hud.has_method("hit_test_chip")) else -1
		if chip_hov != _hover_chip:
			_hover_chip = chip_hov
			if _hud != null and _hud.has_method("set_hover_chip"):
				_hud.set_hover_chip(chip_hov)

		var next_cursor: String = "point"
		if chip_hov == 0:
			_hovered_cell = Vector2i(-1, -1)
			next_cursor = "hover"
		elif chip_hov == 1:
			_hovered_cell = Vector2i(-1, -1)
			next_cursor = "hover" if _local_move_cell.x >= 0 else "invalid"
		elif not _local_locked:
			var hcell: Vector2i = _raycast_cell_from_screen(mpos)
			_hovered_cell = hcell
			if hcell.x >= 0:
				if _local_step == 1:
					if _is_cell_intact(hcell):
						next_cursor = "grab" if _gold_cells.has(hcell) else "hover"
					else:
						next_cursor = "invalid"
				else:
					if _is_valid_bomb_cell(_local_move_cell, hcell):
						next_cursor = "hover"
					else:
						next_cursor = "invalid"
		else:
			_hovered_cell = Vector2i(-1, -1)
		_set_cursor_icon(next_cursor)

	if not _pending_mouse_clicks.is_empty():
		var ev_click: Dictionary = _pending_mouse_clicks.pop_front() as Dictionary
		_pending_mouse_clicks.clear()
		var btn_idx: int = int(ev_click.get("btn", 0))
		var click_pos: Vector2 = ev_click.get("pos", mpos) as Vector2

		if btn_idx == MOUSE_BUTTON_RIGHT:
			if _local_locked:
				_handle_local_undo_to_step(2)
			elif _local_step == 2:
				_handle_local_undo_to_step(1)
			return

		if btn_idx == MOUSE_BUTTON_LEFT:
			var click_chip: int = _hud.hit_test_chip(click_pos) if (_hud != null and _hud.has_method("hit_test_chip")) else -1
			if click_chip == 0:
				_handle_local_undo_to_step(1)
				return
			elif click_chip == 1:
				if _local_move_cell.x >= 0:
					_handle_local_undo_to_step(2)
				return

			if _local_locked:
				return

			var ccell: Vector2i = _raycast_cell_from_screen(click_pos)
			if ccell.x < 0:
				return

			if _local_step == 1:
				if _is_cell_intact(ccell):
					_local_move_cell = ccell
					_local_step = 2
					_play_sfx(_sfx_click)
					_send_local_step1(ccell)
				else:
					_play_sfx(_sfx_click)
					if _craters.has(ccell):
						_set_banner_local(_pick_loc("LAVA CRATER — TILE DESTROYED!", "熔炉坑已塌陷，无法选择!", "熔爐坑已塌陷，無法選擇!"), Color(1.0, 0.46, 0.20), 1.0)
			else:
				if _is_valid_bomb_cell(_local_move_cell, ccell):
					_local_bomb_cell = ccell
					_local_locked = true
					_play_sfx(_sfx_click)
					_set_cursor_icon("point")
					_send_local_full(_local_move_cell, _local_bomb_cell, true)
				else:
					_play_sfx(_sfx_click)
					if ccell == _local_move_cell:
						_set_banner_local(_pick_loc("CANNOT BOMB YOUR OWN DODGE TILE!", "不能轰炸自己的躲避格!", "不能轟炸自己的躲避格!"), Color(1.0, 0.42, 0.24), 1.1)
					elif _craters.has(ccell):
						_set_banner_local(_pick_loc("LAVA CRATER — TILE DESTROYED!", "熔炉坑已塌陷，无法选择!", "熔爐坑已塌陷，無法選擇!"), Color(1.0, 0.46, 0.20), 1.0)


## ============================================================================
## CursorManager Lifecycle (Pure Mouse + PauseMenu Safety)
## ============================================================================

func _get_shared_cursor_state() -> Dictionary:
	if Engine.has_meta(CURSOR_META_KEY):
		var existing = Engine.get_meta(CURSOR_META_KEY)
		if existing is Dictionary:
			return existing as Dictionary
	var created: Dictionary = {"saved": false, "gen": 0}
	Engine.set_meta(CURSOR_META_KEY, created)
	return created


func _cursor_api_enabled() -> bool:
	if not _screenshot_path.is_empty():
		return false
	if _allow_headless_cursor_for_test:
		return true
	return not _is_self_test and DisplayServer.get_name() != "headless"


func _set_cursor_icon(alias: String) -> void:
	if not _cursor_api_enabled():
		return
	if _cur_cursor_alias == alias:
		return
	_cur_cursor_alias = alias
	if get_tree() == null or get_tree().root == null:
		return
	var cm: Node = get_tree().root.get_node_or_null("CursorManager")
	if cm != null and cm.has_method("set_cursor_image"):
		cm.call("set_cursor_image", StringName(alias))


func _enforce_pure_mouse_gm() -> void:
	if get_tree() == null or get_tree().root == null:
		return
	var gm: Node = get_tree().root.get_node_or_null("GameManager")
	if gm != null:
		if bool(gm.get("can_input_switch")):
			gm.set("can_input_switch", false)
		if bool(gm.get("can_set_cursor")):
			gm.set("can_set_cursor", false)
		if int(gm.get("current_input_device")) != 1:
			gm.set("current_input_device", 1)
		var blocker = gm.get("mouse_blocker")
		if blocker is CanvasItem and (blocker as CanvasItem).visible:
			(blocker as CanvasItem).visible = false


func _complete_cursor_acquire() -> void:
	if not _cursor_api_enabled() or not _owns_cursor or _is_pause_menu_open():
		return
	_cursor_acquire_pending = false
	_enforce_pure_mouse_gm()
	var root_node: Node = get_tree().root if (get_tree() != null) else null
	var cm: Node = root_node.get_node_or_null("CursorManager") if root_node != null else null
	if cm != null and is_instance_valid(cm):
		if cm.has_method("set_locked"):
			cm.call("set_locked", false, false)
		if cm.has_method("set_active"):
			cm.call("set_active", true)
		if cm.has_method("set_cursor"):
			cm.call("set_cursor", true, false)
		if cm.has_method("set_mouse_mode"):
			cm.call("set_mouse_mode", Input.MOUSE_MODE_VISIBLE)
		elif DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	elif DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_cur_cursor_alias = ""
	_set_cursor_icon("point")


func _on_pause_menu_unpaused_cursor() -> void:
	if _owns_cursor and not _is_pause_menu_open():
		_complete_cursor_acquire()


func _set_cursor_visible(visible: bool) -> void:
	if not _cursor_api_enabled():
		return
	if not visible and not _owns_cursor:
		return
	var root_node: Node = get_tree().root if (get_tree() != null) else null
	var cm: Node = root_node.get_node_or_null("CursorManager") if root_node != null else null
	var gm: Node = root_node.get_node_or_null("GameManager") if root_node != null else null
	var pm: Node = root_node.get_node_or_null("PauseMenu") if root_node != null else null
	var shared: Dictionary = _get_shared_cursor_state()
	if visible:
		shared["gen"] = int(shared.get("gen", 0)) + 1
		if not bool(shared.get("saved", false)):
			shared["mouse_mode"] = int(Input.get_mouse_mode()) if DisplayServer.get_name() != "headless" else int(Input.MOUSE_MODE_CONFINED_HIDDEN)
			if cm != null:
				var cm_locked: bool = bool(cm.get("locked"))
				shared["cm_locked"] = cm_locked
				shared["cm_active"] = bool(cm.get("active"))
				shared["cm_visible"] = bool(cm.get("visible_after_lock")) if cm_locked else bool(cm.call("is_visible"))
			if gm != null:
				shared["gm_can_set"] = bool(gm.get("can_set_cursor"))
				shared["gm_can_switch"] = bool(gm.get("can_input_switch"))
				shared["gm_dev"] = int(gm.get("current_input_device"))
				var raw_blocker = gm.get("mouse_blocker")
				shared["gm_blocker_vis"] = (raw_blocker as CanvasItem).visible if raw_blocker is CanvasItem else false
			if pm != null:
				shared["pm_vis"] = bool(pm.get("game_target_cursor_visible"))
				shared["pm_act"] = bool(pm.get("game_target_cursor_active"))
				shared["pm_can"] = bool(pm.get("game_target_can_set_cursor"))
				var raw_pm_mode = pm.get("game_target_cursor_mouse_mode")
				shared["pm_mode"] = int(raw_pm_mode) if raw_pm_mode != null else int(Input.MOUSE_MODE_CONFINED)
			shared["saved"] = true
		_owns_cursor = true
		var pause_open_enter: bool = pm != null and bool(pm.get("active"))
		if pm != null:
			pm.set("game_target_can_set_cursor", false)
			pm.set("game_target_cursor_active", true)
			pm.set("game_target_cursor_visible", true)
			pm.set("game_target_cursor_mouse_mode", Input.MOUSE_MODE_VISIBLE)
		if pause_open_enter:
			_cursor_acquire_pending = true
			if pm.has_signal("unpaused"):
				var cb := Callable(self, "_on_pause_menu_unpaused_cursor")
				if not pm.is_connected("unpaused", cb):
					pm.connect("unpaused", cb, Object.CONNECT_ONE_SHOT)
			return
		_complete_cursor_acquire()
	elif _owns_cursor:
		_set_cursor_icon("point")
		_cur_cursor_alias = ""
		_cursor_acquire_pending = false
		_owns_cursor = false
		if pm != null and pm.has_signal("unpaused"):
			var cb := Callable(self, "_on_pause_menu_unpaused_cursor")
			if pm.is_connected("unpaused", cb):
				pm.disconnect("unpaused", cb)
		if not bool(shared.get("saved", false)):
			return
		var my_gen: int = int(shared.get("gen", 0))
		if pm != null:
			pm.set("game_target_can_set_cursor", bool(shared.get("pm_can", false)))
			pm.set("game_target_cursor_active", bool(shared.get("pm_act", false)))
			pm.set("game_target_cursor_visible", bool(shared.get("pm_vis", false)))
			pm.set("game_target_cursor_mouse_mode", int(shared.get("pm_mode", int(Input.MOUSE_MODE_CONFINED))) as Input.MouseMode)
		var apply_restore := func() -> void:
			if int(shared.get("gen", 0)) != my_gen or not bool(shared.get("saved", false)):
				return
			shared["saved"] = false
			if Engine.has_meta(CURSOR_META_KEY) and Engine.get_meta(CURSOR_META_KEY) == shared:
				Engine.remove_meta(CURSOR_META_KEY)
			var saved_mode: Input.MouseMode = int(shared.get("mouse_mode", int(Input.MOUSE_MODE_VISIBLE))) as Input.MouseMode
			var saved_locked: bool = bool(shared.get("cm_locked", false))
			var saved_active: bool = bool(shared.get("cm_active", true))
			var saved_visible: bool = bool(shared.get("cm_visible", false))
			if cm != null and is_instance_valid(cm):
				if cm.has_method("set_locked"):
					cm.call("set_locked", false, false)
				if cm.has_method("set_active"):
					cm.call("set_active", saved_active)
				if cm.has_method("set_cursor"):
					cm.call("set_cursor", saved_visible, false)
				if cm.has_method("set_mouse_mode"):
					cm.call("set_mouse_mode", saved_mode)
				elif DisplayServer.get_name() != "headless":
					Input.set_mouse_mode(saved_mode)
				if saved_locked and cm.has_method("set_locked"):
					cm.call("set_locked", true, false)
			elif DisplayServer.get_name() != "headless":
				Input.set_mouse_mode(saved_mode)
			if gm != null and is_instance_valid(gm):
				gm.set("can_input_switch", bool(shared.get("gm_can_switch", true)))
				gm.set("can_set_cursor", bool(shared.get("gm_can_set", true)))
				gm.set("current_input_device", int(shared.get("gm_dev", 1)))
				var raw_blocker = gm.get("mouse_blocker")
				if raw_blocker is CanvasItem:
					(raw_blocker as CanvasItem).visible = bool(shared.get("gm_blocker_vis", false))
		var pause_open: bool = pm != null and bool(pm.get("active"))
		if pause_open and pm.has_signal("unpaused"):
			pm.connect("unpaused", apply_restore, Object.CONNECT_ONE_SHOT)
			return
		apply_restore.call()


func _is_pause_menu_open() -> bool:
	if get_tree() == null:
		return false
	if get_tree().paused:
		return true
	var root_node: Node = get_tree().root
	if root_node != null:
		var pm: Node = root_node.get_node_or_null("PauseMenu")
		if pm != null and bool(pm.get("active")):
			return true
	return false


## ============================================================================
## Server Choice Handling & Directed Teammate Dodge Hints
## ============================================================================

func _notify_teammates_of_dodge(mover_nid: int, move_cell: Vector2i) -> void:
	if not _is_team_mode_active() or not _players.has(mover_nid):
		return
	var mover_team: int = int((_players[mover_nid] as Dictionary).get("team_id", 0))
	if mover_team <= 0:
		return
	for raw_oid in _player_order:
		var oid: int = int(raw_oid)
		if oid == mover_nid or not _players.has(oid):
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if not bool(op["alive"]) or int(op.get("team_id", 0)) != mover_team:
			continue
		_last_sent_teammate_hints.append({"to": oid, "from": mover_nid, "cell": move_cell, "round_idx": _round_idx})
		if oid == _local_net_id:
			if move_cell.x >= 0:
				_teammate_move_hints[mover_nid] = move_cell
			else:
				_teammate_move_hints.erase(mover_nid)
		elif not _standalone_mode and multiplayer.has_multiplayer_peer() and oid > 1 and not bool(op["is_ai"]) and bool(op["connected"]):
			_rpc_teammate_move_hint.rpc_id(oid, _round_idx, mover_nid, move_cell)


func _apply_step1_choice(nid: int, move_cell: Vector2i, submit_seq: int = 0) -> bool:
	if _phase != PH_CHOOSE or not _players.has(nid):
		return false
	var p: Dictionary = _players[nid] as Dictionary
	if not bool(p["alive"]):
		return false
	if submit_seq > 0 and submit_seq < int(p.get("submit_seq", 0)):
		return false
	if not _is_cell_intact(move_cell):
		return false
	if submit_seq > 0:
		p["submit_seq"] = submit_seq
	p["move_cell"] = move_cell
	p["step1_locked"] = true
	p["locked_in"] = false
	p["bomb_cell"] = Vector2i(-1, -1)
	if _choose_fast_forwarded:
		_choose_fast_forwarded = false
		_phase_timer = maxf(_phase_timer, _choose_deadline_timer)
	_notify_teammates_of_dodge(nid, move_cell)
	return true


func _apply_full_choice(nid: int, move_cell: Vector2i, bomb_cell: Vector2i, locked_in: bool, submit_seq: int = 0) -> bool:
	if _phase != PH_CHOOSE or not _players.has(nid):
		return false
	var p: Dictionary = _players[nid] as Dictionary
	if not bool(p["alive"]):
		return false
	if submit_seq > 0 and submit_seq < int(p.get("submit_seq", 0)):
		return false
	if submit_seq > 0:
		p["submit_seq"] = submit_seq

	if not locked_in:
		p["locked_in"] = false
		p["bomb_cell"] = Vector2i(-1, -1)
		if move_cell.x >= 0 and _is_cell_intact(move_cell):
			p["move_cell"] = move_cell
			p["step1_locked"] = true
		else:
			p["move_cell"] = Vector2i(-1, -1)
			p["step1_locked"] = false
			_notify_teammates_of_dodge(nid, Vector2i(-1, -1))
		if _choose_fast_forwarded:
			_choose_fast_forwarded = false
			_phase_timer = maxf(_phase_timer, _choose_deadline_timer)
		return true

	if not _is_cell_intact(move_cell) or not _is_valid_bomb_cell(move_cell, bomb_cell):
		return false

	var prev_move: Vector2i = p["move_cell"] as Vector2i
	p["move_cell"] = move_cell
	p["bomb_cell"] = bomb_cell
	p["step1_locked"] = true
	p["locked_in"] = true
	if prev_move != move_cell:
		_notify_teammates_of_dodge(nid, move_cell)
	return true


@rpc("any_peer", "call_local", "reliable")
func _rpc_submit_step1(round_idx: int, submit_seq: int, move_cell: Vector2i) -> void:
	if not _is_server_sim or _phase != PH_CHOOSE or round_idx != _round_idx:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var pid: int = 1 if sender == 0 else sender
	_apply_step1_choice(pid, move_cell, submit_seq)
	if sender > 1 and _players.has(pid) and not _standalone_mode and multiplayer.has_multiplayer_peer():
		var p: Dictionary = _players[pid] as Dictionary
		_rpc_choice_ack.rpc_id(sender, _round_idx, maxi(submit_seq, int(p.get("submit_seq", 0))), p["move_cell"] as Vector2i, p["bomb_cell"] as Vector2i, bool(p["locked_in"]))


@rpc("any_peer", "call_local", "reliable")
func _rpc_submit_choice(round_idx: int, submit_seq: int, move_cell: Vector2i, bomb_cell: Vector2i, locked_in: bool) -> void:
	if not _is_server_sim or _phase != PH_CHOOSE or round_idx != _round_idx:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var pid: int = 1 if sender == 0 else sender
	var ok: bool = _apply_full_choice(pid, move_cell, bomb_cell, locked_in, submit_seq)
	if _players.has(pid):
		var p: Dictionary = _players[pid] as Dictionary
		if not ok and submit_seq > int(p.get("submit_seq", 0)):
			p["submit_seq"] = submit_seq
		if sender > 1 and not _standalone_mode and multiplayer.has_multiplayer_peer():
			_rpc_choice_ack.rpc_id(sender, _round_idx, int(p.get("submit_seq", 0)), p["move_cell"] as Vector2i, p["bomb_cell"] as Vector2i, bool(p["locked_in"]))


@rpc("authority", "call_remote", "reliable")
func _rpc_choice_ack(round_idx: int, submit_seq: int, move_cell: Vector2i, bomb_cell: Vector2i, locked_in: bool) -> void:
	if _is_server_sim or round_idx < _round_idx:
		return
	if round_idx > _round_idx:
		var prev_p: Dictionary = _pending_choice_acks.get(round_idx, {}) as Dictionary
		if submit_seq >= int(prev_p.get("submit_seq", 0)):
			_pending_choice_acks[round_idx] = {
				"submit_seq": submit_seq,
				"move_cell": move_cell,
				"bomb_cell": bomb_cell,
				"locked_in": locked_in,
			}
		return
	if submit_seq < _local_submit_seq:
		return
	_local_submit_seq = submit_seq
	_local_move_cell = move_cell
	_local_bomb_cell = bomb_cell
	_local_locked = locked_in
	_local_step = 2 if (move_cell.x >= 0) else 1


@rpc("authority", "call_remote", "reliable")
func _rpc_teammate_move_hint(round_idx: int, teammate_nid: int, move_cell: Vector2i) -> void:
	if _is_server_sim or round_idx < _round_idx:
		return
	if round_idx > _round_idx or _phase != PH_CHOOSE:
		if not _pending_teammate_hints.has(round_idx):
			_pending_teammate_hints[round_idx] = {}
		(_pending_teammate_hints[round_idx] as Dictionary)[teammate_nid] = move_cell
		return
	if move_cell.x >= 0:
		_teammate_move_hints[teammate_nid] = move_cell
	else:
		_teammate_move_hints.erase(teammate_nid)


func _choose_phase_banner(round_idx: int) -> Dictionary:
	if bool(C.is_cross_round(round_idx)):
		return {
			"text": _pick_loc("FINAL ROUND 5/5 — '+' 5-TILE CROSS HEAVY MORTAR!", "第 5/5 轮终局 — 十字重弹! 单发轰 5 格!", "第 5/5 輪終局 — 十字重彈! 單發轟 5 格!"),
			"color": Color(1.0, 0.34, 0.24),
		}
	if bool(C.is_double_vault_round(round_idx)):
		return {
			"text": _pick_loc("ROUND 4/5 — DOUBLE VAULT! GOLD +$80 · KO +$80!", "第 4/5 轮 — 双倍金库! 金格 +$80 · 击杀 +$80!", "第 4/5 輪 — 雙倍金庫! 金格 +$80 · 擊殺 +$80!"),
			"color": Color(1.0, 0.88, 0.22),
		}
	if round_idx == int(C.CRATER_START_ROUND_IDX):
		return {
			"text": _pick_loc("ROUND 2/5 — STACKED BLASTS PUNCH LAVA PITS!", "第 2/5 轮 — 叠炸穿坑启动! 2 发砸穿熔炉洞!", "第 2/5 輪 — 疊炸穿坑啟動! 2 發砸穿熔爐洞!"),
			"color": Color(1.0, 0.56, 0.22),
		}
	return {
		"text": _pick_loc("ROUND %d/5 — CLICK DODGE TILE, THEN BOMB TARGET!", "第 %d/5 轮 — 先点躲避格，再点轰炸格!", "第 %d/5 輪 — 先點躲避格，再點轟炸格!") % [round_idx + 1],
		"color": Color(1.0, 0.84, 0.28),
	}


func _dash_phase_banner() -> Dictionary:
	return {
		"text": _pick_loc("SCRAMBLE!", "全员跳格躲避!", "全員跳格躲避!"),
		"color": Color(0.46, 0.96, 0.60),
	}


func _incoming_phase_banner(round_idx: int) -> Dictionary:
	return {
		"text": _pick_loc("CROSS MORTARS INCOMING!", "十字重弹从天而降!", "十字重彈從天而降!") if bool(C.is_cross_round(round_idx)) else _pick_loc("MORTARS INCOMING!", "迫击炮齐射来袭!", "迫擊砲齊射來襲!"),
		"color": Color(1.0, 0.36, 0.24),
	}


func _impact_phase_banner(round_idx: int, events: Array, all_wiped: bool, new_craters: Array, fallback_txt: String = "", fallback_col: Color = Color(1.0, 0.84, 0.28)) -> Dictionary:
	var any_kill: bool = false
	var any_gold: bool = false
	var any_shield: bool = false
	var any_crater: bool = not new_craters.is_empty()
	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var kind: String = str((raw_ev as Dictionary).get("kind", ""))
		if kind == "kill":
			any_kill = true
		elif kind == "gold_win":
			any_gold = true
		elif kind == "friendly_shield":
			any_shield = true
		elif kind == "crater":
			any_crater = true

	var is_cross: bool = bool(C.is_cross_round(round_idx))
	var kill_pts: int = int(C.kill_bonus(round_idx))
	if all_wiped:
		return {
			"text": _pick_loc("TOTAL WIPEOUT! KILL BOUNTIES ONLY!", "全员报废! 仅结算击杀赏金!", "全員報廢! 僅結算擊殺賞金!"),
			"color": Color(1.0, 0.34, 0.26),
		}
	if is_cross:
		return {
			"text": _pick_loc("CROSS MORTAR DETONATION!", "十字重弹全屏爆破!", "十字重彈全屏爆破!"),
			"color": Color(1.0, 0.38, 0.18),
		}
	if any_crater:
		return {
			"text": _pick_loc("DECK BREACHED! PERMANENT LAVA PIT!", "叠炸穿坑! 永久熔炉洞!", "疊炸穿坑! 永久熔爐洞!"),
			"color": Color(1.0, 0.48, 0.16),
		}
	if any_kill:
		return {
			"text": _pick_loc("DIRECT MORTAR KILL! +$%d!" % kill_pts, "点名精准炸飞! +$%d!" % kill_pts, "點名精準炸飛! +$%d!" % kill_pts),
			"color": Color(1.0, 0.36, 0.26),
		}
	if any_gold:
		return {
			"text": _pick_loc("GOLD PALLET CLAIMED!", "黄金托盘到手!", "黃金托盤到手!"),
			"color": Color(1.0, 0.88, 0.22),
		}
	if any_shield:
		return {
			"text": _pick_loc("FRIENDLY SHIELD DEFLECT!", "友军护盾弹飞炮弹!", "友軍護盾彈飛砲彈!"),
			"color": Color(0.40, 0.90, 1.0),
		}
	if not fallback_txt.is_empty():
		return {"text": fallback_txt, "color": fallback_col}
	return {
		"text": _pick_loc("DIRECT HIT!", "炮击结算!", "砲擊結算!"),
		"color": Color(1.0, 0.84, 0.28),
	}


## ============================================================================
## 5-Round State Machine (PREP -> CHOOSE -> DASH -> INCOMING -> IMPACT -> ENDED)
## ============================================================================

func _step_prep() -> void:
	if _phase_timer <= 0.0:
		_begin_choose_phase()


func _nearest_intact_cell(origin: Vector2i) -> Vector2i:
	var intact: Array[Vector2i] = _get_intact_cells()
	if intact.is_empty():
		return Vector2i(0, 0)
	if intact.has(origin):
		return origin
	var best: Vector2i = intact[0]
	var best_d: int = 999
	for c in intact:
		var d: int = absi(c.x - origin.x) + absi(c.y - origin.y)
		if d < best_d:
			best_d = d
			best = c
	return best


func _begin_choose_phase() -> void:
	_phase = PH_CHOOSE
	_phase_timer = float(C.CHOOSE_DURATION)
	_choose_deadline_timer = float(C.CHOOSE_DURATION)
	_choose_fast_forwarded = false
	_client_choose_fast_forwarded = false
	_client_choose_snap_timer = _phase_timer
	_phase_elapsed = 0.0
	_last_ekg_beat = 99
	_round_all_wiped = false
	_incoming_fx_played_round = -1
	_impact_fx_played_round = -1
	_new_craters_this_round.clear()
	_last_impact_events.clear()
	_last_sent_teammate_hints.clear()

	if _fx_pool != null and _fx_pool.has_method("hide_incoming_visuals"):
		_fx_pool.hide_incoming_visuals()

	# Respawn blasted players (or anyone standing on a newly collapsed crater) onto intact tiles with drop-in!
	var intact: Array[Vector2i] = _get_intact_cells()
	var drop_idx: int = 0
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		var needs_drop: bool = bool(p["round_blasted"]) or _craters.has(p["cell"] as Vector2i)
		if needs_drop and not intact.is_empty():
			var next_c: Vector2i = intact[(drop_idx + _round_idx) % intact.size()]
			drop_idx += 1
			p["cell"] = next_c
			if _player_rigs.has(nid):
				(_player_rigs[nid] as Dictionary)["drop_in_timer"] = 0.48
		p["prev_cell"] = p["cell"]
		p["move_cell"] = Vector2i(-1, -1)
		p["bomb_cell"] = Vector2i(-1, -1)
		p["step1_locked"] = false
		p["locked_in"] = false
		p["submit_seq"] = 0
		p["round_delta"] = 0
		p["round_blasted"] = false
		p["round_shielded"] = false
		p["round_got_gold"] = false
		p["round_kills"] = 0
		p["round_kill_names"] = []
		p["outcome_tag"] = ""

	_pick_round_gold_cells()
	_reset_local_pick_state()

	if _ai_ctrl != null and _ai_ctrl.has_method("reset_round"):
		_ai_ctrl.reset_round(_round_idx, _players, _map_seed)

	var cb: Dictionary = _choose_phase_banner(_round_idx)
	_set_banner_local(str(cb["text"]), cb["color"] as Color, 2.4)


func _step_choose() -> void:
	var team_active: bool = _is_team_mode_active()
	var is_cross: bool = bool(C.is_cross_round(_round_idx))
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]) or not bool(p["is_ai"]) or bool(p["locked_in"]):
			continue
		if _ai_ctrl != null and _ai_ctrl.has_method("compute_choose_step"):
			var dec: Dictionary = _ai_ctrl.compute_choose_step(nid, _phase_elapsed, _grid_size, _craters, _gold_cells, _players, team_active, is_cross, C) as Dictionary
			if not dec.is_empty():
				var kind: String = str(dec.get("kind", ""))
				if kind == "step1":
					_apply_step1_choice(nid, dec["move_cell"] as Vector2i, 0)
				elif kind == "lock":
					_apply_full_choice(nid, dec["move_cell"] as Vector2i, dec["bomb_cell"] as Vector2i, true, 0)

	var all_locked: bool = true
	var connected_alive: int = 0
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		if bool(p["alive"]) and bool(p["connected"]):
			connected_alive += 1
			if not bool(p["locked_in"]):
				all_locked = false
				break

	if connected_alive > 0 and all_locked and _phase_timer > float(C.CHOOSE_FAST_FORWARD):
		_choose_fast_forwarded = true
		_phase_timer = float(C.CHOOSE_FAST_FORWARD)

	if _phase_timer <= 0.0:
		_enter_dash_phase()


func _pick_fallback_bomb_cell(move_cell: Vector2i) -> Vector2i:
	var intact: Array[Vector2i] = _get_intact_cells()
	var cands: Array[Vector2i] = []
	for c in intact:
		if c != move_cell:
			cands.append(c)
	if cands.is_empty():
		return intact[0] if not intact.is_empty() else Vector2i(0, 0)
	return cands[_rng.randi_range(0, cands.size() - 1)]


func _enter_dash_phase() -> void:
	# Apply deterministic timeout fallbacks for anyone who didn't finish Step 1 or Step 2
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]):
			continue
		var m_cell: Vector2i = p["move_cell"] as Vector2i
		if not _is_cell_intact(m_cell):
			m_cell = _nearest_intact_cell(p["cell"] as Vector2i)
			p["move_cell"] = m_cell
		var b_cell: Vector2i = p["bomb_cell"] as Vector2i
		if not _is_valid_bomb_cell(m_cell, b_cell):
			b_cell = _pick_fallback_bomb_cell(m_cell)
			p["bomb_cell"] = b_cell
		p["step1_locked"] = true
		p["locked_in"] = true
		p["prev_cell"] = p["cell"]
		p["cell"] = m_cell
		if nid == _local_net_id:
			_local_move_cell = m_cell
			_local_bomb_cell = b_cell
			_local_locked = true
			_local_step = 2

	_phase = PH_DASH
	_phase_timer = float(C.DASH_DURATION)
	_phase_elapsed = 0.0
	for raw_rig in _player_rigs.values():
		(raw_rig as Dictionary)["drop_in_timer"] = 0.0
	_play_sfx(_sfx_ding)
	var db: Dictionary = _dash_phase_banner()
	_set_banner_local(str(db["text"]), db["color"] as Color, 0.78)


func _step_dash() -> void:
	if _phase_timer <= 0.0:
		_enter_incoming_phase()


func _enter_incoming_phase() -> void:
	_phase = PH_INCOMING
	_phase_timer = float(C.INCOMING_DURATION)
	_phase_elapsed = 0.0
	_mortar_recoil = 1.0
	_play_sfx(_sfx_boom)
	var ib: Dictionary = _incoming_phase_banner(_round_idx)
	_set_banner_local(str(ib["text"]), ib["color"] as Color, 0.80)
	_launch_incoming_visuals()


func _short_owner_label(p: Dictionary) -> String:
	var nick: String = str(p.get("nickname", "P?"))
	if nick.length() > 7:
		nick = nick.left(7)
	var ttag: String = str(p.get("team_tag", ""))
	return ("%s%s" % [ttag, nick]) if not ttag.is_empty() else nick


func _launch_incoming_visuals() -> void:
	if _is_self_test or _fx_pool == null or _incoming_fx_played_round == _round_idx:
		return
	_incoming_fx_played_round = _round_idx
	var is_cross: bool = bool(C.is_cross_round(_round_idx))
	var cell_counts: Dictionary = {}
	var cell_colors: Dictionary = {}
	var shell_specs: Array = []

	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]):
			continue
		var bc: Vector2i = p["bomb_cell"] as Vector2i
		if not bool(C.is_valid_cell(bc, _grid_size)):
			continue
		var idx_on_cell: int = int(cell_counts.get(bc, 0))
		cell_counts[bc] = idx_on_cell + 1
		var col: Color = p["accent_color"] as Color
		cell_colors[bc] = col

		var base_w: Vector3 = C.cell_to_world(bc, _grid_size) as Vector3
		var stack_off := Vector3(0.0, 0.0, 0.0)
		if idx_on_cell > 0:
			var ang: float = float(idx_on_cell) * 2.4 + 0.5
			stack_off = Vector3(cos(ang) * 0.48, 0.0, sin(ang) * 0.42)
		shell_specs.append({
			"pos": base_w + stack_off,
			"color": col,
			"label": _short_owner_label(p),
			"start_y": 8.0 + float(idx_on_cell) * 1.15,
			"tag_y": 0.96,
		})

	# Build ground reticles for direct centers + R5 cross arms
	var reticle_map: Dictionary = {}
	for raw_c in cell_counts.keys():
		var c: Vector2i = raw_c as Vector2i
		var cnt: int = int(cell_counts[raw_c])
		var blast_cells: Array[Vector2i] = C.blast_cells_for_round(c, _grid_size, _round_idx)
		for b_idx in range(blast_cells.size()):
			var bcell: Vector2i = blast_cells[b_idx]
			if not reticle_map.has(bcell):
				reticle_map[bcell] = {
					"pos": C.cell_to_world(bcell, _grid_size),
					"color": Color(1.0, 0.22, 0.14) if is_cross else (cell_colors.get(c, Color(1.0, 0.24, 0.18)) as Color),
					"stacked": false,
					"label": "",
				}
			if b_idx == 0 and cnt >= 2:
				var rd: Dictionary = reticle_map[bcell] as Dictionary
				rd["stacked"] = true
				rd["color"] = Color(1.0, 0.42, 0.08)
				if _round_idx >= int(C.CRATER_START_ROUND_IDX):
					rd["label"] = _pick_loc("×%d CRATER!" % cnt, "×%d 穿坑!" % cnt, "×%d 穿坑!" % cnt)
				else:
					rd["label"] = "×%d" % cnt

	var reticle_specs: Array = reticle_map.values()
	_fx_pool.launch_incoming_shells(shell_specs, reticle_specs, float(C.INCOMING_DURATION))


func _step_incoming() -> void:
	if _phase_timer <= 0.0:
		_enter_impact_phase()


func _enter_impact_phase() -> void:
	_phase = PH_IMPACT
	_phase_timer = float(C.IMPACT_DURATION)
	_phase_elapsed = 0.0
	if _fx_pool != null and _fx_pool.has_method("hide_incoming_visuals"):
		_fx_pool.hide_incoming_visuals()
	_resolve_impact()


func _resolve_impact() -> void:
	var team_active: bool = _is_team_mode_active()
	var is_cross: bool = bool(C.is_cross_round(_round_idx))
	var surv_pts: int = int(C.survive_bonus(_round_idx))
	var gold_pts: int = int(C.gold_bonus(_round_idx))
	var kill_pts: int = int(C.kill_bonus(_round_idx))

	# 1. Gather all active shells and expand their blast footprints
	var direct_hit_counts: Dictionary = {} # Vector2i -> int
	var blast_attackers_by_cell: Dictionary = {} # Vector2i -> Array[int] (shooter nids)
	var all_blast_cells: Dictionary = {} # Vector2i -> true
	var events: Array = []

	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]):
			continue
		var bc: Vector2i = p["bomb_cell"] as Vector2i
		if not bool(C.is_valid_cell(bc, _grid_size)):
			continue
		direct_hit_counts[bc] = int(direct_hit_counts.get(bc, 0)) + 1
		var footprint: Array[Vector2i] = C.blast_cells_for_round(bc, _grid_size, _round_idx)
		for fc in footprint:
			all_blast_cells[fc] = true
			if not blast_attackers_by_cell.has(fc):
				blast_attackers_by_cell[fc] = []
			var arr: Array = blast_attackers_by_cell[fc] as Array
			if not arr.has(nid):
				arr.append(nid)
		events.append({"kind": "explosion", "cell": bc, "is_cross": is_cross, "owner": nid})
		if is_cross:
			for arm_c in footprint:
				if arm_c != bc:
					events.append({"kind": "explosion_arm", "cell": arm_c, "is_cross": true, "owner": nid})

	# 0. Reset per-round outcome fields BEFORE crediting cross-player kill bounties
	for raw_rnid in _player_order:
		var rp: Dictionary = _players[raw_rnid] as Dictionary
		rp["round_delta"] = 0
		rp["round_blasted"] = false
		rp["round_shielded"] = false
		rp["round_got_gold"] = false
		rp["round_kills"] = 0
		rp["round_kill_names"] = []
		rp["outcome_tag"] = ""

	# 2. Determine who is blasted vs friendly-shielded vs survived
	var survivors: Array = []
	var blasted_count: int = 0
	var active_count: int = 0
	var any_kill: bool = false
	var any_shield: bool = false

	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]):
			continue
		active_count += 1
		var my_cell: Vector2i = p["cell"] as Vector2i
		var my_team: int = int(p.get("team_id", 0))
		var attackers: Array = blast_attackers_by_cell.get(my_cell, []) as Array

		var hostile_attackers: Array = []
		var friendly_attackers: Array = []
		var self_hit: bool = false
		for raw_att in attackers:
			var att: int = int(raw_att)
			if att == nid:
				self_hit = true
				continue
			var att_team: int = int((_players[att] as Dictionary).get("team_id", 0))
			if team_active and my_team > 0 and att_team == my_team:
				friendly_attackers.append(att)
			else:
				hostile_attackers.append(att)

		if not hostile_attackers.is_empty() or self_hit:
			p["round_blasted"] = true
			p["blasted_total"] = int(p["blasted_total"]) + 1
			p["outcome_tag"] = "self_blast" if (hostile_attackers.is_empty() and self_hit) else "blasted"
			# Launch vector radially outward from grid center
			var wpos: Vector3 = C.cell_to_world(my_cell, _grid_size) as Vector3
			var horiz := Vector3(wpos.x, 0.0, wpos.z)
			if horiz.length_squared() < 0.05:
				var ang: float = float(nid) * 1.7 + float(_round_idx)
				horiz = Vector3(cos(ang), 0.0, sin(ang))
			p["blast_launch_dir"] = (horiz.normalized() * 0.72 + Vector3(0.0, 1.0, 0.0)).normalized()
			blasted_count += 1

			# Credit each distinct enemy shooter who blasted this victim
			for raw_ha in hostile_attackers:
				var ha: int = int(raw_ha)
				var patt: Dictionary = _players[ha] as Dictionary
				patt["round_delta"] = int(patt["round_delta"]) + kill_pts
				patt["round_kills"] = int(patt["round_kills"]) + 1
				patt["kills_total"] = int(patt["kills_total"]) + 1
				(patt["round_kill_names"] as Array).append(str(p["nickname"]))
				any_kill = true
				if _ai_ctrl != null and _ai_ctrl.has_method("record_grudge"):
					_ai_ctrl.record_grudge(nid, ha)
				events.append({"kind": "kill", "from": ha, "to": nid, "gain": kill_pts})
		else:
			survivors.append(nid)
			if not friendly_attackers.is_empty():
				p["round_shielded"] = true
				any_shield = true
				events.append({"kind": "friendly_shield", "to": nid, "cell": my_cell, "team_id": my_team})

	# 3. Award survival & Gold Pallet bonuses (if at least 1 player survived; all-wipe still keeps kill bounties!)
	_round_all_wiped = (active_count > 0 and survivors.is_empty())
	var any_gold_grab: bool = false
	if not _round_all_wiped:
		for raw_s in survivors:
			var sid: int = int(raw_s)
			var ps: Dictionary = _players[sid] as Dictionary
			ps["round_delta"] = int(ps["round_delta"]) + surv_pts
			if str(ps["outcome_tag"]).is_empty():
				ps["outcome_tag"] = "shielded" if bool(ps["round_shielded"]) else "survived"

		# Gold Pallet distribution per gold cell (split evenly among surviving occupants on that cell)
		for gcell in _gold_cells:
			var winners: Array = []
			for raw_s in survivors:
				var sid: int = int(raw_s)
				if (_players[sid] as Dictionary)["cell"] as Vector2i == gcell:
					winners.append(sid)
			if winners.is_empty():
				continue
			any_gold_grab = true
			var base_cut: int = int(gold_pts / winners.size())
			# If team mode & all winners on this gold tile are same team, keep team total lossless
			var rem: int = gold_pts - base_cut * winners.size()
			var same_team: bool = team_active and winners.size() > 1
			if same_team:
				var tid0: int = int((_players[int(winners[0])] as Dictionary).get("team_id", 0))
				for raw_w in winners:
					if int((_players[int(raw_w)] as Dictionary).get("team_id", 0)) != tid0:
						same_team = false
						break
			for wi in range(winners.size()):
				var wid: int = int(winners[wi])
				var pw: Dictionary = _players[wid] as Dictionary
				var gain: int = base_cut + (rem if (same_team and wi == 0) else 0)
				pw["round_delta"] = int(pw["round_delta"]) + gain
				pw["round_got_gold"] = true
				pw["outcome_tag"] = "gold"
				events.append({"kind": "gold_win", "to": wid, "cell": gcell, "gain": gain})

	# Apply round_delta to total_gold (blasted players still keep kill bounties; never deduct prior total!)
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		p["total_gold"] = int(p["total_gold"]) + int(p["round_delta"])

	# 4. R2+ Permanent Lava Crater Collapse (stacked >= 2 direct hits; forced 1 crater in R2 if none stacked!)
	_new_craters_this_round.clear()
	if _round_idx >= int(C.CRATER_START_ROUND_IDX):
		var min_keep: int = int(C.min_intact_cells_for_grid(_grid_size))
		var intact_cnt: int = _get_intact_cells().size()
		var stacked_cells: Array[Vector2i] = []
		var hit_intact_cells: Array[Vector2i] = []
		var dkeys: Array = direct_hit_counts.keys()
		dkeys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return a.y < b.y if a.y != b.y else a.x < b.x
		)
		for raw_c in dkeys:
			var c: Vector2i = raw_c as Vector2i
			if _craters.has(c):
				continue
			hit_intact_cells.append(c)
			if int(direct_hit_counts[raw_c]) >= 2:
				stacked_cells.append(c)

		for sc in stacked_cells:
			if intact_cnt <= min_keep:
				break
			_craters[sc] = true
			_new_craters_this_round.append(sc)
			intact_cnt -= 1
			events.append({"kind": "crater", "cell": sc})

		# R2 guarantee: if no cell got double-bombed, collapse 1 hit cell so the pit definitely tightens!
		if _round_idx == int(C.CRATER_START_ROUND_IDX) and _new_craters_this_round.is_empty() and not hit_intact_cells.is_empty() and intact_cnt > min_keep:
			var forced_c: Vector2i = hit_intact_cells[_rng.randi_range(0, hit_intact_cells.size() - 1)]
			_craters[forced_c] = true
			_new_craters_this_round.append(forced_c)
			events.append({"kind": "crater", "cell": forced_c})

	_last_impact_events = events
	_sync_crater_lights()

	var imp_b: Dictionary = _impact_phase_banner(_round_idx, events, _round_all_wiped, _new_craters_this_round)
	var btxt: String = str(imp_b["text"])
	var bcol: Color = imp_b["color"] as Color

	_set_banner_local(btxt, bcol, 1.75)
	_apply_impact_fx_local(events, _round_all_wiped)

	if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_impact_resolution.rpc(_round_idx, events, btxt, bcol, _round_all_wiped, _new_craters_this_round)


func _apply_impact_fx_local(events: Array, all_wiped: bool) -> void:
	if _is_self_test or _impact_fx_played_round == _round_idx:
		return
	_impact_fx_played_round = _round_idx
	var any_exp: bool = false
	var any_kill: bool = false
	var any_gold: bool = false
	var exploded_cells: Dictionary = {}

	# Pass 1: Direct shell centers always claim full particle bursts & OmniLight flash
	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev as Dictionary
		if str(ev.get("kind", "")) != "explosion":
			continue
		var c: Vector2i = ev.get("cell", Vector2i(0, 0)) as Vector2i
		if exploded_cells.has(c):
			continue
		exploded_cells[c] = true
		any_exp = true
		if _fx_pool != null:
			var wpos: Vector3 = C.cell_to_world(c, _grid_size) as Vector3
			_fx_pool.trigger_explosion(wpos, bool(ev.get("is_cross", false)), not _craters.has(c), true)

	# Pass 2: Cross-arm splash cells use lightweight pooled BlastCell + scorch decal without starving particle pool
	for raw_ev in events:
		if not (raw_ev is Dictionary):
			continue
		var ev: Dictionary = raw_ev as Dictionary
		var kind: String = str(ev.get("kind", ""))
		if kind == "explosion_arm":
			var c: Vector2i = ev.get("cell", Vector2i(0, 0)) as Vector2i
			if exploded_cells.has(c):
				continue
			exploded_cells[c] = true
			any_exp = true
			if _fx_pool != null:
				var wpos: Vector3 = C.cell_to_world(c, _grid_size) as Vector3
				_fx_pool.trigger_explosion(wpos, true, not _craters.has(c), false)
		elif kind == "kill":
			any_kill = true
		elif kind == "gold_win":
			any_gold = true
			var to_nid: int = int(ev.get("to", 0))
			var gcell: Vector2i = ev.get("cell", Vector2i(0, 0)) as Vector2i
			if _fx_pool != null and _players.has(to_nid):
				var from_p: Vector3 = C.cell_to_world(gcell, _grid_size) as Vector3
				var to_p: Vector3 = _compute_player_world_pos(to_nid)
				_fx_pool.trigger_gold_fly(from_p, to_p)
		elif kind == "friendly_shield":
			var to_nid: int = int(ev.get("to", 0))
			var tid: int = int(ev.get("team_id", 1))
			if _fx_pool != null and _players.has(to_nid):
				_fx_pool.trigger_friendly_shield(_compute_player_world_pos(to_nid), C.team_color(tid) as Color)

	if any_exp:
		_play_sfx(_sfx_explosion)
		_cam_shake = 1.05 if bool(C.is_cross_round(_round_idx)) else 0.78
	if any_kill or all_wiped:
		_play_sfx(_sfx_scream)
	if all_wiped:
		_play_sfx(_sfx_horn)
	elif any_gold:
		_play_sfx(_sfx_ding)


func _step_impact() -> void:
	if _phase_timer > 0.0:
		return
	var any_active: bool = false
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		if bool(p["alive"]) and bool(p["connected"]):
			any_active = true
			break
	if not any_active or _round_idx + 1 >= int(C.TOTAL_ROUNDS):
		_finish_match()
	else:
		_round_idx += 1
		_begin_choose_phase()


func _build_awards_text() -> String:
	var best_killer_name: String = ""
	var best_kills: int = 0
	var worst_target_name: String = ""
	var worst_blasts: int = 0
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		var k: int = int(p["kills_total"])
		var b: int = int(p["blasted_total"])
		if k > best_kills:
			best_kills = k
			best_killer_name = str(p["nickname"])
		if b > worst_blasts:
			worst_blasts = b
			worst_target_name = str(p["nickname"])
	var parts: Array[String] = []
	if best_kills > 0:
		parts.append(_pick_loc("SHARPSHOOTER: %s (%d KO)" % [best_killer_name, best_kills], "最准炮手: %s (%d 击杀)" % [best_killer_name, best_kills], "最準砲手: %s (%d 擊殺)" % [best_killer_name, best_kills]))
	if worst_blasts > 0:
		parts.append(_pick_loc("BLAST MAGNET: %s (%d×)" % [worst_target_name, worst_blasts], "最惨靶子: %s (被炸 %d 次)" % [worst_target_name, worst_blasts], "最慘靶子: %s (被炸 %d 次)" % [worst_target_name, worst_blasts]))
	return "   ·   ".join(parts)


func _finish_match() -> void:
	if _phase == PH_ENDED:
		return
	_phase = PH_ENDED
	_phase_timer = float(C.ENDED_DURATION)

	var team_active: bool = _is_team_mode_active()
	var alive_ids: Array = []
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		if bool(p["alive"]):
			alive_ids.append(int(raw_nid))

	var entries: Array = []
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		entries.append({
			"network_id": int(p["network_id"]),
			"nickname": str(p["nickname"]),
			"team_id": int(p["team_id"]),
			"team_tag": str(p["team_tag"]),
			"gold": int(p["total_gold"]),
			"kills": int(p["kills_total"]),
			"blasted": int(p["blasted_total"]),
			"alive": bool(p["alive"]),
			"is_local": (not bool(p["is_ai"])) and (int(p["network_id"]) == _local_net_id),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["alive"]) != bool(b["alive"]):
			return bool(a["alive"])
		if int(a["gold"]) != int(b["gold"]):
			return int(a["gold"]) > int(b["gold"])
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		return int(a["network_id"]) < int(b["network_id"])
	)

	_summary_rows.clear()
	for i in range(entries.size()):
		var row: Dictionary = (entries[i] as Dictionary).duplicate(false)
		row["rank"] = i + 1
		_summary_rows.append(row)

	var raw_scores: Dictionary = {}
	var winner_tid: int = 0

	if team_active:
		var team_gold: Dictionary = {}
		var team_alive: Dictionary = {}
		for raw_e in entries:
			var e: Dictionary = raw_e as Dictionary
			var tid: int = int(e["team_id"])
			if tid <= 0:
				continue
			team_gold[tid] = int(team_gold.get(tid, 0)) + int(e["gold"])
			if bool(e["alive"]):
				team_alive[tid] = true
		var ranked_teams: Array = []
		for raw_tid in team_gold.keys():
			var tid: int = int(raw_tid)
			ranked_teams.append({
				"tid": tid,
				"gold": int(team_gold[tid]),
				"alive": bool(team_alive.get(tid, false)),
			})
		ranked_teams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["gold"]) != int(b["gold"]):
				return int(a["gold"]) > int(b["gold"])
			return int(a["tid"]) < int(b["tid"])
		)
		var team_pts: Dictionary = {}
		var t_total: int = ranked_teams.size()
		for ti in range(t_total):
			var rt: Dictionary = ranked_teams[ti] as Dictionary
			team_pts[int(rt["tid"])] = maxi(2, (t_total - ti) * 2)
		if not ranked_teams.is_empty():
			winner_tid = int((ranked_teams[0] as Dictionary)["tid"])
		for raw_e in entries:
			var e: Dictionary = raw_e as Dictionary
			var nid: int = int(e["network_id"])
			var tid: int = int(e["team_id"])
			raw_scores[nid] = int(team_pts.get(tid, 1))
		if _team != null:
			_final_scores = _team.sync_scores(raw_scores, alive_ids) as Dictionary
			_team.notify_round_win(_final_scores, self)
			if not _standalone_mode:
				_team.mark_scores_applied(self)
		else:
			_final_scores = raw_scores
	else:
		var total_p: int = _summary_rows.size()
		for raw_row in _summary_rows:
			var row: Dictionary = raw_row as Dictionary
			raw_scores[int(row["network_id"])] = maxi(1, total_p - int(row["rank"]) + 1)
		_final_scores = raw_scores
		if not _standalone_mode and _team != null:
			_team.mark_scores_applied(self)

	_summary_awards = _build_awards_text()
	var title: String = _pick_loc("FINAL RESULTS", "最终结算", "最終結算")
	if team_active and winner_tid > 0 and _team != null:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)

	_set_banner_local(title, Color(1.0, 0.86, 0.28), float(C.ENDED_DURATION) + 2.0)
	if _hud != null and not _is_self_test and _standalone_mode:
		_hud.show_summary(title, _summary_rows, _summary_awards, true)
	if not _is_self_test:
		_set_cursor_visible(false)

	if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_round_end.rpc(_final_scores, _summary_rows, _summary_awards, winner_tid)

	round_finished.emit(_final_scores)


func _set_banner_local(txt: String, col: Color, dur: float) -> void:
	_banner_text = txt
	_banner_color = col
	_banner_timer = dur
	if _hud != null and not _is_self_test:
		_hud.set_banner(txt, col, not txt.is_empty())


## ============================================================================
## Anti-Cheat Snapshots & Client RPC Handlers
## ============================================================================

func _build_snapshot() -> Dictionary:
	# STRICT ANTI-CHEAT:
	# - PH_CHOOSE exposes ONLY alive, cell (pre-move), step1_locked, locked_in, total_gold (ZERO move_cell or bomb_cell!)
	# - PH_DASH exposes move_cell & prev_cell (STILL ZERO bomb_cell!)
	# - PH_INCOMING / PH_IMPACT / PH_ENDED expose bomb_cell & impact results
	var expose_moves: bool = (_phase >= PH_DASH)
	var expose_bombs: bool = (_phase >= PH_INCOMING)
	var expose_impact: bool = (_phase >= PH_IMPACT)

	var p_snap: Dictionary = {}
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		var d: Dictionary = {
			"alive": bool(p["alive"]),
			"cell": p["cell"] as Vector2i,
			"step1_locked": bool(p["step1_locked"]),
			"locked_in": bool(p["locked_in"]),
			"total_gold": int(p["total_gold"]),
			"kills_total": int(p["kills_total"]),
			"blasted_total": int(p["blasted_total"]),
		}
		if expose_moves:
			d["prev_cell"] = p["prev_cell"] as Vector2i
			d["move_cell"] = p["move_cell"] as Vector2i
		if expose_bombs:
			d["bomb_cell"] = p["bomb_cell"] as Vector2i
		if expose_impact:
			d["round_delta"] = int(p["round_delta"])
			d["round_blasted"] = bool(p["round_blasted"])
			d["round_shielded"] = bool(p["round_shielded"])
			d["round_got_gold"] = bool(p["round_got_gold"])
			d["round_kills"] = int(p["round_kills"])
			d["round_kill_names"] = (p["round_kill_names"] as Array).duplicate()
			d["outcome_tag"] = str(p["outcome_tag"])
			d["blast_launch_dir"] = p["blast_launch_dir"] as Vector3
		p_snap[nid] = d

	var crater_list: Array = _craters.keys()
	var gold_list: Array = []
	for gc in _gold_cells:
		gold_list.append(gc)

	return {
		"phase": _phase,
		"round_idx": _round_idx,
		"phase_timer": _phase_timer,
		"choose_fast_forwarded": _choose_fast_forwarded,
		"all_wiped": _round_all_wiped,
		"craters": crater_list,
		"gold_cells": gold_list,
		"players": p_snap,
	}


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state_snapshot(snap: Dictionary) -> void:
	if _is_server_sim:
		return
	var incoming_phase: int = int(snap.get("phase", _phase))
	if (_client_round_end_locked or _phase == PH_ENDED) and incoming_phase != PH_ENDED:
		return

	var prev_phase: int = _phase
	var prev_round: int = _round_idx
	_phase = incoming_phase
	_round_idx = int(snap.get("round_idx", _round_idx))
	var snap_timer: float = float(snap.get("phase_timer", _phase_timer))
	var snap_ff: bool = bool(snap.get("choose_fast_forwarded", false))
	_round_all_wiped = bool(snap.get("all_wiped", false))

	var cr_arr = snap.get("craters", [])
	if cr_arr is Array:
		_craters.clear()
		for raw_c in (cr_arr as Array):
			if raw_c is Vector2i:
				_craters[raw_c as Vector2i] = true
		_sync_crater_lights()

	var gc_arr = snap.get("gold_cells", [])
	if gc_arr is Array:
		_gold_cells.clear()
		for raw_g in (gc_arr as Array):
			if raw_g is Vector2i:
				_gold_cells.append(raw_g as Vector2i)

	var phase_changed: bool = (prev_phase != _phase or prev_round != _round_idx)
	var enter_new_choose: bool = phase_changed and _phase == PH_CHOOSE
	if enter_new_choose:
		_incoming_fx_played_round = -1
		_impact_fx_played_round = -1
		_new_craters_this_round.clear()
		_last_impact_events.clear()
		for raw_onid in _player_order:
			var onid: int = int(raw_onid)
			var op: Dictionary = _players[onid] as Dictionary
			var needs_drop: bool = bool(op["round_blasted"]) or _craters.has(op["cell"] as Vector2i)
			if needs_drop and _player_rigs.has(onid):
				(_player_rigs[onid] as Dictionary)["drop_in_timer"] = 0.48
			op["move_cell"] = Vector2i(-1, -1)
			op["bomb_cell"] = Vector2i(-1, -1)
			op["round_delta"] = 0
			op["round_blasted"] = false
			op["round_shielded"] = false
			op["round_got_gold"] = false
			op["round_kills"] = 0
			op["round_kill_names"] = []
			op["outcome_tag"] = ""

	var p_snap: Dictionary = snap.get("players", {}) as Dictionary
	for raw_nid in p_snap.keys():
		var nid: int = int(raw_nid)
		if not _players.has(nid):
			continue
		var src: Dictionary = p_snap[raw_nid] as Dictionary
		var dst: Dictionary = _players[nid] as Dictionary
		dst["alive"] = bool(src.get("alive", true))
		if src.has("cell"):
			dst["cell"] = src["cell"] as Vector2i
			if enter_new_choose and not src.has("prev_cell"):
				dst["prev_cell"] = dst["cell"]
		dst["step1_locked"] = bool(src.get("step1_locked", false))
		dst["locked_in"] = bool(src.get("locked_in", false))
		dst["total_gold"] = int(src.get("total_gold", 0))
		dst["kills_total"] = int(src.get("kills_total", 0))
		dst["blasted_total"] = int(src.get("blasted_total", 0))
		if src.has("prev_cell"):
			dst["prev_cell"] = src["prev_cell"] as Vector2i
		if src.has("move_cell"):
			dst["move_cell"] = src["move_cell"] as Vector2i
		if src.has("bomb_cell"):
			dst["bomb_cell"] = src["bomb_cell"] as Vector2i
		if src.has("round_delta"):
			dst["round_delta"] = int(src.get("round_delta", 0))
		if src.has("round_blasted"):
			dst["round_blasted"] = bool(src.get("round_blasted", false))
		if src.has("round_shielded"):
			dst["round_shielded"] = bool(src.get("round_shielded", false))
		if src.has("round_got_gold"):
			dst["round_got_gold"] = bool(src.get("round_got_gold", false))
		if src.has("round_kills"):
			dst["round_kills"] = int(src.get("round_kills", 0))
		if src.has("round_kill_names"):
			dst["round_kill_names"] = (src["round_kill_names"] as Array).duplicate()
		if src.has("outcome_tag"):
			dst["outcome_tag"] = str(src.get("outcome_tag", ""))
		if src.has("blast_launch_dir"):
			dst["blast_launch_dir"] = src["blast_launch_dir"] as Vector3

	# Mirror authoritative host fallback selections back into local HUD chips on DASH/INCOMING/IMPACT
	if _phase >= PH_DASH and _phase <= PH_IMPACT and _players.has(_local_net_id):
		var lp: Dictionary = _players[_local_net_id] as Dictionary
		var auth_move: Vector2i = lp["move_cell"] as Vector2i
		var auth_bomb: Vector2i = lp["bomb_cell"] as Vector2i
		if auth_move.x >= 0:
			_local_move_cell = auth_move
			_local_step = 2
			_local_locked = true
		if auth_bomb.x >= 0:
			_local_bomb_cell = auth_bomb
			_local_locked = true

	if phase_changed:
		_phase_elapsed = 0.0
		_phase_timer = snap_timer
		_client_choose_fast_forwarded = snap_ff
		_client_choose_snap_timer = snap_timer
		_last_ekg_beat = 99
		if _phase == PH_CHOOSE:
			if _fx_pool != null and _fx_pool.has_method("hide_incoming_visuals"):
				_fx_pool.hide_incoming_visuals()
			_reset_local_pick_state()
			if _pending_choice_acks.has(_round_idx):
				var ack: Dictionary = _pending_choice_acks[_round_idx] as Dictionary
				_local_submit_seq = int(ack.get("submit_seq", 0))
				_local_move_cell = ack.get("move_cell", Vector2i(-1, -1)) as Vector2i
				_local_bomb_cell = ack.get("bomb_cell", Vector2i(-1, -1)) as Vector2i
				_local_locked = bool(ack.get("locked_in", false))
				_local_step = 2 if _local_move_cell.x >= 0 else 1
				_pending_choice_acks.erase(_round_idx)
			if _pending_teammate_hints.has(_round_idx):
				var hmap: Dictionary = _pending_teammate_hints[_round_idx] as Dictionary
				for raw_tid in hmap.keys():
					var hcell: Vector2i = hmap[raw_tid] as Vector2i
					if hcell.x >= 0:
						_teammate_move_hints[int(raw_tid)] = hcell
					else:
						_teammate_move_hints.erase(int(raw_tid))
				_pending_teammate_hints.erase(_round_idx)
			for stale_map in [_pending_choice_acks, _pending_teammate_hints, _pending_impact_bundles]:
				var stale_keys: Array = []
				for rk in (stale_map as Dictionary).keys():
					if int(rk) < _round_idx:
						stale_keys.append(rk)
				for sk in stale_keys:
					(stale_map as Dictionary).erase(sk)
			var cb: Dictionary = _choose_phase_banner(_round_idx)
			_set_banner_local(str(cb["text"]), cb["color"] as Color, 2.4)
		elif _phase == PH_DASH:
			for raw_rig in _player_rigs.values():
				(raw_rig as Dictionary)["drop_in_timer"] = 0.0
			_play_sfx(_sfx_ding)
			var db: Dictionary = _dash_phase_banner()
			_set_banner_local(str(db["text"]), db["color"] as Color, 0.78)
		elif _phase == PH_INCOMING:
			for raw_rig in _player_rigs.values():
				(raw_rig as Dictionary)["drop_in_timer"] = 0.0
			_mortar_recoil = 1.0
			_play_sfx(_sfx_boom)
			var ib: Dictionary = _incoming_phase_banner(_round_idx)
			_set_banner_local(str(ib["text"]), ib["color"] as Color, 0.80)
			_launch_incoming_visuals()
		elif _phase == PH_IMPACT:
			if _fx_pool != null and _fx_pool.has_method("hide_incoming_visuals"):
				_fx_pool.hide_incoming_visuals()
			if _pending_impact_bundles.has(_round_idx):
				var bundle: Dictionary = _pending_impact_bundles[_round_idx] as Dictionary
				var b_craters: Array = bundle.get("new_craters", []) as Array
				for raw_nc in b_craters:
					if raw_nc is Vector2i:
						_craters[raw_nc as Vector2i] = true
				_sync_crater_lights()
				_round_all_wiped = bool(bundle.get("all_wiped", false))
				var b_events: Array = bundle.get("events", []) as Array
				var loc_ib: Dictionary = _impact_phase_banner(_round_idx, b_events, _round_all_wiped, b_craters, str(bundle.get("btxt", "")), bundle.get("bcol", Color.WHITE) as Color)
				_set_banner_local(str(loc_ib["text"]), loc_ib["color"] as Color, 1.75)
				_apply_impact_fx_local(b_events, _round_all_wiped)
				_pending_impact_bundles.erase(_round_idx)
	elif _phase == PH_CHOOSE:
		if _client_choose_fast_forwarded and not snap_ff:
			_client_choose_snap_timer = snap_timer
			_phase_timer = maxf(_phase_timer, snap_timer)
			_client_choose_fast_forwarded = false
		else:
			_client_choose_snap_timer = minf(_client_choose_snap_timer, snap_timer)
			if not _client_choose_fast_forwarded and snap_ff:
				_phase_timer = minf(_phase_timer, _client_choose_snap_timer)
			_client_choose_fast_forwarded = snap_ff
	else:
		_phase_timer = snap_timer
		_client_choose_fast_forwarded = false


@rpc("authority", "call_remote", "reliable")
func _rpc_phase_banner(txt: String, col: Color, dur: float) -> void:
	if _is_server_sim:
		return
	_set_banner_local(txt, col, dur)


@rpc("authority", "call_remote", "reliable")
func _rpc_impact_resolution(round_idx: int, events: Array, btxt: String, bcol: Color, all_wiped: bool, new_craters: Array) -> void:
	if _is_server_sim or round_idx < _round_idx:
		return
	_pending_impact_bundles[round_idx] = {
		"events": events.duplicate(true),
		"btxt": btxt,
		"bcol": bcol,
		"all_wiped": all_wiped,
		"new_craters": new_craters.duplicate(),
	}
	if round_idx == _round_idx and _phase == PH_IMPACT:
		for raw_c in new_craters:
			if raw_c is Vector2i:
				_craters[raw_c as Vector2i] = true
		_sync_crater_lights()
		_round_all_wiped = all_wiped
		var loc_ib: Dictionary = _impact_phase_banner(_round_idx, events, all_wiped, new_craters, btxt, bcol)
		_set_banner_local(str(loc_ib["text"]), loc_ib["color"] as Color, 1.75)
		_apply_impact_fx_local(events, all_wiped)
		_pending_impact_bundles.erase(round_idx)


@rpc("authority", "call_remote", "reliable")
func _rpc_round_end(scores: Dictionary, rows: Array, awards_text: String, winner_tid: int) -> void:
	if _is_server_sim:
		return
	_client_round_end_locked = true
	_phase = PH_ENDED
	_final_scores = scores.duplicate()
	_summary_rows = rows.duplicate(true)
	_summary_awards = awards_text
	var title: String = _pick_loc("FINAL RESULTS", "最终结算", "最終結算")
	if _team != null and _team.is_active() and winner_tid > 0:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)
	_set_banner_local(title, Color(1.0, 0.86, 0.28), float(C.ENDED_DURATION) + 2.0)
	if not _is_self_test:
		_set_cursor_visible(false)


## ============================================================================
## 3D Visuals, Animations & HUD Synchronization
## ============================================================================

func _compute_cell_slot_map(use_prev: bool = false) -> Dictionary:
	# Maps nid -> Vector3 world position (with neat multi-occupant sub-offsets inside shared tiles)
	var by_cell: Dictionary = {}
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["alive"]):
			continue
		var c: Vector2i = (p["prev_cell"] if use_prev else p["cell"]) as Vector2i
		if not by_cell.has(c):
			by_cell[c] = []
		(by_cell[c] as Array).append(nid)
	var out: Dictionary = {}
	for raw_c in by_cell.keys():
		var c: Vector2i = raw_c as Vector2i
		var list: Array = by_cell[raw_c] as Array
		var base_w: Vector3 = C.cell_to_world(c, _grid_size) as Vector3
		var is_gold: bool = _gold_cells.has(c)
		for idx in range(list.size()):
			var nid: int = int(list[idx])
			var off: Vector3 = C.occupant_sub_offset(idx, list.size(), _grid_size) as Vector3
			# When a single player stands on a Gold Pallet, step slightly to the side edge of the gold stack
			if is_gold and list.size() == 1:
				off = Vector3(0.0, 0.0, 0.44)
			out[nid] = base_w + off
	return out


func _compute_player_world_pos(nid: int) -> Vector3:
	if _player_rigs.has(nid):
		var root_n := (_player_rigs[nid] as Dictionary).get("root", null) as Node3D
		if root_n != null and is_instance_valid(root_n):
			return root_n.position
	if _players.has(nid):
		return C.cell_to_world((_players[nid] as Dictionary)["cell"] as Vector2i, _grid_size) as Vector3
	return Vector3.ZERO


func _set_tile_highlight(tile: Dictionary, visible: bool, fill_col: Color, border_col: Color, energy: float = 2.2) -> void:
	var ov := tile.get("overlay", null) as Node3D
	if ov == null or not is_instance_valid(ov):
		return
	ov.visible = visible
	if not visible:
		return
	var omat := tile.get("ov_mat", null) as StandardMaterial3D
	var bmat := tile.get("border_mat", null) as StandardMaterial3D
	if omat != null:
		omat.albedo_color = fill_col
		omat.emission = Color(fill_col.r, fill_col.g, fill_col.b, 1.0)
		omat.emission_energy_multiplier = energy * 0.65
	if bmat != null:
		bmat.albedo_color = border_col
		bmat.emission = Color(border_col.r, border_col.g, border_col.b, 1.0)
		bmat.emission_energy_multiplier = energy


func _animate_visuals(dt: float) -> void:
	if _is_self_test:
		return

	# 1. Camera shake & atmospheric props (fans, overhead spotlight sway, mortar battery recoil, lava ember pulse)
	if _camera != null and is_instance_valid(_camera):
		if _cam_shake > 0.001:
			_cam_shake = maxf(0.0, _cam_shake - dt * 2.0)
			var ox: float = sin(_vis_time * 54.0) * _cam_shake * 0.18
			var oy: float = cos(_vis_time * 46.0) * _cam_shake * 0.14
			_camera.position = _cam_base_pos + Vector3(ox, oy, 0.0)
		else:
			_camera.position = _cam_base_pos
		_camera.look_at(_cam_look_at, Vector3.UP)

	if _lamp_sway != null and is_instance_valid(_lamp_sway):
		_lamp_sway.rotation.z = sin(_vis_time * 0.90) * 0.018
		_lamp_sway.rotation.x = cos(_vis_time * 0.68) * 0.012

	for raw_f in _fans:
		var fn := raw_f as Node3D
		if fn != null and is_instance_valid(fn):
			fn.rotation.z += dt * 1.45

	if _mortar_recoil > 0.001:
		_mortar_recoil = maxf(0.0, _mortar_recoil - dt * 3.8)
	for raw_mp in _mortar_pivots:
		var mp := raw_mp as Node3D
		if mp != null and is_instance_valid(mp):
			mp.position.y = 0.18 - _mortar_recoil * 0.24

	if _lava_mat != null:
		_lava_mat.emission_energy_multiplier = 2.15 + 0.45 * sin(_vis_time * 4.2)

	# 2. Update Steel Tiles, Lava Craters, Gold Pallets & Local 2-Step Hover/Selection Overlays
	var is_cross: bool = bool(C.is_cross_round(_round_idx))
	var g_bonus: int = int(C.gold_bonus(_round_idx))
	var k_bonus: int = int(C.kill_bonus(_round_idx))

	var bomb_preview_cells: Dictionary = {}
	var self_arm_warn: bool = false
	if _phase == PH_CHOOSE and _local_step == 2:
		var active_bc: Vector2i = _local_bomb_cell if _local_locked else _hovered_cell
		if active_bc.x >= 0 and _is_valid_bomb_cell(_local_move_cell, active_bc):
			var bcells: Array[Vector2i] = C.blast_cells_for_round(active_bc, _grid_size, _round_idx)
			for bc in bcells:
				bomb_preview_cells[bc] = true
			if not _local_locked and _is_r5_cross_side_arm_self_hit(_local_move_cell, active_bc):
				self_arm_warn = true

	var tm_hint_cells: Dictionary = {}
	if _phase == PH_CHOOSE and _is_team_mode_active():
		for raw_tmid in _teammate_move_hints.keys():
			var tmc: Vector2i = _teammate_move_hints[raw_tmid] as Vector2i
			if tmc.x >= 0:
				tm_hint_cells[tmc] = C.team_color(int((_players.get(int(raw_tmid), {}) as Dictionary).get("team_id", 1)))

	for raw_cell in _tile_nodes.keys():
		var cell: Vector2i = raw_cell as Vector2i
		var tile: Dictionary = _tile_nodes[raw_cell] as Dictionary
		var is_crater: bool = _craters.has(cell)
		var intact_n := tile["intact"] as Node3D
		var crater_n := tile["crater"] as Node3D
		if intact_n != null:
			intact_n.visible = not is_crater
		if crater_n != null:
			crater_n.visible = is_crater

		var gold_n := tile["gold_root"] as Node3D
		var show_gold: bool = (not is_crater) and _gold_cells.has(cell)
		if gold_n != null:
			gold_n.visible = show_gold
			if show_gold:
				var gstack := tile["gold_stack"] as Node3D
				if gstack != null:
					gstack.position.y = 0.11 + sin(_vis_time * 3.4 + float(cell.x + cell.y)) * 0.025
				var glbl := tile["gold_label"] as Label3D
				if glbl != null:
					glbl.text = "+$%d" % g_bonus

		# Tile tactical highlight priority during PH_CHOOSE
		if _phase == PH_CHOOSE and not is_crater:
			if cell == _local_move_cell:
				if self_arm_warn:
					_set_tile_highlight(tile, true, Color(1.0, 0.78, 0.12, 0.40), Color(1.0, 0.86, 0.16, 0.98), 2.8)
				else:
					_set_tile_highlight(tile, true, Color(0.20, 0.96, 0.46, 0.34), Color(0.28, 1.0, 0.54, 0.98), 2.6)
			elif bomb_preview_cells.has(cell):
				var b_alpha: float = 0.42 if _local_locked else 0.30
				_set_tile_highlight(tile, true, Color(1.0, 0.18, 0.14, b_alpha), Color(1.0, 0.24, 0.18, 0.98), 2.8)
			elif _local_step == 1 and not _local_locked and cell == _hovered_cell:
				_set_tile_highlight(tile, true, Color(0.28, 0.96, 0.52, 0.26), Color(0.36, 1.0, 0.58, 0.94), 2.2)
			elif tm_hint_cells.has(cell):
				var tcol: Color = tm_hint_cells[cell] as Color
				_set_tile_highlight(tile, true, Color(tcol.r, tcol.g, tcol.b, 0.18), Color(tcol.r, tcol.g, tcol.b, 0.76), 1.6)
			else:
				_set_tile_highlight(tile, false, Color.TRANSPARENT, Color.TRANSPARENT)
		else:
			_set_tile_highlight(tile, false, Color.TRANSPARENT, Color.TRANSPARENT)

	# 3. Update Local Parabolic Jump Arc Preview & Teammate Soft Dashed Dodge Arrows
	if _fx_pool != null:
		var show_jump_arc: bool = false
		var arc_from: Vector3 = Vector3.ZERO
		var arc_to: Vector3 = Vector3.ZERO
		if _phase == PH_CHOOSE and _players.has(_local_net_id):
			var lp_arc: Dictionary = _players[_local_net_id] as Dictionary
			if bool(lp_arc["alive"]) and not bool(lp_arc["is_ai"]):
				arc_from = C.cell_to_world(lp_arc["cell"] as Vector2i, _grid_size) as Vector3
				if _local_move_cell.x >= 0:
					arc_to = C.cell_to_world(_local_move_cell, _grid_size) as Vector3
					show_jump_arc = true
				elif _local_step == 1 and _hovered_cell.x >= 0 and _is_cell_intact(_hovered_cell):
					arc_to = C.cell_to_world(_hovered_cell, _grid_size) as Vector3
					show_jump_arc = true
		_fx_pool.update_local_jump_arc(show_jump_arc, arc_from, arc_to, _local_move_cell.x >= 0)

		var tm_arrows: Array = []
		if _phase == PH_CHOOSE and _is_team_mode_active():
			for raw_tmid in _teammate_move_hints.keys():
				var tmid: int = int(raw_tmid)
				if not _players.has(tmid):
					continue
				var tp_m: Dictionary = _players[tmid] as Dictionary
				if not bool(tp_m["alive"]):
					continue
				var dest_c: Vector2i = _teammate_move_hints[raw_tmid] as Vector2i
				if dest_c.x >= 0:
					tm_arrows.append({
						"from": C.cell_to_world(tp_m["cell"] as Vector2i, _grid_size),
						"to": C.cell_to_world(dest_c, _grid_size),
						"color": tp_m["accent_color"] as Color,
					})
		_fx_pool.update_teammate_arrows(tm_arrows)

	# 4. Animate All Players (Parabolic Dash Leap, Drop-In Respawn, Panic Flinch, Blast Launch, Celebrations)
	var cur_pos_map: Dictionary = _compute_cell_slot_map(false)
	var prev_pos_map: Dictionary = _compute_cell_slot_map(true)
	var dash_frac: float = clampf(_phase_elapsed / maxf(0.05, float(C.DASH_DURATION)), 0.0, 1.0)
	var incoming_blast_set: Dictionary = {}
	if _phase == PH_INCOMING:
		for raw_id in _player_order:
			var sp: Dictionary = _players[raw_id] as Dictionary
			if bool(sp["alive"]):
				var b_c: Vector2i = sp["bomb_cell"] as Vector2i
				if bool(C.is_valid_cell(b_c, _grid_size)):
					for fc in C.blast_cells_for_round(b_c, _grid_size, _round_idx):
						incoming_blast_set[fc] = true

	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		if not _player_rigs.has(nid) or not _players.has(nid):
			continue
		var p: Dictionary = _players[nid] as Dictionary
		var rig: Dictionary = _player_rigs[nid] as Dictionary
		var root_n := rig["root"] as Node3D
		var avatar := rig["avatar"] as Node3D
		var shadow := rig["shadow"] as Node3D
		var foot_ring := rig.get("foot_ring", null) as Node3D
		var ap := rig.get("anim_player", null) as AnimationPlayer
		var alive: bool = bool(p["alive"])
		var blasted: bool = (_phase == PH_IMPACT) and bool(p["round_blasted"])

		if root_n != null and is_instance_valid(root_n):
			root_n.visible = alive
		if not alive:
			continue

		var target_pos: Vector3 = cur_pos_map.get(nid, C.cell_to_world(p["cell"] as Vector2i, _grid_size)) as Vector3
		var prev_pos: Vector3 = prev_pos_map.get(nid, C.cell_to_world(p["prev_cell"] as Vector2i, _grid_size)) as Vector3
		var want_anim: String = "idle"
		var avatar_scale := Vector3.ONE
		var avatar_rot := Vector3.ZERO
		var show_shadow: bool = true

		var drop_t: float = maxf(0.0, float(rig.get("drop_in_timer", 0.0)) - dt)
		rig["drop_in_timer"] = drop_t

		if _phase == PH_DASH:
			var smooth_t: float = dash_frac * dash_frac * (3.0 - 2.0 * dash_frac)
			var xz: Vector3 = prev_pos.lerp(target_pos, smooth_t)
			var move_dist: float = prev_pos.distance_to(target_pos)
			var arc_y: float = sin(dash_frac * PI) * (1.25 if move_dist > 0.25 else 0.48)
			root_n.position = Vector3(xz.x, arc_y, xz.z)
			if move_dist > 0.12:
				var dir_xz := Vector3(target_pos.x - prev_pos.x, 0.0, target_pos.z - prev_pos.z)
				avatar.rotation.y = atan2(dir_xz.x, dir_xz.z)
			# Elastic takeoff & landing squash-stretch
			var stretch: float = 1.0 + sin(dash_frac * PI) * 0.16
			avatar_scale = Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))
			want_anim = "run"
			if shadow != null:
				shadow.position.y = -arc_y + 0.012
		elif blasted:
			var t_f: float = _phase_elapsed
			var launch_dir: Vector3 = p.get("blast_launch_dir", Vector3(0.0, 1.0, -0.5)) as Vector3
			var speed: float = 9.5
			var pos_off: Vector3 = launch_dir * (speed * t_f) + Vector3(0.0, -4.8 * t_f * t_f, 0.0)
			root_n.position = target_pos + pos_off
			avatar_rot = Vector3(t_f * 8.5, t_f * 6.0, t_f * 7.2)
			want_anim = "falling"
			show_shadow = false
		elif _phase == PH_IMPACT and not _round_all_wiped:
			var hop_y: float = absf(sin(_phase_elapsed * 9.5 + float(nid))) * 0.28
			root_n.position = Vector3(target_pos.x, hop_y, target_pos.z)
			# Face camera slightly when celebrating!
			avatar.rotation.y = lerpf(avatar.rotation.y, 0.0, clampf(dt * 8.0, 0.0, 1.0)) if dt > 0.0 else 0.0
			if shadow != null:
				shadow.position.y = -hop_y + 0.012
		else:
			var drop_y: float = (drop_t / 0.48) * (drop_t / 0.48) * 5.2 if drop_t > 0.0 else 0.0
			root_n.position = Vector3(target_pos.x, drop_y, target_pos.z)
			# Face gently toward camera / center so faces & hats read crisply
			var to_center := Vector3(-target_pos.x * 0.35, 0.0, 1.2)
			avatar.rotation.y = atan2(to_center.x, to_center.z)
			if _phase == PH_INCOMING and incoming_blast_set.has(p["cell"] as Vector2i):
				# Panic shiver & defensive crouch standing under incoming mortar (never face-plant before impact!)
				root_n.position.x += sin(_vis_time * 48.0 + float(nid)) * 0.05
				avatar_scale = Vector3(1.06, 0.90, 1.06)
				want_anim = "idle"
			if shadow != null:
				shadow.position.y = -drop_y + 0.012

		if avatar != null:
			avatar.scale = avatar_scale
			avatar.rotation.x = avatar_rot.x
			avatar.rotation.z = avatar_rot.z
		if shadow != null:
			shadow.visible = show_shadow
		if foot_ring != null and is_instance_valid(foot_ring):
			foot_ring.visible = not blasted

		if ap != null and is_instance_valid(ap):
			var cur_a: String = str(rig.get("cur_anim", "idle"))
			if cur_a != want_anim:
				rig["cur_anim"] = want_anim
				var anim_key := StringName("mr_anim/" + want_anim)
				if ap.has_animation(anim_key):
					ap.play(anim_key)
				elif ap.has_animation(&"mr_anim/idle"):
					ap.play(&"mr_anim/idle")

		# Eye blinking & panic/blasted shut eyes
		var eye_mat := rig.get("eye_mat", null) as StandardMaterial3D
		var eye_open := rig.get("eye_open_tex", null) as Texture2D
		var eye_closed := rig.get("eye_closed_tex", null) as Texture2D
		if eye_mat != null and eye_open != null and eye_closed != null:
			var bt: float = float(rig.get("blink_timer", 2.0)) - dt
			if bt <= -0.14:
				bt = 2.2 + fmod(float(nid) * 0.79 + _vis_time * 0.41, 2.2)
			rig["blink_timer"] = bt
			var shut: bool = blasted or (bt < 0.0)
			var want_tex: Texture2D = eye_closed if shut else eye_open
			if eye_mat.albedo_texture != want_tex:
				eye_mat.albedo_texture = want_tex

		# Overhead Nameplate & Dynamic Status / Score Popup
		var name_lbl := rig.get("name_label", null) as Label3D
		if name_lbl != null and is_instance_valid(name_lbl):
			var ttag: String = str(p["team_tag"])
			var prefix: String = "" if ttag.is_empty() else ("%s" % ttag)
			name_lbl.text = "%s%s $%d" % [prefix, str(p["nickname"]), int(p["total_gold"])]

		var pop_lbl := rig.get("popup_label", null) as Label3D
		if pop_lbl != null and is_instance_valid(pop_lbl):
			if _phase == PH_CHOOSE:
				if bool(p["locked_in"]):
					pop_lbl.text = "✓"
					pop_lbl.modulate = Color(0.42, 0.98, 0.56)
				elif bool(p["step1_locked"]):
					pop_lbl.text = "1/2"
					pop_lbl.modulate = Color(1.0, 0.86, 0.34)
				else:
					pop_lbl.text = "?"
					pop_lbl.modulate = Color(0.88, 0.88, 0.92)
			elif _phase == PH_IMPACT:
				var delta_g: int = int(p["round_delta"])
				var k_names: Array = p.get("round_kill_names", []) as Array
				if blasted:
					if delta_g > 0:
						if k_names.size() >= 2:
							pop_lbl.text = _pick_loc("BOOM! %d× KO +$%d" % [k_names.size(), delta_g], "被炸飞! 连杀%d +$%d" % [k_names.size(), delta_g], "被炸飛! 連殺%d +$%d" % [k_names.size(), delta_g])
						else:
							pop_lbl.text = _pick_loc("BOOM! +$%d KO" % delta_g, "被炸飞! 击杀 +$%d" % delta_g, "被炸飛! 擊殺 +$%d" % delta_g)
						pop_lbl.modulate = Color(1.0, 0.64, 0.24)
					else:
						pop_lbl.text = _pick_loc("BOOM! $0", "被炸飞! $0", "被炸飛! $0")
						pop_lbl.modulate = Color(1.0, 0.28, 0.22)
				elif bool(p["round_shielded"]):
					pop_lbl.text = _pick_loc("SHIELD! +$%d" % delta_g, "友军护盾! +$%d" % delta_g, "友軍護盾! +$%d" % delta_g)
					pop_lbl.modulate = Color(0.38, 0.92, 1.0)
				elif not k_names.is_empty():
					if k_names.size() >= 2:
						pop_lbl.text = _pick_loc("%d× KO! +$%d!" % [k_names.size(), delta_g], "连杀 %d 人! +$%d!" % [k_names.size(), delta_g], "連殺 %d 人! +$%d!" % [k_names.size(), delta_g])
					else:
						var kn: String = str(k_names[0])
						pop_lbl.text = _pick_loc("KO %s! +$%d" % [kn, delta_g], "击杀 %s +$%d!" % [kn, delta_g], "擊殺 %s +$%d!" % [kn, delta_g])
					pop_lbl.modulate = Color(1.0, 0.88, 0.26)
				elif bool(p["round_got_gold"]):
					pop_lbl.text = _pick_loc("GOLD! +$%d" % delta_g, "黄金! +$%d" % delta_g, "黃金! +$%d" % delta_g)
					pop_lbl.modulate = Color(1.0, 0.90, 0.28)
				elif delta_g > 0:
					pop_lbl.text = "+$%d" % delta_g
					pop_lbl.modulate = Color(0.42, 0.98, 0.56)
				else:
					pop_lbl.text = ""
			else:
				pop_lbl.text = ""

	if _fx_pool != null:
		_fx_pool.tick(dt)

	# 5. Synchronize 2D HUD & Urgent 2.5s EKG Beeps
	if _hud != null:
		var alive_cnt: int = 0
		var locked_cnt: int = 0
		for raw_cid in _player_order:
			var cp: Dictionary = _players[raw_cid] as Dictionary
			if bool(cp["alive"]) and bool(cp.get("connected", true)):
				alive_cnt += 1
				if bool(cp["locked_in"]):
					locked_cnt += 1

		var lp_alive: bool = _players.has(_local_net_id) and bool((_players[_local_net_id] as Dictionary)["alive"])
		var lp_ai: bool = (not _players.has(_local_net_id)) or bool((_players[_local_net_id] as Dictionary)["is_ai"])
		var choose_ff: bool = _choose_fast_forwarded if _is_server_sim else _client_choose_fast_forwarded

		if _phase == PH_PREP and _phase_timer > 0.0:
			var sec_left: int = clampi(int(ceil(_phase_timer)), 1, 3)
			if sec_left != _last_countdown_sec:
				_last_countdown_sec = sec_left
				_play_sfx(_sfx_boom)
			_hud.set_countdown(str(sec_left), true, false)
		elif _phase == PH_CHOOSE and _round_idx == 0 and _phase_elapsed < 0.65:
			_hud.set_countdown(_pick_loc("GO!", "开始!", "開始!"), true, false)
		elif _phase == PH_CHOOSE and lp_alive and not lp_ai and not _local_locked and not choose_ff and _phase_timer > 0.0 and _phase_timer <= 2.5:
			var beat_idx: int = int(ceil(_phase_timer * 2.0))
			if beat_idx < _last_ekg_beat:
				_last_ekg_beat = beat_idx
				_play_sfx(_sfx_ekg)
			var disp_sec: int = clampi(int(ceil(_phase_timer)), 1, 3)
			_hud.set_countdown(str(disp_sec), true, _phase_timer <= 1.5)
		else:
			_hud.set_countdown("", false, false)

		if self_arm_warn:
			_hud.set_banner(_pick_loc("⚠ CROSS ARM HITS YOUR OWN TILE!", "⚠ 十字侧翼将波及自己!", "⚠ 十字側翼將波及自己!"), Color(1.0, 0.86, 0.16), true)
		elif _banner_timer <= 0.0 and _phase == PH_CHOOSE:
			_hud.set_banner("", Color.WHITE, false)
		elif _banner_timer > 0.0 and not _banner_text.is_empty():
			_hud.set_banner(_banner_text, _banner_color, true)

		if _players.has(_local_net_id):
			var lp: Dictionary = _players[_local_net_id] as Dictionary
			_hud.set_round_header(_round_idx, int(C.TOTAL_ROUNDS), _phase, _phase_timer, int(lp["total_gold"]), g_bonus, k_bonus, is_cross)
			_hud.set_you_marker(_camera, _compute_player_world_pos(_local_net_id), _phase == PH_PREP and _you_marker_timer > 0.0 and not bool(lp["is_ai"]))
			_hud.set_step_strip(_phase, bool(lp["alive"]), _local_step, _local_move_cell, _local_bomb_cell, _local_locked, is_cross)
			_hud.set_choose_timer(_phase == PH_CHOOSE, _phase_timer, float(C.CHOOSE_DURATION), _local_step, _local_locked, locked_cnt, alive_cnt, is_cross, not bool(lp["alive"]) or bool(lp["is_ai"]))
		else:
			_hud.set_round_header(_round_idx, int(C.TOTAL_ROUNDS), _phase, _phase_timer, 0, g_bonus, k_bonus, is_cross)
			_hud.set_you_marker(_camera, Vector3.ZERO, false)
			_hud.set_step_strip(_phase, false, 1, Vector2i(-1, -1), Vector2i(-1, -1), false, is_cross)
			_hud.set_choose_timer(false, 0.0, float(C.CHOOSE_DURATION), 1, false, 0, 0, is_cross, true)


func _exit_tree() -> void:
	_set_cursor_visible(false)
	for ap in [_sfx_boom, _sfx_explosion, _sfx_scream, _sfx_ding, _sfx_ekg, _sfx_horn, _sfx_click]:
		if ap != null and is_instance_valid(ap):
			(ap as AudioStreamPlayer).stop()
			(ap as AudioStreamPlayer).stream = null
	_clear_scene_children()
	if _hud != null and _hud._layer != null and is_instance_valid(_hud._layer):
		_hud._layer.queue_free()
		_hud._layer = null
	if _shader_layer != null and is_instance_valid(_shader_layer):
		_shader_layer.queue_free()
		_shader_layer = null
	_players.clear()
	_player_order.clear()
	_craters.clear()
	_gold_cells.clear()
	_teammate_move_hints.clear()
