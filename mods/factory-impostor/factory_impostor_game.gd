extends Node3D

## ============================================================================
## Factory Impostor / 冒牌工人 — Crowd-Stealth Industrial Deduction Minigame
## ============================================================================
## - Unified cold-gray faceless clones: 2-8+ real players hidden among 14-18 NPC dummies
## - Fixed 55-degree single-screen industrial workshop panorama (14x10 or 18x12)
## - Only 2 actions: WASD walk (stand 1.2s near lit punch clock -> auto +$45 & 2.0s red wave)
##   + SPACE punch (1.55m / 100 deg cone -> catch rival +$80 & blow hat/name, or hit dummy
##   for bouncing GLB_SPRING + 3.0s spinning red head siren!)
## - Local-only anti-lost aids: opening/respawn amber YOU bracket + Shift/Tab 0.45s chest ping
## - Strict anti-cheat: public snapshots NEVER leak owner_nid or human vs NPC identity;
##   only directed rpc_id delivers local actor_id & same-team secret overhead triangle IDs
## - Zero sitting out: KO'd players secretly hijack a distant living NPC dummy after 2.5s!
## - Final 15s Blackout 2x Overtime (+$90 clock-in / +$160 catch)

signal round_finished(scores: Dictionary)

const CONFIG_RES := "res://mods_factory_impostor/config.gd"
const MESHES_RES := "res://mods_factory_impostor/arena_meshes.gd"
const FX_POOL_RES := "res://mods_factory_impostor/fx_pool.gd"
const HUD_RES := "res://mods_factory_impostor/hud_ui.gd"
const AI_RES := "res://mods_factory_impostor/ai_controller.gd"
const SELF_TEST_RES := "res://mods_factory_impostor/self_test.gd"

const PH_PREP := 0
const PH_PLAY := 1
const PH_ENDED := 2

const SFX_SHOVE := "res://audio/unique/disco dodge/dd shove.ogg"
const SFX_SCREAM_IMPACT := "res://audio/unique/disco dodge/dd fall scream impact.ogg"
const SFX_DING := "res://audio/sfx/airplane ding.ogg"
const SFX_CLOWN_HORN := "res://audio/sfx/intermission/definitely_not_a_clown_horn.ogg"
const SFX_EKG := "res://audio/sfx/ekg_beep.ogg"
const SFX_ALARM := "res://minigames/junk_platform/audio/junk platform indicator alarm.ogg"
const SFX_AMBIENCE := "res://audio/ambience/industrial-machine-cycle_loop.ogg"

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
var _cli_scenario: String = "stealth"

var _is_server_sim: bool = true
var _match_started: bool = false
var _standalone_team_active: bool = false
var _local_net_id: int = 1
var _pck_mounted: bool = false

var _phase: int = PH_PREP
var _srv_time: float = 0.0
var _vis_time: float = 0.0
var _prep_timer: float = 2.5
var _time_remaining: float = 57.5
var _overtime_active: bool = false
var _overtime_blend: float = 0.0
var _clock_rotate_timer: float = 12.0
var _inspection_state: int = 0
var _inspection_timer: float = 11.5
var _inspection_elapsed: float = 0.0
var _inspection_cycle: int = 0
var _hitstop_timer: float = 0.0
var _last_clock_tick_step: int = -1
var _sync_accum: float = 0.0
var _fx_warmed_up: bool = false
var _client_round_end_locked: bool = false
var _last_countdown_sec: int = 4
var _last_end_beep_sec: int = 6
var _map_seed: int = 20261231
var _rng := RandomNumberGenerator.new()

var _banner_timer: float = 0.0
var _banner_text: String = ""
var _banner_color: Color = Color.WHITE

# Server-authoritative simulation tables
var _layout: Dictionary = {}
var _clocks: Array = [] # [{id, label, pos, yaw, state, alert_timer}]
var _players: Dictionary = {} # nid -> Dictionary
var _player_order: Array = []
var _actors: Dictionary = {} # opaque shuffled actor_id -> Dictionary
var _actor_order: Array = []
var _client_inputs: Dictionary = {} # nid -> {dir: Vector2, punch: bool}
var _final_scores: Dictionary = {}
var _summary_rows: Array = []
var _summary_awards: String = ""

# Strictly local-client-only orientation & anti-lost state (NEVER broadcast!)
var _local_actor_id: int = 0
var _local_you_timer: float = 0.0
var _local_punch_cd: float = 0.0
var _local_clock_prog: float = 0.0
var _local_respawn_rem: float = 0.0
var _local_teammate_actor_ids: Array = [] # Array[int] — ONLY own living teammates!
var _local_ping_timer: float = 0.0
var _local_ping_cd: float = 0.0
var _prev_punch_pressed: bool = false
var _prev_ping_pressed: bool = false

# Test verification hook: records every directed private identity packet emitted by server
var _last_sent_private_identities: Array = []

# 3D Scene handles
var _arena_root: Node3D = null
var _players_root: Node3D = null
var _fx_root: Node3D = null
var _cosmetics_park: Node3D = null
var _local_spotlight_anchor: Node3D = null
var _shader_layer: CanvasLayer = null
var _world_env: Environment = null
var _camera: Camera3D = null
var _cam_base_pos: Vector3 = Vector3.ZERO
var _cam_look_at: Vector3 = Vector3.ZERO
var _cam_shake: float = 0.0

var _stage_handles: Dictionary = {}
var _clock_visuals: Array = []
var _actor_rigs: Dictionary = {} # actor_id -> rig Dictionary
var _player_cosmetics: Dictionary = {} # nid -> {hat_node, glasses_node}

# Audio players
var _sfx_shove: AudioStreamPlayer = null
var _sfx_scream: AudioStreamPlayer = null
var _sfx_ding: AudioStreamPlayer = null
var _sfx_horn: AudioStreamPlayer = null
var _sfx_ekg: AudioStreamPlayer = null
var _sfx_alarm: AudioStreamPlayer = null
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
	for raw_arg in args:
		var arg: String = str(raw_arg)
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
		elif arg.begins_with("--scenario="):
			_cli_scenario = arg.substr("--scenario=".length()).strip_edges().to_lower()

	if smoke_test:
		_is_self_test = true
		_standalone_mode = true
		_is_server_sim = true
		var smoke_roster: Array = _build_standalone_roster(true)
		_setup_match_local(_map_seed, smoke_roster, true)
		for _i in range(420):
			step_simulation(1.0 / 60.0)
		print("SMOKE_TEST_PASSED players=%d actors=%d teams=%s" % [smoke_roster.size(), _actors.size(), str(_cli_use_teams)])
		get_tree().quit(0)
		return

	if not _screenshot_path.is_empty():
		_standalone_mode = true
		_is_server_sim = true
		_mount_preview_pck()
		var demo_roster: Array = _build_screenshot_roster()
		_setup_match_local(_map_seed, demo_roster, false)
		stage_screenshot_scene(_cli_scenario, _cli_use_teams)
		call_deferred("_capture_and_quit")
		return

	if get_parent() == get_tree().root:
		_standalone_mode = true
		_is_server_sim = true
		_mount_preview_pck()
		var roster: Array = _build_standalone_roster(false)
		_setup_match_local(_map_seed, roster, false)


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
	if _is_self_test or not _screenshot_path.is_empty() or not _standalone_mode:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_R:
			_map_seed += 1
			_setup_match_local(_map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F2:
			_cli_use_teams = false
			_cli_players = 4
			_map_seed += 1
			_setup_match_local(_map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F3:
			_cli_use_teams = true
			_cli_teams = 2
			_cli_per_team = 2
			_map_seed += 1
			_setup_match_local(_map_seed, _build_standalone_roster(false), false)
		elif kc == KEY_F4:
			_cli_use_teams = false
			_cli_players = 8
			_map_seed += 1
			_setup_match_local(_map_seed, _build_standalone_roster(false), false)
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
				"nickname": "Player %d" % nid if (i == 0 and not all_ai) else "Worker %d" % nid,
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
## Public Lifecycle & Headless Test API
## ============================================================================

@rpc("authority", "call_local", "reliable")
func start_round(roster: Array) -> void:
	_load_helpers()
	_standalone_mode = (get_parent() == get_tree().root)
	_is_server_sim = _standalone_mode or (not multiplayer.has_multiplayer_peer()) or multiplayer.is_server()
	_local_net_id = 1 if (_standalone_mode or not multiplayer.has_multiplayer_peer()) else multiplayer.get_unique_id()

	var shared_seed: int = _map_seed
	if not roster.is_empty() and roster[0] is Dictionary and (roster[0] as Dictionary).has("match_seed"):
		shared_seed = int((roster[0] as Dictionary)["match_seed"])
	_setup_match_local(shared_seed, roster, false)


func player_disconnected(network_id: int) -> void:
	if not _is_server_sim or not _players.has(network_id):
		return
	var p: Dictionary = _players[network_id] as Dictionary
	p["connected"] = false
	p["alive"] = false
	var aid: int = int(p.get("actor_id", 0))
	if aid > 0 and _actors.has(aid):
		var a: Dictionary = _actors[aid] as Dictionary
		# Convert disconnected player's actor smoothly back into a regular NPC dummy!
		a["owner_nid"] = 0
		a["exposed_nid"] = 0
		a["alarm_timer"] = 0.0
		a["state"] = int(C.ACTOR_NORMAL)
		a["npc_brain"] = _ai_ctrl.init_npc_brain(aid, _layout["waypoints"] as Array, _rng)
	p["actor_id"] = 0
	_broadcast_all_private_identities()


func setup_headless_match(roster: Array, _team_mode: bool = false, seed_val: int = 20261231, all_ai: bool = false) -> void:
	_load_helpers()
	_is_self_test = true
	_standalone_mode = true
	_is_server_sim = true
	_local_net_id = 1
	_setup_match_local(seed_val, roster, all_ai)


func start_play_for_test(time_remaining_override: float = -1.0) -> void:
	_phase = PH_PLAY
	_prep_timer = 0.0
	if time_remaining_override > 0.0:
		_time_remaining = time_remaining_override
		_overtime_active = (_time_remaining <= float(C.OVERTIME_THRESHOLD))
		_rotate_active_clocks(true)


func set_player_input_for_test(nid: int, dir: Vector2, punch: bool = false) -> void:
	_client_inputs[nid] = {"dir": dir, "punch": punch}


func get_player_state(nid: int) -> Dictionary:
	if _players.has(nid):
		return (_players[nid] as Dictionary).duplicate(true)
	return {}


func get_actor_state(aid: int) -> Dictionary:
	if _actors.has(aid):
		return (_actors[aid] as Dictionary).duplicate(true)
	return {}


func get_public_snapshot_for_test() -> Dictionary:
	return _build_public_snapshot()


func trigger_local_ping_for_test() -> bool:
	return _try_local_ping()


func _is_team_mode_active() -> bool:
	if _team != null and _team.is_active():
		return true
	return _standalone_team_active


## ============================================================================
## Match Setup & 3D Industrial Scene Construction
## ============================================================================

func _clear_scene_children() -> void:
	if _fx_pool != null:
		_fx_pool.clear_all()
	for n in [_arena_root, _players_root, _fx_root, _cosmetics_park]:
		if n != null and is_instance_valid(n):
			for ch in n.get_children():
				n.remove_child(ch)
				ch.free()
	_actor_rigs.clear()
	_player_cosmetics.clear()
	_clock_visuals.clear()
	_stage_handles.clear()
	_local_spotlight_anchor = null


func _ensure_scene_containers() -> void:
	if _arena_root == null or not is_instance_valid(_arena_root):
		_arena_root = Node3D.new()
		_arena_root.name = "ArenaRoot"
		add_child(_arena_root)
	if _players_root == null or not is_instance_valid(_players_root):
		_players_root = Node3D.new()
		_players_root.name = "ActorsRoot"
		add_child(_players_root)
	if _fx_root == null or not is_instance_valid(_fx_root):
		_fx_root = Node3D.new()
		_fx_root.name = "FxRoot"
		add_child(_fx_root)
	if _cosmetics_park == null or not is_instance_valid(_cosmetics_park):
		_cosmetics_park = Node3D.new()
		_cosmetics_park.name = "CosmeticsPark"
		_cosmetics_park.visible = false
		add_child(_cosmetics_park)


func _setup_environment_and_camera() -> void:
	if _world_env == null:
		var env := Environment.new()
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.016, 0.019)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.30, 0.34, 0.40)
		env.ambient_light_energy = 0.34
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.02
		env.adjustment_contrast = 1.10
		env.adjustment_saturation = 0.84
		env.glow_enabled = true
		env.glow_intensity = 0.34
		env.glow_bloom = 0.10
		env.ssao_enabled = true
		env.ssao_radius = 0.72
		env.ssao_intensity = 1.65
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = Color(0.020, 0.022, 0.026)
		env.fog_depth_begin = 24.0
		env.fog_depth_end = 56.0
		_world_env = env
		var we := WorldEnvironment.new()
		we.name = "WorldEnv"
		we.environment = env
		add_child(we)

	if _camera == null or not is_instance_valid(_camera):
		_camera = Camera3D.new()
		_camera.name = "WorkshopCamera"
		_camera.current = true
		add_child(_camera)

	var cam_pose: Dictionary = C.camera_pose_for_players(_player_order.size()) as Dictionary
	_cam_base_pos = cam_pose["pos"] as Vector3
	_cam_look_at = cam_pose["look_at"] as Vector3
	_camera.fov = float(cam_pose["fov"])
	_camera.position = _cam_base_pos
	_camera.look_at(_cam_look_at, Vector3.UP)


func _setup_post_fx() -> void:
	if _is_self_test or (_shader_layer != null and is_instance_valid(_shader_layer)):
		return
	var post_shader = M.load_optional("res://shaders/posterization.gdshader")
	var vig_shader = M.load_optional("res://shaders/vignette.gdshader")
	if not (post_shader is Shader or vig_shader is Shader):
		return

	_shader_layer = CanvasLayer.new()
	_shader_layer.name = "PostFXLayer"
	_shader_layer.layer = 1
	add_child(_shader_layer)

	var fx_root := Control.new()
	fx_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_layer.add_child(fx_root)

	if vig_shader is Shader:
		var vig_holder := Control.new()
		vig_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vig_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(vig_holder)
		var bbc := BackBufferCopy.new()
		bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		vig_holder.add_child(bbc)
		var vr := ColorRect.new()
		vr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vmat := ShaderMaterial.new()
		vmat.shader = vig_shader as Shader
		vmat.set_shader_parameter("radius", 0.86)
		vmat.set_shader_parameter("softness", 0.38)
		vmat.set_shader_parameter("intensity", 1.65)
		vmat.set_shader_parameter("contrast", 1.85)
		vr.material = vmat
		vig_holder.add_child(vr)

	if post_shader is Shader:
		var p_holder := Control.new()
		p_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fx_root.add_child(p_holder)
		var bbc2 := BackBufferCopy.new()
		bbc2.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		p_holder.add_child(bbc2)
		var pr := ColorRect.new()
		pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pmat := ShaderMaterial.new()
		pmat.shader = post_shader as Shader
		pr.material = pmat
		p_holder.add_child(pr)


