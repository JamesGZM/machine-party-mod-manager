extends SceneTree

## Integration test for Catwalk Shove + mpm-core + team-party:
## - Dynamic Hub v3 slot (>= 1000) & 256x256 monochrome CRT icon
## - MpmFxPool warmup/clear_all replay safety & strictly 2 pooled abyss lights
## - "both" admission gating matrix with allow_local_couch = false hard-block
## - Team Party live HUD stats, no-friendly-shove, teammate +15% speed boost,
##   synchronized squad scores & win counter in 2-team & 4-team (2v2v2v2) modes
## - Anti-cheat snapshot privacy (never leaks unrevealed safe_side) + client sync
## - Hub v3 playlist/game/local_game/picker inclusion in FFA & team modes and exclusion in local couch

var _last_round_scores: Dictionary = {}


func _fail(msg: String) -> void:
	push_error("CATWALK_SHOVE_TEAM_TEST_FAIL: " + msg)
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
	var cs = loader.compile(loader.dir_of("catwalk-shove").path_join("main.gd")).new()
	root.add_child(core)
	root.add_child(tp)
	root.add_child(cs)

	core._mod_init(loader)
	tp._mod_init(loader)
	cs._mod_init(loader)
	core._mod_ready(loader)
	tp._mod_ready(loader)
	cs._mod_ready(loader)

	# 1. Dynamic Hub v3 slot >= 1000 & 256x256 icon
	var custom_map: Dictionary = loader.registry("custom_minigames")
	var cs_slot: int = -1
	var cs_spec: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary and str((sp as Dictionary).get("mod_id", "")) == "catwalk-shove":
			cs_slot = int(k)
			cs_spec = sp as Dictionary
			break
	if not _expect(cs_slot >= 1000, "catwalk-shove must receive dynamic Hub v3 slot >= 1000, got %d" % cs_slot):
		return
	var cs_icon = cs_spec.get("icon_texture", null)
	if not _expect(cs_icon is Texture2D and (cs_icon as Texture2D).get_size() == Vector2(256, 256), "catwalk-shove must register a 256x256 Texture2D icon"):
		return

	# 1b. FX pool backed by MpmFxPool: warmup, 2-light cap, clear_all replay safety
	var fx_script: GDScript = ResourceLoader.load("res://mods_catwalk_shove/fx_pool.gd") as GDScript
	var fx_pool = fx_script.new()
	var fx_p1 := Node3D.new()
	root.add_child(fx_p1)
	fx_pool.setup(fx_p1, 8)
	if not _expect(fx_pool._core_pool != null and (fx_pool._abyss_lights as Array).size() == 2, "fx_pool must acquire MpmFxPool and cap abyss OmniLight3Ds at 2"):
		return
	fx_pool.trigger_shove_burst(Vector3.ZERO, 0.0)
	fx_pool.trigger_plate_snap(Vector3(1.6, 0.0, -3.0))
	fx_pool.trigger_furnace_splash(Vector3(1.6, 0.0, -3.0))
	fx_pool.tick(0.05)
	fx_pool.clear_all()
	fx_p1.free()

	var fx_p2 := Node3D.new()
	root.add_child(fx_p2)
	fx_pool.setup(fx_p2, 8)
	fx_pool.warmup_in_frustum(Vector3.ZERO)
	fx_pool.tick(0.016)
	if not _expect(
		(fx_pool._shove_rings[0]["node"] as Node3D).visible
		and (fx_pool._scrap_bursts[0]["node"] as Node3D).visible
		and (fx_pool._furnace_splashes[0]["node"] as Node3D).visible
		and (fx_pool._jump_dusts[0]["node"] as Node3D).visible
		and (fx_pool._gold_fountains[0]["node"] as Node3D).visible,
		"All 5 FX pools must stay visible through the first warmup tick"
	):
		return
	fx_pool.tick(0.016)
	if not _expect(
		not (fx_pool._shove_rings[0]["node"] as Node3D).visible
		and not (fx_pool._gold_fountains[0]["node"] as Node3D).visible,
		"Warmup FX nodes must hide cleanly after warmup completes"
	):
		return
	fx_pool.clear_all()
	fx_p2.free()

	# 2. "both" admission gating matrix with allow_local_couch = false
	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var res_ffa: Dictionary = sdk.evaluate_minigame_eligibility(cs_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 4})
	if not _expect(bool(res_ffa["eligible"]), "FFA online 4P must be eligible for catwalk-shove"):
		return
	var res_local: Dictionary = sdk.evaluate_minigame_eligibility(cs_spec, {"is_local": true, "team_enabled": false, "team_count": 0, "total_players": 2})
	if not _expect(not bool(res_local["eligible"]) and bool(res_local["hard_blocked"]) and str(res_local["reason_key"]) == "local_unsupported", "Local couch must hard-block catwalk-shove"):
		return
	for ok_ctx in [
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 2},
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 8},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 4, "teams": {1: 1, 2: 1, 3: 2, 4: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 4, "total_players": 8, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 4}},
	]:
		var res_ok: Dictionary = sdk.evaluate_minigame_eligibility(cs_spec, ok_ctx)
		if not _expect(bool(res_ok["eligible"]), "Valid online FFA/team config must be eligible: " + str(ok_ctx)):
			return

	# 3. Team Party 2v2 Stage: idle guard, HUD live stats, no-friendly-shove, teammate 0.15s boost, score sync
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

	var packed: PackedScene = cs_spec["packed_scene"] as PackedScene
	var mg_inst: Node = packed.instantiate()
	root.add_child(mg_inst)
	var stage: Node3D = mg_inst.get_node("Stage") as Node3D
	stage.round_finished.connect(Callable(self, "_on_round_finished"))

	# Idle guard before start_round()
	for _idle in range(120):
		stage._process(0.05)
	if not _expect(not bool(stage._match_started) and is_zero_approx(float(stage._srv_time)) and _last_round_scores.is_empty(), "Idle Stage before start_round must not advance timers or finish"):
		return

	var roster2 := [
		{"id": 0, "network_id": 1, "nickname": "A1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster2, true, 20261231, false)
	stage.enter_race_for_test()

	if not _expect(bool(mg_inst.get_meta(&"mpm_custom_team_game", false)), "mpm_custom_team_game meta must be set on parent in team mode"):
		return
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("alive", 0)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("alive", 0)) == 2, "team-party HUD must see 2 alive per team"):
		return

	# Friendly shove ignored; rival in same cone gets shoved into ST_STUNNED with 7.8 m/s knockback!
	stage.place_player_for_test(1, Vector3(0.0, 0.0, -0.30), 0.0)
	stage.place_player_for_test(2, Vector3(-0.20, 0.0, -1.05), 0.0) # Teammate in cone
	stage.place_player_for_test(3, Vector3(0.20, 0.0, -1.05), 0.0) # Enemy in cone
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	if not _expect(int((stage._players[2] as Dictionary)["state"]) == int(stage.C.ST_RUN), "Team mode must NOT shove teammate in cone"):
		return
	if not _expect(int((stage._players[3] as Dictionary)["state"]) == int(stage.C.ST_STUNNED) and ((stage._players[3] as Dictionary)["shove_vel"] as Vector3).length() > 6.5, "Team mode must shove enemy rival in cone with 7.8 m/s knockback"):
		return

	# Teammate finish boost check (+15% move speed = 5.29 m/s)
	var fin_z: float = float(stage.C.finish_line_z(stage._bridge_rows))
	stage.place_player_for_test(1, Vector3(0.0, 0.0, fin_z + 0.20), 0.0)
	stage.set_player_input_for_test(1, Vector2(0.0, -1.0), false)
	for _fi in range(6):
		stage.step_simulation(0.05)
	if not _expect(int((stage._players[1] as Dictionary)["state"]) == int(stage.C.ST_FINISHED), "Teammate 1 must finish across Finish Line"):
		return
	stage.set_row_safe_side_for_test(1, int(stage.C.SIDE_LEFT))
	stage.place_player_for_test(2, Vector3(-1.30, 0.0, -0.50), 0.0)
	stage.set_player_input_for_test(2, Vector2(0.0, -1.0), false)
	for _bi in range(8):
		stage.step_simulation(0.05)
	var r2_spd: float = ((stage._players[2] as Dictionary)["vel"] as Vector3).length()
	if not _expect(r2_spd >= float(stage.C.MOVE_SPEED) * 1.12, "Squadmate must receive +15%% move speed boost once teammate crosses Finish (got %.2f)" % r2_spd):
		return

	# Score sync & team-party win counter
	(stage._players[1] as Dictionary)["score"] = 220
	(stage._players[2] as Dictionary)["score"] = 90
	(stage._players[3] as Dictionary)["score"] = 60
	(stage._players[4] as Dictionary)["score"] = 30
	stage._finish_match()
	if not _expect(
		int(_last_round_scores.get(1, -1)) == 5 and int(_last_round_scores.get(2, -1)) == 5
		and int(_last_round_scores.get(3, -1)) == 3 and int(_last_round_scores.get(4, -1)) == 3,
		"2v2 synced scores must credit winning Team 1 = 5 and Team 2 = 3 (got %s)" % str(_last_round_scores)
	):
		return
	if not _expect(int(tp._hud_wins.get(1, 0)) == 1 and int(tp._hud_wins.get(2, 0)) == 0, "team-party win counter must credit ONLY Team 1"):
		return
	mg_inst.free()

	# 4. Official initialize() lobby-bot vs high-ID human distinction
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

	# 5. 4-team (2v2v2v2) Stage: anti-cheat snapshot round-trip + disconnect HUD sync + 4-team scoring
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
	stage4.enter_race_for_test()

	# Snapshot must hide safe_side on unrevealed rows and sync cleanly to client stage
	var net_snap: Dictionary = stage4._build_snapshot()
	var row1_snap: Dictionary = (net_snap["rows"] as Array)[1] as Dictionary
	if not _expect(not row1_snap.has("safe_side") and int(row1_snap["revealed_safe"]) == -1, "4-team snapshot must not expose safe_side for unrevealed rows"):
		return

	stage4.player_disconnected(5)
	var hud4: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud4.get(3, {}) as Dictionary).get("alive", -1)) == 1 and int((hud4.get(2, {}) as Dictionary).get("alive", 0)) == 2, "Disconnecting player 5 must update team-party HUD alive=1 for Team 3"):
		return

	# Client snapshot round-trip
	var client_script: GDScript = ResourceLoader.load("res://mods_catwalk_shove/catwalk_shove_game.gd") as GDScript
	var client_stage: Node3D = client_script.new()
	client_stage._is_self_test = true
	client_stage._standalone_mode = true
	root.add_child(client_stage)
	client_stage._is_server_sim = false
	client_stage._setup_match_local(0, 20261231, roster4, false)
	client_stage._rpc_state_snapshot(stage4._build_snapshot())
	if not _expect(not bool((client_stage._players[5] as Dictionary)["alive"]) and int(client_stage._phase) == stage4.PH_RACE, "Client snapshot must sync phase & disconnect status"):
		return
	client_stage.free()

	(stage4._players[1] as Dictionary)["score"] = 140
	(stage4._players[2] as Dictionary)["score"] = 120
	(stage4._players[3] as Dictionary)["score"] = 200
	(stage4._players[4] as Dictionary)["score"] = 180
	(stage4._players[5] as Dictionary)["score"] = 30
	(stage4._players[6] as Dictionary)["score"] = 0
	(stage4._players[7] as Dictionary)["score"] = 100
	(stage4._players[8] as Dictionary)["score"] = 80
	stage4._finish_match()
	if not _expect(
		int(_last_round_scores.get(3, -1)) == 9 and int(_last_round_scores.get(4, -1)) == 9
		and int(_last_round_scores.get(1, -1)) == 7 and int(_last_round_scores.get(2, -1)) == 7
		and int(_last_round_scores.get(7, -1)) == 5 and int(_last_round_scores.get(8, -1)) == 5
		and int(_last_round_scores.get(5, -1)) == 2 and int(_last_round_scores.get(6, -1)) == 2,
		"4-team final scores must rank teams cleanly with all-alive bonus (got %s)" % str(_last_round_scores)
	):
		return
	mg4.free()

	# 6. Hub v3 end-to-end: online FFA & 2/3/4-team included, local couch EXCLUDED
	tp.set_team_mode(0)
	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	var mp := Node.new()
	game_node.minigame_parent = mp
	root.add_child(mp)
	root.add_child(game_node)
	game_node.generate_session_playlist()
	if not _expect(game_node.session_minigame_list.has(cs_slot), "Online FFA playlist must include catwalk-shove"):
		return

	var gm_node: Node = root.get_node("GameManager")
	gm_node.set("local_game", true)
	var local_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_node = local_script.new()
	var mp_local := Node.new()
	local_node.minigame_parent = mp_local
	root.add_child(mp_local)
	root.add_child(local_node)
	local_node.generate_session_playlist()
	if not _expect(not local_node.session_minigame_list.has(cs_slot), "Local couch playlist must EXCLUDE allow_local_couch=false catwalk-shove"):
		return
	gm_node.set("local_game", false)

	game_node.load_minigame(cs_slot, false, 1)
	if not _expect(game_node.minigame != null and game_node.minigame.is_inside_tree() and game_node.minigame.has_node("Stage"), "override_game.load_minigame must mount catwalk-shove dynamic slot"):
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
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 5\n" % cs_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	picker_node.pick_next_game(cs_slot, 0)
	if not _expect(int(game_node.session_next_minigame_identifier) == cs_slot and int(picker_node.last_moved_grid_idx) == 5, "override_picker must preserve catwalk-shove dynamic slot"):
		return

	print("CATWALK_SHOVE_TEAM_INTEGRATION_PASSED slot=%d" % cs_slot)
	backend_node.free()
	net_node.set("active_backend", null)
	im_mgr.minigame_icon_resource_array.clear()
	picker_node.free()
	im_mgr.free()
	local_node.free()
	mp_local.free()
	game_node.free()
	mp.free()
	lobby.free()
	cs.free()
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
