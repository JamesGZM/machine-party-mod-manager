extends Node3D

## ============================================================================
## Catwalk Shove / 脆皮钢桥 — High-Altitude Molten Foundry Twin-Plate Race
## Flush continuous 6/7-row twin steel bridge + pure keyboard WASD free 8-way
## movement + Space vanilla-style directional power shove + 5.0s back-row
## collapse push + 1.6s chute respawn + native team-party synergy.
## ============================================================================

signal round_finished(scores: Dictionary)

const CONFIG_RES := "res://mods_catwalk_shove/config.gd"
const MESHES_RES := "res://mods_catwalk_shove/arena_meshes.gd"
const FX_POOL_RES := "res://mods_catwalk_shove/fx_pool.gd"
const HUD_RES := "res://mods_catwalk_shove/hud_ui.gd"
const AI_RES := "res://mods_catwalk_shove/ai_controller.gd"
const SELF_TEST_RES := "res://mods_catwalk_shove/self_test.gd"

const PH_PREP := 0
const PH_RACE := 1
const PH_ENDED := 2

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
var _cli_scene: String = ""
var _cli_locale: String = ""

var _is_server_sim: bool = true
var _match_started: bool = false
var _standalone_team_active: bool = false
var _local_net_id: int = 1
var _pck_mounted: bool = false

var _phase: int = PH_PREP
var _srv_time: float = 0.0
var _vis_time: float = 0.0
var _phase_timer: float = 2.5
var _race_elapsed: float = 0.0
var _bridge_rows: int = 7
var _finish_row: int = 8
var _finish_countdown_active: bool = false
var _finish_countdown: float = 8.0
var _final_collapse_grace: float = -1.0
var _finish_order_counter: int = 0
var _last_countdown_sec: int = 4
var _last_sprint_beep_sec: int = 99
var _you_marker_timer: float = 0.0
var _map_seed: int = 20261231
var _sync_accum: float = 0.0
var _input_sync_accum: float = 0.0
var _last_sent_move: Vector2 = Vector2.ZERO
var _local_shove_queued: bool = false
var _fx_warmed_up: bool = false
var _client_round_end_locked: bool = false
var _rng := RandomNumberGenerator.new()

var _banner_timer: float = 0.0
var _banner_text: String = ""
var _banner_color: Color = Color.WHITE

var _players: Dictionary = {}
var _player_order: Array = []
var _rows_state: Array = []
var _player_rigs: Dictionary = {}
var _final_scores: Dictionary = {}
var _summary_rows: Array = []
var _awards_summary: String = ""

var _arena_root: Node3D = null
var _players_root: Node3D = null
var _fx_root: Node3D = null
var _shader_layer: CanvasLayer = null
var _camera: Camera3D = null
var _cam_focus_z: float = 0.0
var _cam_shake: float = 0.0

var _stage_handles: Dictionary = {}
var _row_visuals: Array = []
var _catwalk_spot: SpotLight3D = null
var _finish_beacon_mat: StandardMaterial3D = null
var _molten_mat: StandardMaterial3D = null
var _molten_core_mat: StandardMaterial3D = null
var _fans: Array = []

var _sfx_shove: AudioStreamPlayer = null
var _sfx_fall: AudioStreamPlayer = null
var _sfx_crack: AudioStreamPlayer = null
var _sfx_explode: AudioStreamPlayer = null
var _sfx_alarm: AudioStreamPlayer = null
var _sfx_ding: AudioStreamPlayer = null
var _sfx_beep: AudioStreamPlayer = null
var _sfx_boom: AudioStreamPlayer = null
var _sfx_go: AudioStreamPlayer = null
var _sfx_steps: Array = []
var _step_sfx_cursor: int = 0
var _ambience_player: AudioStreamPlayer = null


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
		elif arg.begins_with("--scene="):
			_cli_scene = arg.substr("--scene=".length()).strip_edges().to_lower()
		elif arg.begins_with("--locale="):
			_cli_locale = arg.substr("--locale=".length()).strip_edges()

	if not _cli_locale.is_empty():
		TranslationServer.set_locale(_cli_locale)

	if smoke_test:
		_is_self_test = true
		_standalone_mode = true
		_is_server_sim = true
		var smoke_roster: Array = _build_standalone_roster(true)
		_setup_match_local(0, _map_seed, smoke_roster, true)
		for _i in range(360):
			step_simulation(1.0 / 60.0)
		print("SMOKE_TEST_PASSED players=%d bridge_rows=%d teams=%s" % [smoke_roster.size(), _bridge_rows, str(_cli_use_teams)])
		get_tree().quit(0)
		return

	if not _screenshot_path.is_empty():
		_standalone_mode = true
		_is_server_sim = true
		_mount_preview_pck()
		var demo_roster: Array = _build_screenshot_roster()
		_setup_match_local(0, _map_seed, demo_roster, false)
		var st_cls2 = _load_script_res(SELF_TEST_RES, "self_test.gd")
		if st_cls2 != null:
			_self_test_runner = st_cls2.new()
			if _self_test_runner.has_method("stage_screenshot_scene"):
				_self_test_runner.stage_screenshot_scene(self, _cli_scene, _cli_use_teams)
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
		(roster[0] as Dictionary)["nickname"] = _pick_loc("YOU", "你", "你")
	return roster


## ============================================================================
## Headless / Test API
## ============================================================================

func setup_headless_match(roster: Array, _team_mode: bool = false, seed_val: int = 20261231, all_ai: bool = false) -> void:
	_is_self_test = true
	_standalone_mode = true
	_is_server_sim = true
	_local_net_id = 1
	_setup_match_local(0, seed_val, roster, all_ai)


func enter_race_for_test() -> void:
	_phase = PH_RACE
	_phase_timer = 0.0
	_race_elapsed = 0.0
	_you_marker_timer = 0.0


func set_row_safe_side_for_test(row_idx: int, side: int) -> void:
	if row_idx >= 1 and row_idx <= _bridge_rows and row_idx < _rows_state.size():
		(_rows_state[row_idx] as Dictionary)["safe_side"] = clampi(side, 0, 1)


func place_player_for_test(nid: int, pos: Vector3, yaw: float = 0.0) -> void:
	if not _players.has(nid):
		return
	var p: Dictionary = _players[nid] as Dictionary
	p["pos"] = pos
	p["vel"] = Vector3.ZERO
	p["shove_vel"] = Vector3.ZERO
	p["yaw"] = yaw
	p["row"] = int(C.row_index_for_z(pos.z, _bridge_rows))
	p["side"] = int(C.SIDE_LEFT) if pos.x < 0.0 else int(C.SIDE_RIGHT)
	p["state"] = int(C.ST_RUN)
	p["state_timer"] = 0.0
	p["move_input"] = Vector2.ZERO
	p["shove_queued"] = false


func set_player_input_for_test(nid: int, move_dir: Vector2, shove_pressed: bool = false) -> void:
	if not _players.has(nid):
		return
	var p: Dictionary = _players[nid] as Dictionary
	var m: Vector2 = move_dir
	if m.length() > 1.0:
		m = m.normalized()
	p["move_input"] = m
	if shove_pressed:
		p["shove_queued"] = true


func step_simulation(dt: float) -> void:
	if not _is_server_sim or _phase == PH_ENDED or not _match_started:
		return
	_srv_time += dt
	if _phase == PH_PREP:
		_phase_timer = maxf(0.0, _phase_timer - dt)
		if _phase_timer <= 0.0:
			_begin_race_phase()
		return
	if _phase == PH_RACE:
		_step_race(dt)


func get_player_state(nid: int) -> Dictionary:
	if _players.has(nid):
		return (_players[nid] as Dictionary).duplicate(true)
	return {}


func get_row_state(row_idx: int) -> Dictionary:
	if row_idx >= 0 and row_idx < _rows_state.size():
		return (_rows_state[row_idx] as Dictionary).duplicate(true)
	return {}


func get_network_snapshot_for_test() -> Dictionary:
	return _build_snapshot()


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
	if not roster.is_empty() and roster[0] is Dictionary:
		round_num = int((roster[0] as Dictionary).get("round_number", 0))
	_setup_match_local(round_num, _pick_match_seed(round_num), roster, false)


func player_disconnected(network_id: int) -> void:
	if not _is_server_sim or not _players.has(network_id):
		return
	var p: Dictionary = _players[network_id] as Dictionary
	p["connected"] = false
	p["alive"] = false
	p["state"] = int(C.ST_FALLING)
	p["state_timer"] = 0.0
	p["move_input"] = Vector2.ZERO
	p["shove_queued"] = false
	_check_race_completion()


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
	_row_visuals.clear()
	_player_rigs.clear()
	_fans.clear()
	_catwalk_spot = null
	_finish_beacon_mat = null
	_molten_mat = null
	_molten_core_mat = null


func _prepare_sorted_roster(roster: Array) -> Array:
	var team_active: bool = _team != null and _team.is_active()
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


func _is_team_mode_active() -> bool:
	if _team != null and _team.is_active():
		return true
	return _standalone_team_active


static func _fallback_team_tag(tid: int) -> String:
	match tid:
		1: return _pick_loc("[RED]", "[红]", "[紅]")
		2: return _pick_loc("[BLU]", "[蓝]", "[藍]")
		3: return _pick_loc("[GRN]", "[绿]", "[綠]")
		4: return _pick_loc("[YEL]", "[黄]", "[黃]")
		_: return ""


