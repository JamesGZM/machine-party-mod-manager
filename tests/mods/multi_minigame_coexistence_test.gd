extends SceneTree

class MockLoader:
	extends RefCounted
	var _regs: Dictionary = {}
	var override_calls: int = 0
	var _kept: Array = []

	func dir_of(id: String) -> String:
		return ProjectSettings.globalize_path("res://mods").path_join(id)

	func registry(name: String) -> Dictionary:
		if not _regs.has(name):
			_regs[name] = {}
		return _regs[name]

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
		override_calls += 1
		var gd := compile(dir_of(id).path_join(rel))
		if gd == null:
			return false
		gd.take_over_path(res_path)
		return true

	func on_node_added(_cb: Callable) -> void: pass
	func on_lobby(_cb: Callable) -> void: pass
	func on_scene_script(_p: String, _cb: Callable) -> void: pass
	func note(_msg: String) -> void: pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var loader := MockLoader.new()
	var core = loader.compile(loader.dir_of("mpm-core").path_join("main.gd")).new()
	var bubble = loader.compile(loader.dir_of("bubble-blitz").path_join("main.gd")).new()
	var standoff = loader.compile(loader.dir_of("bonus-standoff").path_join("main.gd")).new()
	var mortar = loader.compile(loader.dir_of("mortar-roulette").path_join("main.gd")).new()
	var catwalk = loader.compile(loader.dir_of("catwalk-shove").path_join("main.gd")).new()
	var impostor = loader.compile(loader.dir_of("factory-impostor").path_join("main.gd")).new()
	var mods_list: Array = [core, bubble, standoff, mortar, catwalk, impostor]
	for mod_node in mods_list:
		root.add_child(mod_node)
	for mod_node in mods_list:
		mod_node._mod_init(loader)
	for mod_node in mods_list:
		mod_node._mod_ready(loader)

	var custom_map: Dictionary = loader.registry("custom_minigames")
	var dynamic_ids: Array[String] = ["bonus-standoff", "mortar-roulette", "catwalk-shove", "factory-impostor"]
	var dynamic_slots: Dictionary = {}
	var seen_slots: Dictionary = {}
	for k in custom_map.keys():
		var sp = custom_map[k]
		if sp is Dictionary:
			var mid: String = str((sp as Dictionary).get("mod_id", ""))
			if dynamic_ids.has(mid):
				dynamic_slots[mid] = int(k)
				seen_slots[int(k)] = mid
	if not custom_map.has(8):
		return _fail("bubble-blitz (slot 8) must be registered in custom_minigames")
	for mid in dynamic_ids:
		var slot: int = int(dynamic_slots.get(mid, -1))
		if slot < 1000:
			return _fail("%s must be registered on a dynamic slot >= 1000, got %d" % [mid, slot])
	if seen_slots.size() != dynamic_ids.size():
		return _fail("all 4 dynamic minigames must receive distinct slots: " + str(dynamic_slots))

	# Hub overrides should only be installed once (4 scripts) even when all 5 minigame mods load.
	if loader.override_calls != 4:
		return _fail("expected exactly 4 idempotent hub overrides, got %d" % loader.override_calls)

	# Static-slot minigame (bubble-blitz) must be reachable through its stock scene path and instantiate with Stage.
	var bubble_packed := ResourceLoader.load("res://minigames/scavenger_chairs/scavenger_chairs.tscn") as PackedScene
	if bubble_packed == null:
		return _fail("missing packed scene: res://minigames/scavenger_chairs/scavenger_chairs.tscn")
	var bubble_inst := bubble_packed.instantiate()
	if not bubble_inst.has_node("Stage"):
		bubble_inst.free()
		return _fail("bubble-blitz scene missing Stage node")
	bubble_inst.free()

	# Every dynamic-slot minigame must expose its packed scene in custom_map and instantiate with Stage.
	for mid in dynamic_ids:
		var slot: int = int(dynamic_slots[mid])
		var spec: Dictionary = custom_map[slot]
		var packed: PackedScene = spec.get("packed_scene", null) as PackedScene
		if packed == null:
			return _fail("%s dynamic slot %d has no packed_scene" % [mid, slot])
		var inst := packed.instantiate()
		if not inst.has_node("Stage"):
			inst.free()
			return _fail("%s scene missing Stage node" % mid)
		inst.free()

	# Verify overridden game.gd includes all 5 coexisting custom minigames in default & arcade playlists.
	var game_script := ResourceLoader.load("res://scripts/scenes/game/game.gd") as GDScript
	var game_node = game_script.new()
	root.add_child(game_node)
	game_node.generate_session_playlist()
	var required_slots: Array[int] = [8]
	for mid in dynamic_ids:
		required_slots.append(int(dynamic_slots[mid]))
	for req_slot in required_slots:
		if not game_node.session_minigame_list.has(req_slot):
			return _fail("default playlist missing coexisting custom minigame slot %d: %s" % [req_slot, str(game_node.session_minigame_list)])

	var gm: Node = root.get_node("GameManager")
	gm.set("custom_game", true)
	gm.set("arcade_game", true)
	game_node.generate_session_playlist()
	for req_slot in required_slots:
		if not game_node.session_minigame_list.has(req_slot):
			return _fail("arcade playlist missing coexisting custom minigame slot %d: %s" % [req_slot, str(game_node.session_minigame_list)])

	# Verify admission gating in override_game.gd (FFA excludes team_only, empty custom falls back, Team Party includes)
	var core_meta: Dictionary = Engine.get_meta(&"mpm_core") as Dictionary
	var sdk = core_meta["minigame_sdk"]
	var team_slot: int = 1010
	var team_reg: Dictionary = sdk.register_minigame({
		"mod_id": "team-only-fixture",
		"slot_id": team_slot,
		"admission": {"mode_support": "team_only", "min_teams": 2},
	}, loader)
	if not bool(team_reg.get("ok", false)):
		return _fail("failed to register team-only-fixture")

	Engine.set_meta(&"mpm_team_party", {"enabled": false, "team_count": 0, "teams": {}})
	gm.set("custom_game", false)
	gm.set("arcade_game", false)
	game_node.generate_session_playlist()
	if game_node.session_minigame_list.has(team_slot):
		return _fail("FFA default playlist must exclude team_only slot %d" % team_slot)

	gm.set("custom_game", true)
	gm.set("arcade_game", true)
	game_node.generate_session_playlist()
	if game_node.session_minigame_list.has(team_slot):
		return _fail("FFA arcade playlist must exclude team_only slot %d" % team_slot)

	# Custom playlist with ONLY team_slot in FFA must fall back to eligible defaults
	var globals_node: Node = root.get_node("Globals")
	var saved_session: Array = (globals_node.get("session_playlist") as Array).duplicate()
	globals_node.set("session_playlist", [MinigameListResource.create(team_slot, 1)])
	gm.set("arcade_game", false)
	game_node.generate_session_playlist()
	if game_node.session_minigame_list.is_empty() or game_node.session_minigame_list.has(team_slot):
		return _fail("empty custom playlist fallback failed in FFA: " + str(game_node.session_minigame_list))
	globals_node.set("session_playlist", saved_session)

	# Enable Team Party 2v2 -> team_slot is now included in default playlist
	Engine.set_meta(&"mpm_team_party", {"enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}})
	gm.set("custom_game", false)
	gm.set("arcade_game", false)
	game_node.generate_session_playlist()
	if not game_node.session_minigame_list.has(team_slot):
		return _fail("Team Party default playlist should include team_only slot %d" % team_slot)

	# Regression: same-frame cleanup_rpc() + round-2 load_minigame() must not double-cleanup or rename new node
	var mp_node := Node.new()
	mp_node.name = "MinigameParent"
	game_node.minigame_parent = mp_node
	root.add_child(mp_node)
	var stub_mg_script := ResourceLoader.load("res://minigame.gd") as GDScript
	var same_root := Node.new()
	same_root.set_script(stub_mg_script)
	same_root.name = "SameNameGame"
	var packed_same := PackedScene.new()
	packed_same.pack(same_root)
	same_root.free()
	var same_slot: int = 1011
	custom_map[same_slot] = {"mod_id": "same-name-fixture", "slot_id": same_slot, "packed_scene": packed_same}
	await game_node.load_minigame(same_slot, false, 2)
	var round1_mg = game_node.minigame
	if round1_mg == null or str(round1_mg.name) != "SameNameGame":
		return _fail("round 1 minigame must keep exact node name SameNameGame, got %s" % str(round1_mg.name if round1_mg != null else null))
	round1_mg.cleanup_rpc()
	await game_node.load_minigame(same_slot, true)
	var round2_mg = game_node.minigame
	if round2_mg == null or str(round2_mg.name) != "SameNameGame":
		return _fail("same-frame round 2 load_minigame must preserve exact node name SameNameGame, got %s" % str(round2_mg.name if round2_mg != null else null))
	if int(round1_mg.cleanup_calls) != 1:
		return _fail("load_minigame must not re-run cleanup on already queued-for-deletion minigame, calls=%d" % int(round1_mg.cleanup_calls))
	round2_mg.free()
	game_node.minigame = null

	# Regression: local loader active round-1 cleanup + 1.0s await frees round 1 cleanly and mounts round 2 without freed-object crash
	var local_game_script := ResourceLoader.load("res://scenes/local_game/script/local_game.gd") as GDScript
	var local_game_node = local_game_script.new()
	local_game_node.minigame_parent = mp_node
	root.add_child(local_game_node)
	await local_game_node.load_minigame(same_slot, false, 2)
	var local_r1 = local_game_node.minigame
	if local_r1 == null or str(local_r1.name) != "SameNameGame":
		return _fail("local round 1 minigame must mount cleanly with SameNameGame")
	await local_game_node.load_minigame(same_slot, true)
	var local_r2 = local_game_node.minigame
	if local_r2 == null or str(local_r2.name) != "SameNameGame":
		return _fail("local round 2 load_minigame after 1.0s cleanup must mount SameNameGame cleanly")
	if is_instance_valid(local_r1):
		return _fail("local round 1 minigame should have been freed after cleanup await")
	local_r2.free()
	local_game_node.minigame = null
	local_game_node.free()

	custom_map.erase(same_slot)
	mp_node.free()

	# Regression: hard_blocked items stay visible (dimmed & disabled) in override_playlist left list
	globals_node.set("session_playlist", [])
	Engine.set_meta(&"mpm_team_party", {"enabled": false, "team_count": 0, "teams": {}})
	var pl_script := ResourceLoader.load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var pl_node = pl_script.new()
	var item_team := MinigameListItem.new()
	item_team.minigame_identifier = team_slot
	pl_node.all_minigames_list_items.append(item_team)
	root.add_child(pl_node)
	if not item_team.visible or not item_team.add_button.disabled or not bool(item_team.get_meta(&"_mpm_hard_blocked", false)):
		return _fail("hard_blocked team_only slot must remain visible with disabled add_button in FFA")
	Engine.set_meta(&"mpm_team_party", {"enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}})
	core_meta["event_bus"].emit_event("team_party.state_changed", {"enabled": true, "team_count": 2})
	if not item_team.visible or item_team.add_button.disabled or bool(item_team.get_meta(&"_mpm_hard_blocked", false)):
		return _fail("team_slot must remain visible and re-enable add_button when Team Party activates")

	# Regression: drag-and-drop in-place _drop_data swap restores custom name/icon & clears vanilla modulate via NOTIFICATION_DRAG_END
	var sel_container := VBoxContainer.new()
	pl_node.selected_minigames_list = sel_container
	root.add_child(sel_container)
	var sel_item_0 := MinigameListItem.new()
	sel_item_0.minigame_identifier = 0
	sel_item_0.rounds = 3
	sel_item_0.name_label.text = "Chisel Gauntlet"
	var sel_item_1 := MinigameListItem.new()
	sel_item_1.minigame_identifier = team_slot
	sel_item_1.rounds = 2
	sel_item_1.modulate = Color(0.5, 0.5, 0.5, 0.5)
	sel_item_1.set_meta(&"_mpm_hard_blocked", true)
	var sel_tex := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	custom_map[team_slot]["icon_texture"] = sel_tex
	custom_map[team_slot]["display_name"] = "Team Fixture"
	pl_node.selected_minigames_list_items.append(sel_item_0)
	pl_node.selected_minigames_list_items.append(sel_item_1)
	sel_container.add_child(sel_item_0)
	sel_container.add_child(sel_item_1)
	# Emulate vanilla MinigameListItem._drop_data swapping fields in-place between sel_item_1 (team_slot) and sel_item_0 (0)
	sel_item_0.minigame_identifier = team_slot
	sel_item_0.rounds = 2
	sel_item_0.name_label.text = "N/A"
	sel_item_0.minigame_icon.texture = null
	sel_item_1.minigame_identifier = 0
	sel_item_1.rounds = 3
	sel_item_1.name_label.text = "Chisel Gauntlet"
	var drag_hook := pl_node.get_node_or_null("MpmDragRefreshHook") as Control
	if drag_hook == null:
		return _fail("MpmDragRefreshHook must attach to pl_node")
	drag_hook.notification(Control.NOTIFICATION_DRAG_END)
	await process_frame
	if sel_item_0.name_label.text != "Team Fixture" or sel_item_0.minigame_icon.texture != sel_tex or sel_item_0.rounds != 2:
		return _fail("NOTIFICATION_DRAG_END after in-place swap must restore custom name/icon/rounds on slot 0, got '%s'" % sel_item_0.name_label.text)
	if sel_item_1.name_label.text != "Chisel Gauntlet" or sel_item_1.modulate != Color.WHITE or bool(sel_item_1.get_meta(&"_mpm_hard_blocked", true)) or sel_item_1.rounds != 3:
		return _fail("NOTIFICATION_DRAG_END after in-place swap must reset non-custom modulate/meta and keep rounds on slot 1")
	if sel_container.get_child_count() != 2:
		return _fail("MpmDragRefreshHook must attach to pl_node without polluting selected_minigames_list")
	sel_container.remove_child(sel_item_1)
	pl_node.selected_minigames_list_items.erase(sel_item_1)
	sel_item_1.add_button.free()
	sel_item_1.name_label.free()
	sel_item_1.minigame_icon.free()
	sel_item_1.free()

	# Regression: custom playlist sidecar survives vanilla load_playlist() dropping team_slot
	pl_node._on_accept_button_pressed()
	globals_node.set("session_playlist", [])
	globals_node.load_playlist()
	if (globals_node.get("session_playlist") as Array).size() != 0:
		return _fail("vanilla load_playlist() should drop dynamic team_slot before sidecar restoration")
	gm.set("custom_game", true)
	gm.set("arcade_game", false)
	game_node.generate_session_playlist()
	if not game_node.session_minigame_list.has(team_slot) or int(game_node.session_minigame_rounds.get(team_slot, 0)) != 2:
		return _fail("override_game.generate_session_playlist must restore dynamic team_slot with rounds=2 from sidecar")
	# Regression: returning from Official mode leaves >=1000 slots in memory; sidecar must still restore [team_slot]
	globals_node.set("session_playlist", [MinigameListResource.create(0, 1), MinigameListResource.create(same_slot, 1)])
	globals_node.load_playlist()
	game_node.generate_session_playlist()
	if game_node.session_minigame_list.size() != 1 or int(game_node.session_minigame_list[0]) != team_slot:
		return _fail("Official -> Custom transition must restore saved [team_slot] sidecar instead of keeping [0, same_slot], got %s" % str(game_node.session_minigame_list))
	sel_container.remove_child(sel_item_0)
	pl_node.selected_minigames_list_items.erase(sel_item_0)
	sel_item_0.add_button.free()
	sel_item_0.name_label.free()
	sel_item_0.minigame_icon.free()
	sel_item_0.free()
	# Regression: if saved custom mod is disabled, matched empty sidecar must clear stale Official session_playlist
	var saved_slot_team = custom_map[team_slot]
	custom_map.erase(team_slot)
	globals_node.set("session_playlist", [MinigameListResource.create(0, 1), MinigameListResource.create(same_slot, 1)])
	globals_node.load_playlist()
	pl_node.load_current_playlist()
	if not (globals_node.get("session_playlist") as Array).is_empty():
		return _fail("matched sidecar with all saved mods disabled must clear stale session_playlist instead of keeping Official leftovers")
	custom_map[team_slot] = saved_slot_team
	gm.set("custom_game", false)
	var p_save_abs: String = ProjectSettings.globalize_path(str(globals_node.get("playlist_save_path")))
	var p_sidecar_abs: String = p_save_abs.get_base_dir().path_join("mpm_custom_playlist.json")
	if FileAccess.file_exists(p_save_abs):
		DirAccess.remove_absolute(p_save_abs)
	if FileAccess.file_exists(p_sidecar_abs):
		DirAccess.remove_absolute(p_sidecar_abs)
	sel_container.free()
	custom_map[team_slot]["icon_texture"] = null

	# Regression: override_picker.pick_next_game preserves dynamic slot >= 1000 instead of falling back to 0
	var picker_script := ResourceLoader.load("res://minigames/intermission_new/components/intermission_game_picker.gd") as GDScript
	var picker_node = picker_script.new()
	var im_script := GDScript.new()
	im_script.source_code = "extends Node\nvar minigame_icon_resource_array: Array = []\nvar game = null\n"
	im_script.reload()
	var im_mgr := Node.new()
	im_mgr.set_script(im_script)
	im_mgr.game = game_node
	picker_node.intermission_manager = im_mgr
	var icon_stub_script := GDScript.new()
	icon_stub_script.source_code = "extends RefCounted\nvar minigame_identifier: int = %d\nvar icons_array_assigned_index: int = 4\n" % team_slot
	icon_stub_script.reload()
	picker_node.active_icons.append(icon_stub_script.new())
	root.add_child(im_mgr)
	root.add_child(picker_node)
	picker_node.pick_next_game(team_slot, 0)
	if int(game_node.session_next_minigame_identifier) != team_slot or int(picker_node.last_moved_grid_idx) != 4:
		return _fail("override_picker.pick_next_game must preserve team_slot and move viewfinder to grid index 4, got id=%d idx=%d" % [int(game_node.session_next_minigame_identifier), int(picker_node.last_moved_grid_idx)])

	# Regression: unknown controls_data icon keys are skipped instead of coerced to MouseLeftButton (0)
	custom_map[team_slot]["controls_data"] = [{
		"control_text": "TEST",
		"controller_text": "TEST",
		"keyboard_icons": ["KeyboardSpace", "KeyboardWASD"],
		"controller_icons": ["ControllerLeftStick", "ControllerFaceSouth"],
	}]
	picker_node._ensure_custom_icon_resources()
	var checked_ctrl_res: Intermission_IconResource = null
	for res in im_mgr.minigame_icon_resource_array:
		if int(res.identifier) == team_slot:
			checked_ctrl_res = res
			break
	if checked_ctrl_res == null or checked_ctrl_res.controls_data.is_empty():
		return _fail("override_picker must build controls_data for dynamic team_slot")
	var ctrl_entry: IntermissionControlInputLabelData = checked_ctrl_res.controls_data[0]
	if ctrl_entry.keyboard_icons != [InputIconMapping.InputAction.KeyboardWASD]:
		return _fail("unknown keyboard icon keys must be skipped instead of coerced to MouseLeftButton, got %s" % str(ctrl_entry.keyboard_icons))
	if ctrl_entry.controller_icons != [InputIconMapping.InputAction.ControllerFaceSouth]:
		return _fail("unknown controller icon keys must be skipped instead of coerced to MouseLeftButton, got %s" % str(ctrl_entry.controller_icons))

	Engine.remove_meta(&"mpm_team_party")
	Engine.remove_meta(&"mpm_core")
	Engine.remove_meta(&"_mpm_custom_minigames")
	Engine.remove_meta(&"_mpm_custom_minigames_hub")
	item_team.add_button.free()
	item_team.name_label.free()
	item_team.minigame_icon.free()
	item_team.free()
	picker_node.free()
	im_mgr.free()
	pl_node.free()
	game_node.free()
	impostor.free()
	catwalk.free()
	mortar.free()
	standoff.free()
	bubble.free()
	core.free()
	print("MULTI_MINIGAME_COEXISTENCE_PASSED")
	quit(0)


func _fail(msg: String) -> void:
	push_error("COEXISTENCE_TEST_FAIL: " + msg)
	quit(1)