func _make_sfx_player(path: String, vol_db: float = -4.0, loop_audio: bool = false) -> AudioStreamPlayer:
	var stream = M.load_optional(path)
	if not (stream is AudioStream):
		return null
	var asp := AudioStreamPlayer.new()
	asp.stream = stream as AudioStream
	asp.volume_db = vol_db
	var sfx_bus: int = AudioServer.get_bus_index("MINIGAME_SFX")
	if sfx_bus >= 0:
		asp.bus = &"MINIGAME_SFX"
	if loop_audio and stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	add_child(asp)
	return asp


func _setup_audio() -> void:
	if _is_self_test:
		return
	if _sfx_shove == null:
		_sfx_shove = _make_sfx_player(SFX_SHOVE, -3.5)
	if _sfx_scream == null:
		_sfx_scream = _make_sfx_player(SFX_SCREAM_IMPACT, -3.0)
	if _sfx_ding == null:
		_sfx_ding = _make_sfx_player(SFX_DING, -2.5)
	if _sfx_horn == null:
		_sfx_horn = _make_sfx_player(SFX_CLOWN_HORN, -2.0)
	if _sfx_ekg == null:
		_sfx_ekg = _make_sfx_player(SFX_EKG, -5.0)
	if _sfx_alarm == null:
		_sfx_alarm = _make_sfx_player(SFX_ALARM, -4.0)
	if _ambience_player == null:
		_ambience_player = _make_sfx_player(SFX_AMBIENCE, -15.0, true)


func _play_sfx(asp: AudioStreamPlayer, pitch: float = 1.0) -> void:
	if _is_self_test or not _screenshot_path.is_empty():
		return
	if asp != null and is_instance_valid(asp) and asp.stream != null:
		asp.pitch_scale = pitch
		asp.play()


func _setup_match_local(seed_val: int, roster: Array, force_all_ai: bool) -> void:
	_map_seed = seed_val
	_rng.seed = seed_val
	_match_started = true
	_client_round_end_locked = false
	_phase = PH_PREP
	_srv_time = 0.0
	_vis_time = 0.0
	_prep_timer = float(C.PREP_DURATION)
	_time_remaining = float(C.PLAY_DURATION)
	_overtime_active = false
	_overtime_blend = 0.0
	_clock_rotate_timer = float(C.CLOCK_ROTATE_INTERVAL)
	_inspection_state = int(C.INSP_NONE)
	_inspection_timer = float(C.INSPECTION_FIRST_DELAY)
	_inspection_elapsed = 0.0
	_inspection_cycle = 0
	_hitstop_timer = 0.0
	_last_clock_tick_step = -1
	_sync_accum = 0.0
	_fx_warmed_up = false
	_last_countdown_sec = 4
	_last_end_beep_sec = 6
	_banner_timer = 0.0
	_banner_text = ""
	_final_scores.clear()
	_summary_rows.clear()
	_summary_awards = ""
	_last_sent_private_identities.clear()

	_players.clear()
	_player_order.clear()
	_actors.clear()
	_actor_order.clear()
	_client_inputs.clear()
	_local_actor_id = 0
	_local_you_timer = float(C.OPENING_YOU_DURATION)
	_local_punch_cd = 0.0
	_local_clock_prog = 0.0
	_local_respawn_rem = 0.0
	_local_teammate_actor_ids.clear()
	_local_ping_timer = 0.0
	_local_ping_cd = 0.0
	_prev_punch_pressed = false
	_prev_ping_pressed = false

	_standalone_team_active = false
	if _team != null:
		_team.begin_match(self, roster)
	var team_ids_seen: Dictionary = {}
	for raw_entry in roster:
		if raw_entry is Dictionary:
			var t_id: int = int((raw_entry as Dictionary).get("team_id", 0))
			if t_id > 0:
				team_ids_seen[t_id] = true
	if team_ids_seen.size() >= 2 and (_team == null or not _team.is_active()):
		_standalone_team_active = true

	var team_active: bool = _is_team_mode_active()
	for i in range(roster.size()):
		var entry: Dictionary = roster[i] as Dictionary
		var nid: int = int(entry.get("network_id", i + 1))
		var tid: int = 0
		if _team != null and _team.is_active():
			tid = int(_team.player_team(nid))
		elif _standalone_team_active:
			tid = int(entry.get("team_id", 0))
		var accent: Color = (C.team_color(tid) as Color) if (team_active and tid > 0) else (C.player_fallback_color(i) as Color)
		var ttag: String = ""
		if team_active and tid > 0:
			if _team != null and _team.has_method("team_tag"):
				ttag = str(_team.team_tag(tid))
			else:
				ttag = "[T%d]" % tid
		var cust_raw = entry.get("customization", [])
		var cust: Array = (cust_raw as Array).duplicate() if cust_raw is Array else []
		var is_ai_seat: bool = true if force_all_ai else bool(entry.get("is_ai", false))
		_players[nid] = {
			"slot": i,
			"network_id": nid,
			"nickname": str(entry.get("nickname", "P%d" % nid)),
			"team_id": tid,
			"team_tag": ttag,
			"accent_color": accent,
			"customization": cust,
			"is_ai": is_ai_seat,
			"connected": true,
			"alive": true,
			"actor_id": 0,
			"total_gold": 0,
			"catches": 0,
			"clock_ins": 0,
			"wrong_punches": 0,
			"punch_cd": 0.0,
			"clock_progress": 0.0,
			"clock_target_id": -1,
			"grab_pause_timer": 0.0,
			"insp_busted_cycle": -1,
			"respawn_timer": 0.0,
			"ko_pos": Vector3.ZERO,
			"you_timer": float(C.OPENING_YOU_DURATION),
		}
		_player_order.append(nid)
		_client_inputs[nid] = {"dir": Vector2.ZERO, "punch": false}

	# Build workshop layout & 3 punch-in clocks
	_layout = C.build_layout(_player_order.size()) as Dictionary
	_clocks.clear()
	for raw_c in (_layout["clocks"] as Array):
		var cd: Dictionary = raw_c as Dictionary
		_clocks.append({
			"id": int(cd["id"]),
			"label": str(cd["label"]),
			"pos": cd["pos"] as Vector3,
			"yaw": float(cd["yaw"]),
			"state": int(C.CLOCK_STATE_IDLE),
			"alert_timer": 0.0,
			"busy": false,
		})

	# Create unified pool of TOTAL_ACTORS = players + 14..18 NPC mechanical dummies
	var npc_count: int = int(C.npc_count_for_players(_player_order.size()))
	var total_actors: int = _player_order.size() + npc_count

	# Shuffle opaque actor_id assignment ONLY on server with a private RNG so clients can NEVER
	# reconstruct who owns which actor from the shared match_seed!
	var owner_slots: Array = []
	if _is_server_sim:
		var secret_rng := RandomNumberGenerator.new()
		if _is_self_test or _standalone_mode:
			secret_rng.seed = int(seed_val) ^ 0x9E3779B1
		else:
			secret_rng.randomize()
		for raw_nid in _player_order:
			owner_slots.append(int(raw_nid))
		for _ni in range(npc_count):
			owner_slots.append(0)
		for si in range(owner_slots.size() - 1, 0, -1):
			var swap_j: int = secret_rng.randi_range(0, si)
			var tmp = owner_slots[si]
			owner_slots[si] = owner_slots[swap_j]
			owner_slots[swap_j] = tmp
	else:
		for _ti in range(total_actors):
			owner_slots.append(0)

	var hx: float = float(_layout["half_x"])
	var hz: float = float(_layout["half_z"])
	var obstacles: Array = _layout["obstacles"] as Array
	var waypoints: Array = _layout["waypoints"] as Array

	# Generate well-spaced initial workshop floor coordinates (so actors never spawn stacked!)
	var spawn_pts: Array = []
	for ai in range(total_actors):
		var best_p := Vector3.ZERO
		for _try in range(28):
			var cand := Vector3(
				_rng.randf_range(-hx + 0.85, hx - 0.85),
				0.0,
				_rng.randf_range(-hz + 0.85, hz - 0.85)
			)
			cand = C.resolve_actor_pos(cand, hx, hz, obstacles, float(C.ACTOR_RADIUS) + 0.14)
			var ok: bool = true
			for raw_sp in spawn_pts:
				if cand.distance_to(raw_sp as Vector3) < 1.15:
					ok = false
					break
			if ok:
				best_p = cand
				break
			best_p = cand
		spawn_pts.append(best_p)

	if _ai_ctrl != null:
		_ai_ctrl.reset_match(_players, seed_val)

	for ai in range(total_actors):
		var aid: int = ai + 1
		var owner_nid: int = int(owner_slots[ai])
		var pos: Vector3 = spawn_pts[ai] as Vector3
		var yaw: float = _rng.randf_range(-PI, PI)
		var brain: Dictionary = _ai_ctrl.init_npc_brain(aid, waypoints, _rng) if _ai_ctrl != null else {}
		_actors[aid] = {
			"actor_id": aid,
			"owner_nid": owner_nid, # SERVER-ONLY! Always 0 on remote clients; NEVER put in public snapshot!
			"pos": pos,
			"net_pos": pos,
			"vel": Vector3.ZERO,
			"yaw": yaw,
			"net_yaw": yaw,
			"moving": false,
			"state": int(C.ACTOR_NORMAL),
			"punch_t": 0.0,
			"alarm_timer": 0.0,
			"boing_t": 0.0,
			"nod": _rng.randf_range(0.0, TAU),
			"exposed_nid": 0,
			"knock_vel": Vector3.ZERO,
			"knock_t": 0.0,
			"npc_brain": brain,
		}
		_actor_order.append(aid)
		if owner_nid > 0 and _players.has(owner_nid):
			(_players[owner_nid] as Dictionary)["actor_id"] = aid

	# Choose initial active punch clock(s)
	_rotate_active_clocks(true)

	# Build visuals when not headless self-test
	_clear_scene_children()
	_ensure_scene_containers()
	if not _is_self_test:
		_setup_environment_and_camera()
		_setup_post_fx()
		_setup_audio()
		_stage_handles = M.build_stage(_arena_root, _layout) as Dictionary
		_clock_visuals = _stage_handles.get("clocks", []) as Array

		# Pre-instantiate each human player's hat & glasses ONCE (zero runtime allocs!)
		for raw_nid in _player_order:
			var nid: int = int(raw_nid)
			var p: Dictionary = _players[nid] as Dictionary
			_player_cosmetics[nid] = M.build_player_cosmetics(int(p["slot"]), p["customization"] as Array, _cosmetics_park)

		# Build identical cold-gray faceless rigs for EVERY actor
		for raw_aid in _actor_order:
			var aid: int = int(raw_aid)
			var a: Dictionary = _actors[aid] as Dictionary
			_actor_rigs[aid] = M.build_actor_rig(_players_root, aid, a["pos"] as Vector3, C.DISGUISE_GRAY as Color)

		# Dedicated local player-spotlight tracker anchor (active ONLY during YOU / Shift-Tab ping / End Reveal!)
		_local_spotlight_anchor = Node3D.new()
		_local_spotlight_anchor.name = "LocalSpotlightAnchor"
		_local_spotlight_anchor.add_to_group(&"mpm_local_player")
		_local_spotlight_anchor.set_meta(&"mpm_local_player", true)
		_local_spotlight_anchor.set_meta(&"mpm_alive", true)
		_players_root.add_child(_local_spotlight_anchor)

		if _fx_pool != null:
			_fx_pool.setup(_fx_root, false, M.load_cjk_terminal_font())
			_fx_pool.warmup_in_frustum(Vector3.ZERO)
			_fx_warmed_up = true

		if _hud != null:
			_hud.setup(self)
			_hud.show_summary("", [], "", false)
			_set_banner_local(_pick_loc("BLEND IN! FIND THE IMPOSTORS!", "混进灰衣人群！偷打卡 & 揪出真人！", "混進灰衣人群！偷打卡 & 揪出真人！"), Color(1.0, 0.86, 0.30), 2.4)

		if _ambience_player != null and not _ambience_player.playing and _screenshot_path.is_empty():
			_ambience_player.play()

	if _is_server_sim:
		_broadcast_all_private_identities(float(C.OPENING_YOU_DURATION))
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_rpc_public_snapshot.rpc(_build_public_snapshot())


## ============================================================================
## Main Loop, Local Input & Host Simulation
## ============================================================================

func _is_input_blocked() -> bool:
	if get_tree() == null or get_tree().root == null:
		return false
	var pm: Node = get_tree().root.get_node_or_null("PauseMenu")
	if pm != null and bool(pm.get("active")):
		return true
	var gm: Node = get_tree().root.get_node_or_null("GameManager")
	if gm != null and gm.get("game_focused") == false:
		return true
	return false


func _try_local_ping() -> bool:
	## 100% client-local anti-lost self-ping (Shift / Tab, 6.0s CD):
	## Flashes chest beacon + amber YOU corner bracket + local cyan floor pulse (NEVER sent over network!).
	if _phase == PH_ENDED:
		return false
	if _local_ping_cd > 0.0 or _local_actor_id <= 0 or _local_respawn_rem > 0.0:
		return false
	_local_ping_timer = float(C.PING_DURATION)
	_local_you_timer = maxf(_local_you_timer, 1.25)
	_local_ping_cd = float(C.PING_COOLDOWN)
	if not _is_self_test and _fx_pool != null and _actors.has(_local_actor_id):
		var lpos: Vector3 = (_actors[_local_actor_id] as Dictionary)["pos"] as Vector3
		_fx_pool.trigger_clock_alert_wave(lpos, 0.85, Color(0.24, 0.96, 1.0, 1.0))
	_play_sfx(_sfx_ekg, 1.35)
	return true