func _setup_match_local(round_idx: int, seed_val: int, roster: Array, all_ai: bool = false) -> void:
	_load_helpers()
	_clear_scene_children()
	_map_seed = seed_val + round_idx * 31
	_rng.seed = _map_seed

	if _team != null:
		_team.begin_match(self, roster)
	var distinct_tids: Dictionary = {}
	for raw_tr in roster:
		if raw_tr is Dictionary:
			var r_tid: int = int((raw_tr as Dictionary).get("team_id", 0))
			if r_tid > 0:
				distinct_tids[r_tid] = true
	_standalone_team_active = (_team == null or not _team.is_active()) and distinct_tids.size() >= 2

	var sorted_roster: Array = _prepare_sorted_roster(roster)
	_bridge_rows = int(C.bridge_rows_for_count(sorted_roster.size()))
	_finish_row = int(C.finish_row_index(_bridge_rows))

	_phase = PH_PREP
	_srv_time = 0.0
	_vis_time = 0.0
	_phase_timer = float(C.PREP_DURATION)
	_race_elapsed = 0.0
	_finish_countdown_active = false
	_finish_countdown = float(C.FINISH_COUNTDOWN_DURATION)
	_final_collapse_grace = -1.0
	_finish_order_counter = 0
	_last_countdown_sec = 4
	_last_sprint_beep_sec = 99
	_you_marker_timer = float(C.PREP_DURATION)
	_sync_accum = 0.0
	_input_sync_accum = 0.0
	_last_sent_move = Vector2.ZERO
	_local_shove_queued = false
	_fx_warmed_up = false
	_client_round_end_locked = false
	_banner_timer = 0.0
	_banner_text = ""
	_cam_shake = 0.0
	_cam_focus_z = 0.0
	_final_scores.clear()
	_summary_rows.clear()
	_awards_summary = ""
	_players.clear()
	_player_order.clear()
	_rows_state.clear()

	# Initialize flush twin-plate rows (row 0 = Start deck, 1..bridge_rows = twin steel plates)
	var safe_sides: Array = C.generate_safe_sides(_bridge_rows, _rng) as Array
	_rows_state.append({
		"safe_side": -1,
		"revealed_safe": 0,
		"broken_left": false,
		"broken_right": false,
		"fuse_left": -1.0,
		"fuse_right": -1.0,
		"trailblazer_claimed": true,
		"warn_state": int(C.ROW_INTACT),
		"collapse_anim": 0.0,
	})
	for r in range(_bridge_rows):
		_rows_state.append({
			"safe_side": int(safe_sides[r]),
			"revealed_safe": -1,
			"broken_left": false,
			"broken_right": false,
			"fuse_left": -1.0,
			"fuse_right": -1.0,
			"trailblazer_claimed": false,
			"warn_state": int(C.ROW_INTACT),
			"collapse_anim": 0.0,
		})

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

	_spawn_players(sorted_roster, all_ai)

	if not _is_self_test:
		_ensure_environment_and_camera()
		_setup_post_fx()
		_init_audio()
		if M != null and M.has_method("build_stage"):
			_stage_handles = M.build_stage(_arena_root, C, _bridge_rows) as Dictionary
			var rv_raw = _stage_handles.get("row_visuals", [])
			if rv_raw is Array:
				_row_visuals = rv_raw as Array
			_catwalk_spot = _stage_handles.get("catwalk_spot", null) as SpotLight3D
			_finish_beacon_mat = _stage_handles.get("finish_beacon_mat", null) as StandardMaterial3D
			_molten_mat = _stage_handles.get("molten_mat", null) as StandardMaterial3D
			_molten_core_mat = _stage_handles.get("molten_core_mat", null) as StandardMaterial3D
			var fans_raw = _stage_handles.get("fans", [])
			if fans_raw is Array:
				_fans = fans_raw as Array
		if _fx_pool != null and _fx_pool.has_method("setup"):
			_fx_pool.setup(_fx_root, sorted_roster.size())
		if _hud != null and _hud.has_method("setup"):
			_hud.setup(self, _bridge_rows)
			_hud.show_summary("", [], "", false)
			_hud.set_banner("", Color.WHITE, false)
			_hud.set_countdown("", false)
			_hud.set_sprint_countdown(false, 0.0)

	if _ai_ctrl != null:
		_ai_ctrl.reset_match(_players, _map_seed)

	_match_started = true
	if not _is_self_test:
		_ensure_cursor_hidden()
		_animate_visuals(0.0)


func _ensure_cursor_hidden() -> void:
	if _is_self_test or not _screenshot_path.is_empty() or DisplayServer.get_name() == "headless":
		return
	var root_node: Node = get_tree().root if get_tree() != null else null
	var cm: Node = root_node.get_node_or_null("CursorManager") if root_node != null else null
	if cm != null and is_instance_valid(cm) and cm.has_method("set_cursor"):
		cm.call("set_cursor", false, false)
	elif _standalone_mode:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _spawn_players(sorted_roster: Array, all_ai: bool) -> void:
	var team_active: bool = _is_team_mode_active()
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
		var accent: Color = C.team_color(tid) as Color if (team_active and tid > 0) else (C.player_fallback_color(i) as Color)
		var t_tag: String = ""
		if team_active and tid > 0:
			t_tag = _team.team_tag(tid) if (_team != null and _team.is_active()) else _fallback_team_tag(tid)
		var is_local: bool = (not is_ai) and (nid == _local_net_id)
		var start_pos: Vector3 = C.slot_world_pos(0, 0, i % 8, _bridge_rows) as Vector3

		if not _is_self_test and M != null and M.has_method("build_player_rig") and _players_root != null:
			var rig: Dictionary = M.build_player_rig(_players_root, i, nid, accent, nick, cust, t_tag, is_local, sorted_roster.size(), tid) as Dictionary
			var rnode := rig.get("root", null) as Node3D
			if rnode != null:
				rnode.position = start_pos
			_player_rigs[nid] = rig

		_player_order.append(nid)
		_players[nid] = {
			"network_id": nid,
			"slot_index": i,
			"plate_slot": i % 8,
			"nickname": nick,
			"team_id": tid,
			"team_tag": t_tag,
			"is_ai": is_ai,
			"connected": true,
			"alive": true,
			"row": 0,
			"side": 0,
			"state": int(C.ST_RUN),
			"state_timer": 0.0,
			"pos": start_pos,
			"vel": Vector3.ZERO,
			"shove_vel": Vector3.ZERO,
			"yaw": 0.0,
			"move_input": Vector2.ZERO,
			"shove_queued": false,
			"shove_cd": 0.0,
			"shove_anim_timer": 0.0,
			"spawn_shield": 0.0,
			"last_shoved_by": 0,
			"last_shoved_time": -99.0,
			"from_pos": start_pos,
			"to_pos": start_pos,
			"respawn_row": 0,
			"respawn_side": 0,
			"splash_fired": false,
			"footstep_accum": 0.0,
			"score": 0,
			"finish_rank": 0,
			"trailblazer_count": 0,
			"shove_kills": 0,
			"meatshield_count": 0,
			"falls_count": 0,
			"popup_text": "",
			"popup_color": Color(1.0, 0.88, 0.28),
			"popup_timer": 0.0,
			"accent_color": accent,
		}


func _ensure_environment_and_camera() -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = Camera3D.new()
		_camera.name = "StageCamera"
		_camera.current = true
		add_child(_camera)

	var pose: Dictionary = C.camera_pose_for_focus_z(0.0, _bridge_rows) as Dictionary
	_camera.fov = float(pose["fov"])
	_camera.position = pose["pos"] as Vector3
	_camera.look_at(pose["look_at"] as Vector3, Vector3.UP)

	if get_node_or_null("WorldEnv") == null:
		var env_node := WorldEnvironment.new()
		env_node.name = "WorldEnv"
		var env := Environment.new()
		# Official Machine Party visual profile (LINEAR tonemap + no neon bloom + gritty 0.66 saturation)
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.014, 0.014)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.50, 0.56, 0.64)
		env.ambient_light_energy = 0.28
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.04
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 0.66
		env.glow_enabled = false
		env.ssao_enabled = true
		env.ssao_radius = 0.68
		env.ssao_intensity = 1.85
		env.ssao_power = 1.45
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(0.024, 0.020, 0.018)
		env.fog_depth_begin = 14.0
		env.fog_depth_end = 42.0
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
		vm.set_shader_parameter("radius", 0.922)
		vm.set_shader_parameter("softness", 0.367)
		vm.set_shader_parameter("intensity", 2.0)
		vm.set_shader_parameter("contrast", 1.572)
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
	if _sfx_shove != null:
		return
	_sfx_shove = _make_audio_player("res://audio/unique/disco dodge/dd shove.ogg", -2.5)
	_sfx_fall = _make_audio_player("res://audio/unique/disco dodge/dd fall scream impact.ogg", -3.0)
	_sfx_crack = _make_audio_player("res://audio/unique/disco dodge/dd tiles fall.ogg", -3.5)
	_sfx_explode = _make_audio_player("res://audio/sfx/bad_explosion.ogg", -4.5)
	_sfx_alarm = _make_audio_player("res://audio/sfx/countdown_mechanism2.ogg", -4.0)
	_sfx_ding = _make_audio_player("res://audio/sfx/airplane ding.ogg", -3.0)
	_sfx_beep = _make_audio_player("res://audio/sfx/ekg_beep.ogg", -4.5)
	_sfx_boom = _make_audio_player("res://audio/sfx/countdown_boom.ogg", -5.0)
	_sfx_go = _make_audio_player("res://audio/sfx/countdown_boom_last.ogg", -4.0)
	_sfx_steps.clear()
	for idx in range(4):
		var stp: AudioStreamPlayer = _make_audio_player("res://audio/sfx/footstep_metal%d.wav" % idx, -9.5)
		if stp != null:
			_sfx_steps.append(stp)
	_ambience_player = _make_audio_player("res://audio/ambience/industrial-machine-cycle_loop.ogg", -15.0)
	if _ambience_player != null and _screenshot_path.is_empty() and DisplayServer.get_name() != "headless":
		_ambience_player.play()


func _play_sfx(ap: AudioStreamPlayer) -> void:
	if ap != null and is_instance_valid(ap) and not _is_self_test and _screenshot_path.is_empty() and DisplayServer.get_name() != "headless":
		ap.play()


func _play_footstep() -> void:
	if _sfx_steps.is_empty() or _is_self_test or not _screenshot_path.is_empty() or DisplayServer.get_name() == "headless":
		return
	var ap := _sfx_steps[_step_sfx_cursor % _sfx_steps.size()] as AudioStreamPlayer
	_step_sfx_cursor += 1
	if ap != null and is_instance_valid(ap):
		ap.pitch_scale = 0.94 + fmod(float(_step_sfx_cursor) * 0.07, 0.14)
		ap.play()


## ============================================================================
## Pure Keyboard Input (WASD / Arrows Free Movement + Space Power Shove)
## ============================================================================

func _is_pause_menu_open() -> bool:
	if get_tree() == null or get_tree().root == null:
		return false
	var pm: Node = get_tree().root.get_node_or_null("PauseMenu")
	return pm != null and (bool(pm.get("active")) or (pm is CanvasItem and (pm as CanvasItem).visible))


func _sample_local_move_input() -> Vector2:
	if _is_self_test or not _screenshot_path.is_empty() or _is_pause_menu_open():
		return Vector2.ZERO
	var ix: float = 0.0
	var iz: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		ix -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		ix += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		iz -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		iz += 1.0
	var v := Vector2(ix, iz)
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v


func _unhandled_input(event: InputEvent) -> void:
	if _is_self_test or not _screenshot_path.is_empty() or not _match_started:
		return
	if _is_pause_menu_open():
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if _standalone_mode:
		if ke.keycode == KEY_R:
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
			return
		elif ke.keycode == KEY_F2:
			_cli_use_teams = false
			_cli_players = 4
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
			return
		elif ke.keycode == KEY_F3:
			_cli_use_teams = true
			_cli_teams = 2
			_cli_per_team = 2
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
			return
		elif ke.keycode == KEY_F4:
			_cli_use_teams = false
			_cli_players = 8
			_map_seed += 1
			_setup_match_local(0, _map_seed, _build_standalone_roster(false), false)
			return
		elif ke.keycode == KEY_ESCAPE:
			get_tree().quit(0)
			return

	if _phase == PH_RACE and ke.keycode == KEY_SPACE and _players.has(_local_net_id):
		var lp: Dictionary = _players[_local_net_id] as Dictionary
		if not bool(lp["is_ai"]) and bool(lp["connected"]):
			_local_shove_queued = true
			get_viewport().set_input_as_handled()


func _dispatch_local_input(dt: float) -> void:
	if _is_self_test or not _screenshot_path.is_empty() or _phase != PH_RACE:
		_local_shove_queued = false
		return
	if not _players.has(_local_net_id):
		_local_shove_queued = false
		return
	var lp: Dictionary = _players[_local_net_id] as Dictionary
	if bool(lp["is_ai"]) or not bool(lp["connected"]):
		_local_shove_queued = false
		return

	var move_dir: Vector2 = _sample_local_move_input()
	var shove_now: bool = _local_shove_queued
	_local_shove_queued = false

	if _is_server_sim:
		lp["move_input"] = move_dir
		if shove_now:
			lp["shove_queued"] = true
	elif multiplayer.has_multiplayer_peer():
		_input_sync_accum += dt
		var changed: bool = move_dir.distance_squared_to(_last_sent_move) > 0.002
		if shove_now or changed or _input_sync_accum >= float(C.SNAPSHOT_INTERVAL):
			_input_sync_accum = 0.0
			_last_sent_move = move_dir
			_rpc_player_input.rpc_id(1, move_dir, shove_now)


