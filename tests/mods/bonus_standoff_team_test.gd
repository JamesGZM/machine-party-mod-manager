extends SceneTree

## Integration test for Bonus Standoff + mpm-core + team-party:
## - Dynamic Hub v2 slot (>= 1000) & trilingual metadata + Texture2D icon
## - "both" admission gating matrix with allow_local_couch = false hard-block
## - Team Party live HUD stats & synchronized Squads score + win counter in 2-team & 4-team (2v2v2v2) modes
## - Anti-cheat snapshot round-trip (PICK hides target & use_live; STANDOFF hides use_live)
## - Hub v2 playlist/game/local_game/picker inclusion in FFA & team modes and exclusion in local couch

var _last_round_scores: Dictionary = {}


func _fail(msg: String) -> void:
	push_error("BONUS_STANDOFF_TEAM_TEST_FAIL: " + msg)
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
	var bs = loader.compile(loader.dir_of("bonus-standoff").path_join("main.gd")).new()
	root.add_child(core)
	root.add_child(tp)
	root.add_child(bs)

	core._mod_init(loader)
	tp._mod_init(loader)
	bs._mod_init(loader)
	core._mod_ready(loader)
	tp._mod_ready(loader)
	bs._mod_ready(loader)

	# 1. Dynamic Hub v2 slot >= 1000 & icon
	var custom_map: Dictionary = loader.registry("custom_minigames")
	var bs_slot: int = -1
	var bs_spec: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary and str((sp as Dictionary).get("mod_id", "")) == "bonus-standoff":
			bs_slot = int(k)
			bs_spec = sp as Dictionary
			break
	if not _expect(bs_slot >= 1000, "bonus-standoff must receive dynamic Hub v2 slot >= 1000, got %d" % bs_slot):
		return
	var bs_icon = bs_spec.get("icon_texture", null)
	if not _expect(bs_icon is Texture2D and (bs_icon as Texture2D).get_size() == Vector2(256, 256), "bonus-standoff must register a 256x256 Texture2D icon"):
		return

	# 1b. FX pool setup/clear_all replay safety
	var fx_script: GDScript = ResourceLoader.load("res://mods_bonus_standoff/fx_pool.gd") as GDScript
	var fx_pool = fx_script.new()
	var fx_parent1 := Node3D.new()
	root.add_child(fx_parent1)
	fx_pool.setup(fx_parent1)
	fx_pool.update_aim_lasers([{"from": Vector3.ZERO, "to": Vector3(0.0, 1.0, 2.0), "color": Color.RED, "thickness": 0.03, "energy": 2.5}], true, Vector3.ZERO)
	fx_pool.trigger_live_shot(Vector3.ZERO, Vector3(0.0, 1.0, 2.0))
	fx_pool.tick(0.05)
	fx_pool.clear_all()
	fx_parent1.free()

	var fx_parent2 := Node3D.new()
	root.add_child(fx_parent2)
	fx_pool.setup(fx_parent2)
	fx_pool.warmup_in_frustum(Vector3.ZERO)
	fx_pool.tick(0.016)
	if not _expect(
		(fx_pool._aim_lasers[0]["node"] as Node3D).visible
		and (fx_pool._muzzle_flashes[0]["node"] as Node3D).visible
		and (fx_pool._tracers[0]["node"] as Node3D).visible
		and (fx_pool._smoke_puffs[0]["node"] as Node3D).visible
		and (fx_pool._blood_bursts[0]["node"] as Node3D).visible
		and (fx_pool._gold_sparks[0]["node"] as Node3D).visible,
		"All 6 FX categories must remain visible through the first rendered warmup tick"
	):
		return
	fx_pool.tick(0.016)
	if not _expect(
		not (fx_pool._muzzle_flashes[0]["node"] as Node3D).visible
		and not (fx_pool._gold_sparks[0]["node"] as Node3D).visible,
		"Warmup FX nodes must reset to hidden after completing warmup frames"
	):
		return
	fx_pool.trigger_blank_click(Vector3.ZERO)
	fx_pool.trigger_blood_hit(Vector3(1.0, 1.0, 0.0))
	fx_pool.trigger_gold_payout(Vector3.ZERO, Vector3(1.0, 1.0, 0.0))
	fx_pool.tick(0.05)
	if not _expect(fx_parent2.get_child_count() > 0, "fx_pool must cleanly rebuild nodes after clear_all() and setup()"):
		return
	fx_pool.clear_all()
	fx_parent2.free()

	# 2. "both" admission gating matrix with allow_local_couch = false
	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var res_ffa: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 4})
	if not _expect(bool(res_ffa["eligible"]), "FFA online 4P must be eligible for bonus-standoff"):
		return

	var res_local: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, {"is_local": true, "team_enabled": false, "team_count": 0, "total_players": 2})
	if not _expect(not bool(res_local["eligible"]) and bool(res_local["hard_blocked"]) and str(res_local["reason_key"]) == "local_unsupported", "Local couch must hard-block bonus-standoff with local_unsupported"):
		return

	var res_1p: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, {"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 1})
	if not _expect(not bool(res_1p["eligible"]) and bool(res_1p["soft_warning"]) and str(res_1p["reason_key"]) == "needs_more_players", "1 player must soft-warn needs_more_players"):
		return

	var res_5teams: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, {"is_local": false, "team_enabled": true, "team_count": 5, "total_players": 10})
	if not _expect(not bool(res_5teams["eligible"]) and bool(res_5teams["hard_blocked"]) and str(res_5teams["reason_key"]) == "team_count_out_of_range", "5 teams must hard-block bonus-standoff"):
		return

	var res_1team: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, {"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 3, "teams": {1: 1, 2: 1, 3: 1}})
	if not _expect(not bool(res_1team["eligible"]) and bool(res_1team["soft_warning"]) and str(res_1team["reason_key"]) == "needs_more_teams", "all players on 1 team must soft-warn needs_more_teams"):
		return

	for ok_ctx in [
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 2},
		{"is_local": false, "team_enabled": false, "team_count": 0, "total_players": 8},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 2, "teams": {1: 1, 2: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 4, "teams": {1: 1, 2: 1, 3: 2, 4: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 3, "total_players": 6, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}},
		{"is_local": false, "team_enabled": true, "team_count": 4, "total_players": 8, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 4}},
	]:
		var res_ok: Dictionary = sdk.evaluate_minigame_eligibility(bs_spec, ok_ctx)
		if not _expect(bool(res_ok["eligible"]), "valid online FFA/2-4 team config must be eligible: " + str(ok_ctx)):
			return

	# 3. Team Party state + Bonus Standoff 2-team Stage live HUD & score sync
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

	var packed: PackedScene = bs_spec["packed_scene"] as PackedScene
	var minigame_inst: Node = packed.instantiate()
	root.add_child(minigame_inst)
	var stage: Node3D = minigame_inst.get_node("Stage") as Node3D
	stage.round_finished.connect(Callable(self, "_on_round_finished"))

	# Regression 1: Idle Stage before start_round() must NEVER tick or finish an empty match (240 frames = 12s)
	for _idle in range(240):
		stage._process(0.05)
	if not _expect(not bool(stage._match_started) and is_zero_approx(float(stage._srv_time)) and is_equal_approx(float(stage._phase_timer), float(stage.C.PREP_DURATION)) and _last_round_scores.is_empty() and int(stage._phase) == int(stage.PH_PREP), "Idle Stage before start_round() must not advance timers or emit round_finished"):
		return

	var roster2 := [
		{"id": 0, "network_id": 1, "nickname": "A1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster2, true, 20261128, false)
	stage.begin_round_for_test(0, 3.5)

	if not _expect(bool(minigame_inst.get_meta(&"mpm_custom_team_game", false)), "mpm_custom_team_game meta must be set on parent in team mode"):
		return
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("alive", 0)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("alive", 0)) == 2, "team-party HUD must see 2 alive per team"):
		return

	# Regression 7: Team 1 leads gold (300) with 1 dead member (all_alive=false -> base 4 + 0 = 4),
	# Team 2 trails gold (150) with all alive (base 2 + 1 = 3). Banner & win count must credit ONLY Team 1!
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
	if not _expect(s1 == 4 and s2 == 4 and s3 == 3 and s4 == 3, "2-team final scores must preserve winner margin over all-alive bonus: Team 1 == 4, Team 2 == 3 (got %s)" % str(_last_round_scores)):
		return
	if not _expect(int(tp._hud_wins.get(1, 0)) == 1 and int(tp._hud_wins.get(2, 0)) == 0, "team-party win counter must credit ONLY Team 1 (no tie with Team 2)"):
		return
	minigame_inst.free()

	# Regression 3: Official initialize() with Node-based MultiplayerBackend must mark Lobby Bots as is_ai=true
	# while keeping high positive-ID human peers as is_ai=false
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
	if not _expect(not bool((st_bot._players[1] as Dictionary)["is_ai"]) and not bool((st_bot._players[2147483100] as Dictionary)["is_ai"]) and bool((st_bot._players[2147483646] as Dictionary)["is_ai"]), "official_minigame.initialize must mark Lobby Bots is_ai=true and high-ID Node-backend humans is_ai=false"):
		return
	mg_bot.free()
	mock_bots.free()
	p_host.free()
	p_human.free()
	p_bot.free()
	pm_node.set("player_presences", orig_pres)

	# 4. 4-team (2v2v2v2) Stage: focus-fire elimination updates team-party HUD + snapshot privacy round-trip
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
	stage4.setup_headless_match(roster4, true, 20261128, false)
	stage4.begin_round_for_test(0, 3.5)

	stage4.submit_action(1, stage4.C.ACT_SHOOT, 5, true)
	stage4.submit_action(2, stage4.C.ACT_SHOOT, 5, true)
	stage4.submit_action(5, stage4.C.ACT_GRAB, 0, true)
	for oid in [3, 4, 6, 7, 8]:
		stage4.submit_action(oid, stage4.C.ACT_DUCK, 0, true)

	var pick_snap: Dictionary = stage4._build_snapshot()
	var pick_p1: Dictionary = (pick_snap.get("players", {}) as Dictionary).get(1, {}) as Dictionary
	if not _expect(not pick_p1.has("aim_target_nid") and not pick_p1.has("action"), "CHOOSE snapshot must never leak action or aim_target_nid"):
		return

	stage4.advance_to_reveal_for_test(2.6)
	var rev_snap: Dictionary = stage4._build_snapshot()
	var st_p1: Dictionary = (rev_snap.get("players", {}) as Dictionary).get(1, {}) as Dictionary
	if not _expect(int(st_p1.get("action", -1)) == stage4.C.ACT_SHOOT and int(st_p1.get("aim_target_nid", 0)) == 5 and int((stage4._players[5] as Dictionary)["total_gold"]) == 0, "REVEAL must expose target/action and rob grabbing player 5 cleanly"):
		return

	# Player 5 disconnects -> Team 3 alive becomes 1 in team-party HUD
	stage4.player_disconnected(5)
	var hud4: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud4.get(3, {}) as Dictionary).get("alive", -1)) == 1 and int((hud4.get(2, {}) as Dictionary).get("alive", 0)) == 2, "Disconnecting player 5 must update team-party HUD alive=1 for Team 3"):
		return

	# Host -> Client snapshot round-trip + client countdown transition check (PREP -> CHOOSE -> hide)
	var net_snap: Dictionary = stage4._build_snapshot()
	var client_stage_script: GDScript = ResourceLoader.load("res://mods_bonus_standoff/bonus_standoff_game.gd") as GDScript
	var client_stage: Node3D = client_stage_script.new()
	client_stage._is_self_test = false
	client_stage._standalone_mode = true
	root.add_child(client_stage)
	client_stage._is_server_sim = false
	client_stage._setup_match_local(0, 20261128, roster4, false)
	client_stage._rpc_state_snapshot({"phase": client_stage.PH_PREP, "round_idx": 0, "phase_timer": 2.1, "players": {}})
	client_stage._animate_visuals(0.016)
	if not _expect(client_stage._hud._countdown_label.visible and client_stage._hud._countdown_label.text == "3", "Client in PH_PREP must display synced countdown"):
		return
	client_stage._rpc_state_snapshot({"phase": client_stage.PH_CHOOSE, "round_idx": 0, "phase_timer": 3.5, "players": {}})
	client_stage._animate_visuals(0.016)
	if not _expect(client_stage._hud._countdown_label.visible and client_stage._hud._countdown_label.text == "GO!", "Client entering round-1 PH_CHOOSE must switch countdown to GO!"):
		return
	client_stage._phase_elapsed = 0.85
	client_stage._animate_visuals(0.016)
	if not _expect(not client_stage._hud._countdown_label.visible, "Client must hide GO! after 0.7s in PH_CHOOSE"):
		return
	client_stage._rpc_state_snapshot(net_snap)
	if not _expect(not bool((client_stage._players[5] as Dictionary)["alive"]) and int((client_stage._players[1] as Dictionary)["ammo"]) == 1, "Client snapshot must sync player alive & ammo state"):
		return
	# Full-ammo (3) Ducker hit by two Shooters earns +$60 and visual badge renders $60 without ammo suffix
	client_stage._is_server_sim = true
	client_stage.begin_round_for_test(1, 3.5)
	(client_stage._players[3] as Dictionary)["ammo"] = 3
	client_stage.submit_action(1, client_stage.C.ACT_SHOOT, 3, true)
	client_stage.submit_action(2, client_stage.C.ACT_SHOOT, 3, true)
	client_stage.submit_action(3, client_stage.C.ACT_DUCK, 0, true)
	client_stage.advance_to_reveal_for_test(2.6)
	client_stage._phase_elapsed = 0.55
	client_stage._animate_visuals(0.016)
	var p3_vis: Dictionary = client_stage.get_player_state(3)
	var badge3_vis: String = str((client_stage._seat_rigs[3] as Dictionary)["badge_label"].text) if client_stage._seat_rigs.has(3) else ""
	if not _expect(client_stage._seat_rigs.has(3) and int(p3_vis["round_delta"]) == 60 and int(p3_vis["ammo_gained"]) == 0 and badge3_vis.contains("$60") and not badge3_vis.contains("●"), "Visual badge for full-ammo Ducker must render +$60 without ammo suffix (got: %s)" % badge3_vis):
		return
	client_stage.free()

	# Finish 4-team match (spacing 2 per rank + 1 all-alive bonus: T2=8+1=9, T1=6+1=7, T4=4+1=5, T3=2+0=2)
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
		"4-team final scores must rank teams by gold + all-alive bonus cleanly (got %s)" % str(_last_round_scores)
	):
		return
	mg4.free()

	# 5. Hub v2 end-to-end: FFA & 2/3/4-team unlocked, Local Couch MUST BE EXCLUDED
	tp.set_team_mode(0) # FFA
	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	var mp := Node.new()
	game_node.minigame_parent = mp
	root.add_child(mp)
	root.add_child(game_node)
	game_node.generate_session_playlist()
	if not _expect(game_node.session_minigame_list.has(bs_slot), "Online FFA playlist must include bonus-standoff"):
		return

	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var item_bs := MinigameListItem.new()
	item_bs.minigame_identifier = bs_slot
	pl_node.all_minigames_list_items.append(item_bs)
	root.add_child(pl_node)
	if not _expect(not bool(item_bs.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in online FFA"):
		return

	# Local couch check via override_local_game.gd -> MUST EXCLUDE bonus-standoff
	var gm_node: Node = root.get_node("GameManager")
	gm_node.set("local_game", true)
	var local_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_node = local_script.new()
	var mp_local := Node.new()
	local_node.minigame_parent = mp_local
	root.add_child(mp_local)
	root.add_child(local_node)
	local_node.generate_session_playlist()
	if not _expect(not local_node.session_minigame_list.has(bs_slot), "local couch playlist must EXCLUDE allow_local_couch=false bonus-standoff"):
		return
	gm_node.set("local_game", false)

	for t_mode in [2, 3, 4]:
		tp.set_team_mode(t_mode)
		for tid in range(1, t_mode + 1):
			tp.assign_player_team(tid, tid)
		if not _expect(not bool(item_bs.get_meta(&"_mpm_hard_blocked", false)), "playlist item must stay unlocked in %d-team mode" % t_mode):
			return
		game_node.generate_session_playlist()
		if not _expect(game_node.session_minigame_list.has(bs_slot), "%d-team playlist must include bonus-standoff" % t_mode):
			return

	tp.set_team_mode(0)
	game_node.load_minigame(bs_slot, false, 1)
	if not _expect(game_node.minigame != null and game_node.minigame.is_inside_tree() and game_node.minigame.has_node("Stage") and game_node.minigame.get_node("Stage").is_inside_tree(), "override_game.load_minigame must attach dynamic bonus-standoff slot and Stage into scene tree"):
		return

	# Regression: online game.gd:_ready() calls generate_session_playlist() before PlayerManager.add_player();
	# selecting ONLY bonus-standoff must keep bs_slot instead of falling back to ExplodingCollarRace (1).
	var reg_pm: Node = root.get_node("PlayerManager")
	var reg_saved_presences: Dictionary = (reg_pm.get("player_presences") as Dictionary).duplicate()
	reg_pm.set("player_presences", {})
	var reg_globals: Node = root.get_node("Globals")
	var reg_saved_default: Array = (reg_globals.get("default_playlist") as Array).duplicate()
	var reg_saved_session: Array = (reg_globals.get("session_playlist") as Array).duplicate()
	reg_globals.set("default_playlist", [MinigameListResource.create(1, 3), MinigameListResource.create(bs_slot, 1)])
	reg_globals.set("session_playlist", [MinigameListResource.create(bs_slot, 1)])
	gm_node.set("custom_game", true)
	gm_node.set("arcade_game", false)
	game_node.generate_session_playlist()
	if not _expect(game_node.session_minigame_list.size() == 1 and int(game_node.session_minigame_list[0]) == bs_slot, "custom playlist with only bonus-standoff must not fall back to Minefield (got %s)" % str(game_node.session_minigame_list)):
		return
	gm_node.set("custom_game", false)
	reg_globals.set("default_playlist", reg_saved_default)
	reg_globals.set("session_playlist", reg_saved_session)
	reg_pm.set("player_presences", reg_saved_presences)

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
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 6\n" % bs_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	var found_icon_res: bool = false
	for res in im_mgr.minigame_icon_resource_array:
		if int(res.identifier) == bs_slot:
			found_icon_res = true
			break
	if not _expect(found_icon_res, "override_picker must register Intermission_IconResource for dynamic slot"):
		return
	picker_node.pick_next_game(bs_slot, 0)
	if not _expect(int(game_node.session_next_minigame_identifier) == bs_slot and int(picker_node.last_moved_grid_idx) == 6, "override_picker.pick_next_game must preserve bonus-standoff slot"):
		return

	print("BONUS_STANDOFF_TEAM_INTEGRATION_PASSED slot=%d" % bs_slot)
	backend_node.free()
	net_node.set("active_backend", null)
	im_mgr.minigame_icon_resource_array.clear()
	item_bs.add_button.free()
	item_bs.name_label.free()
	item_bs.minigame_icon.free()
	item_bs.free()
	picker_node.free()
	im_mgr.free()
	pl_node.free()
	local_node.free()
	mp_local.free()
	game_node.free()
	mp.free()
	lobby.free()
	bs.free()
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