func _read_local_input() -> void:
	if _is_self_test or not _screenshot_path.is_empty():
		return
	if not _players.has(_local_net_id) or bool((_players[_local_net_id] as Dictionary).get("is_ai", false)):
		return

	var dir := Vector2.ZERO
	var punch_edge: bool = false
	var ping_edge: bool = false

	if _is_input_blocked():
		_prev_punch_pressed = false
		_prev_ping_pressed = false
	else:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.y += 1.0
		if dir.length_squared() < 0.01:
			var jx: float = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
			var jy: float = Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
			if absf(jx) > 0.22 or absf(jy) > 0.22:
				dir = Vector2(jx, jy)
		if dir.length_squared() > 1.0:
			dir = dir.normalized()
		elif dir.length_squared() > 0.01:
			dir = dir.normalized()

		var punch_now: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
		punch_edge = punch_now and not _prev_punch_pressed
		_prev_punch_pressed = punch_now

		var ping_now: bool = Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_TAB) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
		ping_edge = ping_now and not _prev_ping_pressed
		_prev_ping_pressed = ping_now

	if ping_edge:
		_try_local_ping()

	if _is_server_sim:
		var prev_p: bool = false
		if _client_inputs.has(_local_net_id):
			prev_p = bool((_client_inputs[_local_net_id] as Dictionary).get("punch", false))
		_client_inputs[_local_net_id] = {"dir": dir, "punch": prev_p or punch_edge}
	elif multiplayer.has_multiplayer_peer():
		_rpc_client_move.rpc_id(1, dir)
		if punch_edge:
			_rpc_client_punch.rpc_id(1)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_client_move(dir: Vector2) -> void:
	if not _is_server_sim:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _players.has(sender):
		return
	var clamped: Vector2 = dir.normalized() if dir.length_squared() > 0.01 else Vector2.ZERO
	var prev_p: bool = false
	if _client_inputs.has(sender):
		prev_p = bool((_client_inputs[sender] as Dictionary).get("punch", false))
	_client_inputs[sender] = {"dir": clamped, "punch": prev_p}


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_punch() -> void:
	if not _is_server_sim:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _players.has(sender):
		return
	var cur_d: Vector2 = Vector2.ZERO
	if _client_inputs.has(sender):
		cur_d = (_client_inputs[sender] as Dictionary).get("dir", Vector2.ZERO) as Vector2
	_client_inputs[sender] = {"dir": cur_d, "punch": true}


func _process(delta: float) -> void:
	if not _match_started:
		return
	var dt: float = minf(delta, 0.05)
	_vis_time += dt
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - dt)
	if _local_you_timer > 0.0:
		_local_you_timer = maxf(0.0, _local_you_timer - dt)
	if _local_ping_timer > 0.0:
		_local_ping_timer = maxf(0.0, _local_ping_timer - dt)
	if _local_ping_cd > 0.0:
		_local_ping_cd = maxf(0.0, _local_ping_cd - dt)
	if _local_punch_cd > 0.0 and not _is_server_sim:
		_local_punch_cd = maxf(0.0, _local_punch_cd - dt)

	_read_local_input()

	if _is_server_sim:
		step_simulation(dt)
		_sync_accum += dt
		if _sync_accum >= float(C.SNAPSHOT_INTERVAL):
			_sync_accum = 0.0
			if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				_rpc_public_snapshot.rpc(_build_public_snapshot())
			_broadcast_all_private_identities()
	else:
		# Smooth 20Hz -> 60-144Hz client-side visual interpolation (instant snap on > 2.5m door respawn)
		var pos_alpha: float = clampf(dt * 18.0, 0.0, 1.0)
		var yaw_alpha: float = clampf(dt * 20.0, 0.0, 1.0)
		for raw_aid in _actor_order:
			var a: Dictionary = _actors[raw_aid] as Dictionary
			var cur_p: Vector3 = a["pos"] as Vector3
			var tgt_p: Vector3 = a.get("net_pos", cur_p) as Vector3
			if cur_p.distance_squared_to(tgt_p) > 6.25:
				a["pos"] = tgt_p
			else:
				a["pos"] = cur_p.lerp(tgt_p, pos_alpha)
			a["yaw"] = lerp_angle(float(a["yaw"]), float(a.get("net_yaw", a["yaw"])), yaw_alpha)

	if not _is_self_test:
		_animate_visuals(dt)


func step_simulation(dt: float) -> void:
	if not _is_server_sim or not _match_started or _phase == PH_ENDED:
		return
	_srv_time += dt

	if _phase == PH_PREP:
		# NPC dummies gently shuffle/nod during prep so workshop feels alive right away
		_step_npc_dummies(dt * 0.45)
		_prep_timer = maxf(0.0, _prep_timer - dt)
		if _prep_timer <= 0.0:
			_phase = PH_PLAY
			_set_banner_local(_pick_loc("CLOCK IN OR CATCH IMPOSTORS!", "开始摸鱼！偷打卡或一拳揪真人！", "開始摸魚！偷打卡或一拳揪真人！"), Color(0.42, 0.98, 0.56), 1.8)
		return

	# PH_PLAY simulation
	_time_remaining = maxf(0.0, _time_remaining - dt)

	# Trigger Blackout 2x Overtime at final 15s!
	if not _overtime_active and _time_remaining <= float(C.OVERTIME_THRESHOLD):
		_overtime_active = true
		_rotate_active_clocks(true)
		var ot_txt: String = _pick_loc("POWER OUTAGE! 2× OVERTIME! (+$90 / +$160)", "停电加班！双倍收益 2×！(+$90 / +$160)", "停電加班！雙倍收益 2×！(+$90 / +$160)")
		_set_banner_local(ot_txt, Color(1.0, 0.58, 0.18), 3.2)
		_play_sfx(_sfx_alarm)
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_rpc_event_fx.rpc("overtime", Vector3.ZERO, Vector3.ZERO, 0, 0, 0)

	# Periodic Boss Inspection ("厂长查岗! 全体立正!"): NPCs freeze in unison, moving humans get buzzed!
	_step_boss_inspection(dt)

	# Tick punch clocks (alert countdown & 12s rotation)
	_step_clocks(dt)

	# Tick actor timers (punch lunge, wrong-dummy boing, head alarm siren, KO knockback flyout)
	_step_actor_timers(dt)

	# Decay AI suspicion memory from observable cues
	if _ai_ctrl != null:
		_ai_ctrl.decay_observations(dt, _actors)

	# Reset per-frame clock busy flags before players update clock-in progress
	for ci in range(_clocks.size()):
		(_clocks[ci] as Dictionary)["busy"] = false

	# Step Bots & Human player locomotion + punching + clock-in + secret possession respawn
	_step_players(dt)

	# Feed observable clock-sparking cues to AI detectives
	if _ai_ctrl != null:
		for ci in range(_clocks.size()):
			var cl: Dictionary = _clocks[ci] as Dictionary
			if bool(cl.get("busy", false)):
				_ai_ctrl.observe_clock_spark(cl["pos"] as Vector3, _actors, dt)

	# Step all NPC mechanical dummies (100% strict cardinal 90-deg robot walk & inspection freeze!)
	_step_npc_dummies(dt)

	# Gentle anti-stack separation among standing/walking actors
	_apply_actor_separation(dt)

	# Mirror local player's authoritative state on host
	if _players.has(_local_net_id):
		var lp: Dictionary = _players[_local_net_id] as Dictionary
		_local_actor_id = int(lp["actor_id"])
		_local_punch_cd = float(lp["punch_cd"])
		_local_clock_prog = float(lp["clock_progress"])
		_local_respawn_rem = float(lp["respawn_timer"])

	if _time_remaining <= 0.0:
		_finish_match()