## ============================================================================
## Main Loop & Server Authoritative Continuous Physics Simulation
## ============================================================================

func _process(delta: float) -> void:
	if _is_self_test or not _match_started or not _screenshot_path.is_empty():
		return
	var dt: float = minf(delta, 0.05)
	_vis_time += dt

	if not _fx_warmed_up and _fx_pool != null and _fx_pool.has_method("warmup_in_frustum"):
		_fx_warmed_up = true
		_fx_pool.warmup_in_frustum(Vector3(0.0, 0.5, -2.5))

	if _you_marker_timer > 0.0:
		_you_marker_timer = maxf(0.0, _you_marker_timer - dt)
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - dt)

	_dispatch_local_input(dt)

	if _is_server_sim:
		step_simulation(dt)
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_sync_accum += dt
			if _sync_accum >= float(C.SNAPSHOT_INTERVAL):
				_sync_accum = 0.0
				_rpc_state_snapshot.rpc(_build_snapshot())
	else:
		if _phase == PH_PREP:
			_phase_timer = maxf(0.0, _phase_timer - dt)
		elif _phase == PH_RACE:
			_race_elapsed += dt
			if _finish_countdown_active:
				_finish_countdown = maxf(0.0, _finish_countdown - dt)
		for raw_nid in _player_order:
			var p: Dictionary = _players[raw_nid] as Dictionary
			if float(p["shove_anim_timer"]) > 0.0:
				p["shove_anim_timer"] = maxf(0.0, float(p["shove_anim_timer"]) - dt)
			if float(p["popup_timer"]) > 0.0:
				p["popup_timer"] = maxf(0.0, float(p["popup_timer"]) - dt)
			if float(p["shove_cd"]) > 0.0:
				p["shove_cd"] = maxf(0.0, float(p["shove_cd"]) - dt)
			if float(p["spawn_shield"]) > 0.0:
				p["spawn_shield"] = maxf(0.0, float(p["spawn_shield"]) - dt)
			var pst: int = int(p["state"])
			if pst == int(C.ST_FALLING):
				p["state_timer"] = float(p["state_timer"]) + dt

	_animate_visuals(dt)


func _begin_race_phase() -> void:
	_phase = PH_RACE
	_race_elapsed = 0.0
	_play_sfx(_sfx_go)
	var btxt: String = _pick_loc("GO! RUN WITH WASD · SPACE TO SHOVE!", "开跑! WASD 过桥 · 空格强力推搡!", "開跑! WASD 過橋 · 空白鍵強力推搡!")
	_emit_fx_event({"kind": "banner", "text": btxt, "color": Color(1.0, 0.86, 0.28), "dur": 2.2})


func _assign_free_plate_slot(row_idx: int, side: int, exclude_nid: int, preferred_slot: int) -> int:
	var used: Dictionary = {}
	for raw_nid in _player_order:
		var oid: int = int(raw_nid)
		if oid == exclude_nid:
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if not bool(op["connected"]):
			continue
		if int(op["state"]) == int(C.ST_FALLING):
			continue
		if int(op["row"]) == row_idx and (row_idx == 0 or row_idx >= _finish_row or int(op["side"]) == side):
			used[int(op["plate_slot"])] = true
	var pref: int = posmod(preferred_slot, 8)
	if not used.has(pref):
		return pref
	for s in range(8):
		if not used.has(s):
			return s
	return pref


func _has_team_finish_boost(nid: int) -> bool:
	if not _is_team_mode_active() or not _players.has(nid):
		return false
	var my_team: int = int((_players[nid] as Dictionary).get("team_id", 0))
	if my_team <= 0:
		return false
	for raw_oid in _player_order:
		var oid: int = int(raw_oid)
		if oid == nid:
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if int(op.get("team_id", 0)) == my_team and int(op["state"]) == int(C.ST_FINISHED):
			return true
	return false


func _has_enemy_in_shove_cone(nid: int) -> bool:
	if not _players.has(nid):
		return false
	var me: Dictionary = _players[nid] as Dictionary
	if int(me["state"]) != int(C.ST_RUN) or not bool(me["connected"]):
		return false
	var my_pos: Vector3 = me["pos"] as Vector3
	var my_yaw: float = float(me["yaw"])
	var my_fwd := Vector3(-sin(my_yaw), 0.0, -cos(my_yaw))
	var team_active: bool = _is_team_mode_active()
	var my_team: int = int(me.get("team_id", 0))
	var max_r: float = float(C.SHOVE_RANGE)
	var cos_min: float = float(C.SHOVE_CONE_COS)

	for raw_oid in _player_order:
		var oid: int = int(raw_oid)
		if oid == nid:
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if not bool(op["connected"]):
			continue
		var ost: int = int(op["state"])
		if ost == int(C.ST_FALLING) or ost == int(C.ST_FINISHED):
			continue
		if float(op["spawn_shield"]) > 0.0:
			continue
		if team_active and my_team > 0 and int(op.get("team_id", 0)) == my_team:
			continue
		var op_pos: Vector3 = op["pos"] as Vector3
		var diff := Vector3(op_pos.x - my_pos.x, 0.0, op_pos.z - my_pos.z)
		var dist: float = diff.length()
		if dist > max_r:
			continue
		if dist <= 0.44 or my_fwd.dot(diff / dist) >= cos_min:
			return true
	return false


func _has_solid_support(px: float, pz: float) -> bool:
	var rad_sq: float = float(C.FOOT_SUPPORT_RADIUS) * float(C.FOOT_SUPPORT_RADIUS)

	# Row 0 Start Deck (while intact/warning)
	if int((_rows_state[0] as Dictionary)["warn_state"]) != int(C.ROW_COLLAPSED):
		var b0: Dictionary = C.plate_bounds(0, 0, _bridge_rows) as Dictionary
		if float(C.point_to_bounds_dist_sq(px, pz, b0)) <= rad_sq:
			return true

	# Finish Golden Gate Deck (always solid!)
	var bf: Dictionary = C.plate_bounds(_finish_row, 0, _bridge_rows) as Dictionary
	if float(C.point_to_bounds_dist_sq(px, pz, bf)) <= rad_sq:
		return true

	# Bridge twin steel plates 1..bridge_rows (forgiving 0.32m corner radius prevents diagonal crack drops!)
	for r in range(1, _bridge_rows + 1):
		var rinfo: Dictionary = _rows_state[r] as Dictionary
		if int(rinfo["warn_state"]) == int(C.ROW_COLLAPSED):
			continue
		if not bool(rinfo["broken_left"]):
			var bl: Dictionary = C.plate_bounds(r, int(C.SIDE_LEFT), _bridge_rows) as Dictionary
			if float(C.point_to_bounds_dist_sq(px, pz, bl)) <= rad_sq:
				return true
		if not bool(rinfo["broken_right"]):
			var br_b: Dictionary = C.plate_bounds(r, int(C.SIDE_RIGHT), _bridge_rows) as Dictionary
			if float(C.point_to_bounds_dist_sq(px, pz, br_b)) <= rad_sq:
				return true
	return false


func _perform_power_shove(nid: int) -> int:
	if _phase != PH_RACE or not _players.has(nid):
		return 0
	var p: Dictionary = _players[nid] as Dictionary
	if not bool(p["connected"]) or int(p["state"]) != int(C.ST_RUN):
		return 0
	if float(p["shove_cd"]) > 0.0:
		return 0

	# Align facing immediately with held WASD direction so Space shoves where player is aiming
	var mi: Vector2 = p["move_input"] as Vector2
	if mi.length_squared() > 0.01:
		var mn: Vector2 = mi.normalized()
		p["yaw"] = atan2(-mn.x, -mn.y)

	var my_pos: Vector3 = p["pos"] as Vector3
	var my_yaw: float = float(p["yaw"])
	var my_fwd := Vector3(-sin(my_yaw), 0.0, -cos(my_yaw))
	var team_active: bool = _is_team_mode_active()
	var my_team: int = int(p.get("team_id", 0))
	var max_r: float = float(C.SHOVE_RANGE)
	var cos_min: float = float(C.SHOVE_CONE_COS)
	var impulse: float = float(C.SHOVE_IMPULSE_SPEED)

	p["shove_cd"] = float(C.SHOVE_COOLDOWN)
	p["shove_anim_timer"] = float(C.SHOVE_ANIM_DURATION)

	var hit_count: int = 0
	for raw_oid in _player_order:
		var oid: int = int(raw_oid)
		if oid == nid:
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if not bool(op["connected"]):
			continue
		var ost: int = int(op["state"])
		if ost == int(C.ST_FALLING) or ost == int(C.ST_FINISHED):
			continue
		if float(op["spawn_shield"]) > 0.0:
			continue
		if team_active and my_team > 0 and int(op.get("team_id", 0)) == my_team:
			continue

		var op_pos: Vector3 = op["pos"] as Vector3
		var diff := Vector3(op_pos.x - my_pos.x, 0.0, op_pos.z - my_pos.z)
		var dist: float = diff.length()
		if dist > max_r:
			continue
		var dir_to: Vector3 = (diff / dist) if dist > 0.001 else my_fwd
		if dist > 0.44 and my_fwd.dot(dir_to) < cos_min:
			continue

		var push_dir: Vector3 = (my_fwd * 0.72 + dir_to * 0.28).normalized()
		if push_dir.length_squared() < 0.01:
			push_dir = my_fwd
		op["shove_vel"] = push_dir * impulse
		op["vel"] = Vector3.ZERO
		op["state"] = int(C.ST_STUNNED)
		op["state_timer"] = 0.0
		op["last_shoved_by"] = nid
		op["last_shoved_time"] = _race_elapsed
		if _ai_ctrl != null and _ai_ctrl.has_method("record_shoved"):
			_ai_ctrl.record_shoved(oid, nid)
		_set_player_popup(oid, _pick_loc("SHOVED!", "被推飞!", "被推飛!"), Color(1.0, 0.48, 0.22), 0.95)
		hit_count += 1

	var burst_pos: Vector3 = my_pos + my_fwd * 0.62
	_emit_fx_event({"kind": "shove_hit" if hit_count > 0 else "shove_whiff", "pos": burst_pos, "yaw": my_yaw})
	return hit_count


