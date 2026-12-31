extends SceneTree

## Integration test for Factory Impostor + mpm-core + team-party:
## - Dynamic Hub v3 slot (>= 1000) & trilingual metadata + 256x256 Texture2D icon
## - MpmFxPool integration, replay safety & strict OmniLight3D <= 2 cap
## - "both" admission gating matrix with allow_local_couch = false hard-block
## - Team Party live HUD stats, friendly-fire punch immunity, directed private teammate_actor_ids (zero enemy leaks),
##   secret possession respawn teammate-ID refresh & synchronized scores/wins in 2-team & 4-team (8P 18x12) modes
## - Public snapshot privacy & client RPC round-trip
## - Hub v3 playlist/game/local_game/picker inclusion in FFA & team modes and exclusion in local couch

var _last_round_scores: Dictionary = {}


func _fail(msg: String) -> void:
	push_error("FACTORY_IMPOSTOR_TEAM_TEST_FAIL: " + msg)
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
	var fi = loader.compile(loader.dir_of("factory-impostor").path_join("main.gd")).new()
	root.add_child(core)
	root.add_child(tp)
	root.add_child(fi)

	core._mod_init(loader)
	tp._mod_init(loader)
	fi._mod_init(loader)
	core._mod_ready(loader)
	tp._mod_ready(loader)
	fi._mod_ready(loader)

	# 1. Dynamic Hub v3 slot >= 1000 & 256x256 Texture2D icon
	var custom_map: Dictionary = loader.registry("custom_minigames")
	var fi_slot: int = -1
	var fi_spec: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary and str((sp as Dictionary).get("mod_id", "")) == "factory-impostor":
			fi_slot = int(k)
			fi_spec = sp as Dictionary
			break
	if not _expect(fi_slot >= 1000, "factory-impostor must receive dynamic Hub v3 slot >= 1000, got %d" % fi_slot):
		return
	var fi_icon = fi_spec.get("icon_texture", null)
	if not _expect(fi_icon is Texture2D and (fi_icon as Texture2D).get_size() == Vector2(256, 256), "factory-impostor must register a 256x256 Texture2D icon"):
		return

	# 1b. FX pool + MpmFxPool integration, replay safety & max-2 OmniLight3D cap
	var fx_script: GDScript = ResourceLoader.load("res://mods_factory_impostor/fx_pool.gd") as GDScript
	var fx_pool = fx_script.new()
	var fx_parent1 := Node3D.new()
	root.add_child(fx_parent1)
	fx_pool.setup(fx_parent1, true)
	if not _expect(fx_pool._core_pool != null and fx_pool._omni_lights.size() == 2, "fx_pool must hook MpmFxPool and enforce OmniLight3D cap of 2"):
		return
	fx_pool.trigger_clock_alert_wave(Vector3.ZERO, 2.0)
	fx_pool.tick(0.05)
	fx_pool.clear_all()
	fx_parent1.free()

	var fx_parent2 := Node3D.new()
	root.add_child(fx_parent2)
	fx_pool.setup(fx_parent2, true)
	fx_pool.warmup_in_frustum(Vector3.ZERO)
	fx_pool.tick(0.016)
	fx_pool.tick(0.016)
	if not _expect(not (fx_pool._waves[0]["node"] as Node3D).visible and not (fx_pool._springs[0]["node"] as Node3D).visible, "Warmup FX nodes must reset hidden after warmup frames"):
		return
	fx_pool.clear_all()
	fx_parent2.free()

	# 2. "both" admission gating matrix with allow_local_couch = false
	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var res_ffa: Dictionary = sdk.evaluate_minigame_eligibility(fi_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 4})
	if not _expect(bool(res_ffa["eligible"]), "FFA online 4P must be eligible for factory-impostor"):
		return

	var res_local: Dictionary = sdk.evaluate_minigame_eligibility(fi_spec, {"is_local": true, "team_enabled": false, "team_count": 0, "total_players": 2})
	if not _expect(not bool(res_local["eligible"]) and bool(res_local["hard_blocked"]) and str(res_local["reason_key"]) == "local_unsupported", "Local couch must hard-block factory-impostor with local_unsupported"):
		return

	var res_1p: Dictionary = sdk.evaluate_minigame_eligibility(fi_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 1})
	if not _expect(not bool(res_1p["eligible"]) and bool(res_1p["soft_warning"]) and str(res_1p["reason_key"]) == "needs_more_players", "1 player must soft-warn needs_more_players"):
		return

	var res_5teams: Dictionary = sdk.evaluate_minigame_eligibility(fi_spec, {"is_local": false, "team_enabled": true, "team_count": 5, "total_players": 10})
	if not _expect(bool(res_5teams["eligible"]), "'both' factory-impostor must remain eligible with 5 teams via FFA fallback"):
		return

	for ok_ctx in [
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 2},
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 8},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 4, "teams": {1: 1, 2: 1, 3: 2, 4: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 3, "total_players": 6, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}},
		{"is_local": false, "team_enabled": true, "team_count": 4, "total_players": 8, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 4}},
	]:
		var res_ok: Dictionary = sdk.evaluate_minigame_eligibility(fi_spec, ok_ctx)
		if not _expect(bool(res_ok["eligible"]), "valid online FFA/2-4 team config must be eligible: " + str(ok_ctx)):
			return

	# 3. Team Party state + Factory Impostor 2v2 Stage live HUD, friendly immunity, directed teammate IDs & scoring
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

	var packed: PackedScene = fi_spec["packed_scene"] as PackedScene
	var minigame_inst: Node = packed.instantiate()
	root.add_child(minigame_inst)
	var stage: Node3D = minigame_inst.get_node("Stage") as Node3D
	stage.round_finished.connect(Callable(self, "_on_round_finished"))

	# Idle Stage before start_round() must NEVER tick or finish an empty match
	for _idle in range(120):
		stage._process(0.05)
	if not _expect(not bool(stage._match_started) and is_zero_approx(float(stage._srv_time)) and _last_round_scores.is_empty(), "Idle Stage before start_round() must not advance timers or emit round_finished"):
		return

	var roster2 := [
		{"id": 0, "network_id": 1, "nickname": "A1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster2, true, 20261231, false)
	stage.start_play_for_test(40.0)

	if not _expect(bool(minigame_inst.get_meta(&"mpm_custom_team_game", false)), "mpm_custom_team_game meta must be set on parent in team mode"):
		return
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("alive", 0)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("alive", 0)) == 2, "team-party HUD must see 2 alive per team"):
		return

	# Friendly punch immunity + rival catch + secret respawn refreshes teammate's private actor_id!
	var a1_aid: int = int(stage.get_player_state(1)["actor_id"])
	var a2_aid: int = int(stage.get_player_state(2)["actor_id"])
	var b1_aid: int = int(stage.get_player_state(3)["actor_id"])
	for raw_aid in stage._actor_order:
		var aid: int = int(raw_aid)
		if aid != a1_aid and aid != a2_aid and aid != b1_aid:
			(stage._actors[aid] as Dictionary)["pos"] = Vector3(5.2, 0.0, 3.8)
	# A1 punches teammate A2 -> immune!
	(stage._actors[a1_aid] as Dictionary)["pos"] = Vector3(-1.5, 0.0, 0.0)
	(stage._actors[a1_aid] as Dictionary)["yaw"] = 0.0
	(stage._actors[a2_aid] as Dictionary)["pos"] = Vector3(-1.5, 0.0, 0.95)
	(stage._actors[b1_aid] as Dictionary)["pos"] = Vector3(1.5, 0.0, 0.0)
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	if not _expect(bool(stage.get_player_state(2)["alive"]) and float(stage.get_actor_state(a1_aid)["alarm_timer"]) <= 0.0, "Friendly punch on teammate A2 must not KO A2 or raise alarm"):
		return

	# Now A1 catches rival B1 -> B1 knocked out (+80), Team 2 alive temporarily drops to 1, then respawns onto new dummy!
	(stage._players[1] as Dictionary)["punch_cd"] = 0.0
	(stage._actors[a1_aid] as Dictionary)["pos"] = Vector3(1.5, 0.0, -0.95)
	(stage._actors[a1_aid] as Dictionary)["yaw"] = 0.0
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	var hud_mid: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int(stage.get_player_state(1)["total_gold"]) == 80 and int((hud_mid.get(2, {}) as Dictionary).get("alive", -1)) == 1, "KO'ing B1 must award +80 and update team-party HUD Team 2 alive=1 during 2.5s KO"):
		return

	stage._last_sent_private_identities.clear()
	for _s in range(52):
		stage.step_simulation(0.05)
	var b1_new_aid: int = int(stage.get_player_state(3)["actor_id"])
	var b2_notified_new_b1: bool = false
	for raw_pkt in stage._last_sent_private_identities:
		var pkt: Dictionary = raw_pkt as Dictionary
		if int(pkt["to"]) == 4 and (pkt["teammate_actor_ids"] as Array).has(b1_new_aid):
			b2_notified_new_b1 = true
	if not _expect(b1_new_aid != b1_aid and b2_notified_new_b1, "After B1 secret possession respawn, teammate B2 must receive updated private teammate_actor_id"):
		return

	# Team 1 leads gold (300) with 1 disconnected member, Team 2 trails (150) -> Team 1 wins!
	(stage._players[1] as Dictionary)["total_gold"] = 300
	(stage._players[2] as Dictionary)["total_gold"] = 0
	stage.player_disconnected(2)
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

	# 3b. Official initialize() marks Lobby Bots is_ai=true while keeping high-ID humans is_ai=false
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

	# 4. 4-team (2v2v2v2, 8P -> 18x12 workshop + 18 NPCs = 26 actors): privacy, client snapshot sync & 4-team scores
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
	if not _expect(stage4._actors.size() == 26 and (stage4._layout["size"] as Vector2) == Vector2(18.0, 12.0), "8P 4-team match must configure 18x12 workshop with 26 total actors"):
		return
	stage4.start_play_for_test(40.0)

	# Player 5 disconnects -> Team 3 alive becomes 1 in team-party HUD
	stage4.player_disconnected(5)
	var hud4: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud4.get(3, {}) as Dictionary).get("alive", -1)) == 1 and int((hud4.get(2, {}) as Dictionary).get("alive", 0)) == 2, "Disconnecting player 5 must update team-party HUD alive=1 for Team 3"):
		return

	# Client snapshot, zero-leak memory verification, directed private identity, and reliable end unmasking round-trip
	var client_stage_script: GDScript = ResourceLoader.load("res://mods_factory_impostor/factory_impostor_game.gd") as GDScript
	var client_holder := Node.new()
	root.add_child(client_holder)
	var client_stage: Node3D = client_stage_script.new()
	client_stage._is_self_test = true
	client_stage._standalone_mode = false
	client_stage._is_server_sim = false
	client_stage._local_net_id = 3
	client_holder.add_child(client_stage)
	var seeded_roster: Array = []
	for raw_r4 in roster4:
		var rc: Dictionary = (raw_r4 as Dictionary).duplicate()
		rc["match_seed"] = 991122
		seeded_roster.append(rc)
	client_stage._setup_match_local(991122, seeded_roster, false)
	if not _expect(client_stage._map_seed == 991122, "client setup must honor shared match_seed"):
		return
	# Anti-cheat: remote client RAM must have ZERO owner_nid and ZERO player->actor_id mapping!
	var client_leaked: bool = false
	for raw_ca in client_stage._actors.values():
		if int((raw_ca as Dictionary).get("owner_nid", 0)) != 0:
			client_leaked = true
			break
	for raw_cp in client_stage._players.values():
		if int((raw_cp as Dictionary).get("actor_id", 0)) != 0:
			client_leaked = true
			break
	if not _expect(not client_leaked, "Remote client must NEVER reconstruct owner_nid or player actor_ids from match_seed"):
		return
	var pub_snap4: Dictionary = stage4.get_public_snapshot_for_test()
	client_stage._rpc_public_snapshot(pub_snap4)
	var b1_s4_aid: int = int(stage4.get_player_state(3)["actor_id"])
	var b2_s4_aid: int = int(stage4.get_player_state(4)["actor_id"])
	client_stage._rpc_private_identity(b1_s4_aid, 1.6, 0.0, 0.5, 0.0, [b2_s4_aid])
	if not _expect(client_stage._local_actor_id == b1_s4_aid and client_stage._local_teammate_actor_ids == [b2_s4_aid] and client_stage._phase == client_stage.PH_PLAY, "Client must apply public snapshot and directed private identity cleanly"):
		return
	# Reliable _rpc_round_end must unmask players even without a final unreliable snapshot
	client_stage._rpc_round_end({3: 9, 4: 9}, [{"nickname": "B1", "gold": 200}], "", 2, {b1_s4_aid: 3, b2_s4_aid: 4})
	if not _expect(int((client_stage._actors[b1_s4_aid] as Dictionary)["exposed_nid"]) == 3 and int((client_stage._actors[b2_s4_aid] as Dictionary)["exposed_nid"]) == 4, "Reliable _rpc_round_end must unmask players on remote clients"):
		return
	client_holder.free()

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
	if not _expect(game_node.session_minigame_list.has(fi_slot), "Online FFA playlist must include factory-impostor"):
		return

	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var item_fi := MinigameListItem.new()
	item_fi.minigame_identifier = fi_slot
	pl_node.all_minigames_list_items.append(item_fi)
	root.add_child(pl_node)
	if not _expect(not bool(item_fi.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in online FFA"):
		return

	# Local couch check -> MUST EXCLUDE factory-impostor
	var gm_node: Node = root.get_node("GameManager")
	gm_node.set("local_game", true)
	var local_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_node = local_script.new()
	var mp_local := Node.new()
	local_node.minigame_parent = mp_local
	root.add_child(mp_local)
	root.add_child(local_node)
	local_node.generate_session_playlist()
	if not _expect(not local_node.session_minigame_list.has(fi_slot), "local couch playlist must EXCLUDE allow_local_couch=false factory-impostor"):
		return
	gm_node.set("local_game", false)

	for t_mode in [2, 3, 4]:
		tp.set_team_mode(t_mode)
		for tid in range(1, t_mode + 1):
			tp.assign_player_team(tid, tid)
		if not _expect(not bool(item_fi.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in %d-team mode" % t_mode):
			return
		game_node.generate_session_playlist()
		if not _expect(game_node.session_minigame_list.has(fi_slot), "%d-team playlist must include factory-impostor" % t_mode):
			return

	tp.set_team_mode(0)
	game_node.load_minigame(fi_slot, false, 1)
	if not _expect(game_node.minigame != null and game_node.minigame.is_inside_tree() and game_node.minigame.has_node("Stage") and game_node.minigame.get_node("Stage").is_inside_tree(), "override_game.load_minigame must attach dynamic factory-impostor slot and Stage"):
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
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 7\n" % fi_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	var found_icon_res: bool = false
	for res in im_mgr.minigame_icon_resource_array:
		if int(res.identifier) == fi_slot:
			found_icon_res = true
			break
	if not _expect(found_icon_res, "override_picker must register Intermission_IconResource for dynamic slot"):
		return
	picker_node.pick_next_game(fi_slot, 0)
	if not _expect(int(game_node.session_next_minigame_identifier) == fi_slot and int(picker_node.last_moved_grid_idx) == 7, "override_picker.pick_next_game must preserve factory-impostor slot"):
		return

	print("FACTORY_IMPOSTOR_TEAM_INTEGRATION_PASSED slot=%d" % fi_slot)
	backend_node.free()
	net_node.set("active_backend", null)
	im_mgr.minigame_icon_resource_array.clear()
	item_fi.add_button.free()
	item_fi.name_label.free()
	item_fi.minigame_icon.free()
	item_fi.free()
	picker_node.free()
	im_mgr.free()
	pl_node.free()
	local_node.free()
	mp_local.free()
	game_node.free()
	mp.free()
	lobby.free()
	fi.free()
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
