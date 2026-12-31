extends SceneTree

## Integration test for Mortar Roulette + mpm-core + team-party:
## - Dynamic Hub v3 slot (>= 1000) & trilingual metadata + 256x256 Texture2D icon
## - FX pool replay safety + strict OmniLight3D <= 2 cap
## - "both" admission gating matrix with allow_local_couch = false hard-block
## - Team Party live HUD stats, friendly-fire shield, directed team dodge hints & synchronized scores/wins in 2-team & 4-team (8P 4x4) modes
## - Anti-cheat snapshot privacy across PH_CHOOSE -> PH_DASH -> PH_INCOMING -> PH_IMPACT
## - Hub v3 playlist/game/local_game/picker inclusion in FFA & team modes and exclusion in local couch

var _last_round_scores: Dictionary = {}


func _fail(msg: String) -> void:
	push_error("MORTAR_ROULETTE_TEAM_TEST_FAIL: " + msg)
	quit(1)


func _expect(cond: bool, msg: String) -> bool:
	if not cond:
		_fail(msg)
		return false
	return true


class MockLoader extends RefCounted:
	var _regs: Dictionary = {}
	var _kept: Array = []
	var scene_hooks: Dictionary = {}
	var node_cbs: Array = []

	func dir_of(id: String) -> String:
		return ProjectSettings.globalize_path("res://mods").path_join(id)

	func registry(name: String) -> Dictionary:
		if not _regs.has(name):
			_regs[name] = {}
		return _regs[name] as Dictionary

	func has_api(name: String) -> bool:
		return name in ["registry", "register_script", "override_script_rel", "compile"]

	func compile(abs_path: String) -> GDScript:
		var src: String = FileAccess.get_file_as_string(abs_path)
		if src.is_empty():
			return null
		var gd := GDScript.new()
		gd.source_code = src
		if gd.reload() != OK:
			return null
		_kept.append(gd)
		return gd

	func register_script(id: String, rel: String, res_id: String) -> bool:
		var gd := compile(dir_of(id).path_join(rel))
		if gd == null:
			return false
		gd.take_over_path(res_id)
		return true

	func override_script_rel(id: String, res_path: String, rel: String) -> bool:
		var gd := compile(dir_of(id).path_join(rel))
		if gd == null:
			return false
		gd.take_over_path(res_path)
		return true

	func on_node_added(cb: Callable) -> void:
		node_cbs.append(cb)

	func on_lobby(_cb: Callable) -> void: pass

	func on_scene_script(p: String, cb: Callable) -> void:
		scene_hooks[p] = cb

	func note(_msg: String) -> void: pass


func _initialize() -> void:
	call_deferred("_run")


func _on_round_finished(scores: Dictionary) -> void:
	_last_round_scores = scores.duplicate()


func preload_inline_handler() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Control\nsignal start_pressed\nsignal back_pressed\nvar active := true\nvar root: Control = self\nvar players: Array = []\nvar nametags: Array = []\nfunc send_lobby_message(_m: String) -> void: pass\n"
	s.reload()
	return s


func preload_inline_lobby() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar lobby_handler = null\nvar loading := false\nvar player_order_by_seat := {0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 5: 6, 6: 7, 7: 8}\n"
	s.reload()
	return s