func _step_race(dt: float) -> void:
	_race_elapsed += dt
	var team_active: bool = _is_team_mode_active()
	var fin_z_max: float = float(C.row_z_max(_finish_row, _bridge_rows))
	var fin_z_min: float = float(C.row_z_min(_finish_row, _bridge_rows))
	var start_front_z: float = float(C.START_FRONT_Z)
	var start_back_z: float = start_front_z + float(C.START_DEPTH) - 0.26

	# 1. Tick per-row collapse schedule & 0.15s fake-plate tremble fuses!
	for r in range(_rows_state.size()):
		var rinfo: Dictionary = _rows_state[r] as Dictionary
		var ws: int = int(rinfo["warn_state"])
		if ws == int(C.ROW_INTACT) and _race_elapsed >= float(C.row_warn_start_time(r)):
			rinfo["warn_state"] = int(C.ROW_WARNING)
			var wtxt: String = _pick_loc("ROW %d COLLAPSING!" % r, "后排第 %d 排即将塌陷!" % r, "後排第 %d 排即將塌陷!" % r) if r > 0 else _pick_loc("START DECK COLLAPSING — MOVE!", "起点桥即将塌陷 — 快冲!", "起點橋即將塌陷 — 快衝!")
			_emit_fx_event({"kind": "collapse_warn", "row": r, "text": wtxt})
		elif ws == int(C.ROW_WARNING) and _race_elapsed >= float(C.row_collapse_time(r)):
			rinfo["warn_state"] = int(C.ROW_COLLAPSED)
			var cpos: Vector3 = C.plate_center(r, 0, _bridge_rows) as Vector3
			_emit_fx_event({"kind": "row_collapse", "row": r, "pos": Vector3(0.0, 0.0, cpos.z)})
			if r == _bridge_rows and _final_collapse_grace < 0.0:
				_final_collapse_grace = float(C.FINAL_COLLAPSE_GRACE)
		elif ws == int(C.ROW_COLLAPSED):
			rinfo["collapse_anim"] = minf(1.0, float(rinfo["collapse_anim"]) + dt * 1.45)

		if r >= 1 and ws != int(C.ROW_COLLAPSED):
			for side_idx in range(2):
				var fkey: String = "fuse_left" if side_idx == 0 else "fuse_right"
				var bkey: String = "broken_left" if side_idx == 0 else "broken_right"
				var fuse: float = float(rinfo[fkey])
				if fuse >= 0.0 and not bool(rinfo[bkey]):
					fuse -= dt
					if fuse <= 0.0:
						rinfo[fkey] = -1.0
						rinfo[bkey] = true
						rinfo["revealed_safe"] = int(rinfo["safe_side"])
						var snap_pos: Vector3 = C.plate_center(r, side_idx, _bridge_rows) as Vector3
						_emit_fx_event({"kind": "plate_snap", "pos": snap_pos, "text": "", "color": Color(1.0, 0.48, 0.22)})
					else:
						rinfo[fkey] = fuse

	# 2. Tick AI inputs, player continuous WASD movement, directional Space shoves & stunned sliding
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if float(p["shove_cd"]) > 0.0:
			p["shove_cd"] = maxf(0.0, float(p["shove_cd"]) - dt)
		if float(p["shove_anim_timer"]) > 0.0:
			p["shove_anim_timer"] = maxf(0.0, float(p["shove_anim_timer"]) - dt)
		if float(p["spawn_shield"]) > 0.0:
			p["spawn_shield"] = maxf(0.0, float(p["spawn_shield"]) - dt)
		if float(p["popup_timer"]) > 0.0:
			p["popup_timer"] = maxf(0.0, float(p["popup_timer"]) - dt)

		if not bool(p["connected"]):
			continue

		var st: int = int(p["state"])
		if st == int(C.ST_RUN):
			if bool(p["is_ai"]) and _ai_ctrl != null:
				var ctrl: Dictionary = _ai_ctrl.compute_control(nid, dt, _race_elapsed, _players, _rows_state, _bridge_rows, team_active, C) as Dictionary
				p["move_input"] = ctrl.get("move_dir", Vector2.ZERO) as Vector2
				if bool(ctrl.get("shove", false)):
					p["shove_queued"] = true

			var mi: Vector2 = p["move_input"] as Vector2
			if mi.length() > 1.0:
				mi = mi.normalized()
			var spd: float = float(C.MOVE_SPEED) * (float(C.TEAM_BOOST_MULT) if _has_team_finish_boost(nid) else 1.0)
			var wish_vel := Vector3(mi.x * spd, 0.0, mi.y * spd)
			var cur_vel: Vector3 = p["vel"] as Vector3
			if mi.length_squared() > 0.002:
				cur_vel = cur_vel.move_toward(wish_vel, dt * float(C.MOVE_ACCEL))
				var target_yaw: float = atan2(-mi.x, -mi.y)
				p["yaw"] = rotate_toward(float(p["yaw"]), target_yaw, dt * 14.0)
			else:
				cur_vel = cur_vel.move_toward(Vector3.ZERO, dt * float(C.MOVE_DECEL))

			var svel: Vector3 = (p["shove_vel"] as Vector3).move_toward(Vector3.ZERO, dt * float(C.SHOVE_DECAY))
			p["shove_vel"] = svel

			if bool(p["shove_queued"]):
				p["shove_queued"] = false
				_perform_power_shove(nid)

			var pos: Vector3 = p["pos"] as Vector3
			var voluntary: bool = svel.length_squared() < 0.64

			# Gentle outer-edge guard damping ONLY when voluntarily walking (NEVER resists power shove!)
			if voluntary and pos.z < start_front_z and pos.z > fin_z_max:
				if pos.x >= float(C.OUTER_EDGE_GUARD_X) and cur_vel.x > 0.0:
					cur_vel.x *= float(C.OUTER_EDGE_GUARD_DAMP)
				elif pos.x <= -float(C.OUTER_EDGE_GUARD_X) and cur_vel.x < 0.0:
					cur_vel.x *= float(C.OUTER_EDGE_GUARD_DAMP)

			pos += (cur_vel + svel) * dt
			pos.y = 0.0

			if voluntary:
				if pos.z < start_front_z and pos.z > fin_z_max:
					pos.x = clampf(pos.x, -float(C.OUTER_EDGE_WALK_CLAMP_X), float(C.OUTER_EDGE_WALK_CLAMP_X))
				elif pos.z >= start_front_z and int((_rows_state[0] as Dictionary)["warn_state"]) != int(C.ROW_COLLAPSED):
					pos.x = clampf(pos.x, -float(C.START_WIDTH) * 0.5 + 0.24, float(C.START_WIDTH) * 0.5 - 0.24)
					pos.z = minf(pos.z, start_back_z)
				elif pos.z <= fin_z_max:
					pos.x = clampf(pos.x, -float(C.FINISH_WIDTH) * 0.5 + 0.30, float(C.FINISH_WIDTH) * 0.5 - 0.30)
					pos.z = maxf(pos.z, fin_z_min + 0.30)

			p["vel"] = cur_vel
			p["pos"] = pos
			p["row"] = int(C.row_index_for_z(pos.z, _bridge_rows))
			p["side"] = int(C.SIDE_LEFT) if pos.x < 0.0 else int(C.SIDE_RIGHT)

			# Rhythmic metallic footsteps on steel plates for local player
			if nid == _local_net_id and cur_vel.length() > 1.2:
				p["footstep_accum"] = float(p["footstep_accum"]) + dt
				if float(p["footstep_accum"]) >= 0.34:
					p["footstep_accum"] = 0.0
					_play_footstep()
			else:
				p["footstep_accum"] = 0.0

		elif st == int(C.ST_STUNNED):
			p["shove_queued"] = false
			p["state_timer"] = float(p["state_timer"]) + dt
			var svel2: Vector3 = p["shove_vel"] as Vector3
			var pos2: Vector3 = (p["pos"] as Vector3) + svel2 * dt
			pos2.y = 0.0
			# Stunned knockback COMPLETELY IGNORES outer-edge guard damping -> straight off bridge or into holes!
			svel2 = svel2.move_toward(Vector3.ZERO, dt * float(C.SHOVE_DECAY))
			p["shove_vel"] = svel2
			p["vel"] = Vector3.ZERO
			p["pos"] = pos2
			p["row"] = int(C.row_index_for_z(pos2.z, _bridge_rows))
			p["side"] = int(C.SIDE_LEFT) if pos2.x < 0.0 else int(C.SIDE_RIGHT)
			if float(p["state_timer"]) >= float(C.SHOVE_STUN_DURATION):
				p["state"] = int(C.ST_RUN)
				p["state_timer"] = 0.0

		elif st == int(C.ST_FALLING):
			p["shove_queued"] = false
			_step_player_falling(nid, dt)

		elif st == int(C.ST_FINISHED):
			p["shove_queued"] = false
			p["vel"] = Vector3.ZERO
			p["shove_vel"] = Vector3.ZERO

	# 3. Safe soft player-player separation (prevents 8P stacking/clipping without ever pushing anyone off!)
	_apply_safe_player_separation(dt)

	# 4. Finish line crossing, unknown real/fake plate detection & forgiving 0.32m solid-support check
	var finish_z: float = float(C.finish_line_z(_bridge_rows))
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["connected"]):
			continue
		var st: int = int(p["state"])
		if st != int(C.ST_RUN) and st != int(C.ST_STUNNED):
			continue
		var pos: Vector3 = p["pos"] as Vector3

		# Crossed Golden Finish Gate!
		if pos.z <= finish_z and absf(pos.x) <= float(C.FINISH_WIDTH) * 0.5:
			_on_player_finished(nid)
			continue

		_check_plate_step_and_support(nid)

	# 5. Tick 8.0s final sprint countdown & final collapse grace
	if _finish_countdown_active:
		_finish_countdown = maxf(0.0, _finish_countdown - dt)
		var sec_ceil: int = int(ceil(_finish_countdown))
		if sec_ceil <= 5 and sec_ceil >= 1 and sec_ceil != _last_sprint_beep_sec:
			_last_sprint_beep_sec = sec_ceil
			_emit_fx_event({"kind": "sprint_beep"})
		if _finish_countdown <= 0.0:
			_finish_match()
			return

	if _final_collapse_grace >= 0.0:
		_final_collapse_grace -= dt
		if _final_collapse_grace <= 0.0:
			_finish_match()
			return

	_check_race_completion()


func _apply_safe_player_separation(dt: float) -> void:
	var min_sep: float = float(C.PLAYER_RADIUS) * 2.0
	var min_sep_sq: float = min_sep * min_sep
	var cnt: int = _player_order.size()
	for i in range(cnt):
		var nid_a: int = int(_player_order[i])
		var pa: Dictionary = _players[nid_a] as Dictionary
		if not bool(pa["connected"]) or int(pa["state"]) != int(C.ST_RUN):
			continue
		if (pa["shove_vel"] as Vector3).length_squared() >= 0.64:
			continue
		for j in range(i + 1, cnt):
			var nid_b: int = int(_player_order[j])
			var pb: Dictionary = _players[nid_b] as Dictionary
			if not bool(pb["connected"]) or int(pb["state"]) != int(C.ST_RUN):
				continue
			if (pb["shove_vel"] as Vector3).length_squared() >= 0.64:
				continue
			var pos_a: Vector3 = pa["pos"] as Vector3
			var pos_b: Vector3 = pb["pos"] as Vector3
			var diff := Vector3(pos_b.x - pos_a.x, 0.0, pos_b.z - pos_a.z)
			var d_sq: float = diff.length_squared()
			if d_sq >= min_sep_sq or d_sq < 0.00001:
				continue
			var dist: float = sqrt(d_sq)
			var push_mag: float = minf((min_sep - dist) * 0.5, dt * 3.8)
			var dir_n: Vector3 = diff / dist
			var cand_a: Vector3 = pos_a - dir_n * push_mag
			var cand_b: Vector3 = pos_b + dir_n * push_mag
			# Only commit separation nudges that keep each player firmly on safe support and inside clamp!
			if absf(cand_a.x) <= float(C.OUTER_EDGE_WALK_CLAMP_X) and _has_solid_support(cand_a.x, cand_a.z):
				pa["pos"] = cand_a
			if absf(cand_b.x) <= float(C.OUTER_EDGE_WALK_CLAMP_X) and _has_solid_support(cand_b.x, cand_b.z):
				pb["pos"] = cand_b