func _rotate_active_clocks(force_refresh: bool = false) -> void:
	var target_active: int = int(C.active_clock_count(_player_order.size(), _overtime_active))
	var current_active: Array = []
	var available: Array = []
	for ci in range(_clocks.size()):
		var cl: Dictionary = _clocks[ci] as Dictionary
		var st: int = int(cl["state"])
		if st == int(C.CLOCK_STATE_ACTIVE):
			current_active.append(ci)
		if st != int(C.CLOCK_STATE_ALERT):
			available.append(ci)

	if force_refresh:
		for raw_idx in available:
			(_clocks[int(raw_idx)] as Dictionary)["state"] = int(C.CLOCK_STATE_IDLE)
		# Shuffle available clocks and activate target_active of them
		var picks: Array = available.duplicate()
		for i in range(picks.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp = picks[i]
			picks[i] = picks[j]
			picks[j] = tmp
		for k in range(mini(target_active, picks.size())):
			(_clocks[int(picks[k])] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE)
		_clock_rotate_timer = float(C.CLOCK_ROTATE_INTERVAL)
		return

	# Ensure at least target_active clocks are active among non-alerting clocks
	if current_active.size() < target_active:
		var idle_list: Array = []
		for raw_idx in available:
			var idx: int = int(raw_idx)
			if int((_clocks[idx] as Dictionary)["state"]) == int(C.CLOCK_STATE_IDLE):
				idle_list.append(idx)
		while current_active.size() < target_active and not idle_list.is_empty():
			var pick_i: int = _rng.randi_range(0, idle_list.size() - 1)
			var chosen: int = int(idle_list[pick_i])
			idle_list.remove_at(pick_i)
			(_clocks[chosen] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE)
			current_active.append(chosen)


func _step_boss_inspection(dt: float) -> void:
	if _inspection_state == int(C.INSP_NONE):
		# Don't start a fresh inspection in the final 4.5s
		if _time_remaining <= 4.5:
			return
		_inspection_timer -= dt
		if _inspection_timer <= 0.0:
			_inspection_state = int(C.INSP_WARN)
			_inspection_timer = float(C.INSPECTION_WARN_DURATION)
			_inspection_elapsed = 0.0
			_inspection_cycle += 1
			_apply_inspection_fx_local(int(C.INSP_WARN))
			if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				_rpc_event_fx.rpc("insp_warn", Vector3.ZERO, Vector3.ZERO, _inspection_cycle, 0, 0)
	elif _inspection_state == int(C.INSP_WARN):
		_inspection_timer -= dt
		_inspection_elapsed += dt
		if _inspection_timer <= 0.0:
			_inspection_state = int(C.INSP_FREEZE)
			_inspection_timer = float(C.INSPECTION_FREEZE_DURATION)
			_inspection_elapsed = 0.0
			_apply_inspection_fx_local(int(C.INSP_FREEZE))
			if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				_rpc_event_fx.rpc("insp_freeze", Vector3.ZERO, Vector3.ZERO, _inspection_cycle, 0, 0)
	elif _inspection_state == int(C.INSP_FREEZE):
		_inspection_timer -= dt
		_inspection_elapsed += dt
		if _inspection_timer <= 0.0:
			_inspection_state = int(C.INSP_NONE)
			_inspection_timer = float(C.INSPECTION_INTERVAL)
			_inspection_elapsed = 0.0
			_set_banner_local(_pick_loc("INSPECTION CLEAR! BACK TO WORK!", "查岗结束！继续摸鱼！", "查崗結束！繼續摸魚！"), Color(0.42, 0.98, 0.56), 1.3)
			if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				_rpc_event_fx.rpc("insp_clear", Vector3.ZERO, Vector3.ZERO, _inspection_cycle, 0, 0)


func _step_clocks(dt: float) -> void:
	var any_alert_finished: bool = false
	for ci in range(_clocks.size()):
		var cl: Dictionary = _clocks[ci] as Dictionary
		if int(cl["state"]) == int(C.CLOCK_STATE_ALERT):
			var at: float = maxf(0.0, float(cl["alert_timer"]) - dt)
			cl["alert_timer"] = at
			if at <= 0.0:
				cl["state"] = int(C.CLOCK_STATE_IDLE)
				any_alert_finished = true

	_clock_rotate_timer -= dt
	if _clock_rotate_timer <= 0.0:
		_rotate_active_clocks(true)
	elif any_alert_finished:
		_rotate_active_clocks(false)


func _step_actor_timers(dt: float) -> void:
	for raw_aid in _actor_order:
		var a: Dictionary = _actors[raw_aid] as Dictionary
		var st: int = int(a["state"])
		if float(a["punch_t"]) > 0.0:
			a["punch_t"] = maxf(0.0, float(a["punch_t"]) - dt)
			if float(a["punch_t"]) <= 0.0 and st == int(C.ACTOR_PUNCHING):
				a["state"] = int(C.ACTOR_NORMAL)
		if float(a["boing_t"]) > 0.0:
			a["boing_t"] = maxf(0.0, float(a["boing_t"]) - dt)
			if float(a["boing_t"]) <= 0.0 and st == int(C.ACTOR_BOING):
				a["state"] = int(C.ACTOR_NORMAL)
		if float(a["alarm_timer"]) > 0.0:
			a["alarm_timer"] = maxf(0.0, float(a["alarm_timer"]) - dt)
			if float(a["alarm_timer"]) <= 0.0 and st != int(C.ACTOR_KNOCKED_OUT):
				a["exposed_nid"] = 0
		if st == int(C.ACTOR_KNOCKED_OUT):
			a["knock_t"] = float(a["knock_t"]) + dt
			var kv: Vector3 = a["knock_vel"] as Vector3
			var pos: Vector3 = (a["pos"] as Vector3) + kv * dt
			kv.y -= 13.5 * dt
			if pos.y < 0.0:
				pos.y = 0.0
				kv.x *= 0.65
				kv.z *= 0.65
				kv.y = absf(kv.y) * 0.28
			a["pos"] = pos
			a["knock_vel"] = kv


func _step_players(dt: float) -> void:
	var hx: float = float(_layout["half_x"])
	var hz: float = float(_layout["half_z"])
	var obstacles: Array = _layout["obstacles"] as Array
	var waypoints: Array = _layout["waypoints"] as Array
	var team_active: bool = _is_team_mode_active()

	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if not bool(p["connected"]):
			continue

		if float(p["punch_cd"]) > 0.0:
			p["punch_cd"] = maxf(0.0, float(p["punch_cd"]) - dt)
		if float(p["you_timer"]) > 0.0:
			p["you_timer"] = maxf(0.0, float(p["you_timer"]) - dt)
		if float(p.get("grab_pause_timer", 0.0)) > 0.0:
			p["grab_pause_timer"] = maxf(0.0, float(p["grab_pause_timer"]) - dt)

		# Secret Possession Respawn Countdown (2.5s)
		if float(p["respawn_timer"]) > 0.0:
			p["respawn_timer"] = maxf(0.0, float(p["respawn_timer"]) - dt)
			if float(p["respawn_timer"]) <= 0.0:
				_complete_secret_possession_respawn(nid)
			continue

		var aid: int = int(p["actor_id"])
		if aid <= 0 or not _actors.has(aid):
			continue
		var a: Dictionary = _actors[aid] as Dictionary
		if int(a["state"]) == int(C.ACTOR_KNOCKED_OUT):
			continue

		# Read player or Bot input
		var move_dir := Vector2.ZERO
		var want_punch: bool = false
		if bool(p["is_ai"]) and _ai_ctrl != null:
			var ai_out: Dictionary = _ai_ctrl.compute_bot_input(nid, dt, _players, _actors, _clocks, waypoints, team_active, _overtime_active, _inspection_state, _inspection_elapsed, _inspection_cycle, C) as Dictionary
			move_dir = ai_out.get("dir", Vector2.ZERO) as Vector2
			want_punch = bool(ai_out.get("punch", false))
		elif _client_inputs.has(nid):
			var inp: Dictionary = _client_inputs[nid] as Dictionary
			move_dir = inp.get("dir", Vector2.ZERO) as Vector2
			want_punch = bool(inp.get("punch", false))
			inp["punch"] = false

		if float(p.get("grab_pause_timer", 0.0)) > 0.0:
			move_dir = Vector2.ZERO

		if move_dir.length_squared() > 1.0:
			move_dir = move_dir.normalized()

		# Locomotion at exact WALK_SPEED = 3.2 m/s (matches NPC dummies 1:1!)
		var old_pos: Vector3 = a["pos"] as Vector3
		var speed_scale: float = 0.35 if int(a["state"]) == int(C.ACTOR_PUNCHING) else 1.0
		var move_vec := Vector3(move_dir.x, 0.0, move_dir.y) * (float(C.WALK_SPEED) * speed_scale)
		var new_pos: Vector3 = C.resolve_actor_pos(old_pos + move_vec * dt, hx, hz, obstacles)
		var actual_vel: Vector3 = (new_pos - old_pos) / maxf(0.001, dt)
		var speed_len: float = Vector2(actual_vel.x, actual_vel.z).length()
		a["pos"] = new_pos
		a["vel"] = actual_vel
		a["moving"] = speed_len > 0.25
		if move_dir.length_squared() > 0.04:
			a["yaw"] = lerp_angle(float(a["yaw"]), atan2(move_dir.x, move_dir.y), clampf(dt * 12.0, 0.0, 1.0))
		else:
			a["nod"] = float(a["nod"]) + dt * 2.8

		# Boss Inspection violation check: moving after 0.28s grace exposes slacker with a red head siren!
		if _inspection_state == int(C.INSP_FREEZE) and _inspection_elapsed >= float(C.INSPECTION_GRACE_SEC):
			if (speed_len > float(C.INSPECTION_MOVE_SPEED_LIMIT) or want_punch) and int(p.get("insp_busted_cycle", -1)) != _inspection_cycle:
				p["insp_busted_cycle"] = _inspection_cycle
				a["alarm_timer"] = maxf(float(a["alarm_timer"]), float(C.INSPECTION_ALARM_DURATION))
				a["exposed_nid"] = nid
				if _ai_ctrl != null:
					_ai_ctrl.observe_punch_event(aid, false)
				_apply_inspection_bust_fx_local(new_pos, nid)
				if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
					_rpc_event_fx.rpc("insp_bust", new_pos, Vector3.ZERO, nid, 0, 0)

		# Punch action (Space)
		if want_punch and float(p["punch_cd"]) <= 0.0:
			_execute_punch(nid)

		# Auto Clock-In: stand still within 1.65m of a lit active punch clock for 1.2s!
		_step_player_clock_in(nid, a, speed_len, dt)


func _step_player_clock_in(nid: int, actor: Dictionary, speed_len: float, dt: float) -> void:
	var p: Dictionary = _players[nid] as Dictionary
	var apos: Vector3 = actor["pos"] as Vector3
	var in_clock_id: int = -1

	if speed_len <= float(C.CLOCK_STAND_SPEED_MAX) and int(actor["state"]) == int(C.ACTOR_NORMAL):
		var best_d: float = float(C.CLOCK_INTERACT_RADIUS)
		for ci in range(_clocks.size()):
			var cl: Dictionary = _clocks[ci] as Dictionary
			if int(cl["state"]) != int(C.CLOCK_STATE_ACTIVE):
				continue
			var d: float = apos.distance_to(cl["pos"] as Vector3)
			if d <= best_d:
				best_d = d
				in_clock_id = ci

	if in_clock_id >= 0:
		if int(p["clock_target_id"]) != in_clock_id:
			p["clock_target_id"] = in_clock_id
			p["clock_progress"] = 0.0
		p["clock_progress"] = float(p["clock_progress"]) + dt
		if float(p["clock_progress"]) >= 0.15:
			(_clocks[in_clock_id] as Dictionary)["busy"] = true
		if float(p["clock_progress"]) >= float(C.CLOCK_HOLD_DURATION):
			# Auto Clock-In Completed!
			p["clock_progress"] = 0.0
			p["clock_target_id"] = -1
			p["grab_pause_timer"] = float(C.CLOCK_GRAB_PAUSE)
			var reward: int = int(C.clock_payout(_overtime_active))
			p["total_gold"] = int(p["total_gold"]) + reward
			p["clock_ins"] = int(p["clock_ins"]) + 1

			var cl: Dictionary = _clocks[in_clock_id] as Dictionary
			cl["state"] = int(C.CLOCK_STATE_ALERT)
			cl["alert_timer"] = float(C.CLOCK_ALERT_DURATION)
			cl["busy"] = false
			var cpos: Vector3 = cl["pos"] as Vector3

			# Ensure another clock lights up so action stays constant
			_rotate_active_clocks(false)

			if _ai_ctrl != null:
				_ai_ctrl.observe_clock_alert(cpos, _actors)

			_apply_clock_alert_fx_local(in_clock_id, cpos, reward)
			if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
				_rpc_event_fx.rpc("clock_in", cpos, Vector3.ZERO, in_clock_id, reward, 0)
	else:
		p["clock_progress"] = 0.0
		p["clock_target_id"] = -1


func _execute_punch(attacker_nid: int) -> void:
	var patt: Dictionary = _players[attacker_nid] as Dictionary
	var att_aid: int = int(patt["actor_id"])
	if att_aid <= 0 or not _actors.has(att_aid):
		return
	var att_actor: Dictionary = _actors[att_aid] as Dictionary
	patt["punch_cd"] = float(C.PUNCH_COOLDOWN)
	patt["clock_progress"] = 0.0
	att_actor["state"] = int(C.ACTOR_PUNCHING)
	att_actor["punch_t"] = float(C.PUNCH_ANIM_DURATION)

	var att_pos: Vector3 = att_actor["pos"] as Vector3
	var att_yaw: float = float(att_actor["yaw"])
	var att_team: int = int(patt["team_id"])
	var team_active: bool = _is_team_mode_active()

	# Priority 1: Closest enemy real player in 1.65m / 100-deg cone (checked from pre-lunge origin so point-blank never whiffs!)
	var best_enemy_aid: int = 0
	var best_enemy_dist: float = 999.0
	var best_npc_aid: int = 0
	var best_npc_dist: float = 999.0

	for raw_aid in _actor_order:
		var aid: int = int(raw_aid)
		if aid == att_aid:
			continue
		var a: Dictionary = _actors[aid] as Dictionary
		if int(a["state"]) == int(C.ACTOR_KNOCKED_OUT):
			continue
		var tpos: Vector3 = a["pos"] as Vector3
		if not bool(C.is_in_punch_cone(att_pos, att_yaw, tpos)):
			continue
		var d: float = att_pos.distance_to(tpos)
		var owner_nid: int = int(a["owner_nid"])
		if owner_nid > 0 and _players.has(owner_nid):
			var vic_team: int = int((_players[owner_nid] as Dictionary)["team_id"])
			if team_active and att_team > 0 and vic_team == att_team:
				# Friendly fire immunity!
				continue
			if d < best_enemy_dist:
				best_enemy_dist = d
				best_enemy_aid = aid
		elif owner_nid == 0:
			if d < best_npc_dist:
				best_npc_dist = d
				best_npc_aid = aid

	# Apply crisp forward lunge impulse AFTER hit check (keeps point-blank hits 100% reliable!)
	var lunge_dir := Vector3(sin(att_yaw), 0.0, cos(att_yaw))
	var hx: float = float(_layout["half_x"])
	var hz: float = float(_layout["half_z"])
	att_actor["pos"] = C.resolve_actor_pos(att_pos + lunge_dir * float(C.PUNCH_LUNGE_DIST), hx, hz, _layout["obstacles"] as Array)

	if best_enemy_aid > 0:
		# HIT REAL IMPOSTOR!
		var vic_actor: Dictionary = _actors[best_enemy_aid] as Dictionary
		var vic_nid: int = int(vic_actor["owner_nid"])
		var pvic: Dictionary = _players[vic_nid] as Dictionary
		var reward: int = int(C.catch_payout(_overtime_active))
		patt["total_gold"] = int(patt["total_gold"]) + reward
		patt["catches"] = int(patt["catches"]) + 1

		var knock_dir := Vector3(
			(vic_actor["pos"] as Vector3).x - att_pos.x,
			0.0,
			(vic_actor["pos"] as Vector3).z - att_pos.z
		)
		if knock_dir.length_squared() < 0.01:
			knock_dir = Vector3(sin(att_yaw), 0.0, cos(att_yaw))
		else:
			knock_dir = knock_dir.normalized()

		vic_actor["state"] = int(C.ACTOR_KNOCKED_OUT)
		vic_actor["exposed_nid"] = vic_nid
		vic_actor["alarm_timer"] = 0.0
		vic_actor["knock_vel"] = knock_dir * 6.4 + Vector3(0.0, 5.8, 0.0)
		vic_actor["knock_t"] = 0.0
		vic_actor["moving"] = false

		pvic["alive"] = false
		pvic["respawn_timer"] = float(C.RESPAWN_DURATION)
		pvic["ko_pos"] = vic_actor["pos"] as Vector3
		pvic["clock_progress"] = 0.0

		if _ai_ctrl != null:
			_ai_ctrl.observe_punch_event(att_aid, true)

		_apply_catch_fx_local(vic_actor["pos"] as Vector3, knock_dir, vic_nid, reward)
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_rpc_event_fx.rpc("catch", vic_actor["pos"] as Vector3, knock_dir, vic_nid, reward, attacker_nid)
		_broadcast_all_private_identities()
		return

	if best_npc_aid > 0:
		# HIT INNOCENT NPC DUMMY! Springs pop + 3.0s rotating red head siren + real hat exposed!
		var npc_actor: Dictionary = _actors[best_npc_aid] as Dictionary
		npc_actor["state"] = int(C.ACTOR_BOING)
		npc_actor["boing_t"] = float(C.BOING_DURATION)
		att_actor["alarm_timer"] = float(C.ALARM_DURATION)
		att_actor["exposed_nid"] = attacker_nid
		patt["wrong_punches"] = int(patt["wrong_punches"]) + 1

		if _ai_ctrl != null:
			_ai_ctrl.observe_punch_event(att_aid, false)

		_apply_wrong_dummy_fx_local(npc_actor["pos"] as Vector3, att_pos, attacker_nid)
		if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			_rpc_event_fx.rpc("wrong_dummy", npc_actor["pos"] as Vector3, att_pos, attacker_nid, 0, 0)
		return

	# Empty air whiff
	var fwd := Vector3(sin(att_yaw), 0.0, cos(att_yaw))
	_apply_whiff_fx_local(att_pos, fwd)
	if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_event_fx.rpc("whiff", att_pos, fwd, attacker_nid, 0, 0)


func _complete_secret_possession_respawn(vic_nid: int) -> void:
	## 2.5s after KO: secretly hijack a living NPC dummy farthest from the KO site!
	## Zero teleport or disguise flicker on the hijacked dummy; recycle old knocked-out actor
	## as a fresh replacement NPC entering from a side door to keep dummy count constant!
	if not _players.has(vic_nid):
		return
	var p: Dictionary = _players[vic_nid] as Dictionary
	if not bool(p["connected"]):
		return

	var old_aid: int = int(p["actor_id"])
	var ko_pos: Vector3 = p.get("ko_pos", Vector3.ZERO) as Vector3
	var best_npc_aid: int = 0
	var best_dist: float = -1.0

	for raw_aid in _actor_order:
		var aid: int = int(raw_aid)
		if aid == old_aid:
			continue
		var a: Dictionary = _actors[aid] as Dictionary
		if int(a["owner_nid"]) != 0:
			continue
		if int(a["state"]) != int(C.ACTOR_NORMAL) or float(a["alarm_timer"]) > 0.0:
			continue
		var d: float = (a["pos"] as Vector3).distance_to(ko_pos)
		if d > best_dist:
			best_dist = d
			best_npc_aid = aid

	if best_npc_aid > 0:
		# Secretly hijack this existing living NPC dummy in-place!
		var target_a: Dictionary = _actors[best_npc_aid] as Dictionary
		target_a["owner_nid"] = vic_nid
		target_a["exposed_nid"] = 0
		target_a["alarm_timer"] = 0.0
		p["actor_id"] = best_npc_aid
		p["alive"] = true
		p["you_timer"] = float(C.RESPAWN_YOU_DURATION)
		p["clock_progress"] = 0.0

		# Recycle old KO actor as a brand-new replacement NPC walking in from a side door!
		if old_aid > 0 and _actors.has(old_aid):
			var old_a: Dictionary = _actors[old_aid] as Dictionary
			var entries: Array = _layout["door_entries"] as Array
			var entry_pos: Vector3 = (entries[_rng.randi_range(0, entries.size() - 1)] as Vector3) if not entries.is_empty() else Vector3.ZERO
			old_a["owner_nid"] = 0
			old_a["exposed_nid"] = 0
			old_a["state"] = int(C.ACTOR_NORMAL)
			old_a["alarm_timer"] = 0.0
			old_a["boing_t"] = 0.0
			old_a["knock_t"] = 0.0
			old_a["knock_vel"] = Vector3.ZERO
			old_a["pos"] = entry_pos
			old_a["vel"] = Vector3.ZERO
			old_a["yaw"] = atan2(-entry_pos.x, -entry_pos.z)
			old_a["npc_brain"] = _ai_ctrl.init_npc_brain(old_aid, _layout["waypoints"] as Array, _rng) if _ai_ctrl != null else {}
	elif old_aid > 0 and _actors.has(old_aid):
		# Fallback if somehow zero NPCs available
		var old_a2: Dictionary = _actors[old_aid] as Dictionary
		old_a2["state"] = int(C.ACTOR_NORMAL)
		old_a2["exposed_nid"] = 0
		old_a2["pos"] = Vector3.ZERO
		p["alive"] = true
		p["you_timer"] = float(C.RESPAWN_YOU_DURATION)

	_send_private_identity(vic_nid, float(C.RESPAWN_YOU_DURATION))
	# Also refresh teammates so their local secret triangle moves immediately to vic_nid's new dummy!
	var vic_team: int = int(p["team_id"])
	if _is_team_mode_active() and vic_team > 0:
		for raw_oid in _player_order:
			var oid: int = int(raw_oid)
			if oid != vic_nid and int((_players[oid] as Dictionary)["team_id"]) == vic_team:
				_send_private_identity(oid)


func _step_npc_dummies(dt: float) -> void:
	if _ai_ctrl == null:
		return
	var hx: float = float(_layout["half_x"])
	var hz: float = float(_layout["half_z"])
	var obstacles: Array = _layout["obstacles"] as Array
	var waypoints: Array = _layout["waypoints"] as Array

	for raw_aid in _actor_order:
		var a: Dictionary = _actors[raw_aid] as Dictionary
		if int(a["owner_nid"]) != 0:
			continue
		if int(a["state"]) != int(C.ACTOR_NORMAL):
			a["moving"] = false
			continue
		_ai_ctrl.step_npc_dummy(a, dt, waypoints, hx, hz, obstacles, _inspection_state, C, _rng)


func _apply_actor_separation(dt: float) -> void:
	var min_sep: float = float(C.SEPARATION_RADIUS)
	var min_sep_sq: float = min_sep * min_sep
	var hx: float = float(_layout["half_x"])
	var hz: float = float(_layout["half_z"])
	var obstacles: Array = _layout["obstacles"] as Array
	var n: int = _actor_order.size()

	for i in range(n):
		var a1: Dictionary = _actors[_actor_order[i]] as Dictionary
		if int(a1["state"]) == int(C.ACTOR_KNOCKED_OUT):
			continue
		var p1: Vector3 = a1["pos"] as Vector3
		for j in range(i + 1, n):
			var a2: Dictionary = _actors[_actor_order[j]] as Dictionary
			if int(a2["state"]) == int(C.ACTOR_KNOCKED_OUT):
				continue
			var p2: Vector3 = a2["pos"] as Vector3
			var dx: float = p2.x - p1.x
			var dz: float = p2.z - p1.z
			var d_sq: float = dx * dx + dz * dz
			if d_sq < min_sep_sq:
				var nx: float = 1.0
				var nz: float = 0.0
				var d: float = sqrt(d_sq)
				if d > 0.001:
					nx = dx / d
					nz = dz / d
				var push: float = (min_sep - d) * minf(0.45, dt * 6.0)
				p1.x -= nx * push
				p1.z -= nz * push
				p2.x += nx * push
				p2.z += nz * push
				a1["pos"] = C.resolve_actor_pos(p1, hx, hz, obstacles)
				a2["pos"] = C.resolve_actor_pos(p2, hx, hz, obstacles)
				p1 = a1["pos"] as Vector3


## ============================================================================
## Match End & Fun Titles
## ============================================================================

func _build_awards_text() -> String:
	var best_actor_name: String = ""
	var best_actor_score: int = -1
	var worst_dummy_name: String = ""
	var worst_dummy_hits: int = 0
	var best_clock_name: String = ""
	var best_clock_cnt: int = 0

	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		var gold: int = int(p["total_gold"])
		var wp: int = int(p["wrong_punches"])
		var ci: int = int(p["clock_ins"])
		if gold > best_actor_score:
			best_actor_score = gold
			best_actor_name = str(p["nickname"])
		if wp > worst_dummy_hits:
			worst_dummy_hits = wp
			worst_dummy_name = str(p["nickname"])
		if ci > best_clock_cnt:
			best_clock_cnt = ci
			best_clock_name = str(p["nickname"])

	var parts: Array[String] = []
	if not best_actor_name.is_empty():
		parts.append(_pick_loc("MASTER ACTOR: %s ($%d)" % [best_actor_name, best_actor_score], "最强影帝: %s ($%d)" % [best_actor_name, best_actor_score], "最強影帝: %s ($%d)" % [best_actor_name, best_actor_score]))
	if best_clock_cnt > 0:
		parts.append(_pick_loc("CLOCK-IN KING: %s (%d×)" % [best_clock_name, best_clock_cnt], "摸鱼之王: %s (%d 次打卡)" % [best_clock_name, best_clock_cnt], "摸魚之王: %s (%d 次打卡)" % [best_clock_name, best_clock_cnt]))
	if worst_dummy_hits > 0:
		parts.append(_pick_loc("DUMMY SLAYER: %s (%d×)" % [worst_dummy_name, worst_dummy_hits], "假人杀手: %s (错揍 %d 次)" % [worst_dummy_name, worst_dummy_hits], "假人殺手: %s (錯揍 %d 次)" % [worst_dummy_name, worst_dummy_hits]))
	return "   ·   ".join(parts)


func _finish_match() -> void:
	if _phase == PH_ENDED:
		return
	_phase = PH_ENDED

	# Reveal EVERY real player's hat, glasses, colorful suit, and nameplate at match end!
	var end_reveals: Dictionary = {}
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		var aid: int = int(p["actor_id"])
		if aid > 0 and _actors.has(aid):
			var a: Dictionary = _actors[aid] as Dictionary
			a["exposed_nid"] = nid
			a["alarm_timer"] = 0.0
			end_reveals[aid] = nid

	var team_active: bool = _is_team_mode_active()
	var alive_ids: Array = []
	for raw_nid in _player_order:
		var p: Dictionary = _players[raw_nid] as Dictionary
		if bool(p["connected"]):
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
			"catches": int(p["catches"]),
			"clock_ins": int(p["clock_ins"]),
			"wrong_punches": int(p["wrong_punches"]),
			"connected": bool(p["connected"]),
			"is_local": (not bool(p["is_ai"])) and (int(p["network_id"]) == _local_net_id),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["connected"]) != bool(b["connected"]):
			return bool(a["connected"])
		if int(a["gold"]) != int(b["gold"]):
			return int(a["gold"]) > int(b["gold"])
		if int(a["catches"]) != int(b["catches"]):
			return int(a["catches"]) > int(b["catches"])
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
		for raw_e in entries:
			var e: Dictionary = raw_e as Dictionary
			var tid: int = int(e["team_id"])
			if tid <= 0:
				continue
			team_gold[tid] = int(team_gold.get(tid, 0)) + int(e["gold"])
		var ranked_teams: Array = []
		for raw_tid in team_gold.keys():
			var tid: int = int(raw_tid)
			ranked_teams.append({"tid": tid, "gold": int(team_gold[tid])})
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
	var title: String = _pick_loc("SHIFT OVER! IMPOSTORS UNMASKED!", "下班揭面！真老六全员现形！", "下班揭面！真老六全員現形！")
	if team_active and winner_tid > 0 and _team != null:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)

	_set_banner_local(title, Color(1.0, 0.86, 0.28), float(C.ENDED_DURATION) + 2.0)
	if _hud != null and not _is_self_test and _standalone_mode:
		_hud.show_summary(title, _summary_rows, _summary_awards, true)

	if not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_rpc_public_snapshot.rpc(_build_public_snapshot())
		_rpc_round_end.rpc(_final_scores, _summary_rows, _summary_awards, winner_tid, end_reveals)

	round_finished.emit(_final_scores)


