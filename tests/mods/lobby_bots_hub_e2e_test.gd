extends SceneTree

## End-to-end regression suite covering:
## - All 4 dynamic-slot minigames (core-heist, bomb-cart, voltage-greed, bonus-standoff)
## - Lobby Bots discovery at deeper tree depth & admission with empty player_presences
## - Team Party OFF, 2/TEAM single-team collapse, 4/TEAM 2v0 collapse, and 2..4 explicit teams
## - override_playlist / override_game / override_local_game / override_picker (no fallback to Minefield=1)
## - Auto-temp-teams roster split & score isolation when Team Party collapses onto 1 team
## - Windows sidecar double-overwrite reliability
## - Overtime v1.7 round-handoff hook compatibility (_mp8_round_open / mp8_claim_round_finish)

var _failed: bool = false


func _fail(msg: String) -> void:
	_failed = true
	push_error("LOBBY_BOTS_HUB_E2E_FAIL: " + msg)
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
		if not ResourceLoader.exists(res_path):
			return true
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


func _preload_inline_handler() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Control\nsignal start_pressed\nsignal back_pressed\nvar active := true\nvar root: Control = self\nvar players: Array = []\nvar nametags: Array = []\nfunc send_lobby_message(_m: String) -> void: pass\n"
	s.reload()
	return s


func _preload_inline_lobby() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar lobby_handler = null\nvar loading := false\nvar player_order_by_seat := {0: 1, 1: 2147483646, 2: 2147483645, 3: 2147483644}\n"
	s.reload()
	return s