func _check_plate_step_and_support(nid: int) -> void:
	var p: Dictionary = _players[nid] as Dictionary
	var pos: Vector3 = p["pos"] as Vector3
	var r: int = int(C.row_index_for_z(pos.z, _bridge_rows))
	p["row"] = r
	p["side"] = int(C.SIDE_LEFT) if pos.x < 0.0 else int(C.SIDE_RIGHT)

	# 1. Trigger unknown real/fake steel plate when player's center enters inset plate rectangle
	if r >= 1 and r <= _bridge_rows:
		var rinfo: Dictionary = _rows_state[r] as Dictionary
		if int(rinfo["warn_state"]) != int(C.ROW_COLLAPSED):
			var inset: float = float(C.PLATE_TRIGGER_INSET)
			for side_idx in range(2):
				var bkey: String = "broken_left" if side_idx == 0 else "broken_right"
				if bool(rinfo[bkey]):
					continue
				var b: Dictionary = C.plate_bounds(r, side_idx, _bridge_rows) as Dictionary
				if pos.x >= float(b["x_min"]) + inset and pos.x <= float(b["x_max"]) - inset and pos.z >= float(b["z_min"]) + inset and pos.z <= float(b["z_max"]) - inset:
					var safe_side: int = int(rinfo["safe_side"])
					if side_idx == safe_side:
						if int(rinfo["revealed_safe"]) < 0:
							rinfo["revealed_safe"] = safe_side
						if not bool(rinfo["trailblazer_claimed"]):
							_award_trailblazer(nid, r)
					else:
						var fkey: String = "fuse_left" if side_idx == 0 else "fuse_right"
						if float(rinfo[fkey]) < 0.0:
							rinfo[fkey] = float(C.FAKE_PLATE_FUSE_DURATION)
							_emit_fx_event({"kind": "plate_creak", "pos": C.plate_center(r, side_idx, _bridge_rows) as Vector3})
					break

	# 2. Forgiving 0.32m solid-support check: drop if no intact deck/plate supports feet!
	if not _has_solid_support(pos.x, pos.z):
		_trigger_player_fall(nid, true)


func _on_player_finished(nid: int) -> void:
	var p: Dictionary = _players[nid] as Dictionary
	if int(p["state"]) == int(C.ST_FINISHED):
		return
	_finish_order_counter += 1
	var bonus: int = int(C.finish_bonus_for_rank(_finish_order_counter))
	var slot: int = _assign_free_plate_slot(_finish_row, 0, nid, int(p["slot_index"]))
	p["state"] = int(C.ST_FINISHED)
	p["row"] = _finish_row
	p["side"] = 0
	p["plate_slot"] = slot
	p["pos"] = C.slot_world_pos(_finish_row, 0, slot, _bridge_rows) as Vector3
	p["vel"] = Vector3.ZERO
	p["shove_vel"] = Vector3.ZERO
	p["yaw"] = PI
	p["finish_rank"] = _finish_order_counter
	p["score"] = int(p["score"]) + bonus
	p["last_shoved_by"] = 0
	_set_player_popup(nid, _pick_loc("#%d +$%d!" % [_finish_order_counter, bonus], "第%d名 +$%d!" % [_finish_order_counter, bonus], "第%d名 +$%d!" % [_finish_order_counter, bonus]), Color(1.0, 0.90, 0.28), 2.2)
	var btxt: String = _pick_loc("%s FINISHED #%d! (+$%d)" % [str(p["nickname"]), _finish_order_counter, bonus], "%s 第 %d 名冲线! (+$%d)" % [str(p["nickname"]), _finish_order_counter, bonus], "%s 第 %d 名衝線! (+$%d)" % [str(p["nickname"]), _finish_order_counter, bonus])
	_emit_fx_event({"kind": "finish_cross", "pos": p["pos"] as Vector3, "text": btxt})
	if not _finish_countdown_active:
		_finish_countdown_active = true
		_finish_countdown = float(C.FINISH_COUNTDOWN_DURATION)
		_last_sprint_beep_sec = 99


func _award_trailblazer(nid: int, row_idx: int) -> void:
	var rinfo: Dictionary = _rows_state[row_idx] as Dictionary
	if bool(rinfo["trailblazer_claimed"]):
		return
	rinfo["trailblazer_claimed"] = true
	var p: Dictionary = _players[nid] as Dictionary
	p["score"] = int(p["score"]) + int(C.SCORE_TRAILBLAZER)
	p["trailblazer_count"] = int(p["trailblazer_count"]) + 1
	_set_player_popup(nid, _pick_loc("TRAILBLAZER +$%d!" % int(C.SCORE_TRAILBLAZER), "开路先锋 +$%d!" % int(C.SCORE_TRAILBLAZER), "開路先鋒 +$%d!" % int(C.SCORE_TRAILBLAZER)), Color(0.42, 1.0, 0.56), 1.6)

	var shover_id: int = int(p["last_shoved_by"])
	var shoved_recently: bool = shover_id > 0 and (_race_elapsed - float(p["last_shoved_time"])) <= float(C.SHOVE_ATTRIB_WINDOW)
	if shoved_recently and _players.has(shover_id):
		var sname: String = str((_players[shover_id] as Dictionary)["nickname"])
		var vname: String = str(p["nickname"])
		var btxt: String = _pick_loc(
			"THANKS %s! %s LANDED SAFE (+$%d)!" % [sname, vname, int(C.SCORE_TRAILBLAZER)],
			"谢谢 %s 送 %s 过河! (+$%d 开路先锋!)" % [sname, vname, int(C.SCORE_TRAILBLAZER)],
			"謝謝 %s 送 %s 過河! (+$%d 開路先鋒!)" % [sname, vname, int(C.SCORE_TRAILBLAZER)]
		)
		_emit_fx_event({"kind": "trailblazer", "pos": p["pos"] as Vector3, "text": btxt, "color": Color(0.42, 0.98, 0.58)})
	else:
		_emit_fx_event({"kind": "trailblazer", "pos": p["pos"] as Vector3, "text": "", "color": Color(0.42, 0.98, 0.58)})


func _compute_respawn_plate() -> Dictionary:
	for r in range(0, _bridge_rows + 1):
		var rinfo: Dictionary = _rows_state[r] as Dictionary
		if int(rinfo["warn_state"]) != int(C.ROW_COLLAPSED):
			if r == 0:
				return {"row": 0, "side": 0}
			var safe_side: int = int(rinfo["safe_side"])
			rinfo["revealed_safe"] = safe_side
			return {"row": r, "side": safe_side}
	return {"row": -1, "side": 0}


func _trigger_player_fall(nid: int, play_scream: bool) -> void:
	var p: Dictionary = _players[nid] as Dictionary
	if int(p["state"]) == int(C.ST_FALLING):
		return

	# Check 2.5s shove attribution window -> +$40 Meat-Shield bonus!
	var shover_id: int = int(p["last_shoved_by"])
	var shoved_recently: bool = shover_id > 0 and (_race_elapsed - float(p["last_shoved_time"])) <= float(C.SHOVE_ATTRIB_WINDOW)
	if shoved_recently and _players.has(shover_id):
		var att: Dictionary = _players[shover_id] as Dictionary
		att["score"] = int(att["score"]) + int(C.SCORE_MEATSHIELD)
		att["shove_kills"] = int(att["shove_kills"]) + 1
		p["meatshield_count"] = int(p["meatshield_count"]) + 1
		_set_player_popup(shover_id, _pick_loc("MEAT-SHIELD +$%d!" % int(C.SCORE_MEATSHIELD), "肉垫探路 +$%d!" % int(C.SCORE_MEATSHIELD), "肉墊探路 +$%d!" % int(C.SCORE_MEATSHIELD)), Color(1.0, 0.84, 0.22), 1.8)
		var btxt: String = _pick_loc(
			"%s SHOVED %s INTO THE FURNACE! (+$%d)" % [str(att["nickname"]), str(p["nickname"]), int(C.SCORE_MEATSHIELD)],
			"%s 一把推飞 %s 探路! (+$%d 肉垫探路!)" % [str(att["nickname"]), str(p["nickname"]), int(C.SCORE_MEATSHIELD)],
			"%s 一把推飛 %s 探路! (+$%d 肉墊探路!)" % [str(att["nickname"]), str(p["nickname"]), int(C.SCORE_MEATSHIELD)]
		)
		_emit_fx_event({"kind": "meatshield_kill", "pos": att["pos"] as Vector3, "text": btxt, "color": Color(1.0, 0.78, 0.22)})

	p["state"] = int(C.ST_FALLING)
	p["state_timer"] = 0.0
	p["from_pos"] = p["pos"] as Vector3
	p["vel"] = Vector3.ZERO
	p["shove_vel"] = Vector3.ZERO
	p["splash_fired"] = false
	p["last_shoved_by"] = 0
	p["last_shoved_time"] = -99.0
	p["falls_count"] = int(p["falls_count"]) + 1
	_set_player_popup(nid, _pick_loc("AAAHHH!", "啊——!", "啊——!"), Color(1.0, 0.36, 0.18), 1.0)
	if play_scream:
		_emit_fx_event({"kind": "fall_scream", "pos": p["pos"] as Vector3})


func _step_player_falling(nid: int, dt: float) -> void:
	var p: Dictionary = _players[nid] as Dictionary
	p["state_timer"] = float(p["state_timer"]) + dt
	var t: float = float(p["state_timer"])
	var drop_dur: float = float(C.FALL_DROP_DURATION)
	var total_dur: float = float(C.RESPAWN_TOTAL_DURATION)
	var start_p: Vector3 = p["from_pos"] as Vector3

	if t < drop_dur:
		var u: float = clampf(t / drop_dur, 0.0, 1.0)
		var fall_y: float = lerpf(start_p.y, float(C.FURNACE_FLOOR_Y) + 0.3, u * u)
		p["pos"] = Vector3(start_p.x, fall_y, start_p.z)
		if t >= 0.58 and not bool(p["splash_fired"]):
			p["splash_fired"] = true
			_emit_fx_event({"kind": "furnace_splash", "pos": Vector3(start_p.x, float(C.FURNACE_FLOOR_Y), start_p.z)})
	else:
		var rp: Dictionary = _compute_respawn_plate()
		var r_row: int = int(rp["row"])
		var r_side: int = int(rp["side"])
		if r_row < 0:
			p["pos"] = Vector3(start_p.x, float(C.FURNACE_FLOOR_Y) - 1.5, start_p.z)
			return
		if int(p["respawn_row"]) != r_row or int(p["respawn_side"]) != r_side or int(p["row"]) != r_row:
			p["respawn_row"] = r_row
			p["respawn_side"] = r_side
			p["row"] = r_row
			p["side"] = r_side
			p["plate_slot"] = _assign_free_plate_slot(r_row, r_side, nid, int(p["slot_index"]))
			p["to_pos"] = C.slot_world_pos(r_row, r_side, int(p["plate_slot"]), _bridge_rows) as Vector3
		var land_p: Vector3 = p["to_pos"] as Vector3
		var chute_u: float = clampf((t - drop_dur) / maxf(0.05, total_dur - drop_dur), 0.0, 1.0)
		var chute_y: float = lerpf(6.2, 0.0, chute_u * chute_u)
		p["pos"] = Vector3(land_p.x, chute_y, land_p.z)
		p["yaw"] = 0.0
		if t >= total_dur:
			p["state"] = int(C.ST_RUN)
			p["state_timer"] = 0.0
			p["pos"] = land_p
			p["vel"] = Vector3.ZERO
			p["shove_vel"] = Vector3.ZERO
			p["spawn_shield"] = float(C.SPAWN_SHIELD_DURATION)
			_emit_fx_event({"kind": "jump_dust", "pos": land_p})