## ============================================================================
## Strict Anti-Cheat Snapshots & Directed Private Identity RPCs
## ============================================================================

func _build_public_snapshot() -> Dictionary:
	## STRICT ANTI-CHEAT CONTRACT:
	## - NEVER includes owner_nid, is_npc, is_human, or player->actor_id mapping!
	## - ONLY includes revealed_nid on an actor if that actor is currently KO'd,
	##   flashing the 3.0s wrong-dummy head siren, or the match is in PH_ENDED!
	var actors_pub: Dictionary = {}
	for raw_aid in _actor_order:
		var aid: int = int(raw_aid)
		var a: Dictionary = _actors[aid] as Dictionary
		var st: int = int(a["state"])
		var alarm_t: float = float(a["alarm_timer"])
		var rec: Dictionary = {
			"pos": a["pos"] as Vector3,
			"yaw": float(a["yaw"]),
			"moving": bool(a["moving"]),
			"state": st,
			"punch_t": float(a["punch_t"]),
			"alarm_t": alarm_t,
			"boing_t": float(a["boing_t"]),
			"nod": float(a["nod"]),
			"knock_t": float(a["knock_t"]),
		}
		var is_exposed: bool = (st == int(C.ACTOR_KNOCKED_OUT)) or (alarm_t > 0.0) or (_phase == PH_ENDED)
		if is_exposed and int(a["exposed_nid"]) > 0:
			rec["revealed_nid"] = int(a["exposed_nid"])
		actors_pub[aid] = rec

	var clocks_pub: Array = []
	for raw_c in _clocks:
		var cl: Dictionary = raw_c as Dictionary
		clocks_pub.append({
			"id": int(cl["id"]),
			"state": int(cl["state"]),
			"alert_timer": float(cl["alert_timer"]),
			"busy": bool(cl.get("busy", false)),
		})

	var score_pub: Dictionary = {}
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		score_pub[nid] = {
			"total_gold": int(p["total_gold"]),
			"catches": int(p["catches"]),
			"clock_ins": int(p["clock_ins"]),
			"wrong_punches": int(p["wrong_punches"]),
			"alive": bool(p["alive"]),
			"connected": bool(p["connected"]),
		}

	return {
		"phase": _phase,
		"prep_timer": _prep_timer,
		"time_remaining": _time_remaining,
		"overtime": _overtime_active,
		"inspection_state": _inspection_state,
		"clocks": clocks_pub,
		"actors": actors_pub,
		"scoreboard": score_pub,
	}


func _collect_teammate_actor_ids(for_nid: int) -> Array:
	var out: Array = []
	if not _is_team_mode_active() or not _players.has(for_nid):
		return out
	var my_tid: int = int((_players[for_nid] as Dictionary)["team_id"])
	if my_tid <= 0:
		return out
	for raw_oid in _player_order:
		var oid: int = int(raw_oid)
		if oid == for_nid:
			continue
		var op: Dictionary = _players[oid] as Dictionary
		if bool(op["connected"]) and bool(op["alive"]) and int(op["team_id"]) == my_tid:
			var o_aid: int = int(op["actor_id"])
			if o_aid > 0:
				out.append(o_aid)
	return out


func _send_private_identity(nid: int, force_you_timer: float = -1.0) -> void:
	if not _is_server_sim or not _players.has(nid):
		return
	var p: Dictionary = _players[nid] as Dictionary
	var aid: int = int(p["actor_id"])
	var you_t: float = force_you_timer if force_you_timer >= 0.0 else float(p["you_timer"])
	var p_cd: float = float(p["punch_cd"])
	var c_prog: float = float(p["clock_progress"])
	var resp_rem: float = float(p["respawn_timer"])
	var tm_aids: Array = _collect_teammate_actor_ids(nid)

	_last_sent_private_identities.append({
		"to": nid,
		"actor_id": aid,
		"you_timer": you_t,
		"teammate_actor_ids": tm_aids.duplicate(),
	})
	if _last_sent_private_identities.size() > 64:
		_last_sent_private_identities.remove_at(0)

	if nid == _local_net_id:
		var swapped_host: bool = (_local_actor_id > 0 and aid > 0 and aid != _local_actor_id)
		_local_actor_id = aid
		if force_you_timer >= 0.0:
			_local_you_timer = force_you_timer
		_local_punch_cd = p_cd
		_local_clock_prog = c_prog
		_local_respawn_rem = resp_rem
		_local_teammate_actor_ids = tm_aids
		if swapped_host:
			_set_banner_local(_pick_loc("HIJACKED NEW DUMMY! BLEND BACK IN!", "已秘密附身新假人！立刻混回人群复仇！", "已秘密附身新假人！立刻混回人群復仇！"), Color(0.36, 0.96, 0.56), 2.0)
	elif not _standalone_mode and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		if multiplayer.get_peers().has(nid):
			_rpc_private_identity.rpc_id(nid, aid, you_t, p_cd, c_prog, resp_rem, tm_aids)


func _broadcast_all_private_identities(force_you_timer: float = -1.0) -> void:
	for raw_nid in _player_order:
		var nid: int = int(raw_nid)
		var p: Dictionary = _players[nid] as Dictionary
		if bool(p["connected"]) and (not bool(p["is_ai"]) or nid == _local_net_id or _is_self_test):
			_send_private_identity(nid, force_you_timer)


@rpc("authority", "call_remote", "reliable")
func _rpc_private_identity(my_aid: int, you_timer: float, punch_cd: float, clock_prog: float, respawn_rem: float, tm_aids: Array) -> void:
	if _is_server_sim:
		return
	var swapped: bool = (_local_actor_id > 0 and my_aid > 0 and my_aid != _local_actor_id)
	_local_actor_id = my_aid
	if you_timer > _local_you_timer or swapped:
		_local_you_timer = you_timer
	_local_punch_cd = punch_cd
	_local_clock_prog = clock_prog
	_local_respawn_rem = respawn_rem
	_local_teammate_actor_ids = tm_aids.duplicate()
	if swapped:
		_set_banner_local(_pick_loc("HIJACKED NEW DUMMY! BLEND BACK IN!", "已秘密附身新假人！立刻混回人群复仇！", "已秘密附身新假人！立刻混回人群復仇！"), Color(0.36, 0.96, 0.56), 2.0)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_public_snapshot(snap: Dictionary) -> void:
	if _is_server_sim:
		return
	var inc_phase: int = int(snap.get("phase", _phase))
	if (_client_round_end_locked or _phase == PH_ENDED) and inc_phase != PH_ENDED:
		return
	_phase = inc_phase
	_prep_timer = float(snap.get("prep_timer", _prep_timer))
	_time_remaining = float(snap.get("time_remaining", _time_remaining))
	_overtime_active = bool(snap.get("overtime", _overtime_active))
	_inspection_state = int(snap.get("inspection_state", _inspection_state))

	var cl_arr = snap.get("clocks", [])
	if cl_arr is Array:
		for raw_c in (cl_arr as Array):
			if not (raw_c is Dictionary):
				continue
			var cd: Dictionary = raw_c as Dictionary
			var cid: int = int(cd.get("id", -1))
			if cid >= 0 and cid < _clocks.size():
				(_clocks[cid] as Dictionary)["state"] = int(cd.get("state", 0))
				(_clocks[cid] as Dictionary)["alert_timer"] = float(cd.get("alert_timer", 0.0))
				(_clocks[cid] as Dictionary)["busy"] = bool(cd.get("busy", false))

	var act_map = snap.get("actors", {})
	if act_map is Dictionary:
		for raw_aid in (act_map as Dictionary).keys():
			var aid: int = int(raw_aid)
			if not _actors.has(aid):
				continue
			var src: Dictionary = (act_map as Dictionary)[raw_aid] as Dictionary
			var dst: Dictionary = _actors[aid] as Dictionary
			var incoming_pos: Vector3 = src.get("pos", dst["pos"]) as Vector3
			var incoming_yaw: float = float(src.get("yaw", dst["yaw"]))
			dst["net_pos"] = incoming_pos
			dst["net_yaw"] = incoming_yaw
			if (dst["pos"] as Vector3).distance_squared_to(incoming_pos) > 6.25:
				dst["pos"] = incoming_pos
				dst["yaw"] = incoming_yaw
			dst["moving"] = bool(src.get("moving", false))
			dst["state"] = int(src.get("state", 0))
			dst["punch_t"] = float(src.get("punch_t", 0.0))
			dst["alarm_timer"] = float(src.get("alarm_t", 0.0))
			dst["boing_t"] = float(src.get("boing_t", 0.0))
			dst["nod"] = float(src.get("nod", 0.0))
			dst["knock_t"] = float(src.get("knock_t", 0.0))
			dst["exposed_nid"] = int(src.get("revealed_nid", 0))

	var sb_map = snap.get("scoreboard", {})
	if sb_map is Dictionary:
		for raw_nid in (sb_map as Dictionary).keys():
			var nid: int = int(raw_nid)
			if not _players.has(nid):
				continue
			var s_src: Dictionary = (sb_map as Dictionary)[raw_nid] as Dictionary
			var p_dst: Dictionary = _players[nid] as Dictionary
			p_dst["total_gold"] = int(s_src.get("total_gold", 0))
			p_dst["catches"] = int(s_src.get("catches", 0))
			p_dst["clock_ins"] = int(s_src.get("clock_ins", 0))
			p_dst["wrong_punches"] = int(s_src.get("wrong_punches", 0))
			p_dst["alive"] = bool(s_src.get("alive", true))
			p_dst["connected"] = bool(s_src.get("connected", true))


