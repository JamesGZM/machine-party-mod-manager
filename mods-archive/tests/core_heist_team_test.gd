extends SceneTree

## Integration test for Core Heist + mpm-core + team-party:
## - Dynamic Hub v2 slot (>= 1000) & coexistence
## - Admission gating matrix (FFA, local couch, 1v1, 1v2, 2v2v2, 2v2v2v2, 1-team, >4 teams)
## - Team Party live HUD stats & score synchronization (no spurious +1 survival bonus)
## - Host -> Client snapshot round-trip

var _failed: bool = false
var _last_round_scores: Dictionary = {}


func _fail(msg: String) -> void:
	_failed = true
	push_error("CORE_HEIST_TEAM_TEST_FAIL: " + msg)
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


func preload_inline_lobby(h: Control) -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar lobby_handler = null\nvar loading := false\nvar player_order_by_seat := {0: 1, 1: 2, 2: 3, 3: 4}\n"
	s.reload()
	return s


func _run() -> void:
	TranslationServer.set_locale("en")
	var loader := MockLoader.new()

	var core = loader.compile(loader.dir_of("mpm-core").path_join("main.gd")).new()
	var tp = loader.compile(loader.dir_of("team-party").path_join("main.gd")).new()
	var ch = loader.compile(loader.dir_of("core-heist").path_join("main.gd")).new()
	root.add_child(core)
	root.add_child(tp)
	root.add_child(ch)

	core._mod_init(loader)
	tp._mod_init(loader)
	ch._mod_init(loader)
	core._mod_ready(loader)
	tp._mod_ready(loader)
	ch._mod_ready(loader)

	# 1. Dynamic Hub v2 slot >= 1000
	var custom_map: Dictionary = loader.registry("custom_minigames")
	var ch_slot: int = -1
	var ch_spec: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary and str((sp as Dictionary).get("mod_id", "")) == "core-heist":
			ch_slot = int(k)
			ch_spec = sp as Dictionary
			break
	if not _expect(ch_slot >= 1000, "core-heist must receive dynamic Hub v2 slot >= 1000, got %d" % ch_slot):
		return
	var ch_icon = ch_spec.get("icon_texture", null)
	if not _expect(ch_icon is Texture2D and (ch_icon as Texture2D).get_size() == Vector2(256, 256), "core-heist must register a 256x256 Texture2D icon_texture"):
		return

	# 2. Full admission gating matrix via mpm-core minigame_sdk
	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var res_ffa: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, {"is_local": false, "team_enabled": false, "team_count": 2, "total_players": 4})
	if not _expect(not bool(res_ffa["eligible"]) and bool(res_ffa["hard_blocked"]) and str(res_ffa["reason_key"]) == "needs_team_mode", "FFA must hard-block team_only core-heist"):
		return

	var res_local: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, {"is_local": true, "team_enabled": true, "team_count": 2, "total_players": 4})
	if not _expect(not bool(res_local["eligible"]) and bool(res_local["hard_blocked"]) and str(res_local["reason_key"]) == "local_unsupported", "local couch must hard-block core-heist"):
		return

	var res_5teams: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, {"is_local": false, "team_enabled": true, "team_count": 5, "total_players": 5})
	if not _expect(not bool(res_5teams["eligible"]) and bool(res_5teams["hard_blocked"]) and str(res_5teams["reason_key"]) == "team_count_out_of_range", "5 teams must hard-block core-heist"):
		return

	var res_1p: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, {"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 1, "teams": {1: 1}})
	if not _expect(not bool(res_1p["eligible"]) and bool(res_1p["soft_warning"]) and str(res_1p["reason_key"]) == "needs_more_players", "1 player must soft-warn needs_more_players"):
		return

	var res_1team: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, {"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 3, "teams": {1: 1, 2: 1, 3: 1}})
	if not _expect(bool(res_1team["eligible"]) and bool(res_1team.get("auto_temp_teams_active", false)), "all players on 1 team when Team Party ON must stay eligible for core-heist via auto_temp_teams"):
		return

	for ok_ctx in [
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 2, "teams": {1: 1, 2: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 3, "teams": {1: 1, 2: 2, 3: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 2, "total_players": 8, "teams": {1: 1, 2: 1, 3: 1, 4: 1, 5: 2, 6: 2, 7: 2, 8: 2}},
		{"is_local": false, "team_enabled": true, "team_count": 3, "total_players": 6, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3}},
		{"is_local": false, "team_enabled": true, "team_count": 4, "total_players": 8, "teams": {1: 1, 2: 1, 3: 2, 4: 2, 5: 3, 6: 3, 7: 4, 8: 4}},
	]:
		var res_ok: Dictionary = sdk.evaluate_minigame_eligibility(ch_spec, ok_ctx)
		if not _expect(bool(res_ok["eligible"]), "valid team config must be eligible: " + str(ok_ctx)):
			return

	# 3. Team Party state + Core Heist Stage live HUD & score sync
	var lobby := Node.new()
	var handler := Control.new()
	handler.set_script(preload_inline_handler())
	lobby.add_child(handler)
	lobby.set_script(preload_inline_lobby(handler))
	lobby.set("lobby_handler", handler)
	root.add_child(lobby)
	if loader.scene_hooks.has("res://scenes/lobby/scripts/lobby_scene.gd"):
		(loader.scene_hooks["res://scenes/lobby/scripts/lobby_scene.gd"] as Callable).call(lobby)
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2, 1)
	tp.assign_player_team(3, 2)
	tp.assign_player_team(4, 2)

	var packed: PackedScene = ch_spec["packed_scene"] as PackedScene
	var minigame_inst: Node = packed.instantiate()
	root.add_child(minigame_inst)
	var stage: Node3D = minigame_inst.get_node("Stage") as Node3D
	stage._is_self_test = true
	stage._standalone_mode = true
	stage._is_server_sim = true
	stage.round_finished.connect(Callable(self, "_on_round_finished"))

	var roster := [
		{"id": 0, "network_id": 1, "nickname": "A1", "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "is_ai": false, "customization": []},
	]
	stage._setup_match_local(0, 505, roster, false)
	stage._phase = stage.PH_LIVE

	if not _expect(bool(minigame_inst.get_meta(&"mpm_custom_team_game", false)), "mpm_custom_team_game meta must be set on parent"):
		return
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("alive", 0)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("alive", 0)) == 2, "team-party HUD must see 2 alive per team"):
		return

	# Deposit +5 Core for Team 1 and +1 Standard for Team 2
	var b_core: int = stage._spawn_battery(int(stage.C.CELL_CORE), Vector3.ZERO)
	var b_std: int = stage._spawn_battery(int(stage.C.CELL_STANDARD), Vector3.ZERO)
	stage._deposit_battery(b_core, 1)
	stage._deposit_battery(b_std, 2)
	stage._recompute_team_scores()

	# 4. Host -> Client snapshot round-trip (including core warning beacon & derived elapsed time)
	stage._core1_warn_timer = 1.5
	stage._time_remaining = 65.0
	stage._elapsed_time = 10.0
	var snap: Dictionary = stage._build_snapshot()
	var client_stage_script: GDScript = ResourceLoader.load("res://mods_core_heist/core_heist_game.gd") as GDScript
	var client_stage: Node3D = client_stage_script.new()
	client_stage._is_self_test = true
	client_stage._standalone_mode = true
	client_stage._is_server_sim = false
	root.add_child(client_stage)
	client_stage._setup_match_local(0, 505, roster, false)
	client_stage._apply_snapshot(snap)
	if not _expect(int(client_stage._team_scores.get(1, 0)) == 5 and int(client_stage._team_scores.get(2, 0)) == 1, "client snapshot must sync team scores (5 vs 1)"):
		return
	if not _expect(is_equal_approx(float(client_stage._elapsed_time), 10.0), "client snapshot must derive _elapsed_time (10.0) so YOU marker auto-hides"):
		return
	if not _expect(bool(client_stage._client_core_warn) and is_equal_approx(float(client_stage._client_core_warn_z), 3.0), "client snapshot must sync core warning beacon state"):
		return
	client_stage.queue_free()

	# 5. Finish match -> bounded rank scores (2 vs 1 for 5 vs 1 battery totals) & win counter
	stage._finish_match()
	if not _expect(int(_last_round_scores.get(1, -1)) == 2 and int(_last_round_scores.get(2, -1)) == 2, "Team 1 members must both get rank score 2 (got %s)" % str(_last_round_scores)):
		return
	if not _expect(int(_last_round_scores.get(3, -1)) == 1 and int(_last_round_scores.get(4, -1)) == 1, "Team 2 members must both get rank score 1"):
		return
	if not _expect(int(tp._hud_wins.get(1, 0)) == 1, "team-party win counter must increment for Team 1"):
		return

	# High battery totals (e.g., 30 vs 11) must still emit bounded rank scores (2 vs 1, never raw 30 vs 11)
	for _k in range(5):
		var hb1: int = stage._spawn_battery(int(stage.C.CELL_CORE), Vector3.ZERO)
		stage._deposit_battery(hb1, 1)
	for _k in range(3):
		var hb2: int = stage._spawn_battery(int(stage.C.CELL_GOLD), Vector3.ZERO)
		stage._deposit_battery(hb2, 2)
	var hb3: int = stage._spawn_battery(int(stage.C.CELL_STANDARD), Vector3.ZERO)
	stage._deposit_battery(hb3, 2)
	stage._recompute_team_scores()
	_last_round_scores.clear()
	stage._phase = stage.PH_LIVE
	stage._finish_match()
	if not _expect(int(stage._team_scores.get(1, 0)) == 30 and int(stage._team_scores.get(2, 0)) == 11, "internal _team_scores must still preserve real 30 vs 11 totals"):
		return
	if not _expect(int(_last_round_scores.get(1, -1)) == 2 and int(_last_round_scores.get(3, -1)) == 1, "official emitted scores for 30 vs 11 must remain bounded rank points 2 vs 1"):
		return
	minigame_inst.free()

	# Regression: official_minigame.initialize() must mark Lobby Bots as is_ai=true and high-ID humans as is_ai=false
	var mock_bots := Node.new()
	var bots_script := GDScript.new()
	bots_script.source_code = "extends Node\nconst FIRST_ID := 2147483647\nvar bots: Dictionary = {2147483646: 1}\n"
	bots_script.reload()
	mock_bots.set_script(bots_script)
	root.add_child(mock_bots)
	var pm_bot_node: Node = root.get_node("PlayerManager")
	var orig_bot_pres: Dictionary = (pm_bot_node.get("player_presences") as Dictionary).duplicate()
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
	pm_bot_node.set("player_presences", {1: p_host, 2147483100: p_human, 2147483646: p_bot})
	tp.assign_player_team(2147483100, 1)
	tp.assign_player_team(2147483646, 2)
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
	pm_bot_node.set("player_presences", orig_bot_pres)
	tp.teams.erase(2147483100)
	tp.teams.erase(2147483646)

	# 5b. 4v4 (2x4) and 2v2v2v2 (4x2) 8-player scaling + non-standalone results panel suppression
	tp.set_team_mode(2)
	for pid in range(1, 5):
		tp.assign_player_team(pid, 1)
	for pid in range(5, 9):
		tp.assign_player_team(pid, 2)
	var mg_4v4: Node = packed.instantiate()
	root.add_child(mg_4v4)
	var stage_4v4: Node3D = mg_4v4.get_node("Stage") as Node3D
	stage_4v4._is_self_test = true
	stage_4v4._standalone_mode = false
	stage_4v4._is_server_sim = true
	stage_4v4.round_finished.connect(Callable(self, "_on_round_finished"))
	var roster_4v4: Array = []
	for pid in range(1, 9):
		roster_4v4.append({"id": pid - 1, "network_id": pid, "nickname": "P%d" % pid, "is_ai": false, "customization": []})
	stage_4v4._setup_match_local(0, 606, roster_4v4, false)
	if not _expect(stage_4v4._batteries.size() == 32 and int(stage_4v4.C.max_loose_standard(2, 8)) == 14, "4v4 must use 32-battery pool and scaled loose cap (14)"):
		return
	var hud_4v4: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_4v4.get(1, {}) as Dictionary).get("alive", 0)) == 4 and int((hud_4v4.get(2, {}) as Dictionary).get("alive", 0)) == 4, "4v4 team-party HUD must see 4 alive per team"):
		return
	# Build HUD in hosted (non-standalone) mode and verify results panel is suppressed + official_minigame credits score immediately and delays minigame_finished
	stage_4v4._hud.build_hud(stage_4v4, stage_4v4._team, false)
	stage_4v4._is_self_test = false
	mg_4v4._end_banner_delay = 0.05
	var fin_state := {"scores": {}, "finished_count": 0}
	mg_4v4.player_scores_finalized.connect(func(sc: Dictionary) -> void: fin_state["scores"] = sc.duplicate())
	mg_4v4.minigame_finished.connect(func(_id) -> void: fin_state["finished_count"] = int(fin_state["finished_count"]) + 1)
	_last_round_scores.clear()
	var b_4v4_gold: int = stage_4v4._spawn_battery(int(stage_4v4.C.CELL_GOLD), Vector3.ZERO)
	stage_4v4._deposit_battery(b_4v4_gold, 2)
	stage_4v4._finish_match()
	var hosted_res_visible: bool = stage_4v4._hud._results_panel != null and is_instance_valid(stage_4v4._hud._results_panel) and bool(stage_4v4._hud._results_panel.visible)
	if not _expect(not hosted_res_visible, "non-standalone hosted match must suppress custom _results_panel"):
		return
	var mg_scores_now: Dictionary = fin_state["scores"] as Dictionary
	if not _expect(int(mg_scores_now.get(5, -1)) == 2 and int(fin_state["finished_count"]) == 0, "official_minigame must credit player_scores_finalized immediately (score=2) while holding minigame_finished (got %s, fin=%d)" % [str(mg_scores_now), int(fin_state["finished_count"])]):
		return
	await create_timer(0.08).timeout
	if not _expect(int(fin_state["finished_count"]) == 1 and int(_last_round_scores.get(5, -1)) == 2 and int(_last_round_scores.get(8, -1)) == 2 and int(_last_round_scores.get(1, -1)) == 0, "4v4 Team 2 must complete minigame_finished after celebration hold (fin=%d, scores=%s)" % [int(fin_state["finished_count"]), str(_last_round_scores)]):
		return
	if stage_4v4._hud._layer != null and is_instance_valid(stage_4v4._hud._layer):
		stage_4v4._hud._layer.queue_free()
	mg_4v4.queue_free()

	tp.set_team_mode(4)
	for pid in range(1, 9):
		tp.assign_player_team(pid, ((pid - 1) / 2) + 1)
	var mg_4x2: Node = packed.instantiate()
	root.add_child(mg_4x2)
	var stage_4x2: Node3D = mg_4x2.get_node("Stage") as Node3D
	stage_4x2._is_self_test = true
	stage_4x2._standalone_mode = false
	stage_4x2._is_server_sim = true
	stage_4x2.round_finished.connect(Callable(self, "_on_round_finished"))
	stage_4x2._setup_match_local(0, 707, roster_4v4, false)
	if not _expect(stage_4x2._active_team_ids == [1, 2, 3, 4] and int(stage_4x2.C.max_loose_standard(4, 8)) == 18 and int(stage_4x2.C.max_loose_gold(4, 8)) == 6, "2v2v2v2 must scale 4 teams with 18 std / 6 gold loose caps"):
		return
	var hud_4x2: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(hud_4x2.size() == 4 and int((hud_4x2.get(4, {}) as Dictionary).get("alive", 0)) == 2, "2v2v2v2 team-party HUD must see 4 teams x 2 alive"):
		return
	var b_4x2_core: int = stage_4x2._spawn_battery(int(stage_4x2.C.CELL_CORE), Vector3.ZERO)
	stage_4x2._deposit_battery(b_4x2_core, 4)
	stage_4x2._finish_match()
	if not _expect(int(_last_round_scores.get(7, -1)) == 4 and int(_last_round_scores.get(8, -1)) == 4 and int(_last_round_scores.get(1, -1)) == 0, "2v2v2v2 Team 4 members must sync bounded rank score 4"):
		return
	mg_4x2.queue_free()

	# 6. Hub v2 end-to-end: override_playlist, override_game, and override_picker on dynamic slot >= 1000
	tp.set_team_mode(0) # FFA
	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	var mp := Node.new()
	game_node.minigame_parent = mp
	root.add_child(mp)
	root.add_child(game_node)
	game_node.generate_session_playlist()
	if not _expect(not game_node.session_minigame_list.has(ch_slot), "FFA playlist must exclude team_only core-heist"):
		return

	var globals_node: Node = root.get_node("Globals")
	globals_node.set("session_playlist", [MinigameListResource.create(ch_slot, 1)])
	globals_node.set("playlist_save_path", "")
	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var item_ch := MinigameListItem.new()
	item_ch.minigame_identifier = ch_slot
	pl_node.all_minigames_list_items.append(item_ch)
	root.add_child(pl_node)
	if not _expect(
		bool(item_ch.get_meta(&"_mpm_hard_blocked", false)) and item_ch.visible and item_ch.modulate.r < 0.7 and item_ch.add_button.disabled and item_ch.add_button.mouse_filter == Control.MOUSE_FILTER_IGNORE and item_ch.name_label.text.contains("[Team Mode]"),
		"playlist item must remain visible, greyed-out, and disabled with [Team Mode] tag in FFA (visible=%s, modulate=%s, label=%s)" % [str(item_ch.visible), str(item_ch.modulate), item_ch.name_label.text]
	):
		return
	var pre_sel_count: int = pl_node.selected_minigames_list_items.size()
	pl_node._on_minigame_add_pressed(item_ch, false)
	if not _expect(pl_node.selected_minigames_list_items.size() == pre_sel_count, "clicking add on greyed-out core-heist in FFA must not add to selected playlist"):
		return

	# Enable Team Party -> playlist item unlocks live & game.gd includes & loads dynamic slot
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2, 2)
	if not _expect(
		not bool(item_ch.get_meta(&"_mpm_hard_blocked", false)) and item_ch.visible and item_ch.modulate == Color.WHITE and not item_ch.add_button.disabled and item_ch.add_button.mouse_filter == Control.MOUSE_FILTER_STOP,
		"playlist item must unlock live when Team Party enables"
	):
		return
	game_node.generate_session_playlist()
	if not _expect(game_node.session_minigame_list.has(ch_slot), "Team Party playlist must include core-heist"):
		return
	game_node.load_minigame(ch_slot, false, 1)
	if not _expect(game_node.minigame != null and game_node.minigame.has_node("Stage"), "override_game.load_minigame must instantiate dynamic core-heist slot with Stage"):
		return
	# Regression: vanilla mid-race player_scored must NOT fold uncommitted score into disconnected_scores_by_id on disconnect
	var vanilla_mg := Minigame.new()
	var saved_mg = game_node.minigame
	game_node.minigame = vanilla_mg
	game_node.total_score_by_network_id[7] = 100
	game_node.game_score_by_network_id[7] = 0
	game_node.round_score_by_network_id[7] = 0
	game_node._on_minigame_player_scored(7, 2)
	game_node._on_peer_disconnected(7)
	if not _expect(int(game_node.disconnected_scores_by_id.get(7, -1)) == 100, "vanilla mid-race disconnect must preserve vanilla score rule without folding round_score (got %s)" % str(game_node.disconnected_scores_by_id)):
		return
	vanilla_mg.free()
	game_node.minigame = saved_mg

	# Regression: celebration hold disconnect credits round score once, while post-update_scores scoreboard disconnect does not double-count
	game_node.total_score_by_network_id[5] = 100
	game_node.game_score_by_network_id[5] = 0
	game_node.round_score_by_network_id[5] = 0
	game_node.total_score_by_network_id[6] = 100
	game_node.game_score_by_network_id[6] = 0
	game_node.round_score_by_network_id[6] = 0
	game_node.minigame._end_banner_delay = 0.05
	game_node.minigame._finish({5: 2, 6: 2})
	game_node._on_peer_disconnected(5)
	if not _expect(int(game_node.disconnected_scores_by_id.get(5, -1)) == 270 and not game_node.round_score_by_network_id.has(5), "disconnect during celebration hold must fold round score into disconnected_scores_by_id once (got %s)" % str(game_node.disconnected_scores_by_id)):
		return
	await game_node.minigame.minigame_finished
	game_node.update_scores(false)
	game_node._on_peer_disconnected(6)
	if not _expect(int(game_node.disconnected_scores_by_id.get(6, -1)) == 270, "disconnect during scoreboard after update_scores(false) must not double-count scores (got %s)" % str(game_node.disconnected_scores_by_id)):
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
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 2\n" % ch_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	var found_icon_res: bool = false
	for res in im_mgr.minigame_icon_resource_array:
		if int(res.identifier) == ch_slot:
			found_icon_res = true
			break
	if not _expect(found_icon_res, "override_picker must register Intermission_IconResource for dynamic slot"):
		return
	picker_node.pick_next_game(ch_slot, 0)
	if not _expect(int(game_node.session_next_minigame_identifier) == ch_slot and int(picker_node.last_moved_grid_idx) == 2, "override_picker.pick_next_game must preserve core-heist slot"):
		return

	print("CORE_HEIST_TEAM_INTEGRATION_PASSED slot=%d" % ch_slot)
	item_ch.add_button.free()
	item_ch.name_label.free()
	item_ch.minigame_icon.free()
	item_ch.free()
	picker_node.free()
	im_mgr.free()
	pl_node.free()
	game_node.free()
	mp.free()
	lobby.free()
	ch.free()
	tp.free()
	core.free()
	for meta_key in ["_mpm_custom_minigames", "_mpm_custom_minigames_hub", "mpm_core", "mpm_team_party", "mpm_lobby_ui_coordinator_v2"]:
		if Engine.has_meta(meta_key):
			Engine.remove_meta(meta_key)
	loader._regs.clear()
	loader._kept.clear()
	quit(0)