func _check_race_completion() -> void:
	if _phase != PH_RACE:
		return
	var connected_cnt: int = 0
	var finished_cnt: int = 0
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		if bool(p["connected"]):
			connected_cnt += 1
			if int(p["state"]) == int(C.ST_FINISHED):
				finished_cnt += 1
	if connected_cnt == 0 or finished_cnt >= connected_cnt:
		_finish_match()


func _set_player_popup(nid: int, txt: String, col: Color, dur: float) -> void:
	if not _players.has(nid):
		return
	var p: Dictionary = _players[nid] as Dictionary
	p["popup_text"] = txt
	p["popup_color"] = col
	p["popup_timer"] = dur


func _build_awards_line() -> String:
	var best_shover_name: String = ""
	var best_shover_cnt: int = 0
	var best_dummy_name: String = ""
	var best_dummy_cnt: int = 0
	var best_trail_name: String = ""
	var best_trail_cnt: int = 0

	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		var nick: String = str(p["nickname"])
		if int(p["shove_kills"]) > best_shover_cnt:
			best_shover_cnt = int(p["shove_kills"])
			best_shover_name = nick
		var dummy_score: int = int(p["meatshield_count"]) * 2 + int(p["falls_count"])
		if dummy_score > best_dummy_cnt:
			best_dummy_cnt = dummy_score
			best_dummy_name = nick
		if int(p["trailblazer_count"]) > best_trail_cnt:
			best_trail_cnt = int(p["trailblazer_count"])
			best_trail_name = nick

	var parts: Array[String] = []
	if best_shover_cnt > 0:
		parts.append(_pick_loc("Chief Shover: %s" % best_shover_name, "黑心推神: %s" % best_shover_name, "黑心推神: %s" % best_shover_name))
	if best_dummy_cnt > 0:
		parts.append(_pick_loc("Crash Dummy: %s" % best_dummy_name, "首席肉垫: %s" % best_dummy_name, "首席肉墊: %s" % best_dummy_name))
	if best_trail_cnt > 0:
		parts.append(_pick_loc("Trailblazer: %s" % best_trail_name, "天选开路王: %s" % best_trail_name, "天選開路王: %s" % best_trail_name))
	return "  ·  ".join(parts)


func _finish_match() -> void:
	if _phase == PH_ENDED:
		return
	_phase = PH_ENDED

	var team_active: bool = _team != null and _team.is_active()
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
			"score": int(p["score"]),
			"row": int(p["row"]),
			"finished": int(p["state"]) == int(C.ST_FINISHED),
			"finish_rank": int(p["finish_rank"]),
			"alive": bool(p["alive"]),
			"is_local": (not bool(p["is_ai"])) and (int(p["network_id"]) == _local_net_id),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		if bool(a["finished"]) != bool(b["finished"]):
			return bool(a["finished"])
		var fa: int = int(a["finish_rank"]) if int(a["finish_rank"]) > 0 else 999
		var fb: int = int(b["finish_rank"]) if int(b["finish_rank"]) > 0 else 999
		if fa != fb:
			return fa < fb
		if int(a["row"]) != int(b["row"]):
			return int(a["row"]) > int(b["row"])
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
		var team_pts_sum: Dictionary = {}
		var team_fin_cnt: Dictionary = {}
		for raw_e in entries:
			var e: Dictionary = raw_e as Dictionary
			var tid: int = int(e["team_id"])
			if tid <= 0:
				continue
			team_pts_sum[tid] = int(team_pts_sum.get(tid, 0)) + int(e["score"])
			if bool(e["finished"]):
				team_fin_cnt[tid] = int(team_fin_cnt.get(tid, 0)) + 1
		var ranked_teams: Array = []
		for raw_tid in team_pts_sum.keys():
			var tid: int = int(raw_tid)
			ranked_teams.append({
				"tid": tid,
				"score": int(team_pts_sum[tid]),
				"fin": int(team_fin_cnt.get(tid, 0)),
			})
		ranked_teams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["score"]) != int(b["score"]):
				return int(a["score"]) > int(b["score"])
			if int(a["fin"]) != int(b["fin"]):
				return int(a["fin"]) > int(b["fin"])
			return int(a["tid"]) < int(b["tid"])
		)
		var team_rank_pts: Dictionary = {}
		var t_total: int = ranked_teams.size()
		for ti in range(t_total):
			var rt: Dictionary = ranked_teams[ti] as Dictionary
			team_rank_pts[int(rt["tid"])] = maxi(2, (t_total - ti) * 2)
		if not ranked_teams.is_empty():
			winner_tid = int((ranked_teams[0] as Dictionary)["tid"])
		for raw_e in entries:
			var e: Dictionary = raw_e as Dictionary
			var nid: int = int(e["network_id"])
			var tid: int = int(e["team_id"])
			raw_scores[nid] = int(team_rank_pts.get(tid, 1))
		_final_scores = _team.sync_scores(raw_scores, alive_ids) as Dictionary
		_team.notify_round_win(_final_scores, self)
		if not _standalone_mode:
			_team.mark_scores_applied(self)
	else:
		var total_p: int = _summary_rows.size()
		for raw_row in _summary_rows:
			var row: Dictionary = raw_row as Dictionary
			raw_scores[int(row["network_id"])] = maxi(1, total_p - int(row["rank"]) + 1)
		_final_scores = raw_scores
		if not _standalone_mode and _team != null:
			_team.mark_scores_applied(self)

	_awards_summary = _build_awards_line()
	var title: String = _pick_loc("RACE COMPLETE!", "钢桥冲刺结束!", "鋼橋衝刺結束!")
	if team_active and winner_tid > 0 and _team != null:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)

	if _hud != null and not _is_self_test:
		_hud.set_sprint_countdown(false, 0.0)
		_hud.set_banner(title, Color(1.0, 0.86, 0.28), true)
		if _standalone_mode:
			_hud.show_summary(title, _summary_rows, _awards_summary, true)

	if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_round_end.rpc(_final_scores, _summary_rows, winner_tid, _awards_summary)

	round_finished.emit(_final_scores)


## ============================================================================
## Anti-Cheat Snapshots & FX Broadcast RPCs
## ============================================================================

func _emit_fx_event(ev: Dictionary) -> void:
	_handle_fx_event_local(ev)
	if _is_server_sim and not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_fx_event.rpc(ev)


func _handle_fx_event_local(ev: Dictionary) -> void:
	if _is_self_test:
		return
	var kind: String = str(ev.get("kind", ""))
	var pos: Vector3 = ev.get("pos", Vector3.ZERO) as Vector3
	var txt: String = str(ev.get("text", ""))
	var col: Color = ev.get("color", Color(1.0, 0.84, 0.26)) as Color

	if kind == "banner":
		_set_banner_local(txt, col, float(ev.get("dur", 2.0)))
	elif kind == "jump_dust":
		if _fx_pool != null:
			_fx_pool.trigger_jump_dust(pos)
		_play_footstep()
	elif kind == "shove_hit":
		if _fx_pool != null:
			_fx_pool.trigger_shove_burst(pos, float(ev.get("yaw", 0.0)))
		_play_sfx(_sfx_shove)
		_cam_shake = maxf(_cam_shake, 0.45)
	elif kind == "shove_whiff":
		if _fx_pool != null:
			_fx_pool.trigger_shove_burst(pos, float(ev.get("yaw", 0.0)))
		_play_sfx(_sfx_shove)
	elif kind == "plate_creak":
		_play_sfx(_sfx_crack)
	elif kind == "plate_snap":
		if _fx_pool != null:
			_fx_pool.trigger_plate_snap(pos)
		_play_sfx(_sfx_explode)
		_cam_shake = maxf(_cam_shake, 0.85)
		if not txt.is_empty():
			_set_banner_local(txt, col, 2.4)
	elif kind == "meatshield_kill":
		if _fx_pool != null:
			_fx_pool.trigger_gold_fountain(pos)
		_play_sfx(_sfx_ding)
		if not txt.is_empty():
			_set_banner_local(txt, col, 2.5)
	elif kind == "fall_scream":
		_play_sfx(_sfx_fall)
	elif kind == "furnace_splash":
		if _fx_pool != null:
			_fx_pool.trigger_furnace_splash(pos)
		_play_sfx(_sfx_explode)
	elif kind == "trailblazer":
		if _fx_pool != null:
			_fx_pool.trigger_gold_fountain(pos)
		_play_sfx(_sfx_ding)
		if not txt.is_empty():
			_set_banner_local(txt, col, 2.2)
	elif kind == "finish_cross":
		if _fx_pool != null:
			_fx_pool.trigger_gold_fountain(pos)
		_play_sfx(_sfx_ding)
		if not txt.is_empty():
			_set_banner_local(txt, Color(1.0, 0.88, 0.28), 2.4)
	elif kind == "collapse_warn":
		_play_sfx(_sfx_alarm)
		if not txt.is_empty():
			_set_banner_local(txt, Color(1.0, 0.34, 0.22), 1.6)
	elif kind == "row_collapse":
		if _fx_pool != null:
			_fx_pool.trigger_plate_snap(pos)
			_fx_pool.trigger_furnace_splash(pos)
		_play_sfx(_sfx_explode)
		_cam_shake = maxf(_cam_shake, 0.65)
	elif kind == "sprint_beep":
		_play_sfx(_sfx_beep)


func _set_banner_local(txt: String, col: Color, dur: float) -> void:
	_banner_text = txt
	_banner_color = col
	_banner_timer = dur
	if _hud != null and not _is_self_test:
		_hud.set_banner(txt, col, not txt.is_empty())


func _build_snapshot() -> Dictionary:
	# Anti-cheat: NEVER serialize safe_side on unrevealed rows!
	var r_snap: Array = []
	for r in range(_rows_state.size()):
		var ri: Dictionary = _rows_state[r] as Dictionary
		r_snap.append({
			"revealed_safe": int(ri["revealed_safe"]),
			"broken_left": bool(ri["broken_left"]),
			"broken_right": bool(ri["broken_right"]),
			"fuse_left": float(ri["fuse_left"]),
			"fuse_right": float(ri["fuse_right"]),
			"warn_state": int(ri["warn_state"]),
			"collapse_anim": float(ri["collapse_anim"]),
		})
	var p_snap: Dictionary = {}
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		p_snap[nid] = {
			"alive": bool(p["alive"]),
			"connected": bool(p["connected"]),
			"row": int(p["row"]),
			"side": int(p["side"]),
			"state": int(p["state"]),
			"state_timer": float(p["state_timer"]),
			"pos": p["pos"] as Vector3,
			"vel": p["vel"] as Vector3,
			"yaw": float(p["yaw"]),
			"shove_cd": float(p["shove_cd"]),
			"shove_anim_timer": float(p["shove_anim_timer"]),
			"spawn_shield": float(p["spawn_shield"]),
			"score": int(p["score"]),
			"finish_rank": int(p["finish_rank"]),
			"popup_text": str(p["popup_text"]),
			"popup_color": p["popup_color"] as Color,
			"popup_timer": float(p["popup_timer"]),
		}
	return {
		"phase": _phase,
		"phase_timer": _phase_timer,
		"race_elapsed": _race_elapsed,
		"finish_cd_active": _finish_countdown_active,
		"finish_cd": _finish_countdown,
		"rows": r_snap,
		"players": p_snap,
	}