@rpc("authority", "call_remote", "reliable")
func _rpc_event_fx(kind: String, pos_a: Vector3, pos_b: Vector3, arg_a: int, arg_b: int, _arg_c: int) -> void:
	if _is_server_sim:
		return
	if kind == "clock_in":
		_apply_clock_alert_fx_local(arg_a, pos_a, arg_b)
	elif kind == "catch":
		_apply_catch_fx_local(pos_a, pos_b, arg_a, arg_b)
	elif kind == "wrong_dummy":
		_apply_wrong_dummy_fx_local(pos_a, pos_b, arg_a)
	elif kind == "whiff":
		_apply_whiff_fx_local(pos_a, pos_b)
	elif kind == "overtime":
		_overtime_active = true
		_set_banner_local(_pick_loc("POWER OUTAGE! 2× OVERTIME! (+$90 / +$160)", "停电加班！双倍收益 2×！(+$90 / +$160)", "停電加班！雙倍收益 2×！(+$90 / +$160)"), Color(1.0, 0.58, 0.18), 3.2)
		_play_sfx(_sfx_alarm)
	elif kind == "insp_warn":
		_apply_inspection_fx_local(int(C.INSP_WARN))
	elif kind == "insp_freeze":
		_apply_inspection_fx_local(int(C.INSP_FREEZE))
	elif kind == "insp_clear":
		_inspection_state = int(C.INSP_NONE)
		_set_banner_local(_pick_loc("INSPECTION CLEAR! BACK TO WORK!", "查岗结束！继续摸鱼！", "查崗結束！繼續摸魚！"), Color(0.42, 0.98, 0.56), 1.3)
	elif kind == "insp_bust":
		_apply_inspection_bust_fx_local(pos_a, arg_a)


@rpc("authority", "call_remote", "reliable")
func _rpc_round_end(scores: Dictionary, rows: Array, awards_text: String, winner_tid: int, end_reveals: Dictionary = {}) -> void:
	if _is_server_sim:
		return
	_client_round_end_locked = true
	_phase = PH_ENDED
	_final_scores = scores.duplicate()
	_summary_rows = rows.duplicate(true)
	_summary_awards = awards_text
	for raw_aid in end_reveals.keys():
		var aid: int = int(raw_aid)
		if _actors.has(aid):
			(_actors[aid] as Dictionary)["exposed_nid"] = int(end_reveals[raw_aid])
			(_actors[aid] as Dictionary)["alarm_timer"] = 0.0
	var title: String = _pick_loc("SHIFT OVER! IMPOSTORS UNMASKED!", "下班揭面！真老六全员现形！", "下班揭面！真老六全員現形！")
	if _team != null and _team.is_active() and winner_tid > 0:
		title = _team.team_win_banner(winner_tid)
	elif not _summary_rows.is_empty():
		var wname: String = str((_summary_rows[0] as Dictionary)["nickname"])
		title = _pick_loc("%s WINS!" % wname, "%s 获胜!" % wname, "%s 獲勝!" % wname)
	_set_banner_local(title, Color(1.0, 0.86, 0.28), float(C.ENDED_DURATION) + 2.0)


func _set_banner_local(txt: String, col: Color, dur: float) -> void:
	_banner_text = txt
	_banner_color = col
	_banner_timer = dur
	if _hud != null and not _is_self_test:
		_hud.set_banner(txt, col, not txt.is_empty())


func _apply_clock_alert_fx_local(clock_id: int, clock_pos: Vector3, reward: int) -> void:
	var clabel: String = str((_clocks[clock_id] as Dictionary).get("label", "A")) if (clock_id >= 0 and clock_id < _clocks.size()) else "A"
	_set_banner_local(
		_pick_loc("CLOCK %s TRIPPED! +$%d — WHO'S NEAR IT?!" % [clabel, reward], "打卡机 %s 响铃暴露！+$%d — 谁在旁边?!" % [clabel, reward], "打卡機 %s 響鈴暴露！+$%d — 誰在旁邊?!" % [clabel, reward]),
		Color(1.0, 0.42, 0.26),
		2.2
	)
	if not _is_self_test:
		if _fx_pool != null:
			_fx_pool.trigger_clock_alert_wave(clock_pos, float(C.CLOCK_ALERT_DURATION))
			_fx_pool.trigger_popup(clock_pos + Vector3(0.0, 0.55, 0.0), "+$%d!" % reward, Color(1.0, 0.90, 0.28), 1.45)
		_cam_shake = maxf(_cam_shake, 0.28)
		_play_sfx(_sfx_ding)


func _apply_catch_fx_local(vic_pos: Vector3, knock_dir: Vector3, vic_nid: int, reward: int) -> void:
	var vname: String = str((_players[vic_nid] as Dictionary).get("nickname", "???")) if _players.has(vic_nid) else "???"
	var vcol: Color = ((_players[vic_nid] as Dictionary).get("accent_color", Color.ORANGE) as Color) if _players.has(vic_nid) else Color.ORANGE
	_set_banner_local(
		_pick_loc("CAUGHT IMPOSTOR: %s! +$%d!" % [vname, reward], "抓到真老六：%s！+$%d！" % [vname, reward], "抓到真老六：%s！+$%d！" % [vname, reward]),
		Color(1.0, 0.88, 0.28),
		2.4
	)
	if not _is_self_test:
		if _fx_pool != null:
			_fx_pool.trigger_punch_hit_real(vic_pos, knock_dir, vcol)
			_fx_pool.trigger_popup(vic_pos, "+$%d KO!" % reward, Color(1.0, 0.88, 0.26), 1.45)
		_hitstop_timer = float(C.PUNCH_HITSTOP)
		_cam_shake = 0.82
		_play_sfx(_sfx_shove)
		_play_sfx(_sfx_scream)


func _apply_wrong_dummy_fx_local(dummy_pos: Vector3, attacker_pos: Vector3, _attacker_nid: int) -> void:
	_set_banner_local(
		_pick_loc("PUNCHED A DUMMY! SIREN EXPOSED!", "抓错假人！头顶红灯暴露身份！", "抓錯假人！頭頂紅燈暴露身分！"),
		Color(1.0, 0.24, 0.20),
		2.4
	)
	if not _is_self_test:
		if _fx_pool != null:
			_fx_pool.trigger_wrong_dummy_springs(dummy_pos, attacker_pos)
			_fx_pool.trigger_popup(dummy_pos, _pick_loc("DUMMY! BOING!", "假人! 弹飞!", "假人! 彈飛!"), Color(1.0, 0.42, 0.34), 1.25)
		_cam_shake = 0.45
		_play_sfx(_sfx_horn)


func _apply_inspection_fx_local(state: int) -> void:
	if state == int(C.INSP_WARN):
		_set_banner_local(
			_pick_loc("⚠ BOSS INSPECTION! FREEZE IN 1.4s!", "⚠ 厂长查岗！快停下立正！", "⚠ 廠長查崗！快停下立正！"),
			Color(1.0, 0.72, 0.18),
			1.55
		)
		_play_sfx(_sfx_alarm, 1.15)
	elif state == int(C.INSP_FREEZE):
		_set_banner_local(
			_pick_loc("🛑 BOSS INSPECTION — DON'T MOVE!", "🛑 厂长查岗中 — 别动！", "🛑 廠長查崗中 — 別動！"),
			Color(1.0, 0.28, 0.22),
			float(C.INSPECTION_FREEZE_DURATION) + 0.15
		)
		_play_sfx(_sfx_ding, 1.38)


func _apply_inspection_bust_fx_local(pos: Vector3, busted_nid: int) -> void:
	var bname: String = str((_players[busted_nid] as Dictionary).get("nickname", "???")) if _players.has(busted_nid) else "???"
	_set_banner_local(
		_pick_loc("CAUGHT MOVING DURING INSPECTION: %s!" % bname, "查岗乱动暴露：%s！快揍他！" % bname, "查崗亂動暴露：%s！快揍他！" % bname),
		Color(1.0, 0.30, 0.20),
		2.2
	)
	if not _is_self_test:
		if _fx_pool != null:
			_fx_pool.trigger_popup(pos, _pick_loc("CAUGHT MOVING!", "查岗乱动!", "查崗亂動!"), Color(1.0, 0.28, 0.20), 1.35)
		_play_sfx(_sfx_horn, 1.12)


func _apply_whiff_fx_local(att_pos: Vector3, fwd: Vector3) -> void:
	if not _is_self_test:
		if _fx_pool != null:
			_fx_pool.trigger_whiff_puff(att_pos, fwd)
		_play_sfx(_sfx_shove, 1.32)


## ============================================================================
## 3D Visual Animation, Zero-Alloc Cosmetic Swapping & HUD Sync
## ============================================================================

func _sync_actor_cosmetics(rig: Dictionary, want_nid: int, reveal_suit: bool) -> void:
	var cur_nid: int = int(rig.get("attached_cosmetic_nid", 0))
	var suit_mat := rig.get("suit_mat", null) as StandardMaterial3D
	var name_lbl := rig.get("name_label", null) as Label3D

	if want_nid != cur_nid:
		# Park previous cosmetics back cleanly
		if cur_nid > 0 and _player_cosmetics.has(cur_nid):
			var prev_c: Dictionary = _player_cosmetics[cur_nid] as Dictionary
			var ph := prev_c.get("hat_node", null) as Node3D
			var pg := prev_c.get("glasses_node", null) as Node3D
			if ph != null and is_instance_valid(ph) and _cosmetics_park != null:
				ph.visible = false
				ph.reparent(_cosmetics_park, false)
			if pg != null and is_instance_valid(pg) and _cosmetics_park != null:
				pg.visible = false
				pg.reparent(_cosmetics_park, false)
		rig["attached_cosmetic_nid"] = want_nid
		if want_nid > 0 and _player_cosmetics.has(want_nid):
			var new_c: Dictionary = _player_cosmetics[want_nid] as Dictionary
			var nh := new_c.get("hat_node", null) as Node3D
			var ng := new_c.get("glasses_node", null) as Node3D
			var hat_att := rig.get("hat_attach", null) as Node3D
			var head_att := rig.get("head_attach", null) as Node3D
			if nh != null and is_instance_valid(nh) and hat_att != null:
				nh.reparent(hat_att, false)
				nh.visible = true
			if ng != null and is_instance_valid(ng) and head_att != null:
				ng.reparent(head_att, false)
				ng.visible = true

	if suit_mat != null:
		if want_nid > 0 and reveal_suit and _players.has(want_nid):
			var col: Color = ((_players[want_nid] as Dictionary)["accent_color"] as Color).lightened(0.18)
			if suit_mat.albedo_color != col:
				suit_mat.albedo_color = col
		else:
			var gcol: Color = C.DISGUISE_GRAY as Color
			if suit_mat.albedo_color != gcol:
				suit_mat.albedo_color = gcol

	if name_lbl != null and is_instance_valid(name_lbl):
		var show_name: bool = (want_nid > 0 and reveal_suit and _players.has(want_nid))
		name_lbl.visible = show_name
		if show_name:
			var p: Dictionary = _players[want_nid] as Dictionary
			var ttag: String = str(p["team_tag"])
			var prefix: String = "" if ttag.is_empty() else (ttag + " ")
			name_lbl.text = "%s%s" % [prefix, str(p["nickname"])]
			name_lbl.modulate = (p["accent_color"] as Color).lightened(0.42)