func _run() -> void:
	TranslationServer.set_locale("en")
	var loader := MockLoader.new()

	var core = loader.compile(loader.dir_of("mpm-core").path_join("main.gd")).new()
	var tp = loader.compile(loader.dir_of("team-party").path_join("main.gd")).new()
	var ch = loader.compile(loader.dir_of("core-heist").path_join("main.gd")).new()
	var bc = loader.compile(loader.dir_of("bomb-cart").path_join("main.gd")).new()
	var vg = loader.compile(loader.dir_of("voltage-greed").path_join("main.gd")).new()
	var bs = loader.compile(loader.dir_of("bonus-standoff").path_join("main.gd")).new()
	for n in [core, tp, ch, bc, vg, bs]:
		root.add_child(n)
		n._mod_init(loader)
	for n in [core, tp, ch, bc, vg, bs]:
		n._mod_ready(loader)

	var custom_map: Dictionary = loader.registry("custom_minigames")
	var slots: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary:
			slots[str((sp as Dictionary).get("mod_id", ""))] = int(k)
	for mid in ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]:
		if not _expect(int(slots.get(mid, 0)) >= 1000, "%s must get dynamic slot >= 1000" % mid):
			return

	# Depth-4 ModLoader/Holder/lobby-bots mock matching nested loader trees
	var ml_root := Node.new()
	ml_root.name = "ModLoader"
	root.add_child(ml_root)
	var holder := Node.new()
	holder.name = "Holder"
	ml_root.add_child(holder)
	var bot_script := GDScript.new()
	bot_script.source_code = "extends Node\nconst FIRST_ID := 2147483647\nvar bots: Dictionary = {2147483646: 1, 2147483645: 2, 2147483644: 3}\n"
	bot_script.reload()
	var bots_node: Node = bot_script.new() as Node
	bots_node.name = "lobby-bots"
	holder.add_child(bots_node)

	# Host-only presence / NetworkManager before PlayerManager.add_player() (online game._ready() timing)
	var pm_node: Node = root.get_node("PlayerManager")
	var nm_node: Node = root.get_node("NetworkManager")
	var gm_node: Node = root.get_node("GameManager")
	var globals_node: Node = root.get_node("Globals")
	pm_node.set("player_presences", {})
	nm_node.set("active_backend", {"self_data": {}, "connected_players": {1: {"name": "Host"}}})

	var sdk = (Engine.get_meta(&"mpm_core") as Dictionary)["minigame_sdk"]
	var auto_ctx: Dictionary = sdk.build_admission_context({"is_local": false})
	if not _expect(int(auto_ctx.get("total_players", -1)) == 4, "depth-4 lobby-bots + host must count 4 players (got %s)" % str(auto_ctx)):
		return

	# Lobby + Team Party setup
	var lobby := Node.new()
	var handler := Control.new()
	handler.set_script(_preload_inline_handler())
	lobby.add_child(handler)
	lobby.set_script(_preload_inline_lobby())
	lobby.set("lobby_handler", handler)
	root.add_child(lobby)
	if loader.scene_hooks.has("res://scenes/lobby/scripts/lobby_scene.gd"):
		(loader.scene_hooks["res://scenes/lobby/scripts/lobby_scene.gd"] as Callable).call(lobby)

	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	var mp := Node.new()
	game_node.minigame_parent = mp
	root.add_child(mp)
	root.add_child(game_node)

	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var sel_container := VBoxContainer.new()
	pl_node.selected_minigames_list = sel_container
	root.add_child(sel_container)
	var items_by_id: Dictionary = {}
	for mid in ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]:
		var it := MinigameListItem.new()
		it.minigame_identifier = int(slots[mid])
		pl_node.all_minigames_list_items.append(it)
		items_by_id[mid] = it
	root.add_child(pl_node)

	# Scenario A: Team Party OFF + Lobby Bots ->
	# - core-heist & bomb-cart: VISIBLE, greyed-out, disabled [Team Mode], cannot click-add, NOT hidden by default_playlist, excluded from FFA
	# - voltage-greed & bonus-standoff: visible, unlocked, included in FFA
	tp.set_team_mode(0)
	globals_node.set("session_playlist", [
		MinigameListResource.create(int(slots["core-heist"]), 1),
		MinigameListResource.create(int(slots["bomb-cart"]), 1),
		MinigameListResource.create(int(slots["voltage-greed"]), 1),
	])
	globals_node.set("playlist_save_path", "")
	pl_node.load_current_playlist()
	for team_mid in ["core-heist", "bomb-cart"]:
		var mli: MinigameListItem = items_by_id[team_mid] as MinigameListItem
		if not _expect(mli.visible and bool(mli.get_meta(&"_mpm_hard_blocked", false)) and mli.modulate.r < 0.7 and mli.add_button.disabled and mli.add_button.mouse_filter == Control.MOUSE_FILTER_IGNORE and mli.name_label.text.contains("[Team Mode]"), "Team Party OFF playlist item for %s must be visible, greyed-out, and disabled with [Team Mode] (visible=%s, modulate=%s, label=%s)" % [team_mid, str(mli.visible), str(mli.modulate), mli.name_label.text]):
			return
		var before_cnt: int = pl_node.selected_minigames_list_items.size()
		pl_node._on_minigame_add_pressed(mli, false)
		if not _expect(pl_node.selected_minigames_list_items.size() == before_cnt, "clicking add on disabled %s in FFA must do nothing" % team_mid):
			return
	for ffa_mid in ["voltage-greed", "bonus-standoff"]:
		var ffa_mli: MinigameListItem = items_by_id[ffa_mid] as MinigameListItem
		if not _expect(not bool(ffa_mli.get_meta(&"_mpm_hard_blocked", false)) and not ffa_mli.add_button.disabled and ffa_mli.add_button.mouse_filter == Control.MOUSE_FILTER_STOP, "Team Party OFF playlist item for %s must be enabled" % ffa_mid):
			return

	gm_node.set("custom_game", false)
	gm_node.set("arcade_game", false)
	game_node.generate_session_playlist()
	for team_mid in ["core-heist", "bomb-cart"]:
		if not _expect(not game_node.session_minigame_list.has(int(slots[team_mid])), "Team Party OFF default playlist must exclude team_only %s" % team_mid):
			return
	for ffa_mid in ["voltage-greed", "bonus-standoff"]:
		if not _expect(game_node.session_minigame_list.has(int(slots[ffa_mid])), "Team Party OFF default playlist must include %s" % ffa_mid):
			return

	# Custom Playlist sidecar double-save (Windows overwrite test) + reload for EACH eligible mod -> NEVER falls back to Minefield (1)
	var sidecar_save_dir: String = OS.get_user_data_dir().path_join("e2e_sidecar_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(sidecar_save_dir)
	var save_file: String = sidecar_save_dir.path_join("machine_party_playlist.save")
	globals_node.set("playlist_save_path", save_file)

	# Clear playlist selection from scenario A before building single-slot custom saves
	pl_node._on_reset_button_pressed()

	# First write bomb-cart so the second write for each mod must overwrite existing sidecar cleanly
	var dummy_sel := MinigameListItem.new()
	dummy_sel.minigame_identifier = int(slots["bomb-cart"])
	dummy_sel.rounds = 1
	sel_container.add_child(dummy_sel)
	gm_node.set("custom_game", true)
	gm_node.set("arcade_game", false)
	pl_node._on_accept_button_pressed()

	# Scenario matrix: Team Party OFF (voltage-greed/bonus-standoff) AND Team Party 2/TEAM collapse AND 4/TEAM collapse AND 2/TEAM split (all 4 mods)
	for mode_case in [
		{"name": "ffa", "teams_mode": 0, "assign": {}, "mods": ["voltage-greed", "bonus-standoff"]},
		{"name": "2_team_collapse", "teams_mode": 2, "assign": {1: 1, 2147483646: 1, 2147483645: 1, 2147483644: 1}, "mods": ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]},
		{"name": "4_team_collapse", "teams_mode": 4, "assign": {1: 1, 2147483646: 1}, "mods": ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]},
		{"name": "2_team_split", "teams_mode": 2, "assign": {1: 1, 2147483646: 1, 2147483645: 2, 2147483644: 2}, "mods": ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]},
	]:
		var t_mode: int = int(mode_case["teams_mode"])
		tp.set_team_mode(t_mode)
		var assign_map: Dictionary = mode_case["assign"] as Dictionary
		for pid in assign_map.keys():
			tp.assign_player_team(int(pid), int(assign_map[pid]))
		if t_mode >= 2:
			for team_mid in ["core-heist", "bomb-cart"]:
				var unlocked_mli: MinigameListItem = items_by_id[team_mid] as MinigameListItem
				if not _expect(unlocked_mli.visible and not bool(unlocked_mli.get_meta(&"_mpm_hard_blocked", false)) and not unlocked_mli.add_button.disabled, "%s must unlock live for %s when Team Party is ON" % [team_mid, str(mode_case["name"])]):
					return
		for mid in (mode_case["mods"] as Array):
			var target_slot: int = int(slots[mid])
			dummy_sel.minigame_identifier = target_slot
			dummy_sel.rounds = 2
			pl_node._on_accept_button_pressed()
			globals_node.set("session_playlist", [])
			globals_node.load_playlist()
			game_node.generate_session_playlist()
			if not _expect(game_node.session_minigame_list.size() == 1 and int(game_node.session_minigame_list[0]) == target_slot, "%s selecting %s must keep slot %d instead of Minefield (got %s)" % [str(mode_case["name"]), mid, target_slot, str(game_node.session_minigame_list)]):
				return

	var accept_back_count := [0]
	pl_node.back_pressed.connect(func(_prev): accept_back_count[0] = int(accept_back_count[0]) + 1)

	# First-time save with no prior vanilla file: if sidecar save fails, newly created vanilla file must be removed cleanly AND back_pressed/session_playlist unchanged
	var fresh_dir: String = OS.get_user_data_dir().path_join("e2e_fresh_fail_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(fresh_dir)
	var fresh_save: String = fresh_dir.path_join("machine_party_playlist.save")
	var fresh_tmp_block: String = fresh_dir.path_join("mpm_custom_playlist.json.tmp/block")
	DirAccess.make_dir_recursive_absolute(fresh_tmp_block)
	globals_node.set("playlist_save_path", fresh_save)
	var saved_session_before_fail := [MinigameListResource.create(0, 1)]
	globals_node.set("session_playlist", saved_session_before_fail)
	var back_before_fresh: int = int(accept_back_count[0])
	dummy_sel.minigame_identifier = int(slots["core-heist"])
	dummy_sel.rounds = 1
	pl_node._on_accept_button_pressed()
	var after_fresh_pl: Array = globals_node.get("session_playlist") as Array
	if not _expect(not FileAccess.file_exists(fresh_save) and not FileAccess.file_exists(fresh_dir.path_join("mpm_custom_playlist.json")) and int(accept_back_count[0]) == back_before_fresh and after_fresh_pl.size() == 1 and int(after_fresh_pl[0].get("game_identifier")) == 0, "true first-time sidecar failure must remove newly created vanilla save file, stay in editor, and keep Globals.session_playlist unchanged"):
		return
	DirAccess.remove_absolute(fresh_tmp_block)
	DirAccess.remove_absolute(fresh_dir.path_join("mpm_custom_playlist.json.tmp"))
	DirAccess.remove_absolute(fresh_dir)
	globals_node.set("playlist_save_path", save_file)

	# First-time sidecar save failure must roll back vanilla save to previous content without leaving orphan sidecar OR exiting editor
	var tmp_blocker_dir: String = sidecar_save_dir.path_join("mpm_custom_playlist.json.tmp/block")
	var pre_fail_vanilla: String = FileAccess.get_file_as_string(save_file)
	DirAccess.make_dir_recursive_absolute(tmp_blocker_dir)
	var pre_sidecar_path: String = sidecar_save_dir.path_join("mpm_custom_playlist.json")
	if FileAccess.file_exists(pre_sidecar_path):
		DirAccess.remove_absolute(pre_sidecar_path)
	var back_before_overwrite: int = int(accept_back_count[0])
	dummy_sel.minigame_identifier = int(slots["core-heist"])
	dummy_sel.rounds = 1
	pl_node._on_accept_button_pressed()
	var after_overwrite_pl: Array = globals_node.get("session_playlist") as Array
	if not _expect(FileAccess.get_file_as_string(save_file) == pre_fail_vanilla and not FileAccess.file_exists(pre_sidecar_path) and int(accept_back_count[0]) == back_before_overwrite and after_overwrite_pl.size() == 1 and int(after_overwrite_pl[0].get("game_identifier")) == 0, "first-time sidecar failure must roll back vanilla save, keep Globals.session_playlist, and not emit back_pressed"):
		return
	DirAccess.remove_absolute(tmp_blocker_dir)
	DirAccess.remove_absolute(sidecar_save_dir.path_join("mpm_custom_playlist.json.tmp"))

	# P1 #1: Save core-heist while Team Party ON -> switch Team Party OFF -> reopen saved playlist & toggle OFF/ON/OFF -> left list item stays visible & disabled
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 2)
	dummy_sel.minigame_identifier = int(slots["core-heist"])
	dummy_sel.rounds = 2
	pl_node._on_accept_button_pressed()
	tp.set_team_mode(0)
	globals_node.set("session_playlist", [])
	globals_node.load_playlist()
	pl_node.load_current_playlist()
	var ch_left_saved: MinigameListItem = items_by_id["core-heist"] as MinigameListItem
	if not _expect(ch_left_saved.visible and bool(ch_left_saved.get_meta(&"_mpm_hard_blocked", false)) and ch_left_saved.add_button.disabled and ch_left_saved.modulate.r < 0.7 and pl_node.selected_minigames_list_items.size() == 1 and bool(pl_node.selected_minigames_list_items[0].get_meta(&"_mpm_hard_blocked", false)), "reopening saved core-heist playlist when Team Party OFF must keep left item visible & disabled while showing saved right item dimmed"):
		return
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 2)
	if not _expect(not ch_left_saved.visible and not bool(ch_left_saved.get_meta(&"_mpm_hard_blocked", false)), "turning Team Party ON while saved core-heist is selected hides left duplicate item"):
		return
	tp.set_team_mode(0)
	if not _expect(ch_left_saved.visible and bool(ch_left_saved.get_meta(&"_mpm_hard_blocked", false)) and ch_left_saved.add_button.disabled, "turning Team Party back OFF restores visible disabled left item"):
		return
	for leftover_sel in pl_node.selected_minigames_list_items:
		if is_instance_valid(leftover_sel):
			leftover_sel.free()
	pl_node.selected_minigames_list_items.clear()

	# Async controller 1-frame wait inside _on_minigame_add_pressed even if another selected item is reset mid-frame
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 2)
	var pre_dummy := MinigameListItem.new()
	pre_dummy.minigame_identifier = 1
	pl_node.selected_minigames_list_items.append(pre_dummy)
	sel_container.add_child(pre_dummy)
	var async_ch_item: MinigameListItem = items_by_id["core-heist"] as MinigameListItem
	(func():
		pl_node.selected_minigames_list_items.erase(pre_dummy)
		if is_instance_valid(pre_dummy):
			sel_container.remove_child(pre_dummy)
			pre_dummy.add_button.free()
			pre_dummy.name_label.free()
			pre_dummy.minigame_icon.free()
			pre_dummy.free()
		tp.set_team_mode(0)
	).call_deferred()
	await pl_node._on_minigame_add_pressed(async_ch_item, false)
	if not _expect(pl_node.selected_minigames_list_items.is_empty() and async_ch_item.visible and async_ch_item.add_button.disabled, "closing Team Party during async controller add even when selection shrinks mid-frame must roll back addition and keep left item visible & disabled"):
		return

	# P1 #2 startup recovery: interrupted [B=2, CoreHeist] commit over prior vanilla-only [A=1] must reload [A=1] into session_playlist & UI/game
	var vonly_e2e_dir: String = OS.get_user_data_dir().path_join("e2e_vonly_recover_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(vonly_e2e_dir)
	var vonly_e2e_save: String = vonly_e2e_dir.path_join("machine_party_playlist.save")
	var vf_orig := FileAccess.open(vonly_e2e_save, FileAccess.WRITE)
	vf_orig.store_string("[{\"gid\":1,\"r\":2}]\n")
	vf_orig.close()
	var vf_cbak := FileAccess.open(vonly_e2e_save + ".commit.bak", FileAccess.WRITE)
	vf_cbak.store_string("[{\"gid\":1,\"r\":2}]\n")
	vf_cbak.close()
	var vf_corrupt := FileAccess.open(vonly_e2e_save, FileAccess.WRITE)
	vf_corrupt.store_string("[{\"gid\":2,\"r\":1}]\n")
	vf_corrupt.close()
	var vf_j := FileAccess.open(vonly_e2e_dir.path_join("mpm_playlist_commit.json"), FileAccess.WRITE)
	vf_j.store_string(JSON.stringify({"version": 1, "had_prev_vanilla": true, "had_prev_sidecar": false}))
	vf_j.close()
	globals_node.set("playlist_save_path", vonly_e2e_save)
	gm_node.set("custom_game", true)
	gm_node.set("arcade_game", false)
	globals_node.load_playlist()
	pl_node.load_current_playlist()
	game_node.generate_session_playlist()
	if not _expect(globals_node.session_playlist.size() == 1 and int(globals_node.session_playlist[0].get("game_identifier")) == 1 and game_node.session_minigame_list.size() == 1 and int(game_node.session_minigame_list[0]) == 1 and pl_node.selected_minigames_list_items.size() == 1 and int(pl_node.selected_minigames_list_items[0].minigame_identifier) == 1, "recovering interrupted save over vanilla-only [1] must refresh Globals.session_playlist, UI, and game playlist cleanly"):
		return
	for leftover_v in pl_node.selected_minigames_list_items:
		if is_instance_valid(leftover_v):
			leftover_v.free()
	pl_node.selected_minigames_list_items.clear()
	if FileAccess.file_exists(vonly_e2e_save):
		DirAccess.remove_absolute(vonly_e2e_save)
	DirAccess.remove_absolute(vonly_e2e_dir)
	globals_node.set("playlist_save_path", save_file)

	sel_container.remove_child(dummy_sel)
	dummy_sel.add_button.free()
	dummy_sel.name_label.free()
	dummy_sel.minigame_icon.free()
	dummy_sel.free()

	# Verify 1-player solo room enforces min_total_players = 2 eligibility in playlist generation
	tp.set_team_mode(0)
	var tp_solo_meta = Engine.get_meta(&"mpm_team_party", {})
	if tp_solo_meta is Dictionary:
		(tp_solo_meta as Dictionary)["teams"] = {}
	pm_node.set("player_presences", {1: {"network_name": "SoloHost", "customization": []}})
	nm_node.set("active_backend", {"self_data": {}, "connected_players": {1: {"name": "SoloHost"}}})
	holder.remove_child(bots_node)
	gm_node.set("custom_game", false)
	gm_node.set("arcade_game", false)
	game_node.generate_session_playlist()
	if not _expect(not game_node.session_minigame_list.has(int(slots["voltage-greed"])), "solo 1P room must enforce min_total_players=2 eligibility on voltage-greed"):
		return
	# Real lobby-bots module load & CRT Picker candidate RPC in Team Party OFF
	bots_node.free()
	var real_lb = loader.compile(loader.dir_of("lobby-bots").path_join("main.gd")).new()
	real_lb.name = "lobby-bots-real"
	root.add_child(real_lb)
	real_lb._mod_init(loader)
	real_lb._mod_ready(loader)
	var lb_bots: Dictionary = real_lb.get("bots") as Dictionary
	lb_bots[2147483646] = 1
	lb_bots[2147483645] = 2
	lb_bots[2147483644] = 3
	if not _expect(int(real_lb.get("FIRST_ID")) == 2147483647, "real lobby-bots mod loads cleanly with expected FIRST_ID"):
		return

	tp.set_team_mode(0)
	pm_node.set("player_presences", {})
	gm_node.set("custom_game", false)
	gm_node.set("arcade_game", false)
	game_node.generate_session_playlist()
	var picker_script := ResourceLoader.load("res://minigames/intermission_new/components/intermission_game_picker.gd") as GDScript
	var picker_node = picker_script.new()
	var im_script := GDScript.new()
	im_script.source_code = "extends Node\nvar minigame_icon_resource_array: Array = []\nvar game = null\n"
	im_script.reload()
	var im_mgr := Node.new()
	im_mgr.set_script(im_script)
	im_mgr.game = game_node
	picker_node.intermission_manager = im_mgr
	var icon_spawn_parent := Node.new()
	picker_node.minigame_icon_spawn_parent = icon_spawn_parent
	root.add_child(icon_spawn_parent)
	root.add_child(im_mgr)
	root.add_child(picker_node)
	await picker_node.setup_minigame_pick_host()
	var picker_seen_slots: Dictionary = {}
	for entry in (picker_node.rpc_last_icons as Array):
		if entry is Dictionary:
			picker_seen_slots[int((entry as Dictionary).get("_minigame_identifier", -1))] = true
	for ffa_mid in ["voltage-greed", "bonus-standoff"]:
		if not _expect(picker_seen_slots.has(int(slots[ffa_mid])), "CRT picker setup_minigame_pick_host RPC must include %s in FFA" % ffa_mid):
			return
	for team_mid in ["core-heist", "bomb-cart"]:
		if not _expect(not picker_seen_slots.has(int(slots[team_mid])), "CRT picker setup_minigame_pick_host RPC must exclude team_only %s in FFA" % team_mid):
			return
	# When Team Party ON (even single-team collapse with Lobby Bots), CRT picker includes ALL 4 mods
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 1)
	game_node.generate_session_playlist()
	await picker_node.setup_minigame_pick_host()
	var picker_team_slots: Dictionary = {}
	for entry in (picker_node.rpc_last_icons as Array):
		if entry is Dictionary:
			picker_team_slots[int((entry as Dictionary).get("_minigame_identifier", -1))] = true
	for mid in ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]:
		if not _expect(picker_team_slots.has(int(slots[mid])), "CRT picker setup_minigame_pick_host RPC must include %s when Team Party is ON" % mid):
			return

	# Voltage Greed & Bonus Standoff single-team collapse must mark mpm_team_scores_applied so Team Party does NOT flatten FFA scores
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 1)
	for ffa_mod in ["voltage-greed", "bonus-standoff"]:
		var ffa_inst: Node = (custom_map[int(slots[ffa_mod])]["packed_scene"] as PackedScene).instantiate()
		root.add_child(ffa_inst)
		var ffa_stage: Node = ffa_inst.get_node("Stage")
		ffa_stage._is_self_test = true
		ffa_stage._standalone_mode = false
		ffa_stage._is_server_sim = true
		var c_roster := [
			{"id": 0, "network_id": 1, "nickname": "Host", "is_ai": true, "customization": []},
			{"id": 1, "network_id": 2147483646, "nickname": "Bot1", "is_ai": true, "customization": []},
		]
		ffa_stage._setup_match_local(0, 777, c_roster, false)
		ffa_stage._summary_rows = [
			{"rank": 1, "network_id": 1, "nickname": "Host"},
			{"rank": 2, "network_id": 2147483646, "nickname": "Bot1"},
		]
		ffa_stage._finish_match()
		if not _expect(bool(ffa_inst.get_meta(&"mpm_team_scores_applied", false)) and int(ffa_stage._final_scores.get(1, -1)) != int(ffa_stage._final_scores.get(2147483646, -1)), "%s FFA under Team Party collapse must mark mpm_team_scores_applied=true and preserve distinct FFA scores" % ffa_mod):
			return
		ffa_inst.free()

	# Auto-temp-teams runtime split, HUD registration, win isolation, and Team Party OFF runtime rejection
	tp.set_team_mode(0)
	var ffa_blocked_load_prev = game_node.minigame
	await game_node.load_minigame(int(slots["core-heist"]), false, 1)
	if not _expect(game_node.minigame == ffa_blocked_load_prev, "override_game.load_minigame must refuse starting team_only core-heist when Team Party is OFF"):
		return
	var tp_off_ch = (custom_map[int(slots["core-heist"])]["packed_scene"] as PackedScene).instantiate()
	var tp_off_finished := [false]
	tp_off_ch.minigame_finished.connect(func(_id): tp_off_finished[0] = true)
	root.add_child(tp_off_ch)
	tp_off_ch.initialize(1, 1)
	if not _expect(bool(tp_off_finished[0]), "core-heist official_minigame.initialize must abort cleanly when Team Party is OFF"):
		return
	tp_off_ch.free()

	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 1)
	var ts_ch = ((Engine.get_meta(&"mpm_core") as Dictionary)["create_team_support"] as Callable).call()
	var bot_presence_stub := {"customization": [], "network_name": "Bot1"}
	var host_presence_stub := {"customization": [], "network_name": "Host"}
	pm_node.set("player_presences", {1: host_presence_stub, 2147483646: bot_presence_stub})
	var ch_official := (custom_map[int(slots["core-heist"])]["packed_scene"] as PackedScene).instantiate()
	root.add_child(ch_official)
	var collected_bots: Dictionary = ch_official.call("_collect_lobby_bot_ids")
	if not _expect(collected_bots.has(2147483646), "core-heist _collect_lobby_bot_ids must find depth-4 bots"):
		return
	var split_roster: Array = [
		{"id": 0, "network_id": 1, "nickname": "Host", "is_ai": false, "team_id": 1, "_auto_temp_team": true},
		{"id": 1, "network_id": 2147483646, "nickname": "Bot1", "is_ai": true, "team_id": 2, "_auto_temp_team": true},
	]
	var temp_stage := Node.new()
	var temp_stage_script := GDScript.new()
	temp_stage_script.source_code = "extends Node\nvar _players: Dictionary = {1: {\"network_id\": 1, \"alive\": true}, 2147483646: {\"network_id\": 2147483646, \"alive\": true}}\n"
	temp_stage_script.reload()
	temp_stage.set_script(temp_stage_script)
	var temp_mg := Node.new()
	temp_mg.add_child(temp_stage)
	root.add_child(temp_mg)
	ts_ch.begin_match(temp_stage, split_roster)
	tp.current_minigame = temp_mg
	# Move lobby seat of player 1 to Team 4 while temp stage places player 1 on Team 1 -> HUD must render ▶ on Team 1, not Team 4!
	tp.set_team_mode(4)
	tp.assign_player_team(1, 4)
	tp.assign_player_team(2147483646, 4)
	var saved_lobby_ref = tp.lobby
	tp.lobby = null
	tp._hud.refresh_hud(true)
	var arrow_tid: int = -1
	if is_instance_valid(tp._hud_rows):
		for row in tp._hud_rows.get_children():
			var row_text := ""
			for ch_lbl in row.get_children():
				if ch_lbl is Label:
					row_text += (ch_lbl as Label).text
			if row_text.contains("▶"):
				if row_text.contains("RED"):
					arrow_tid = 1
				elif row_text.contains("BLU"):
					arrow_tid = 2
				elif row_text.contains("YEL"):
					arrow_tid = 4
	tp.lobby = saved_lobby_ref
	if not _expect(arrow_tid == 1, "temp-team HUD local arrow ▶ must follow Stage temp team 1 instead of lobby Team 4 (got team %d)" % arrow_tid):
		return
	var temp_hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((temp_hud_stats.get(1, {}) as Dictionary).get("total", -1)) == 1 and int((temp_hud_stats.get(2, {}) as Dictionary).get("total", -1)) == 1, "temp-team HUD must display 2 balanced teams (1 Red, 1 Blue) instead of all on Team 1 (stats=%s)" % str(temp_hud_stats)):
		return
	var isolated_scores: Dictionary = ts_ch.sync_scores({1: 5, 2147483646: 2}, [])
	var wins_before_temp: int = int(tp._hud_wins.get(1, 0))
	ts_ch.notify_round_win(isolated_scores, temp_stage)
	if not _expect(int(isolated_scores.get(1, -1)) == 5 and int(isolated_scores.get(2147483646, -1)) == 2 and int(tp._hud_wins.get(1, 0)) == wins_before_temp, "auto-temp-teams sync_scores must keep opposing temp teams distinct and never increment cumulative _hud_wins"):
		return
	tp.current_minigame = null
	tp._current_stage_node = null
	temp_mg.free()
	ch_official.free()

	# Full CRT pick_next_game -> game_node.load_minigame -> real lobby-bots._node_added -> minigame_ready -> initialize -> Stage.start_round on SAME instance for ALL 4 mods
	var cap_stage_script := GDScript.new()
	cap_stage_script.source_code = "extends Node\nsignal round_finished(scores)\nvar last_roster: Array = []\n@rpc(\"authority\", \"call_local\", \"reliable\") func start_round(r: Array) -> void:\n\tlast_roster = r.duplicate(true)\nfunc player_disconnected(_id: int) -> void: pass\nfunc cleanup() -> void: pass\n"
	cap_stage_script.reload()
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(2147483646, 2)
	pm_node.set("player_presences", {
		1: host_presence_stub,
		2147483646: bot_presence_stub,
		2147483645: bot_presence_stub,
		2147483644: bot_presence_stub,
	})
	real_lb.game = game_node
	var lb_node_hook := func(n: Node):
		real_lb._node_added(n)
	mp.child_entered_tree.connect(lb_node_hook)
	for mod_name in ["core-heist", "bomb-cart", "voltage-greed", "bonus-standoff"]:
		var target_id: int = int(slots[mod_name])
		picker_node.pick_next_game(target_id, 0)
		var picked_id: int = int(game_node.session_next_minigame_identifier)
		if not _expect(picked_id == target_id, "CRT pick_next_game must preserve slot %d for %s" % [target_id, mod_name]):
			return
		var ready_before: int = int(game_node.get("_e2e_ready_count"))
		await game_node.load_minigame(picked_id, false, 1)
		var expected_stage_class: String = {
			"core-heist": "CoreHeist",
			"bomb-cart": "BombCart",
			"voltage-greed": "VoltageGreed",
			"bonus-standoff": "BonusStandoff",
		}[mod_name]
		if not _expect(int(game_node.get("_e2e_ready_count")) == ready_before + 1 and game_node.minigame != null and game_node.minigame.name == expected_stage_class and game_node.minigame.has_node("Stage"), "load_minigame(CRT picked %s) must fire _on_minigame_ready and initialize %s Stage on same instance" % [mod_name, expected_stage_class]):
			return
		var real_stage: Node = game_node.minigame.get_node("Stage")
		var stage_players: Dictionary = real_stage.get("_players") as Dictionary
		var bot_ai_count: int = 0
		var host_human_ok: bool = false
		for p_raw in stage_players.values():
			if p_raw is Dictionary:
				var pd: Dictionary = p_raw as Dictionary
				var nid: int = int(pd.get("network_id", 0))
				if nid == 1:
					host_human_ok = not bool(pd.get("is_ai", true))
				elif nid in [2147483646, 2147483645, 2147483644] and bool(pd.get("is_ai", false)):
					bot_ai_count += 1
		if not _expect(stage_players.size() == 4 and host_human_ok and bot_ai_count == 3, "%s Stage must start on same loaded instance with host human + 3 Lobby Bots marked is_ai (size=%d, ai=%d)" % [mod_name, stage_players.size(), bot_ai_count]):
			return
	mp.child_entered_tree.disconnect(lb_node_hook)

	# Unassigned bot (explicitly team 0 in Team Party) alongside imbalanced 2v1 teams -> host fills smaller Team 2 AND Team Party HUD + wins match roster_teams
	tp.set_team_mode(2)
	tp.assign_player_team(1, 1)
	tp.assign_player_team(3, 1)
	tp.assign_player_team(2, 2)
	(tp.teams as Dictionary).erase(2147483645)
	if Engine.has_meta(&"mpm_team_party"):
		((Engine.get_meta(&"mpm_team_party") as Dictionary)["teams"] as Dictionary).erase(2147483645)
	if not _expect(int(tp.get_team(2147483645)) == 0, "precondition: unassigned bot 2147483645 must have team 0 in Team Party"):
		return
	pm_node.set("player_presences", {1: host_presence_stub, 2: host_presence_stub, 3: host_presence_stub, 2147483645: bot_presence_stub})
	var off_fill = (custom_map[int(slots["core-heist"])]["packed_scene"] as PackedScene).instantiate()
	var fill_old_stage := off_fill.get_node("Stage")
	off_fill.remove_child(fill_old_stage)
	fill_old_stage.free()
	var fill_cap_stage: Node = cap_stage_script.new() as Node
	fill_cap_stage.name = "Stage"
	off_fill.add_child(fill_cap_stage)
	root.add_child(off_fill)
	off_fill.initialize(1, 1)
	var fill_roster: Array = fill_cap_stage.get("last_roster") as Array
	var unassigned_filled_tid: int = 0
	for entry in fill_roster:
		if entry is Dictionary and int((entry as Dictionary).get("network_id", 0)) == 2147483645:
			unassigned_filled_tid = int((entry as Dictionary).get("team_id", 0))
	if not _expect(unassigned_filled_tid == 2, "core-heist host must assign unassigned bot 2147483645 to smaller Team 2 before roster RPC (got %d)" % unassigned_filled_tid):
		return
	var hud_stage_stub := Node.new()
	var hud_stage_script := GDScript.new()
	hud_stage_script.source_code = "extends Node\nvar _players: Dictionary = {1: {\"network_id\": 1, \"alive\": true}, 2: {\"network_id\": 2, \"alive\": true}, 3: {\"network_id\": 3, \"alive\": true}, 2147483645: {\"network_id\": 2147483645, \"alive\": true}}\n"
	hud_stage_script.reload()
	hud_stage_stub.set_script(hud_stage_script)
	var hud_mg_parent := Node.new()
	hud_mg_parent.add_child(hud_stage_stub)
	root.add_child(hud_mg_parent)
	ts_ch.begin_match(hud_stage_stub, fill_roster)
	tp.current_minigame = hud_mg_parent
	tp._current_stage_node = hud_stage_stub
	var hud_stats: Dictionary = tp._hud._gather_hud_teams()
	if not _expect(int((hud_stats.get(1, {}) as Dictionary).get("total", -1)) == 2 and int((hud_stats.get(2, {}) as Dictionary).get("total", -1)) == 2, "Team Party HUD must count host-filled bot onto Team 2 (stats=%s)" % str(hud_stats)):
		return
	var fill_scores: Dictionary = ts_ch.sync_scores({1: 2, 3: 2, 2: 5, 2147483645: 1}, [])
	ts_ch.notify_round_win(fill_scores, hud_stage_stub)
	if not _expect(int(fill_scores.get(2147483645, -1)) == 5 and int(tp._hud_wins.get(2, 0)) == 1, "host-filled bot must sync with Team 2 and credit Team 2 HUD win (scores=%s, wins=%s)" % [str(fill_scores), str(tp._hud_wins)]):
		return
	tp.current_minigame = null
	tp._current_stage_node = null
	hud_mg_parent.free()
	off_fill.free()

	# Overtime v1.7 round-handoff hooks: minigame_finished signal triggers update_scores(false) -> single score commit
	await game_node.load_minigame(int(slots["core-heist"]), false, 1)
	if not _expect(game_node.minigame != null and int(game_node._mp8_round_identifier) == int(slots["core-heist"]) and game_node._mp8_vote_refresh_count >= 1 and game_node._mp8_vote_broadcast_count >= 1, "override_game.load_minigame must call Overtime _mp8_round_open & vote hooks"):
		return
	var pre_epoch: int = int(game_node._mp8_round_epoch)
	game_node.minigame.minigame_finished.connect(func(_id):
		game_node.update_scores(false)
	)
	game_node._on_minigame_player_score_finalized({1: 7, 2147483645: 3})
	game_node.minigame.minigame_finished.emit(1)
	game_node.minigame.minigame_finished.emit(1)
	if not _expect(int(game_node._mp8_finish_commits) == 1 and int(game_node.total_score_by_network_id.get(1, -1)) == 7 and int(game_node._mp8_round_epoch) > pre_epoch and not bool(game_node._mp8_round_active), "Overtime minigame_finished signal -> update_scores must claim and commit score exactly once even on duplicate finish signal"):
		return

	# Remote client peer verification: client stage receiving serialized roster sees identical slot & team assignment
	var client_stage := (custom_map[int(slots["core-heist"])]["packed_scene"] as PackedScene).instantiate()
	var client_stage_node: Node3D = client_stage.get_node("Stage") as Node3D
	client_stage_node._is_self_test = true
	client_stage_node._standalone_mode = false
	client_stage_node._is_server_sim = false
	root.add_child(client_stage)
	client_stage_node._setup_match_local(0, 888, fill_roster, false)
	if not _expect(int(client_stage_node._team.player_team(2147483645)) == 2 and bool(client_stage_node._team.is_active()), "remote client stage must receive identical balanced team_id for unassigned bot"):
		return
	client_stage.free()

	var local_mp := Node.new()
	root.add_child(local_mp)
	var local_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_node = local_script.new()
	local_node.minigame_parent = local_mp
	root.add_child(local_node)
	# Overlapping local load race: first load awaits 1.0s cleanup while second load takes over immediately; wait 1.2s so BOTH timers settle
	await local_node.load_minigame(int(slots["core-heist"]), false, 1)
	local_node.load_minigame(int(slots["bomb-cart"]), false, 1)
	local_node.load_minigame(int(slots["voltage-greed"]), false, 1)
	await create_timer(1.2, false).timeout
	if not _expect(local_node.minigame != null and int(globals_node.get("current_minigame_identifier")) == int(slots["voltage-greed"]) and not local_node._mp8_round_committed and not local_node._mp8_finish_claimed and local_mp.get_child_count() == 1 and local_node.minigame.name == "VoltageGreed", "overlapping local load after 1.2s settle must keep only latest VoltageGreed instance (children=%d, name=%s)" % [local_mp.get_child_count(), str(local_node.minigame.name if local_node.minigame != null else null)]):
		return
	local_node.free()
	local_mp.free()
	real_lb.free()

	# Clean up scratch sidecar and nodes
	var sidecar_json: String = sidecar_save_dir.path_join("mpm_custom_playlist.json")
	if FileAccess.file_exists(sidecar_json):
		DirAccess.remove_absolute(sidecar_json)
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(save_file)
	DirAccess.remove_absolute(sidecar_save_dir)

	for it in items_by_id.values():
		var mli := it as MinigameListItem
		mli.add_button.free()
		mli.name_label.free()
		mli.minigame_icon.free()
		mli.free()
	picker_node.free()
	icon_spawn_parent.free()
	im_mgr.free()
	pl_node.free()
	sel_container.free()
	game_node.free()
	mp.free()
	lobby.free()
	ml_root.free()
	for n in [bs, vg, bc, ch, tp, core]:
		n.free()
	for meta_key in ["_mpm_custom_minigames", "_mpm_custom_minigames_hub", "mpm_core", "mpm_team_party", "mpm_lobby_ui_coordinator_v2"]:
		if Engine.has_meta(meta_key):
			Engine.remove_meta(meta_key)
	loader._regs.clear()
	loader._kept.clear()

	print("LOBBY_BOTS_HUB_E2E_PASSED")
	quit(0)