@rpc("any_peer", "call_local", "unreliable_ordered")
func _rpc_player_input(move_dir: Vector2, shove_pressed: bool) -> void:
	if not _is_server_sim or _phase != PH_RACE:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var pid: int = 1 if sender == 0 else sender
	if not _players.has(pid):
		return
	var p: Dictionary = _players[pid] as Dictionary
	if bool(p["is_ai"]) or not bool(p["connected"]):
		return
	var clamped: Vector2 = move_dir
	if clamped.length() > 1.0:
		clamped = clamped.normalized()
	p["move_input"] = clamped
	if shove_pressed:
		p["shove_queued"] = true


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_state_snapshot(snap: Dictionary) -> void:
	if _is_server_sim:
		return
	var incoming_phase: int = int(snap.get("phase", _phase))
	if (_client_round_end_locked or _phase == PH_ENDED) and incoming_phase != PH_ENDED:
		return
	_phase = incoming_phase
	_phase_timer = float(snap.get("phase_timer", _phase_timer))
	_race_elapsed = float(snap.get("race_elapsed", _race_elapsed))
	_finish_countdown_active = bool(snap.get("finish_cd_active", false))
	_finish_countdown = float(snap.get("finish_cd", _finish_countdown))

	var r_snap: Array = snap.get("rows", []) as Array
	for r in range(mini(r_snap.size(), _rows_state.size())):
		var src_r: Dictionary = r_snap[r] as Dictionary
		var dst_r: Dictionary = _rows_state[r] as Dictionary
		dst_r["revealed_safe"] = int(src_r.get("revealed_safe", -1))
		dst_r["broken_left"] = bool(src_r.get("broken_left", false))
		dst_r["broken_right"] = bool(src_r.get("broken_right", false))
		dst_r["fuse_left"] = float(src_r.get("fuse_left", -1.0))
		dst_r["fuse_right"] = float(src_r.get("fuse_right", -1.0))
		dst_r["warn_state"] = int(src_r.get("warn_state", 0))
		dst_r["collapse_anim"] = float(src_r.get("collapse_anim", 0.0))

	var p_snap: Dictionary = snap.get("players", {}) as Dictionary
	for raw_nid in p_snap.keys():
		var nid: int = int(raw_nid)
		if not _players.has(nid):
			continue
		var src: Dictionary = p_snap[raw_nid] as Dictionary
		var dst: Dictionary = _players[nid] as Dictionary
		dst["alive"] = bool(src.get("alive", true))
		dst["connected"] = bool(src.get("connected", true))
		dst["row"] = int(src.get("row", 0))
		dst["side"] = int(src.get("side", 0))
		dst["state"] = int(src.get("state", 0))
		dst["state_timer"] = float(src.get("state_timer", 0.0))
		var incoming_pos = src.get("pos", dst["pos"])
		if incoming_pos is Vector3:
			dst["pos"] = incoming_pos as Vector3
		var incoming_vel = src.get("vel", dst["vel"])
		if incoming_vel is Vector3:
			dst["vel"] = incoming_vel as Vector3
		dst["yaw"] = float(src.get("yaw", 0.0))
		dst["shove_cd"] = float(src.get("shove_cd", 0.0))
		dst["shove_anim_timer"] = float(src.get("shove_anim_timer", 0.0))
		dst["spawn_shield"] = float(src.get("spawn_shield", 0.0))
		dst["score"] = int(src.get("score", 0))
		dst["finish_rank"] = int(src.get("finish_rank", 0))
		dst["popup_text"] = str(src.get("popup_text", ""))
		var pop_col = src.get("popup_color", Color.WHITE)
		if pop_col is Color:
			dst["popup_color"] = pop_col as Color
		dst["popup_timer"] = float(src.get("popup_timer", 0.0))


@rpc("authority", "call_remote", "reliable")
func _rpc_fx_event(ev: Dictionary) -> void:
	if _is_server_sim:
		return
	_handle_fx_event_local(ev)


@rpc("authority", "call_remote", "reliable")
func _rpc_round_end(scores: Dictionary, rows: Array, winner_tid: int, awards_line: String) -> void:
	if _is_server_sim:
		return
	_client_round_end_locked = true
	_phase = PH_ENDED
	_final_scores = scores.duplicate()
	_summary_rows = rows.duplicate(true)
	_awards_summary = awards_line
	var title: String = _pick_loc("RACE COMPLETE!", "钢桥冲刺结束!", "鋼橋衝刺結束!")
	if _team != null and _team.is_active() and winner_tid > 0:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)
	if _hud != null and not _is_self_test:
		_hud.set_sprint_countdown(false, 0.0)
		_hud.set_banner(title, Color(1.0, 0.86, 0.28), true)


## ============================================================================
## 3D Visuals, Hinged Plate Snap Animation & Minimalist Keyboard HUD Sync
## ============================================================================