func _animate_visuals(dt: float) -> void:
	if _is_self_test:
		return
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - dt)
		dt *= 0.18

	# 1. Camera shake & Overtime Blackout Emergency Lighting transition
	if _camera != null and is_instance_valid(_camera):
		if _cam_shake > 0.001:
			_cam_shake = maxf(0.0, _cam_shake - dt * 2.4)
			var ox: float = sin(_vis_time * 52.0) * _cam_shake * 0.16
			var oy: float = cos(_vis_time * 44.0) * _cam_shake * 0.12
			_camera.position = _cam_base_pos + Vector3(ox, oy, 0.0)
		else:
			_camera.position = _cam_base_pos
		_camera.look_at(_cam_look_at, Vector3.UP)

	var ot_target: float = 1.0 if _overtime_active else 0.0
	_overtime_blend = move_toward(_overtime_blend, ot_target, dt * 1.4)
	var main_spot := _stage_handles.get("main_spot", null) as SpotLight3D
	var base_e: float = float(_stage_handles.get("main_spot_base_energy", 48.0))
	if main_spot != null and is_instance_valid(main_spot):
		var flicker: float = 1.0 - (0.10 * absf(sin(_vis_time * 11.0)) * _overtime_blend)
		var insp_boost: float = 1.38 if _inspection_state == int(C.INSP_FREEZE) else 1.0
		main_spot.light_energy = lerpf(base_e, base_e * 0.42, _overtime_blend) * flicker * insp_boost
		var base_col: Color = Color(0.95, 0.94, 0.88).lerp(Color(1.0, 0.62, 0.22), _overtime_blend)
		if _inspection_state == int(C.INSP_FREEZE):
			base_col = Color(0.86, 0.95, 1.0)
		elif _inspection_state == int(C.INSP_WARN):
			base_col = base_col.lerp(Color(1.0, 0.48, 0.22), 0.35 * absf(sin(_vis_time * 16.0)))
		main_spot.light_color = base_col
	var fill_key := _stage_handles.get("fill_key", null) as DirectionalLight3D
	if fill_key != null and is_instance_valid(fill_key):
		fill_key.light_energy = lerpf(0.56, 0.24, _overtime_blend)
		fill_key.light_color = Color(0.66, 0.76, 0.92).lerp(Color(0.92, 0.52, 0.22), _overtime_blend)
	if _world_env != null:
		_world_env.ambient_light_energy = lerpf(0.36, 0.18, _overtime_blend)
		_world_env.ambient_light_color = Color(0.32, 0.36, 0.42).lerp(Color(0.46, 0.25, 0.12), _overtime_blend)

	var lamp_sway := _stage_handles.get("lamp_sway", null) as Node3D
	if lamp_sway != null and is_instance_valid(lamp_sway):
		lamp_sway.rotation.z = sin(_vis_time * 0.85) * 0.016
		lamp_sway.rotation.x = cos(_vis_time * 0.62) * 0.010
	for raw_f in (_stage_handles.get("fans", []) as Array):
		var fn := raw_f as Node3D
		if fn != null and is_instance_valid(fn):
			fn.rotation.z += dt * 1.45

	# 2. Update the 3 Punch-In Clock Visuals (Idle Steel / Lit Amber / Overtime Gold / Red Alert Strobe)
	var cur_payout: int = int(C.clock_payout(_overtime_active))
	for ci in range(mini(_clocks.size(), _clock_visuals.size())):
		var cl: Dictionary = _clocks[ci] as Dictionary
		var cv: Dictionary = _clock_visuals[ci] as Dictionary
		var st: int = int(cl["state"])
		var smat := cv["screen_mat"] as StandardMaterial3D
		var bmat := cv["beacon_mat"] as StandardMaterial3D
		var bpiv := cv["beam_pivot"] as Node3D
		var beam_mat := cv["beam_mat"] as StandardMaterial3D
		var rmat := cv["ring_mat"] as StandardMaterial3D
		var wsp := cv.get("work_spark", null) as Node3D
		var tlbl := cv["tag_lbl"] as Label3D
		var spot := cv["spot"] as SpotLight3D
		var clabel: String = str(cv["label"])
		var is_busy: bool = bool(cl.get("busy", false))
		if wsp != null and is_instance_valid(wsp):
			var spark_vis: bool = is_busy and st == int(C.CLOCK_STATE_ACTIVE) and (int(floor(_vis_time * 18.0)) % 2 == 0)
			wsp.visible = spark_vis
			if spark_vis:
				wsp.rotation.z = sin(_vis_time * 40.0) * 0.35

		if st == int(C.CLOCK_STATE_ALERT):
			var flash: bool = int(floor(_vis_time * 12.0)) % 2 == 0
			var red_c := Color(1.0, 0.14, 0.12)
			smat.albedo_color = red_c
			smat.emission = red_c
			smat.emission_energy_multiplier = 3.2 if flash else 1.4
			bmat.albedo_color = red_c
			bmat.emission = red_c
			bmat.emission_energy_multiplier = 4.2 if flash else 1.6
			bpiv.visible = true
			bpiv.rotation.y += dt * 11.5
			beam_mat.albedo_color = Color(1.0, 0.14, 0.10, 0.62)
			beam_mat.emission = red_c
			rmat.albedo_color = Color(1.0, 0.18, 0.14, 0.85 if flash else 0.38)
			rmat.emission = red_c
			rmat.emission_energy_multiplier = 2.8
			tlbl.text = _pick_loc("%s · EXPOSED!" % clabel, "%s · 红灯暴露!" % clabel, "%s · 紅燈暴露!" % clabel)
			tlbl.modulate = Color(1.0, 0.28, 0.22)
			spot.light_color = red_c
			spot.light_energy = 18.0 if flash else 6.0
		elif st == int(C.CLOCK_STATE_ACTIVE):
			var pulse: float = 0.78 + 0.22 * sin(_vis_time * 5.2 + float(ci))
			var col: Color = Color(1.0, 0.88, 0.22) if _overtime_active else Color(1.0, 0.74, 0.18)
			smat.albedo_color = col
			smat.emission = col
			smat.emission_energy_multiplier = 2.4 * pulse
			bmat.albedo_color = col
			bmat.emission = col
			bmat.emission_energy_multiplier = 2.8 * pulse
			bpiv.visible = true
			bpiv.rotation.y += dt * 2.8
			beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.34)
			beam_mat.emission = col
			rmat.albedo_color = Color(col.r, col.g, col.b, 0.72 * pulse)
			rmat.emission = col
			rmat.emission_energy_multiplier = 2.1
			tlbl.text = "%s · +$%d%s" % [clabel, cur_payout, " 2×" if _overtime_active else ""]
			tlbl.modulate = col.lightened(0.25)
			spot.light_color = col
			spot.light_energy = (18.0 if _overtime_active else 12.5) * pulse
		else:
			var dim_c := Color(0.22, 0.25, 0.28)
			smat.albedo_color = dim_c
			smat.emission = Color(0.14, 0.18, 0.20)
			smat.emission_energy_multiplier = 0.25
			bmat.albedo_color = Color(0.30, 0.32, 0.35)
			bmat.emission = Color(0.18, 0.20, 0.22)
			bmat.emission_energy_multiplier = 0.15
			bpiv.visible = false
			rmat.albedo_color = Color(0.42, 0.46, 0.50, 0.16)
			rmat.emission = Color(0.42, 0.46, 0.50)
			rmat.emission_energy_multiplier = 0.35
			tlbl.text = clabel
			tlbl.modulate = Color(0.56, 0.60, 0.64)
			spot.light_energy = 1.0

	# 3. Animate All Actors (Identical Gray Disguise, Punch Lunge, KO Flyout, Boing Wobble, Head Siren, Local Aids)
	var tm_set: Dictionary = {}
	for raw_tmaid in _local_teammate_actor_ids:
		tm_set[int(raw_tmaid)] = true
	var my_team_col: Color = Color(0.32, 0.78, 1.0)
	if _players.has(_local_net_id):
		var my_tid: int = int((_players[_local_net_id] as Dictionary)["team_id"])
		if my_tid > 0:
			my_team_col = C.team_color(my_tid) as Color

	var local_actor_pos: Vector3 = Vector3.ZERO
	var has_local_actor: bool = false
	var local_alarm_rem: float = 0.0

	for raw_aid in _actor_order:
		var aid: int = int(raw_aid)
		if not _actor_rigs.has(aid) or not _actors.has(aid):
			continue
		var a: Dictionary = _actors[aid] as Dictionary
		var rig: Dictionary = _actor_rigs[aid] as Dictionary
		var root_n := rig["root"] as Node3D
		var avatar := rig["avatar"] as Node3D
		var shadow := rig["shadow"] as Node3D
		var ap := rig.get("anim_player", null) as AnimationPlayer
		var st: int = int(a["state"])
		var alarm_t: float = float(a["alarm_timer"])
		var boing_t: float = float(a["boing_t"])
		var punch_t: float = float(a["punch_t"])
		var pos: Vector3 = a["pos"] as Vector3
		var yaw: float = float(a["yaw"])
		var is_local_actor: bool = (aid == _local_actor_id and _local_respawn_rem <= 0.0)

		if is_local_actor:
			local_actor_pos = pos
			has_local_actor = true
			local_alarm_rem = alarm_t

		root_n.position = pos
		avatar.rotation.y = yaw

		var want_anim: String = "walk" if bool(a["moving"]) else "idle"
		var anim_speed: float = 0.78 if want_anim == "walk" else 1.0
		var av_scale := Vector3.ONE
		var av_rot_x: float = 0.0
		var av_rot_z: float = 0.0
		var show_shadow: bool = true

		if st == int(C.ACTOR_KNOCKED_OUT):
			var kt: float = float(a["knock_t"])
			av_rot_x = kt * 7.8
			av_rot_z = kt * 6.4
			want_anim = "death"
			show_shadow = false
		elif st == int(C.ACTOR_BOING) or boing_t > 0.0:
			var wob: float = sin(boing_t * 34.0) * (boing_t / float(C.BOING_DURATION))
			av_rot_z = wob * 0.42
			av_scale = Vector3(1.0 + wob * 0.14, 1.0 - wob * 0.12, 1.0 + wob * 0.14)
			want_anim = "idle"
		elif st == int(C.ACTOR_PUNCHING) or punch_t > 0.0:
			var pf: float = sin((punch_t / float(C.PUNCH_ANIM_DURATION)) * PI)
			av_rot_x = pf * 0.28
			av_scale = Vector3(1.04, 0.96, 1.08)
			want_anim = "punch"
		elif not bool(a["moving"]):
			# Subtle mechanical inspection head/body nod when paused at workstation!
			av_rot_x = sin(float(a["nod"])) * 0.045

		avatar.scale = av_scale
		avatar.rotation.x = av_rot_x
		avatar.rotation.z = av_rot_z
		shadow.visible = show_shadow
		if show_shadow:
			shadow.position.y = -pos.y + 0.010

		var punch_glove := rig["punch_glove"] as Node3D
		punch_glove.visible = (punch_t > 0.06)
		if punch_glove.visible:
			var ext: float = sin((punch_t / float(C.PUNCH_ANIM_DURATION)) * PI)
			punch_glove.position = Vector3(0.18, 0.88, 0.42 + ext * 0.46)

		if ap != null and is_instance_valid(ap):
			var cur_a: String = str(rig.get("cur_anim", "idle"))
			if cur_a != want_anim:
				rig["cur_anim"] = want_anim
				var key := StringName("fi_anim/" + want_anim)
				if ap.has_animation(key):
					ap.play(key)
				elif ap.has_animation(&"fi_anim/falling") and want_anim == "death":
					ap.play(&"fi_anim/falling")
				elif ap.has_animation(&"fi_anim/idle"):
					ap.play(&"fi_anim/idle")
			ap.speed_scale = anim_speed

		# Blinking eyes
		var eye_mat := rig.get("eye_mat", null) as StandardMaterial3D
		var eye_open := rig.get("eye_open_tex", null) as Texture2D
		var eye_closed := rig.get("eye_closed_tex", null) as Texture2D
		if eye_mat != null and eye_open != null and eye_closed != null:
			var bt: float = float(rig.get("blink_timer", 2.0)) - dt
			if bt <= -0.14:
				bt = 2.1 + fmod(float(aid) * 0.71 + _vis_time * 0.37, 2.3)
			rig["blink_timer"] = bt
			var want_tex: Texture2D = eye_closed if (st == int(C.ACTOR_KNOCKED_OUT) or bt < 0.0) else eye_open
			if eye_mat.albedo_texture != want_tex:
				eye_mat.albedo_texture = want_tex

		# Cosmetics & Disguise Reveal Rule:
		# - Disguised: uniform gray, NO hat, NO glasses, NO nameplate!
		# - Wrong-punch 3.0s alarm: spinning red head siren + real hat temporarily revealed!
		# - Knocked out / PH_ENDED: real hat + glasses + colorful suit + bold nameplate!
		var exposed_nid: int = int(a.get("exposed_nid", 0))
		var full_reveal: bool = (st == int(C.ACTOR_KNOCKED_OUT)) or (_phase == PH_ENDED)
		var show_cosmetics: bool = exposed_nid > 0 and (full_reveal or alarm_t > 0.0)
		_sync_actor_cosmetics(rig, exposed_nid if show_cosmetics else 0, full_reveal)

		# Rotating Head Red Alarm Siren (3.0s penalty)
		var siren_root := rig["siren_root"] as Node3D
		siren_root.visible = (alarm_t > 0.0 and st != int(C.ACTOR_KNOCKED_OUT))
		if siren_root.visible:
			(rig["siren_spin"] as Node3D).rotation.y += dt * 13.0
			var pulse_s: float = 2.4 + 1.8 * absf(sin(_vis_time * 16.0))
			(rig["siren_dome_mat"] as StandardMaterial3D).emission_energy_multiplier = pulse_s

		# Strictly LOCAL-ONLY orientation markers (always-on green self ring + 100-deg punch fan + overhead emerald pip!)
		var show_local_self: bool = is_local_actor and st != int(C.ACTOR_KNOCKED_OUT) and _phase != PH_ENDED
		var foot_ring := rig["local_foot_ring"] as Node3D
		foot_ring.visible = show_local_self
		if show_local_self:
			foot_ring.rotation.y = yaw
			var fan_mat := rig.get("fan_mat", null) as StandardMaterial3D
			if fan_mat != null:
				var any_in_cone: bool = false
				for raw_oaid in _actor_order:
					var oaid: int = int(raw_oaid)
					if oaid == aid or tm_set.has(oaid):
						continue
					var oa: Dictionary = _actors[oaid] as Dictionary
					if int(oa["state"]) == int(C.ACTOR_KNOCKED_OUT):
						continue
					if bool(C.is_in_punch_cone(pos, yaw, oa["pos"] as Vector3)):
						any_in_cone = true
						break
				var fcol: Color = Color(1.0, 0.90, 0.28, 0.30) if any_in_cone else Color(0.28, 1.0, 0.54, 0.13)
				fan_mat.albedo_color = fcol
				fan_mat.emission = Color(fcol.r, fcol.g, fcol.b, 1.0)

		var self_tri := rig.get("local_self_tri", null) as Node3D
		if self_tri != null and is_instance_valid(self_tri):
			self_tri.visible = show_local_self and alarm_t <= 0.0
			if self_tri.visible:
				self_tri.position.y = 1.72 + sin(_vis_time * 5.2) * 0.06
				self_tri.rotation.y += dt * 2.6

		var ping_dot := rig["ping_dot"] as Node3D
		ping_dot.visible = show_local_self and (_local_ping_timer > 0.0)
		if ping_dot.visible:
			var psc: float = 0.85 + 0.35 * sin(_vis_time * 28.0)
			ping_dot.scale = Vector3(psc, psc, psc)

		var clk_ring := rig["local_clock_ring"] as Node3D
		var clk_lbl := rig.get("local_clock_lbl", null) as Label3D
		var charging_clk: bool = show_local_self and (_local_clock_prog > 0.04) and (_phase == PH_PLAY)
		clk_ring.visible = charging_clk
		if clk_lbl != null and is_instance_valid(clk_lbl):
			clk_lbl.visible = charging_clk
		if charging_clk:
			var frac: float = clampf(_local_clock_prog / float(C.CLOCK_HOLD_DURATION), 0.0, 1.0)
			var rsc: float = lerpf(0.75, 1.25, frac)
			clk_ring.scale = Vector3(rsc, 0.14, rsc)
			var rem_c: float = maxf(0.0, float(C.CLOCK_HOLD_DURATION) - _local_clock_prog)
			if clk_lbl != null:
				clk_lbl.text = _pick_loc("CLOCKING IN %.1fs..." % rem_c, "打卡中 %.1fs..." % rem_c, "打卡中 %.1fs..." % rem_c)
			var step_i: int = int(floor(frac * 3.0))
			if step_i != _last_clock_tick_step:
				_last_clock_tick_step = step_i
				_play_sfx(_sfx_ekg, 1.0 + float(step_i) * 0.16)
		elif is_local_actor:
			_last_clock_tick_step = -1

		# Strictly LOCAL-ONLY Teammate Secret Overhead Triangle (enemy clients NEVER receive teammate IDs!)
		var tm_tri := rig["tm_tri"] as Node3D
		var show_tm: bool = tm_set.has(aid) and st != int(C.ACTOR_KNOCKED_OUT) and _phase != PH_ENDED
		tm_tri.visible = show_tm
		if show_tm:
			tm_tri.position.y = 1.74 + sin(_vis_time * 4.5 + float(aid)) * 0.06
			tm_tri.rotation.y += dt * 2.2
			var tmat := rig["tm_tri_mat"] as StandardMaterial3D
			tmat.albedo_color = Color(my_team_col.r, my_team_col.g, my_team_col.b, 0.96)
			tmat.emission = my_team_col

	# Sync dedicated player-spotlight anchor (only lights up during YOU / Shift-Tab ping / End Reveal!)
	if _local_spotlight_anchor != null and is_instance_valid(_local_spotlight_anchor):
		if has_local_actor:
			_local_spotlight_anchor.position = local_actor_pos
		var spot_on: bool = has_local_actor and (_local_you_timer > 0.0 or _local_ping_timer > 0.0 or _phase == PH_ENDED)
		_local_spotlight_anchor.set_meta(&"mpm_alive", spot_on)

	if _fx_pool != null:
		_fx_pool.tick(dt)

	# 4. Sync 2D HUD
	if _hud != null:
		var lp_gold: int = 0
		var lp_catches: int = 0
		var lp_clocks: int = 0
		var lp_ai: bool = false
		if _players.has(_local_net_id):
			var lp: Dictionary = _players[_local_net_id] as Dictionary
			lp_gold = int(lp["total_gold"])
			lp_catches = int(lp["catches"])
			lp_clocks = int(lp["clock_ins"])
			lp_ai = bool(lp["is_ai"])

		var you_fade: float = clampf(_local_you_timer / 0.35, 0.0, 1.0)
		_hud.set_you_marker(_camera, local_actor_pos, has_local_actor and _local_you_timer > 0.0 and not lp_ai, you_fade)

		if _phase == PH_PREP and _prep_timer > 0.0:
			var sec_p: int = clampi(int(ceil(_prep_timer)), 1, 3)
			if sec_p != _last_countdown_sec:
				_last_countdown_sec = sec_p
				_play_sfx(_sfx_ekg, 1.05)
			_hud.set_countdown(str(sec_p), true, false)
		elif _phase == PH_PLAY and _srv_time < float(C.PREP_DURATION) + 0.65:
			_hud.set_countdown(_pick_loc("GO!", "开始!", "開始!"), true, false)
		elif _phase == PH_PLAY and _time_remaining > 0.0 and _time_remaining <= 5.0:
			var end_s: int = clampi(int(ceil(_time_remaining)), 1, 5)
			if end_s < _last_end_beep_sec:
				_last_end_beep_sec = end_s
				_play_sfx(_sfx_ekg, 1.25)
			_hud.set_countdown(str(end_s), true, true)
		else:
			_hud.set_countdown("", false, false)

		var disp_time: float = (_time_remaining + _prep_timer) if _phase == PH_PREP else _time_remaining
		_hud.set_header(disp_time, _overtime_active, lp_gold, lp_catches, lp_clocks, _is_team_mode_active())
		var lb_rows: Array = []
		for raw_lnid in _player_order:
			var lnid: int = int(raw_lnid)
			var lpd: Dictionary = _players[lnid] as Dictionary
			lb_rows.append({
				"name": _pick_loc("YOU", "你", "你") if (lnid == _local_net_id and not bool(lpd["is_ai"])) else str(lpd["nickname"]),
				"gold": int(lpd["total_gold"]),
				"is_local": (lnid == _local_net_id and not bool(lpd["is_ai"])),
			})
		lb_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["gold"]) > int(b["gold"])
		)
		_hud.set_leaderboard(lb_rows)
		_hud.set_respawn_notice(_local_respawn_rem, _phase == PH_PLAY and _local_respawn_rem > 0.0 and not lp_ai)
		_hud.set_action_strip(_phase != PH_ENDED and not lp_ai, _local_punch_cd, _local_ping_cd, local_alarm_rem, _overtime_active)

		if _banner_timer <= 0.0 and _phase == PH_PLAY:
			_hud.set_banner("", Color.WHITE, false)
		elif _banner_timer > 0.0 and not _banner_text.is_empty():
			_hud.set_banner(_banner_text, _banner_color, true)