func _run() -> void:
	TranslationServer.set_locale("en")
	var loader := MockLoader.new()

	var core = loader.compile(loader.dir_of("mpm-core").path_join("main.gd")).new()
	var tp = loader.compile(loader.dir_of("team-party").path_join("main.gd")).new()
	var mr = loader.compile(loader.dir_of("mortar-roulette").path_join("main.gd")).new()
	root.add_child(core)
	root.add_child(tp)
	root.add_child(mr)

	core._mod_init(loader)
	tp._mod_init(loader)
	mr._mod_init(loader)
	core._mod_ready(loader)
	tp._mod_ready(loader)
	mr._mod_ready(loader)

	# 1. Dynamic Hub v3 slot >= 1000 & 256x256 icon
	var custom_map: Dictionary = loader.registry("custom_minigames")
	var mr_slot: int = -1
	var mr_spec: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary and str((sp as Dictionary).get("mod_id", "")) == "mortar-roulette":
			mr_slot = int(k)
			mr_spec = sp as Dictionary
			break
	if not _expect(mr_slot >= 1000, "mortar-roulette must receive dynamic Hub v3 slot >= 1000, got %d" % mr_slot):
		return
	var mr_icon = mr_spec.get("icon_texture", null)
	if not _expect(mr_icon is Texture2D and (mr_icon as Texture2D).get_size() == Vector2(256, 256), "mortar-roulette must register a 256x256 Texture2D icon"):
		return

	# 1b. FX pool setup/clear_all replay safety & max-2 OmniLight3D cap
	var fx_script: GDScript = ResourceLoader.load("res://mods_mortar_roulette/fx_pool.gd") as GDScript
	var fx_pool = fx_script.new()
	var fx_parent1 := Node3D.new()
	root.add_child(fx_parent1)
	fx_pool.setup(fx_parent1, null, 2.08, true)
	fx_pool.trigger_explosion(Vector3.ZERO, true, true)
	fx_pool.tick(0.05)
	fx_pool.clear_all()
	fx_parent1.free()

	var fx_parent2 := Node3D.new()
	root.add_child(fx_parent2)
	fx_pool.setup(fx_parent2, null, 2.08, true)
	if not _expect(fx_pool._omni_lights.size() == 2, "fx_pool must enforce OmniLight3D cap of 2"):
		return
	fx_pool.warmup_in_frustum(Vector3.ZERO)
	fx_pool.tick(0.016)
	if not _expect((fx_pool._shells[0]["node"] as Node3D).visible and (fx_pool._blast_cells[0]["node"] as Node3D).visible, "Warmup FX nodes must be visible through first frame"):
		return
	fx_pool.tick(0.016)
	if not _expect(not (fx_pool._shells[0]["node"] as Node3D).visible and not (fx_pool._blast_cells[0]["node"] as Node3D).visible, "Warmup FX nodes must reset hidden after warmup frames"):
		return
	fx_pool.clear_all()
	fx_parent2.free()

	# 2. "both" admission gating matrix with allow_local_couch = false
	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var res_ffa: Dictionary = sdk.evaluate_minigame_eligibility(mr_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 4})
	if not _expect(bool(res_ffa["eligible"]), "FFA online 4P must be eligible for mortar-roulette"):
		return

	var res_local: Dictionary = sdk.evaluate_minigame_eligibility(mr_spec, {"is_local": true, "team_enabled": false, "team_count": 0, "total_players": 2})
	if not _expect(not bool(res_local["eligible"]) and bool(res_local["hard_blocked"]) and str(res_local["reason_key"]) == "local_unsupported", "Local couch must hard-block mortar-roulette with local_unsupported"):
		return

	var res_1p: Dictionary = sdk.evaluate_minigame_eligibility(mr_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 1})
	if not _expect(not bool(res_1p["eligible"]) and bool(res_1p["soft_warning"]) and str(res_1p["reason_key"]) == "needs_more_players", "1 player must soft-warn needs_more_players"):
		return

	var res_5teams: Dictionary = sdk.evaluate_minigame_eligibility(mr_spec, {"is_local": false, "team_enabled": true, "team_count": 5, "total_players": 10})
	if not _expect(bool(res_5teams["eligible"]), "'both' mortar-roulette must remain eligible with 5 teams via FFA fallback"):
		return

	for ok_ctx in [
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 2},
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 8},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 4, "teams": {1: 1, 2: 1, 3: 2, 4: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 3, "total_players": 6, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}},
		{"is_local": false, "team_enabled": true, "team_count": 4, "total_players": 8, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 4}},
	]:
		var res_ok: Dictionary = sdk.evaluate_minigame_eligibility(mr_spec, ok_ctx)
		if not _expect(bool(res_ok["eligible"]), "valid online FFA/2-4 team config must be eligible: " + str(ok_ctx)):
			return

	# 3. Team Party state + Mortar Roulette 2v2 Stage live HUD, friendly shield, directed hint & scoring
	var lobby := Node.new()
	var handler := Control.new()
	handler.set_script(preload_inline_handler())
	lobby.add_child(handler)
	lobby.set_script(preload_inline_lobby())
	lobby.set("lobby_handler", handler)
	root.add_child(lobby)
	if loader.scene_hooks.has("res://scenes/lobby/scripts/lobby_scene.gd"):
		(loader.scene_hooks["res://scenes/lobby/scripts/lobby_scene.gd"] as Callable).call(lobby)
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2, 1)
	tp.assign_player_team(3, 2)
	tp.assign_player_team(4, 2)

	var packed: PackedScene = mr_spec["packed_scene"] as PackedScene
	var minigame_inst: Node = packed.instantiate()
	root.add_child(minigame_inst)
	var stage: Node3D = minigame_inst.get_node("Stage") as Node3D
	stage.round_finished.connect(Callable(self, "_on_round_finished"))

	# Idle Stage before start_round() must NEVER tick or finish an empty match
	for _idle in range(180):
		stage._process(0.05)
	if not _expect(not bool(stage._match_started) and is_zero_approx(float(stage._srv_time)) and _last_round_scores.is_empty() and int(stage._phase) == int(stage.PH_PREP), "Idle Stage before start_round() must not advance timers or emit round_finished"):
		return

	var roster2 := [
		{"id": 0, "network_id": 1, "nickname": "A1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster2, true, 20261231, false)
	stage.begin_round_for_test(0, 5.0)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))

	if not _expect(bool(minigame_inst.get_meta(&"mpm_custom_team_game", false)), "mpm_custom_team_game meta must be set on parent in team mode"):
		return
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("alive", 0)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("alive", 0)) == 2, "team-party HUD must see 2 alive per team"):
		return

	# Friendly shield & directed teammate dodge hint test in live team-party session
	stage._last_sent_teammate_hints.clear()
	stage.submit_step1_for_test(2, Vector2i(1, 1))
	if not _expect(stage._last_sent_teammate_hints.size() == 1 and int((stage._last_sent_teammate_hints[0] as Dictionary)["to"]) == 1, "Team 1 dodge hint must route ONLY to Team 1 peer"):
		return
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true) # Friendly bomb on A2
	stage.submit_full_choice_for_test(2, Vector2i(1, 1), Vector2i(2, 2), true) # Blasts B2!
	stage.submit_full_choice_for_test(3, Vector2i(0, 2), Vector2i(2, 0), true)
	stage.submit_full_choice_for_test(4, Vector2i(2, 2), Vector2i(0, 1), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	if not _expect(bool(stage.get_player_state(2)["round_shielded"]) and not bool(stage.get_player_state(2)["round_blasted"]) and bool(stage.get_player_state(4)["round_blasted"]), "Friendly shell must shield A2 while A2's shell blasts rival B2"):
		return

	# Team 1 leads gold (300) with 1 disconnected member (base 4 + 0 = 4), Team 2 trails (150) all connected (base 2 + 1 = 3)
	(stage._players[1] as Dictionary)["total_gold"] = 300
	(stage._players[2] as Dictionary)["total_gold"] = 0
	(stage._players[2] as Dictionary)["alive"] = false
	(stage._players[3] as Dictionary)["total_gold"] = 90
	(stage._players[4] as Dictionary)["total_gold"] = 60
	stage._finish_match()
	var s1: int = int(_last_round_scores.get(1, -1))
	var s2: int = int(_last_round_scores.get(2, -1))
	var s3: int = int(_last_round_scores.get(3, -1))
	var s4: int = int(_last_round_scores.get(4, -1))
	if not _expect(s1 == 4 and s2 == 4 and s3 == 3 and s4 == 3, "2-team final scores must preserve winner margin: Team 1 == 4, Team 2 == 3 (got %s)" % str(_last_round_scores)):
		return
	if not _expect(int(tp._hud_wins.get(1, 0)) == 1 and int(tp._hud_wins.get(2, 0)) == 0, "team-party win counter must credit ONLY Team 1"):
		return
	minigame_inst.free()

	# 3b. Official initialize() marks Lobby Bots is_ai=true while keeping high-ID human peers is_ai=false
	var net_node: Node = root.get_node("NetworkManager")
	var backend_script := GDScript.new()
	backend_script.source_code = "extends Node\nvar self_data: Dictionary = {}\nvar connected_players: Dictionary = {1: {'name': 'Host'}, 2147483100: {'name': 'HighIdHuman'}}\n"
	backend_script.reload()
	var backend_node := Node.new()
	backend_node.set_script(backend_script)
	root.add_child(backend_node)
	net_node.set("active_backend", backend_node)

	var mock_bots := Node.new()
	var bots_script := GDScript.new()
	bots_script.source_code = "extends Node\nconst FIRST_ID := 2147483647\nvar bots: Dictionary = {2147483646: 1}\n"
	bots_script.reload()
	mock_bots.set_script(bots_script)
	root.add_child(mock_bots)
	var pm_node: Node = root.get_node("PlayerManager")
	var orig_pres: Dictionary = (pm_node.get("player_presences") as Dictionary).duplicate()
	var p_stub := GDScript.new()
	p_stub.source_code = "extends Node\nvar network_name: String = 'P'\nvar customization: Array = []\n"
	p_stub.reload()
	var p_host := Node.new()
	p_host.set_script(p_stub)
	p_host.set("network_name", "Host")
	var p_human := Node.new()
	p_human.set_script(p_stub)
	p_human.set("network_name", "HighIdHuman")
	var p_bot := Node.new()
	p_bot.set_script(p_stub)
	p_bot.set("network_name", "Bot 1")
	pm_node.set("player_presences", {1: p_host, 2147483100: p_human, 2147483646: p_bot})
	var mg_bot: Node = packed.instantiate()
	root.add_child(mg_bot)
	var st_bot: Node3D = mg_bot.get_node("Stage") as Node3D
	st_bot._is_self_test = true
	st_bot._standalone_mode = true
	mg_bot.initialize(1, 1)
	if not _expect(not bool((st_bot._players[1] as Dictionary)["is_ai"]) and not bool((st_bot._players[2147483100] as Dictionary)["is_ai"]) and bool((st_bot._players[2147483646] as Dictionary)["is_ai"]), "official_minigame.initialize must mark Lobby Bots is_ai=true and high-ID humans is_ai=false"):
		return
	mg_bot.free()
	mock_bots.free()
	p_host.free()
	p_human.free()
	p_bot.free()
	pm_node.set("player_presences", orig_pres)

	# 4. 4-team (2v2v2v2, 8P -> 4x4 grid + 2 Gold Pallets): anti-cheat snapshots, disconnect HUD & 4-team scores
	tp.set_team_mode(4)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2, 1)
	tp.assign_player_team(3, 2)
	tp.assign_player_team(4, 2)
	tp.assign_player_team(5, 3)
	tp.assign_player_team(6, 3)
	tp.assign_player_team(7, 4)
	tp.assign_player_team(8, 4)

	var mg4: Node = packed.instantiate()
	root.add_child(mg4)
	var stage4: Node3D = mg4.get_node("Stage") as Node3D
	_last_round_scores.clear()
	stage4.round_finished.connect(Callable(self, "_on_round_finished"))
	var roster4 := [
		{"id": 0, "network_id": 1, "nickname": "R1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "R2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
		{"id": 4, "network_id": 5, "nickname": "G1", "is_ai": false, "customization": []},
		{"id": 5, "network_id": 6, "nickname": "G2", "is_ai": false, "customization": []},
		{"id": 6, "network_id": 7, "nickname": "Y1", "is_ai": false, "customization": []},
		{"id": 7, "network_id": 8, "nickname": "Y2", "is_ai": false, "customization": []},
	]
	stage4.setup_headless_match(roster4, true, 20261231, false)
	if not _expect(stage4._grid_size == 4 and stage4._gold_cells.size() == 2, "8P 4-team match must configure 4x4 grid with 2 gold pallets"):
		return
	stage4.begin_round_for_test(0, 5.0)
	stage4.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(3, 3), true)

	var pick_snap: Dictionary = stage4._build_snapshot()
	var pick_p1: Dictionary = (pick_snap["players"] as Dictionary)[1] as Dictionary
	if not _expect(not pick_p1.has("move_cell") and not pick_p1.has("bomb_cell"), "CHOOSE snapshot must never leak move_cell or bomb_cell"):
		return

	stage4.advance_to_dash_for_test()
	var dash_snap: Dictionary = stage4._build_snapshot()
	var dash_p1: Dictionary = (dash_snap["players"] as Dictionary)[1] as Dictionary
	if not _expect(dash_p1.has("move_cell") and not dash_p1.has("bomb_cell"), "DASH snapshot must expose move_cell and still hide bomb_cell"):
		return

	stage4.advance_to_incoming_for_test()
	var inc_snap: Dictionary = stage4._build_snapshot()
	var inc_p1: Dictionary = (inc_snap["players"] as Dictionary)[1] as Dictionary
	if not _expect(inc_p1.has("bomb_cell") and (inc_p1["bomb_cell"] as Vector2i) == Vector2i(3, 3), "INCOMING snapshot must expose bomb_cell"):
		return

	# Player 5 disconnects -> Team 3 alive becomes 1 in team-party HUD
	stage4.player_disconnected(5)
	var hud4: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud4.get(3, {}) as Dictionary).get("alive", -1)) == 1 and int((hud4.get(2, {}) as Dictionary).get("alive", 0)) == 2, "Disconnecting player 5 must update team-party HUD alive=1 for Team 3"):
		return

	# Client snapshot round-trip: shared match_seed, timeout HUD chip mirror, localized phase banners,
	# out-of-order impact crater deferral, out-of-order teammate hint replay, and IMPACT -> CHOOSE drop-in & reset
	var client_stage_script: GDScript = ResourceLoader.load("res://mods_mortar_roulette/mortar_roulette_game.gd") as GDScript
	var client_stage: Node3D = client_stage_script.new()
	client_stage._is_self_test = true
	client_stage._standalone_mode = true
	root.add_child(client_stage)
	var seeded_roster: Array = []
	for raw_r4 in roster4:
		var rc: Dictionary = (raw_r4 as Dictionary).duplicate()
		rc["match_seed"] = 777123
		rc["round_number"] = 0
		seeded_roster.append(rc)
	client_stage.start_round(seeded_roster)
	if not _expect(client_stage._map_seed == 777123, "start_round must honor shared match_seed from roster on clients"):
		return
	client_stage._is_server_sim = false
	client_stage._local_net_id = 2
	client_stage._player_rigs[2] = {"drop_in_timer": 0.0}
	client_stage._player_rigs[5] = {"drop_in_timer": 0.0}

	# Advance host into R2 (round_idx = 1) CHOOSE -> client receives CHOOSE snapshot & banner
	stage4.begin_round_for_test(1, 5.0)
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	if not _expect(client_stage._phase == client_stage.PH_CHOOSE and client_stage._round_idx == 1 and not client_stage._banner_text.is_empty(), "Client entering R2 CHOOSE must set localized round banner"):
		return

	# Player 2 never submits -> host enters DASH (applies fallback) -> client mirrors fallback move_cell & shows SCRAMBLE banner
	stage4.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true)
	stage4.submit_full_choice_for_test(3, Vector2i(2, 2), Vector2i(1, 1), true)
	stage4.advance_to_dash_for_test()
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	var auth_p2_move: Vector2i = (stage4.get_player_state(2)["move_cell"]) as Vector2i
	if not _expect(client_stage._local_move_cell == auth_p2_move and client_stage._local_locked and client_stage._banner_text.contains("SCRAMBLE"), "Client timeout in PH_CHOOSE must mirror host fallback move_cell into HUD chips and show SCRAMBLE banner"):
		return

	# Host enters INCOMING -> client mirrors bomb_cell & shows INCOMING banner
	stage4.advance_to_incoming_for_test()
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	var auth_p2_bomb: Vector2i = (stage4.get_player_state(2)["bomb_cell"]) as Vector2i
	if not _expect(client_stage._local_bomb_cell == auth_p2_bomb and client_stage._banner_text.contains("INCOMING"), "Client PH_INCOMING must mirror host fallback bomb_cell and show INCOMING banner"):
		return

	# Out-of-order reliable _rpc_impact_resolution arrives BEFORE PH_IMPACT snapshot -> must NOT mutate _craters early,
	# and when PH_IMPACT arrives it must localize the impact banner into the client's own locale (EN) even if host sent CN!
	client_stage._rpc_impact_resolution(1, [{"kind": "crater", "cell": Vector2i(1, 1)}], "叠炸穿坑! 永久熔炉洞!", Color.ORANGE, false, [Vector2i(1, 1)])
	if not _expect(not client_stage._craters.has(Vector2i(1, 1)), "Early _rpc_impact_resolution during PH_INCOMING must defer crater mutation until PH_IMPACT"):
		return

	# Now PH_IMPACT snapshot arrives -> deferred crater applies, banner localizes to EN, and blasted player state updates
	(stage4._players[2] as Dictionary)["cell"] = Vector2i(1, 1) # ensure P2 is blasted on (1,1)
	stage4.advance_to_impact_for_test()
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	if not _expect(client_stage._craters.has(Vector2i(1, 1)) and client_stage._banner_text.contains("DECK BREACHED") and bool((client_stage._players[2] as Dictionary)["round_blasted"]) and not bool((client_stage._players[5] as Dictionary)["alive"]), "Client PH_IMPACT must apply deferred craters, localize banner to client locale, and sync blasted/disconnect state"):
		return

	# Out-of-order teammate hint for Round 3 (round_idx = 2) arrives while client is still in R2 PH_IMPACT
	client_stage._rpc_teammate_move_hint(2, 1, Vector2i(3, 0))
	if not _expect(not client_stage._teammate_move_hints.has(1), "Future-round teammate hint must stay buffered until round transition"):
		return

	# Advance host to Round 3 (round_idx = 2) CHOOSE -> client triggers drop_in_timer for blasted P2, resets per-round fields, and replays buffered hint!
	stage4._round_idx = 2
	stage4._begin_choose_phase()
	# Stale round_idx=1 submit RPC arriving on host during round_idx=2 must be ignored without corrupting P1's round_idx=2 submit_seq or selection
	stage4.submit_step1_for_test(1, Vector2i(2, 0))
	stage4._rpc_submit_step1(1, 99, Vector2i(0, 0))
	if not _expect(int((stage4._players[1] as Dictionary)["submit_seq"]) == 0 and (stage4._players[1] as Dictionary)["move_cell"] == Vector2i(2, 0), "Stale-round _rpc_submit_step1 must be ignored without overwriting current round state"):
		return
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	var p2_c: Dictionary = client_stage._players[2] as Dictionary
	var rig2_drop: float = float((client_stage._player_rigs[2] as Dictionary).get("drop_in_timer", 0.0))
	if not _expect(
		rig2_drop > 0.40
		and not bool(p2_c["round_blasted"])
		and int(p2_c["round_delta"]) == 0
		and (p2_c["move_cell"] as Vector2i) == Vector2i(-1, -1)
		and client_stage._teammate_move_hints.get(1, Vector2i(-1, -1)) == Vector2i(3, 0),
		"Client PH_IMPACT->PH_CHOOSE must trigger respawn drop-in, reset per-round state, and replay buffered teammate hints (drop=%.2f hint=%s)" % [rig2_drop, str(client_stage._teammate_move_hints)]
	):
		return

	# Client _rpc_round_end arriving while previous _banner_timer > 0 must update _banner_text/_banner_timer so winner banner is not overwritten next frame
	client_stage._banner_text = "STALE IMPACT BANNER"
	client_stage._banner_timer = 1.5
	client_stage._rpc_round_end({1: 9, 2: 9}, [{"nickname": "R1", "gold": 200}], "", 2)
	if not _expect(client_stage._banner_text != "STALE IMPACT BANNER" and client_stage._banner_timer > 2.0, "Client _rpc_round_end must overwrite _banner_text and refresh _banner_timer"):
		return
	client_stage.free()

	# Finish 4-team match (T2=8+1=9, T1=6+1=7, T4=4+1=5, T3=2+0=2)
	(stage4._players[1] as Dictionary)["total_gold"] = 140
	(stage4._players[2] as Dictionary)["total_gold"] = 120
	(stage4._players[3] as Dictionary)["total_gold"] = 200
	(stage4._players[4] as Dictionary)["total_gold"] = 180
	(stage4._players[5] as Dictionary)["total_gold"] = 50
	(stage4._players[6] as Dictionary)["total_gold"] = 0
	(stage4._players[7] as Dictionary)["total_gold"] = 100
	(stage4._players[8] as Dictionary)["total_gold"] = 80
	stage4._finish_match()
	if not _expect(
		int(_last_round_scores.get(3, -1)) == 9 and int(_last_round_scores.get(4, -1)) == 9
		and int(_last_round_scores.get(1, -1)) == 7 and int(_last_round_scores.get(2, -1)) == 7
		and int(_last_round_scores.get(7, -1)) == 5 and int(_last_round_scores.get(8, -1)) == 5
		and int(_last_round_scores.get(5, -1)) == 2 and int(_last_round_scores.get(6, -1)) == 2,
		"4-team final scores must rank teams cleanly (got %s)" % str(_last_round_scores)
	):
		return
	mg4.free()

	# 5. Hub v3 end-to-end: FFA & 2/3/4-team unlocked, Local Couch MUST BE EXCLUDED
	tp.set_team_mode(0)
	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	var mp := Node.new()
	game_node.minigame_parent = mp
	root.add_child(mp)
	root.add_child(game_node)
	game_node.generate_session_playlist()
	if not _expect(game_node.session_minigame_list.has(mr_slot), "Online FFA playlist must include mortar-roulette"):
		return

	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var item_mr := MinigameListItem.new()
	item_mr.minigame_identifier = mr_slot
	pl_node.all_minigames_list_items.append(item_mr)
	root.add_child(pl_node)
	if not _expect(not bool(item_mr.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in online FFA"):
		return

	# Local couch check -> MUST EXCLUDE mortar-roulette
	var gm_node: Node = root.get_node("GameManager")
	gm_node.set("local_game", true)
	var local_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_node = local_script.new()
	var mp_local := Node.new()
	local_node.minigame_parent = mp_local
	root.add_child(mp_local)
	root.add_child(local_node)
	local_node.generate_session_playlist()
	if not _expect(not local_node.session_minigame_list.has(mr_slot), "local couch playlist must EXCLUDE allow_local_couch=false mortar-roulette"):
		return
	gm_node.set("local_game", false)

	for t_mode in [2, 3, 4]:
		tp.set_team_mode(t_mode)
		for tid in range(1, t_mode + 1):
			tp.assign_player_team(tid, tid)
		if not _expect(not bool(item_mr.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in %d-team mode" % t_mode):
			return
		game_node.generate_session_playlist()
		if not _expect(game_node.session_minigame_list.has(mr_slot), "%d-team playlist must include mortar-roulette" % t_mode):
			return

	tp.set_team_mode(0)
	game_node.load_minigame(mr_slot, false, 1)
	if not _expect(game_node.minigame != null and game_node.minigame.is_inside_tree() and game_node.minigame.has_node("Stage") and game_node.minigame.get_node("Stage").is_inside_tree(), "override_game.load_minigame must attach dynamic mortar-roulette slot and Stage"):
		return

	var picker_script := ResourceLoader.load("res://minigames/intermission_new/components/intermission_game_picker.gd") as GDScript
	var picker_node = picker_script.new()
	var im_mgr := Node.new()
	var im_script := GDScript.new()
	im_script.source_code = "extends Node\nvar minigame_icon_resource_array: Array = []\nvar game = null\n"
	im_script.reload()
	im_mgr.set_script(im_script)
	im_mgr.game = game_node
	picker_node.intermission_manager = im_mgr
	var icon_stub_script := GDScript.new()
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 7\n" % mr_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	var found_icon_res: bool = false
	for res in im_mgr.minigame_icon_resource_array:
		if int(res.identifier) == mr_slot:
			found_icon_res = true
			break
	if not _expect(found_icon_res, "override_picker must register Intermission_IconResource for dynamic slot"):
		return
	picker_node.pick_next_game(mr_slot, 0)
	if not _expect(int(game_node.session_next_minigame_identifier) == mr_slot and int(picker_node.last_moved_grid_idx) == 7, "override_picker.pick_next_game must preserve mortar-roulette slot"):
		return

	print("MORTAR_ROULETTE_TEAM_INTEGRATION_PASSED slot=%d" % mr_slot)
	backend_node.free()
	net_node.set("active_backend", null)
	im_mgr.minigame_icon_resource_array.clear()
	item_mr.add_button.free()
	item_mr.name_label.free()
	item_mr.minigame_icon.free()
	item_mr.free()
	picker_node.free()
	im_mgr.free()
	pl_node.free()
	local_node.free()
	mp_local.free()
	game_node.free()
	mp.free()
	lobby.free()
	mr.free()
	tp.free()
	core.free()
	for meta_key in ["_mpm_custom_minigames", "_mpm_custom_minigames_hub", "mpm_core", "mpm_team_party", "mpm_lobby_ui_coordinator_v2"]:
		if Engine.has_meta(meta_key):
			Engine.remove_meta(meta_key)
	loader._regs.clear()
	loader._kept.clear()
	await process_frame
	await process_frame
	quit(0)