func _animate_visuals(dt: float) -> void:
	if _is_self_test:
		return

	# 1. Dynamic 34-degree oblique chase camera following local player (2.5+ rows lookahead)
	var target_focus_z: float = 0.0
	if _players.has(_local_net_id):
		var lp_cam: Dictionary = _players[_local_net_id] as Dictionary
		var lp_row: int = int(lp_cam["row"])
		if int(lp_cam["state"]) == int(C.ST_FALLING):
			target_focus_z = float(C.row_center_z(maxi(0, lp_row), _bridge_rows))
		else:
			target_focus_z = (lp_cam["pos"] as Vector3).z
	if dt <= 0.0:
		_cam_focus_z = target_focus_z
	else:
		_cam_focus_z = lerpf(_cam_focus_z, target_focus_z, clampf(dt * 6.5, 0.0, 1.0))

	if _camera != null and is_instance_valid(_camera):
		var pose: Dictionary = C.camera_pose_for_focus_z(_cam_focus_z, _bridge_rows) as Dictionary
		var cpos: Vector3 = pose["pos"] as Vector3
		var clook: Vector3 = pose["look_at"] as Vector3
		if _cam_shake > 0.001:
			_cam_shake = maxf(0.0, _cam_shake - dt * 1.9)
			cpos += Vector3(sin(_vis_time * 54.0) * _cam_shake * 0.16, cos(_vis_time * 47.0) * _cam_shake * 0.12, 0.0)
		_camera.fov = float(pose["fov"])
		_camera.position = cpos
		_camera.look_at(clook, Vector3.UP)

	# 2. Overhead cool catwalk spot + furnace abyss shimmer + spinning fans + pooled 2 OmniLight3Ds
	if _catwalk_spot != null and is_instance_valid(_catwalk_spot):
		_catwalk_spot.position = Vector3(0.0, 8.8, _cam_focus_z - 3.6)
	if _molten_mat != null:
		_molten_mat.emission_energy_multiplier = 0.68 + sin(_vis_time * 3.1) * 0.14
	if _molten_core_mat != null:
		_molten_core_mat.emission_energy_multiplier = 1.15 + cos(_vis_time * 4.4) * 0.18
	for raw_fan in _fans:
		var fn := raw_fan as Node3D
		if fn != null and is_instance_valid(fn):
			fn.rotation.z += dt * 2.8
	if _finish_beacon_mat != null:
		if _finish_countdown_active or _phase == PH_ENDED:
			_finish_beacon_mat.albedo_color = Color(0.24, 0.86, 0.42)
			_finish_beacon_mat.emission = Color(0.18, 0.86, 0.36)
			_finish_beacon_mat.emission_energy_multiplier = 1.45 + sin(_vis_time * 12.0) * 0.40
		else:
			_finish_beacon_mat.albedo_color = Color(0.92, 0.66, 0.16)
			_finish_beacon_mat.emission = Color(0.95, 0.58, 0.10)
			_finish_beacon_mat.emission_energy_multiplier = 1.10 + sin(_vis_time * 4.5) * 0.25
	if _fx_pool != null:
		_fx_pool.update_furnace_lights(_cam_focus_z)
		_fx_pool.tick(dt)

	# 3. Animate bridge rows (back-row warning, hinged plate snap folds, 0.15s fuse tremble, inset LED status)
	var red_flash: float = 0.5 + 0.5 * sin(_vis_time * 22.0)
	for r in range(mini(_rows_state.size(), _row_visuals.size())):
		var rinfo: Dictionary = _rows_state[r] as Dictionary
		var rvis: Dictionary = _row_visuals[r] as Dictionary
		var row_root := rvis["row_root"] as Node3D
		var base_rpos: Vector3 = rvis["base_pos"] as Vector3
		var ws: int = int(rinfo["warn_state"])
		var col_anim: float = float(rinfo["collapse_anim"])

		if row_root != null and is_instance_valid(row_root):
			if ws == int(C.ROW_COLLAPSED):
				row_root.position = base_rpos + Vector3(0.0, -col_anim * col_anim * 12.0, 0.0)
				row_root.rotation.x = col_anim * 0.78
				row_root.visible = col_anim < 0.96
			elif ws == int(C.ROW_WARNING):
				row_root.position = base_rpos + Vector3(sin(_vis_time * 48.0) * 0.035, cos(_vis_time * 42.0) * 0.02, 0.0)
				row_root.rotation.x = 0.0
				row_root.visible = true
			else:
				row_root.position = base_rpos
				row_root.rotation.x = 0.0
				row_root.visible = true

		if r == 0:
			var wmats: Array = rvis["warn_mats"] as Array
			if not wmats.is_empty():
				var smat := wmats[0] as StandardMaterial3D
				if smat != null:
					if ws == int(C.ROW_WARNING):
						smat.albedo_color = Color(1.0, 0.16, 0.10)
						smat.emission_enabled = true
						smat.emission = Color(1.0, 0.18, 0.08)
						smat.emission_energy_multiplier = 1.6 + red_flash * 1.8
					else:
						smat.albedo_color = Color(0.86, 0.62, 0.16)
						smat.emission_enabled = true
						smat.emission = Color(0.86, 0.45, 0.06)
						smat.emission_energy_multiplier = 0.25
			continue

		var plates: Array = rvis["plates"] as Array
		var rev_safe: int = int(rinfo["revealed_safe"])
		for side_idx in range(mini(2, plates.size())):
			var pv: Dictionary = plates[side_idx] as Dictionary
			var p_root := pv["plate_root"] as Node3D
			var p_base: Vector3 = pv["base_pos"] as Vector3
			var l_piv := pv["left_pivot"] as Node3D
			var r_piv := pv["right_pivot"] as Node3D
			var rim_mat := pv["rim_mat"] as StandardMaterial3D
			var is_broken: bool = bool(rinfo["broken_left"]) if side_idx == 0 else bool(rinfo["broken_right"])
			var fuse_rem: float = float(rinfo["fuse_left"]) if side_idx == 0 else float(rinfo["fuse_right"])

			if p_root != null and is_instance_valid(p_root):
				if fuse_rem >= 0.0 and not is_broken:
					p_root.position = p_base + Vector3(sin(_vis_time * 95.0) * 0.055, cos(_vis_time * 82.0) * 0.032, 0.0)
					p_root.rotation.z = sin(_vis_time * 88.0) * 0.068
				else:
					p_root.position = p_base
					p_root.rotation.z = 0.0

			var target_hinge: float = 1.44 if is_broken else 0.0
			var cur_hinge: float = float(pv["hinge_angle"])
			cur_hinge = target_hinge if dt <= 0.0 else lerpf(cur_hinge, target_hinge, clampf(dt * 18.0, 0.0, 1.0))
			pv["hinge_angle"] = cur_hinge
			if l_piv != null and is_instance_valid(l_piv):
				l_piv.rotation.z = -cur_hinge
			if r_piv != null and is_instance_valid(r_piv):
				r_piv.rotation.z = cur_hinge

			if rim_mat != null:
				if ws == int(C.ROW_WARNING):
					rim_mat.albedo_color = Color(0.90, 0.20, 0.12)
					rim_mat.emission_enabled = true
					rim_mat.emission = Color(0.96, 0.18, 0.08)
					rim_mat.emission_energy_multiplier = 0.85 + red_flash * 0.75
				elif is_broken:
					rim_mat.albedo_color = Color(0.32, 0.16, 0.12)
					rim_mat.emission_enabled = true
					rim_mat.emission = Color(0.82, 0.24, 0.08)
					rim_mat.emission_energy_multiplier = 0.35
				elif rev_safe == side_idx:
					rim_mat.albedo_color = Color(0.22, 0.72, 0.36)
					rim_mat.emission_enabled = true
					rim_mat.emission = Color(0.20, 0.78, 0.34)
					rim_mat.emission_energy_multiplier = 0.62
				else:
					rim_mat.albedo_color = Color(0.24, 0.26, 0.28)
					rim_mat.emission_enabled = false

	# 4. Animate player characters (running / idle / two-handed shove thrust / stunned / falling + eye blinks)
	var leader_row: int = 0
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if bool(p["connected"]):
			leader_row = maxi(leader_row, int(p["row"]))
		if not _player_rigs.has(nid):
			continue
		var rig: Dictionary = _player_rigs[nid] as Dictionary
		var rnode := rig["root"] as Node3D
		var body := rig["body_root"] as Node3D
		var shadow := rig["shadow"] as Node3D
		var foot_ring := rig["foot_ring"] as Node3D
		var shield_ring := rig["shield_ring"] as Node3D
		var ap := rig["anim_player"] as AnimationPlayer
		var pose_mod = rig["pose_modifier"]
		var st: int = int(p["state"])
		var shove_t: float = float(p["shove_anim_timer"])
		var pos: Vector3 = p["pos"] as Vector3
		var speed: float = (p["vel"] as Vector3).length()

		if rnode != null and is_instance_valid(rnode):
			rnode.visible = bool(p["connected"])
			rnode.position = pos
			rnode.rotation.y = float(p["yaw"])

		var grounded: bool = (st == int(C.ST_RUN) or st == int(C.ST_STUNNED) or st == int(C.ST_FINISHED))
		if shadow != null and is_instance_valid(shadow):
			shadow.visible = grounded
		if foot_ring != null and is_instance_valid(foot_ring):
			foot_ring.visible = grounded and bool(rig.get("foot_ring_enabled", false))
		if shield_ring != null and is_instance_valid(shield_ring):
			var sh_on: bool = float(p["spawn_shield"]) > 0.0 and st != int(C.ST_FALLING)
			shield_ring.visible = sh_on
			if sh_on:
				shield_ring.rotation.y += dt * 4.5

		var on_trembling_fake: bool = false
		var pr: int = int(p["row"])
		if st == int(C.ST_RUN) and pr >= 1 and pr <= _bridge_rows and pr < _rows_state.size():
			var ri_p: Dictionary = _rows_state[pr] as Dictionary
			var ps: int = int(p["side"])
			on_trembling_fake = (float(ri_p["fuse_left"]) >= 0.0) if ps == 0 else (float(ri_p["fuse_right"]) >= 0.0)

		if body != null and is_instance_valid(body):
			if st == int(C.ST_FALLING) and float(p["state_timer"]) < float(C.FALL_DROP_DURATION):
				var ft: float = float(p["state_timer"])
				body.rotation = Vector3(-ft * 6.8, 0.0, sin(ft * 8.0) * 1.15)
				body.position = Vector3.ZERO
			elif st == int(C.ST_STUNNED):
				body.rotation = Vector3(0.28, 0.0, sin(_vis_time * 26.0) * 0.30)
				body.position = Vector3.ZERO
			elif on_trembling_fake:
				body.rotation = Vector3(sin(_vis_time * 58.0) * 0.14, 0.0, cos(_vis_time * 64.0) * 0.18)
				body.position = Vector3.ZERO
			elif st == int(C.ST_FINISHED):
				body.rotation = Vector3.ZERO
				body.position = Vector3(0.0, absf(sin(_vis_time * 6.5 + float(nid))) * 0.14, 0.0)
			else:
				body.rotation = Vector3(-0.08 if speed > 1.2 else 0.0, 0.0, 0.0)
				body.position = Vector3.ZERO

		var want_anim: String = "idle"
		var want_pose: int = 0
		var pose_phase: float = 0.0
		if st == int(C.ST_FALLING) and float(p["state_timer"]) < float(C.FALL_DROP_DURATION):
			want_anim = "falling"
			want_pose = 4
		elif st == int(C.ST_STUNNED):
			want_anim = "shoved"
			want_pose = 3
		elif shove_t > 0.0:
			want_anim = "run" if speed > 0.6 else "idle"
			want_pose = 2
			pose_phase = 1.0 - clampf(shove_t / maxf(0.01, float(C.SHOVE_ANIM_DURATION)), 0.0, 1.0)
		elif st == int(C.ST_RUN) and speed > 0.35:
			want_anim = "run"
			want_pose = 0
		elif st == int(C.ST_FINISHED):
			want_anim = "idle"
			want_pose = 5
			pose_phase = _vis_time + float(nid)

		if ap != null and is_instance_valid(ap):
			var cur_a: String = str(rig.get("cur_anim", "idle"))
			if cur_a != want_anim:
				rig["cur_anim"] = want_anim
				var key := StringName("cs/" + want_anim)
				if ap.has_animation(key):
					ap.play(key)
				elif ap.has_animation(&"cs/idle"):
					ap.play(&"cs/idle")
			ap.speed_scale = clampf(speed / 3.8, 0.85, 1.35) if want_anim == "run" else 1.0
		if pose_mod != null:
			pose_mod.set_pose(want_pose, pose_phase, dt)

		var eye_mat := rig.get("eye_mat", null) as StandardMaterial3D
		var eye_open := rig.get("eye_open_tex", null) as Texture2D
		var eye_closed := rig.get("eye_closed_tex", null) as Texture2D
		if eye_mat != null and eye_open != null and eye_closed != null:
			var bt: float = float(rig.get("blink_timer", 2.0)) - dt
			if bt <= -0.14:
				bt = 2.2 + fmod(float(nid) * 0.77 + _vis_time * 0.41, 2.0)
			rig["blink_timer"] = bt
			var closed: bool = (st == int(C.ST_FALLING) or st == int(C.ST_STUNNED) or bt < 0.0)
			var want_eye: Texture2D = eye_closed if closed else eye_open
			if eye_mat.albedo_texture != want_eye:
				eye_mat.albedo_texture = want_eye

		var name_lbl := rig.get("name_label", null) as Label3D
		if name_lbl != null and is_instance_valid(name_lbl):
			var ttag: String = str(p["team_tag"])
			var prefix: String = "" if ttag.is_empty() else ("%s " % ttag)
			name_lbl.text = "%s%s $%d" % [prefix, str(p["nickname"]), int(p["score"])]
		var pop_lbl := rig.get("popup_label", null) as Label3D
		if pop_lbl != null and is_instance_valid(pop_lbl):
			var pt_rem: float = float(p["popup_timer"])
			if pt_rem > 0.0 and not str(p["popup_text"]).is_empty():
				pop_lbl.text = str(p["popup_text"])
				pop_lbl.modulate = p["popup_color"] as Color
				pop_lbl.position.y = float(rig["base_pop_y"]) + (1.0 - clampf(pt_rem / 1.5, 0.0, 1.0)) * 0.28
			else:
				pop_lbl.text = ""

	# 5. Update Minimalist Pure-Keyboard HUD
	if _hud != null:
		if _phase == PH_PREP and _phase_timer > 0.0:
			var sec_left: int = clampi(int(ceil(_phase_timer)), 1, 3)
			if sec_left != _last_countdown_sec:
				_last_countdown_sec = sec_left
				_play_sfx(_sfx_boom)
			_hud.set_countdown(str(sec_left), true, false)
		elif _phase == PH_RACE and _race_elapsed < 0.72:
			_hud.set_countdown(_pick_loc("GO!", "开跑!", "開跑!"), true, false)
		else:
			_hud.set_countdown("", false, false)

		if _banner_timer <= 0.0 and _phase == PH_RACE:
			_hud.set_banner("", Color.WHITE, false)

		_hud.set_sprint_countdown(_phase == PH_RACE and _finish_countdown_active, _finish_countdown)

		var next_col_sec: float = 0.0
		for r in range(_rows_state.size()):
			var ws_c: int = int((_rows_state[r] as Dictionary)["warn_state"])
			if ws_c != int(C.ROW_COLLAPSED):
				next_col_sec = maxf(0.0, float(C.row_collapse_time(r)) - _race_elapsed)
				break

		if _players.has(_local_net_id):
			var lp: Dictionary = _players[_local_net_id] as Dictionary
			var lrow: int = int(lp["row"])
			_hud.set_header(lrow, _bridge_rows, int(lp["score"]), next_col_sec, _has_team_finish_boost(_local_net_id))
			_hud.update_progress_bar(_rows_state, lrow, leader_row, _bridge_rows)
			_hud.set_you_marker(_camera, lp["pos"] as Vector3, _phase == PH_PREP and _you_marker_timer > 0.0 and not bool(lp["is_ai"]))

			var show_strip: bool = (_phase == PH_RACE and not bool(lp["is_ai"]) and int(lp["state"]) != int(C.ST_FINISHED))
			_hud.set_action_strip(show_strip, float(lp["shove_cd"]), _has_enemy_in_shove_cone(_local_net_id))
		else:
			_hud.set_header(0, _bridge_rows, 0, next_col_sec, false)
			_hud.update_progress_bar(_rows_state, 0, leader_row, _bridge_rows)
			_hud.set_you_marker(_camera, Vector3.ZERO, false)
			_hud.set_action_strip(false, 0.0, false)


func _exit_tree() -> void:
	for ap in [_sfx_shove, _sfx_fall, _sfx_crack, _sfx_explode, _sfx_alarm, _sfx_ding, _sfx_beep, _sfx_boom, _sfx_go, _ambience_player]:
		if ap != null and is_instance_valid(ap):
			(ap as AudioStreamPlayer).stop()
			(ap as AudioStreamPlayer).stream = null
	for raw_stp in _sfx_steps:
		var stp := raw_stp as AudioStreamPlayer
		if stp != null and is_instance_valid(stp):
			stp.stop()
			stp.stream = null
	_sfx_steps.clear()
	_clear_scene_children()
	if _hud != null and _hud._layer != null and is_instance_valid(_hud._layer):
		_hud._layer.queue_free()
		_hud._layer = null
	if _shader_layer != null and is_instance_valid(_shader_layer):
		_shader_layer.queue_free()
		_shader_layer = null
	_players.clear()
	_player_order.clear()
	_rows_state.clear()