## ============================================================================
## Real-Rendered Screenshot Staging (4 Canonical Scenarios)
## ============================================================================

func stage_screenshot_scene(scenario: String, team_mode: bool) -> void:
	_fx_warmed_up = true
	if _fx_pool != null:
		_fx_pool.tick(0.05)
		_fx_pool.tick(0.05)

	_phase = PH_PLAY
	_prep_timer = 0.0
	_srv_time = 24.0
	_time_remaining = 36.0
	_overtime_active = false
	_overtime_blend = 0.0

	# Advance simulation 45 frames so all NPCs and actors settle into organic workshop patrols
	for _s in range(45):
		step_simulation(0.05)

	var c0_pos: Vector3 = (_clocks[0] as Dictionary)["pos"] as Vector3
	var c1_pos: Vector3 = (_clocks[1] as Dictionary)["pos"] as Vector3
	var c2_pos: Vector3 = (_clocks[2] as Dictionary)["pos"] as Vector3

	if scenario == "climax":
		# Blackout 2x Overtime climax:
		# - Player 2 caught mid-air with exploded real hat, glasses, colorful suit & big nameplate!
		# - Player 3 punched an innocent NPC dummy -> 3.0s rotating red head siren + bouncing GLB_SPRING coils!
		# - Clock C just rang red -> 2.0s expanding red exposure wave!
		_time_remaining = 11.4
		_overtime_active = true
		_overtime_blend = 1.0
		(_clocks[0] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE)
		(_clocks[1] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE)
		(_clocks[2] as Dictionary)["state"] = int(C.CLOCK_STATE_ALERT)
		(_clocks[2] as Dictionary)["alert_timer"] = 1.4

		if _player_order.size() >= 3:
			var p1_aid: int = int((_players[_player_order[0]] as Dictionary)["actor_id"])
			var p2_nid: int = int(_player_order[1])
			var p2_aid: int = int((_players[p2_nid] as Dictionary)["actor_id"])
			var p3_nid: int = int(_player_order[2])
			var p3_aid: int = int((_players[p3_nid] as Dictionary)["actor_id"])

			(_players[_player_order[0]] as Dictionary)["total_gold"] = 285
			(_players[_player_order[0]] as Dictionary)["catches"] = 2
			(_players[_player_order[0]] as Dictionary)["clock_ins"] = 2

			# Attacker P1 punching P2 cleanly near upper-center-left
			var a1: Dictionary = _actors[p1_aid] as Dictionary
			a1["pos"] = Vector3(-1.95, 0.0, -0.35)
			a1["yaw"] = PI * 0.45
			a1["state"] = int(C.ACTOR_PUNCHING)
			a1["punch_t"] = 0.16

			# Victim P2 blasted mid-air -> real hat + glasses + colorful suit + bold nameplate!
			var a2: Dictionary = _actors[p2_aid] as Dictionary
			a2["pos"] = Vector3(-0.75, 1.15, -0.55)
			a2["yaw"] = -PI * 0.35
			a2["state"] = int(C.ACTOR_KNOCKED_OUT)
			a2["exposed_nid"] = p2_nid
			a2["knock_t"] = 0.28
			if _fx_pool != null:
				_fx_pool.trigger_punch_hit_real(Vector3(-1.15, 0.0, -0.45), Vector3(1.0, 0.3, -0.2), (_players[p2_nid] as Dictionary)["accent_color"] as Color)
				_fx_pool.trigger_popup(Vector3(-0.75, 0.45, -0.55), "+$160 KO!", Color(1.0, 0.90, 0.26), 1.45)

			# Wrong-puncher P3 on center-right with 3.0s rotating red head siren + bouncing springs off dummy!
			var a3: Dictionary = _actors[p3_aid] as Dictionary
			a3["pos"] = Vector3(2.95, 0.0, -0.25)
			a3["yaw"] = -0.55
			a3["state"] = int(C.ACTOR_NORMAL)
			a3["alarm_timer"] = 2.45
			a3["exposed_nid"] = p3_nid

			# Place a boinging NPC dummy clearly in open aisle beside P3 with springs popping out!
			for raw_aid in _actor_order:
				var da: Dictionary = _actors[raw_aid] as Dictionary
				if int(da["owner_nid"]) == 0:
					da["pos"] = Vector3(2.05, 0.0, 0.65)
					da["yaw"] = 0.9
					da["state"] = int(C.ACTOR_BOING)
					da["boing_t"] = 0.48
					if _fx_pool != null:
						_fx_pool.trigger_wrong_dummy_springs(da["pos"] as Vector3, a3["pos"] as Vector3)
						_fx_pool.trigger_popup(da["pos"] as Vector3, _pick_loc("DUMMY! BOING!", "假人! 弹飞!", "假人! 彈飛!"), Color(1.0, 0.42, 0.34), 1.35)
					break

			if _fx_pool != null:
				_fx_pool.trigger_clock_alert_wave(c2_pos, 2.0)
				for _t in range(4):
					_fx_pool.tick(0.05)

		_local_you_timer = 0.0
		_set_banner_local(
			_pick_loc("CAUGHT IMPOSTOR: Worker 2! +$160  ·  2× OVERTIME!", "抓到真老六：Worker 2！+$160  ·  停电加班 2×！", "抓到真老六：Worker 2！+$160  ·  停電加班 2×！"),
			Color(1.0, 0.86, 0.28),
			6.0
		)
	else:
		# Stealth / 4P FFA / 8P FFA / 2v2 Team preview
		_time_remaining = 44.2
		(_clocks[0] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE)
		(_clocks[1] as Dictionary)["state"] = int(C.CLOCK_STATE_ACTIVE) if (_player_order.size() >= 5 or team_mode) else int(C.CLOCK_STATE_IDLE)
		(_clocks[2] as Dictionary)["state"] = int(C.CLOCK_STATE_ALERT) if _player_order.size() >= 5 else int(C.CLOCK_STATE_IDLE)
		if _player_order.size() >= 5 and _fx_pool != null:
			(_clocks[2] as Dictionary)["alert_timer"] = 1.35
			_fx_pool.trigger_clock_alert_wave(c2_pos, 2.0)
			for _t2 in range(5):
				_fx_pool.tick(0.06)

		# Position local player cleanly near center-left with opening amber YOU box + green foot ring
		if not _player_order.is_empty():
			var lp_nid: int = int(_player_order[0])
			var lp_aid: int = int((_players[lp_nid] as Dictionary)["actor_id"])
			(_players[lp_nid] as Dictionary)["total_gold"] = 125
			(_players[lp_nid] as Dictionary)["catches"] = 1
			(_players[lp_nid] as Dictionary)["clock_ins"] = 1
			if _actors.has(lp_aid):
				var la: Dictionary = _actors[lp_aid] as Dictionary
				la["pos"] = c0_pos + Vector3(0.95, 0.0, 0.95)
				la["yaw"] = 0.55
			_local_actor_id = lp_aid
			_local_you_timer = 1.85
			_local_ping_timer = 0.35 if not team_mode else 0.0

		if team_mode and _player_order.size() >= 2:
			var tm_nid: int = int(_player_order[1])
			var tm_aid: int = int((_players[tm_nid] as Dictionary)["actor_id"])
			if _actors.has(tm_aid):
				(_actors[tm_aid] as Dictionary)["pos"] = c1_pos + Vector3(-0.75, 0.0, 1.05)
				(_actors[tm_aid] as Dictionary)["yaw"] = -0.35
			_local_teammate_actor_ids = [tm_aid]
			_set_banner_local(
				_pick_loc("2v2 TEAM STEALTH — ONLY YOUR TEAM SEES THE ▼ MARK!", "2v2 组队潜伏 — 仅队友可见头顶暗标 ▼！", "2v2 組隊潛伏 — 僅隊友可見頭頂暗標 ▼！"),
				Color(0.38, 0.86, 1.0),
				6.0
			)
		elif _player_order.size() >= 5:
			_set_banner_local(
				_pick_loc("CLOCK C TRIPPED! +$45 — 26 IDENTICAL CLONES!", "打卡机 C 响铃暴露！+$45 — 26 名灰衣工人谁是真老六？", "打卡機 C 響鈴暴露！+$45 — 26 名灰衣工人誰是真老六？"),
				Color(1.0, 0.44, 0.26),
				6.0
			)
		else:
			_set_banner_local(
				_pick_loc("BLEND IN! STAND 1.2s AT CLOCK A TO STEAL +$45!", "全员灰衣伪装！靠近 A 号机站 1.2s 偷打卡 +$45！", "全員灰衣偽裝！靠近 A 號機站 1.2s 偷打卡 +$45！"),
				Color(1.0, 0.86, 0.30),
				6.0
			)

	_animate_visuals(0.02)


func _exit_tree() -> void:
	for asp in [_sfx_shove, _sfx_scream, _sfx_ding, _sfx_horn, _sfx_ekg, _sfx_alarm, _ambience_player]:
		if asp != null and is_instance_valid(asp):
			(asp as AudioStreamPlayer).stop()
			(asp as AudioStreamPlayer).stream = null
	_clear_scene_children()
	if _hud != null and _hud._layer != null and is_instance_valid(_hud._layer):
		_hud._layer.queue_free()
		_hud._layer = null
	if _shader_layer != null and is_instance_valid(_shader_layer):
		_shader_layer.queue_free()
		_shader_layer = null
	if M != null and M.has_method("clear_caches"):
		M.clear_caches()
	_players.clear()
	_player_order.clear()
	_actors.clear()
	_actor_order.clear()
	_clocks.clear()
	_client_inputs.clear()
	_local_teammate_actor_ids.clear()
	_last_sent_private_identities.clear()
