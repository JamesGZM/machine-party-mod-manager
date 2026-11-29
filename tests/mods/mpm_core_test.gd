extends SceneTree

## Headless test for mods/mpm-core/:
## - HUB_VERSION = 2 supersedes legacy HUB_VERSION = 1
## - event_bus (on, once, off, emit_event)
## - locale_utils (TW / CN / EN)
## - lobby_ui_coordinator v2 sets mpm_lobby_ui_coordinator_v2 and resolves overlapping panels

var _failed: bool = false
var _events_seen: Array[String] = []


func expect(cond: bool, label: String) -> void:
	if not cond:
		push_error("FAIL: " + label)
		_failed = true


func _on_once(payload: Dictionary) -> void:
	_events_seen.append("once:" + str(payload.get("v", "")))


func _on_persist(payload: Dictionary) -> void:
	_events_seen.append("on:" + str(payload.get("v", "")))


class MockLoader extends Node:
	var registries: Dictionary = {}
	var notes: Array[String] = []
	var overrides: Dictionary = {}
	var fail_paths: Dictionary = {}
	var _base_scripts: Dictionary = {}
	var _v1_scripts: Dictionary = {}
	var _temp_files: Array[String] = []
	var _kept: Array = []
	var scene_hooks: Dictionary = {}
	var node_cbs: Array = []

	func has_api(name: String) -> bool:
		return name in ["registry", "override_script_rel", "on_scene_script", "on_node_added", "note"]

	func registry(name: String) -> Dictionary:
		if not registries.has(name):
			registries[name] = {}
		return registries[name] as Dictionary

	func note(msg: String) -> void:
		notes.append(msg)

	func on_scene_script(path: String, cb: Callable) -> void:
		scene_hooks[path] = cb

	func on_node_added(cb: Callable) -> void:
		node_cbs.append(cb)

	func prepare_v1_chain(target_path: String) -> Dictionary:
		var idx: int = _base_scripts.size()
		var base_path: String = OS.get_user_data_dir().path_join("mpm_hub_base_%d_%d.gd" % [Time.get_ticks_usec(), idx])
		var bf := FileAccess.open(base_path, FileAccess.WRITE)
		bf.store_string("extends Node\n@export var kept_val: int = 0\nfunc hub_tier() -> int:\n\treturn 0\n")
		bf.close()
		_temp_files.append(base_path)
		var base_gd := ResourceLoader.load(base_path) as GDScript
		var v1_path: String = OS.get_user_data_dir().path_join("mpm_hub_v1_%d_%d.gd" % [Time.get_ticks_usec(), idx])
		var vf := FileAccess.open(v1_path, FileAccess.WRITE)
		vf.store_string("extends \"%s\"\nfunc hub_tier() -> int:\n\treturn 1\n" % base_path)
		vf.close()
		_temp_files.append(v1_path)
		var v1_gd := ResourceLoader.load(v1_path) as GDScript
		_base_scripts[target_path] = base_gd
		_v1_scripts[target_path] = v1_gd
		_kept.append(base_gd)
		_kept.append(v1_gd)
		return {"base": base_gd, "v1": v1_gd}

	func override_script_rel(_mod_id: String, target_path: String, _rel: String) -> bool:
		if fail_paths.has(target_path):
			return false
		var parent_gd: GDScript = _v1_scripts.get(target_path, _base_scripts.get(target_path, null)) as GDScript
		if parent_gd == null:
			var base_path: String = OS.get_user_data_dir().path_join("mpm_hub_base_%d_%d.gd" % [Time.get_ticks_usec(), _base_scripts.size()])
			var bf := FileAccess.open(base_path, FileAccess.WRITE)
			bf.store_string("extends Node\n@export var kept_val: int = 0\nfunc hub_tier() -> int:\n\treturn 0\n")
			bf.close()
			_temp_files.append(base_path)
			parent_gd = ResourceLoader.load(base_path) as GDScript
			_base_scripts[target_path] = parent_gd
		var sub_gd := GDScript.new()
		sub_gd.source_code = "extends \"%s\"\nfunc is_hub_v2_override() -> bool:\n\treturn true\nfunc hub_tier() -> int:\n\treturn 2\n" % parent_gd.resource_path
		if sub_gd.reload() != OK:
			return false
		sub_gd.take_over_path(target_path)
		_kept.append(parent_gd)
		_kept.append(sub_gd)
		overrides[target_path] = true
		return true

	func cleanup_temp_files() -> void:
		for p in _temp_files:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
			if FileAccess.file_exists(p + ".uid"):
				DirAccess.remove_absolute(p + ".uid")
		_temp_files.clear()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var loader := MockLoader.new()
	root.add_child(loader)

	# Simulate legacy HUB_VERSION = 1 installed before mpm-core (including 2-hop base -> v1 -> v2 chain), plus partial upgrade retry on _mod_ready
	var hub: Dictionary = loader.registry("custom_minigames_hub")
	hub["version"] = 1
	hub["installed_paths"] = {
		"res://scripts/scenes/game/game.gd": true,
		"res://scenes/local_game/script/local_game.gd": true,
		"res://scenes/lobby/components/playlist_handler.gd": true,
		"res://minigames/intermission_new/components/intermission_game_picker.gd": true,
	}
	var v1_chain: Dictionary = loader.prepare_v1_chain("res://scripts/scenes/game/game.gd")
	hub["cached_overrides"] = {
		v1_chain["base"]: v1_chain["v1"],
	}
	loader.fail_paths["res://scripts/scenes/game/game.gd"] = true

	var core_script := load("res://main.gd") as GDScript
	var core := core_script.new() as Node
	root.add_child(core)
	core.call("_mod_init", loader)
	expect(int(hub.get("version", 0)) == 1, "partial v2 upgrade keeps HUB_VERSION at 1 until all paths succeed")
	loader.fail_paths.erase("res://scripts/scenes/game/game.gd")
	core.call("_mod_ready", loader)

	expect(int(hub.get("version", 0)) == 3, "mpm-core upgrades HUB_VERSION 1 -> 3 after retry")
	expect(loader.overrides.size() == 4, "mpm-core installs all 4 HUB v2 overrides")
	expect((hub.get("cached_overrides", {}) as Dictionary).size() >= 4, "mpm-core caches all HUB v2 base->override mappings")
	expect(bool(hub.get("node_hook_installed", false)) and loader.node_cbs.size() == 1, "mpm-core registers cached_overrides on_node_added hook")
	var pre_node := Node.new()
	var game_base_gd: GDScript = loader._base_scripts["res://scripts/scenes/game/game.gd"] as GDScript
	pre_node.set_script(game_base_gd)
	pre_node.set(&"kept_val", 42)
	core.call("_apply_cached_override", pre_node)
	expect(pre_node.has_method("is_hub_v2_override") and bool(pre_node.call("is_hub_v2_override")) and int(pre_node.call("hub_tier")) == 2 and int(pre_node.get(&"kept_val")) == 42, "_apply_cached_override upgrades 2-hop preloaded base script directly to v2 and preserves exports")
	pre_node.free()
	expect(Engine.has_meta(&"mpm_core"), "mpm_core Engine meta published")
	var meta: Dictionary = Engine.get_meta(&"mpm_core") as Dictionary
	var bus = meta["event_bus"]
	var loc = meta["locale"]
	var coord = meta["lobby_ui"]

	# Event bus tests
	var persist_cb := Callable(self, "_on_persist")
	bus.on("round.start", persist_cb)
	bus.once("round.start", Callable(self, "_on_once"))
	bus.emit_event("round.start", {"v": "1"})
	bus.emit_event("round.start", {"v": "2"})
	bus.off("round.start", persist_cb)
	bus.emit_event("round.start", {"v": "3"})
	expect(_events_seen == ["on:1", "once:1", "on:2"], "event_bus on/once/off/emit works")

	# Locale helper tests
	expect(bool(loc.is_tw_locale("zh_Hant_TW")), "is_tw_locale detects zh_Hant_TW")
	expect(bool(loc.is_cn_locale("zh_CN")), "is_cn_locale detects zh_CN")

	# Lobby UI coordinator v2 tests
	var lobby := Node.new()
	root.add_child(lobby)
	var ui_layer := CanvasLayer.new()
	lobby.add_child(ui_layer)
	var p1 := PanelContainer.new()
	p1.custom_minimum_size = Vector2(200.0, 100.0)
	p1.offset_left = 24.0
	p1.offset_top = 24.0
	p1.offset_right = 224.0
	p1.offset_bottom = 124.0
	ui_layer.add_child(p1)
	var p2 := PanelContainer.new()
	p2.custom_minimum_size = Vector2(200.0, 100.0)
	p2.offset_left = 24.0
	p2.offset_top = 24.0
	p2.offset_right = 224.0
	p2.offset_bottom = 124.0
	ui_layer.add_child(p2)

	coord.attach_lobby(lobby)
	expect(not Engine.has_meta(&"mpm_lobby_ui_coordinator_v2"), "mpm_lobby_ui_coordinator_v2 stays inactive until a panel registers")
	coord.register_panel(p1)
	coord.register_panel(p2)
	await process_frame
	coord.layout()
	expect(bool(Engine.get_meta(&"mpm_lobby_ui_coordinator_v2", false)), "mpm_lobby_ui_coordinator_v2 active after panel registration")
	expect(p2.offset_top > p1.offset_top, "lobby_ui_coordinator shifts overlapping panel down")

	# Minigame SDK & dynamic slot allocation (>= 1000)
	var sdk = meta["minigame_sdk"]
	var custom_map: Dictionary = loader.registry("custom_minigames")
	custom_map[6] = {"mod_id": "roller-carnival", "slot_id": 6}
	Engine.set_meta("_mpm_custom_minigames", custom_map)
	var reg_events: Array = []
	bus.on("mpm_core.minigame_registered", func(p: Dictionary) -> void:
		reg_events.append(str(p.get("mod_id", "")) + ":" + str(p.get("slot_id", "")))
	)
	var r1: Dictionary = sdk.register_minigame({"mod_id": "demo-a", "display_name": "Demo A"}, loader)
	var r2: Dictionary = sdk.register_minigame({"mod_id": "demo-b", "display_name": "Demo B"}, loader)
	var r1_dup: Dictionary = sdk.register_minigame({"mod_id": "demo-a", "display_name": "Demo A"}, loader)
	var slot_a: int = int(r1.get("slot_id", 0))
	var slot_b: int = int(r2.get("slot_id", 0))
	expect(bool(r1.get("ok", false)) and slot_a >= 1000, "first dynamic slot >= 1000")
	expect(bool(r2.get("ok", false)) and slot_b >= 1000 and slot_b != slot_a, "second dynamic slot >= 1000 and distinct")
	expect(int(r1_dup.get("slot_id", 0)) == slot_a, "re-registering demo-a reuses slot %d" % slot_a)
	expect(reg_events.size() == 3 and reg_events[0] == "demo-a:" + str(slot_a), "minigame_registered event emitted with deterministic slot")
	expect(bool(sdk.unregister_minigame("demo-a", loader)), "unregister_minigame removes demo-a")
	expect(not custom_map.has(slot_a), "slot %d removed from _mpm_custom_minigames" % slot_a)
	var subset_loader := MockLoader.new()
	var r2_subset: Dictionary = sdk.register_minigame({"mod_id": "demo-b", "display_name": "Demo B"}, subset_loader)
	expect(int(r2_subset.get("slot_id", 0)) == slot_b, "demo-b receives identical slot regardless of installed mod subset")
	sdk.unregister_minigame("demo-b", subset_loader)
	sdk.unregister_minigame("demo-b", loader)
	subset_loader.free()
	Engine.set_meta("_mpm_custom_minigames", custom_map)

	# MpmFxPool tests
	var fx_holder := Node3D.new()
	root.add_child(fx_holder)
	var pool = meta["create_fx_pool"].call()
	var created_count: int = int(pool.register_pool("spark", fx_holder, func() -> Node:
		return Node3D.new()
	, 2))
	expect(created_count == 2 and int(pool.available_count("spark")) == 2, "MpmFxPool registers 2 pooled nodes")
	expect(int(pool.warmup("spark")) == 2, "MpmFxPool warmup touches 2 nodes")
	var fx1 = pool.acquire("spark", 0.5)
	var fx2 = pool.acquire("spark", 0.5)
	var fx3 = pool.acquire("spark", 0.5)
	expect(fx1 != null and fx2 != null and fx3 == null, "MpmFxPool caps active nodes at capacity")
	expect(int(pool.active_count("spark")) == 2 and int(pool.available_count("spark")) == 0, "MpmFxPool tracks active/available counts")
	pool.tick(0.3)
	expect(int(pool.active_count("spark")) == 2, "MpmFxPool keeps nodes active before expiry")
	pool.tick(0.3)
	expect(int(pool.active_count("spark")) == 0 and int(pool.available_count("spark")) == 2, "MpmFxPool auto-releases expired nodes")
	pool.clear()
	fx_holder.free()

	# HookChain (SDK-4) tests
	var chain = meta["hook_chain"]
	var hook_order: Array = []
	var h_late: String = str(chain.add_hook("demo.calc", func(ctx, args: Array):
		hook_order.append("late")
		return int(ctx.next([int(args[0]) + 1])) * 2
	, 10))
	var h_early: String = str(chain.add_hook("demo.calc", func(ctx, args: Array):
		hook_order.append("early")
		return int(ctx.next([int(args[0]) * 3]))
	, -10))
	var calc_result: int = int(chain.invoke("demo.calc", func(x: int) -> int:
		hook_order.append("base")
		return x + 5
	, [4]))
	# (4 * 3 + 1 + 5) * 2 = 36
	expect(calc_result == 36, "hook_chain transforms args & return value in priority order")
	expect(hook_order == ["early", "late", "base"], "hook_chain executes lower priority number first")
	expect(bool(chain.remove_hook("demo.calc", h_late)), "hook_chain remove_hook removes late hook")
	expect(int(chain.hook_count("demo.calc")) == 1, "hook_chain hook_count == 1 after removal")
	var h_short: String = str(chain.add_hook("demo.calc", func(_ctx, _args: Array):
		return 999
	, -50))
	expect(int(chain.invoke("demo.calc", func(_x: int) -> int:
		return 0
	, [1])) == 999, "hook_chain supports short-circuit return")
	chain.remove_hook("demo.calc", h_early)
	chain.remove_hook("demo.calc", h_short)
	expect(int(chain.hook_count("demo.calc")) == 0, "hook_chain empty after removing all hooks")

	# Admission gating tests
	var mod_both: Dictionary = {"mod_id": "both-mod"}
	var mod_team: Dictionary = {
		"mod_id": "team-mod",
		"admission": {
			"mode_support": "team_only",
			"min_teams": 2,
			"max_teams": 2,
			"min_total_players": 4,
			"min_players_per_team": 2,
			"allow_local_couch": false,
		},
	}
	var mod_ffa: Dictionary = {
		"mod_id": "ffa-mod",
		"admission": {"mode_support": "ffa_only"},
	}

	var res_both_ffa: Dictionary = sdk.evaluate_minigame_eligibility(mod_both, {"team_enabled": false, "total_players": 2})
	var res_both_team: Dictionary = sdk.evaluate_minigame_eligibility(mod_both, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}, "total_players": 2})
	expect(bool(res_both_ffa.get("eligible", false)) and bool(res_both_team.get("eligible", false)), "default both mod is eligible in FFA and Team Party")

	var res_team_ffa: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": false, "total_players": 4})
	expect(not bool(res_team_ffa.get("eligible", true)) and bool(res_team_ffa.get("hard_blocked", false)) and str(res_team_ffa.get("reason_key", "")) == "needs_team_mode", "team_only hard-blocked in FFA")

	var res_team_ok: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 1, 3: 2, 4: 2}, "total_players": 4})
	expect(bool(res_team_ok.get("eligible", false)) and not bool(res_team_ok.get("hard_blocked", true)), "team_only eligible in 2v2")

	var res_team_3t: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": true, "team_count": 3, "teams": {1: 1, 2: 2, 3: 3, 4: 1}, "total_players": 4})
	expect(not bool(res_team_3t.get("eligible", true)) and bool(res_team_3t.get("hard_blocked", false)) and str(res_team_3t.get("reason_key", "")) == "team_count_out_of_range", "team_only hard-blocked when team_count > max_teams")

	var res_team_2v0: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 1, 3: 1, 4: 1}, "total_players": 4})
	expect(not bool(res_team_2v0.get("eligible", true)) and bool(res_team_2v0.get("soft_warning", false)) and str(res_team_2v0.get("reason_key", "")) == "needs_more_teams", "team_only soft-warned in asymmetric 2v0")

	var res_team_1v2: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 2, 3: 2, 4: 2}, "total_players": 4})
	expect(not bool(res_team_1v2.get("eligible", true)) and bool(res_team_1v2.get("soft_warning", false)) and str(res_team_1v2.get("reason_key", "")) == "needs_more_per_team", "team_only soft-warned in 1v3 when min_players_per_team == 2")

	var res_team_players: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}, "total_players": 2})
	expect(not bool(res_team_players.get("eligible", true)) and bool(res_team_players.get("soft_warning", false)) and str(res_team_players.get("reason_key", "")) == "needs_more_players", "min_total_players triggers soft warning")

	var res_team_local: Dictionary = sdk.evaluate_minigame_eligibility(mod_team, {"is_local": true, "total_players": 4})
	expect(not bool(res_team_local.get("eligible", true)) and bool(res_team_local.get("hard_blocked", false)) and str(res_team_local.get("reason_key", "")) == "local_unsupported", "allow_local_couch=false hard-blocked in local mode")

	var res_ffa_ok: Dictionary = sdk.evaluate_minigame_eligibility(mod_ffa, {"team_enabled": false, "total_players": 2})
	var res_ffa_blocked: Dictionary = sdk.evaluate_minigame_eligibility(mod_ffa, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}, "total_players": 2})
	expect(bool(res_ffa_ok.get("eligible", false)) and not bool(res_ffa_blocked.get("eligible", true)) and bool(res_ffa_blocked.get("hard_blocked", false)) and str(res_ffa_blocked.get("reason_key", "")) == "ffa_only", "ffa_only eligible in FFA and hard-blocked in Team Party")

	expect(not str(sdk.format_admission_tag(res_team_ffa, mod_team)).is_empty(), "format_admission_tag returns non-empty tag for blocked mod")
	expect(str(sdk.format_admission_tag(res_team_ok, mod_team)).is_empty(), "format_admission_tag returns empty string for eligible mod")

	# Auto-temp-teams admission behavior
	var mod_auto_team: Dictionary = {
		"mod_id": "auto-team-mod",
		"admission": {
			"mode_support": "team_only",
			"auto_temp_teams": true,
			"min_teams": 2,
			"max_teams": 4,
			"min_total_players": 2,
			"min_players_per_team": 1,
			"allow_local_couch": false,
		},
	}
	var saved_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var res_auto_ffa: Dictionary = sdk.evaluate_minigame_eligibility(mod_auto_team, {"team_enabled": false, "total_players": 2})
	expect(not bool(res_auto_ffa.get("eligible", true)) and bool(res_auto_ffa.get("hard_blocked", false)) and str(res_auto_ffa.get("reason_key", "")) == "needs_team_mode" and not bool(res_auto_ffa.get("auto_temp_teams_active", true)), "team_only mod stays hard-blocked in FFA even with auto_temp_teams=true")
	expect(str(sdk.format_admission_tag(res_auto_ffa, mod_auto_team)) == "[Team Mode]", "format_admission_tag returns [Team Mode] for team_only mod in FFA")
	TranslationServer.set_locale("zh_TW")
	expect(str(sdk.format_admission_tag(res_auto_ffa, mod_auto_team)) == "[需組隊]", "format_admission_tag returns [需組隊] for team_only mod in zh_TW FFA")
	TranslationServer.set_locale("en")
	var res_auto_collapse: Dictionary = sdk.evaluate_minigame_eligibility(mod_auto_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 1}, "total_players": 2})
	expect(bool(res_auto_collapse.get("eligible", false)) and bool(res_auto_collapse.get("auto_temp_teams_active", false)), "auto_temp_teams team_only mod stays eligible on single-team collapse when Team Party is ON")
	expect(str(sdk.format_admission_tag(res_auto_collapse, mod_auto_team)) == "[Auto Teams]", "format_admission_tag returns [Auto Teams] on single-team collapse")
	TranslationServer.set_locale("zh_TW")
	expect(str(sdk.format_admission_tag(res_auto_collapse, mod_auto_team)) == "[自動分隊]", "format_admission_tag returns [自動分隊] in zh_TW on single-team collapse")
	TranslationServer.set_locale(saved_locale)
	var res_auto_5teams: Dictionary = sdk.evaluate_minigame_eligibility(mod_auto_team, {"team_enabled": true, "team_count": 5, "total_players": 5})
	expect(not bool(res_auto_5teams.get("eligible", true)) and bool(res_auto_5teams.get("hard_blocked", false)) and str(res_auto_5teams.get("reason_key", "")) == "team_count_out_of_range", "team_only still enforces max_teams even when auto_temp_teams=true")
	var res_auto_2teams: Dictionary = sdk.evaluate_minigame_eligibility(mod_auto_team, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 2}, "total_players": 2})
	expect(bool(res_auto_2teams.get("eligible", false)) and not bool(res_auto_2teams.get("auto_temp_teams_active", true)) and str(sdk.format_admission_tag(res_auto_2teams, mod_auto_team)).is_empty(), "auto_temp_teams clears flag and tag when explicit teams are active")
	var res_auto_local: Dictionary = sdk.evaluate_minigame_eligibility(mod_auto_team, {"is_local": true, "total_players": 2})
	expect(bool(res_auto_local.get("hard_blocked", false)) and str(res_auto_local.get("reason_key", "")) == "local_unsupported", "auto_temp_teams still respects allow_local_couch=false")

	# Explicit bounds on a "both" mod WITHOUT auto_ffa_fallback must still be enforced
	var mod_strict_both: Dictionary = {
		"mod_id": "strict-both",
		"admission": {"mode_support": "both", "min_teams": 2, "max_teams": 2, "min_players_per_team": 2},
	}
	var res_sb_5t: Dictionary = sdk.evaluate_minigame_eligibility(mod_strict_both, {"team_enabled": true, "team_count": 3, "total_players": 6})
	expect(bool(res_sb_5t.get("hard_blocked", false)) and str(res_sb_5t.get("reason_key", "")) == "team_count_out_of_range", "strict both mod enforces max_teams")
	var res_sb_1t: Dictionary = sdk.evaluate_minigame_eligibility(mod_strict_both, {"team_enabled": true, "team_count": 2, "teams": {1: 1, 2: 1}, "total_players": 2})
	expect(bool(res_sb_1t.get("soft_warning", false)) and str(res_sb_1t.get("reason_key", "")) == "needs_more_teams", "strict both mod enforces min_teams on single-team collapse")

	# Regression #1: register_minigame() round-trip must preserve default "both" without forcing explicit bounds
	var reg_both: Dictionary = sdk.register_minigame({"mod_id": "default-both-rt"}, loader)
	var reg_both_entry: Dictionary = reg_both["entry"] as Dictionary
	var res_both_rt: Dictionary = sdk.evaluate_minigame_eligibility(reg_both_entry, {"team_enabled": true, "team_count": 2, "teams": {1: 1}, "total_players": 1})
	expect(bool(res_both_rt.get("eligible", false)), "registered default both mod stays eligible for solo player in team mode")

	# Regression #2: build_admission_context() auto-detects GameManager.local_game
	var gm_script := GDScript.new()
	gm_script.source_code = "extends Node\nvar local_game: bool = true\n"
	gm_script.reload()
	var gm_node := gm_script.new() as Node
	gm_node.name = "GameManager"
	root.add_child(gm_node)
	var auto_ctx: Dictionary = sdk.build_admission_context({})
	expect(bool(auto_ctx.get("is_local", false)), "build_admission_context auto-detects GameManager.local_game = true")
	gm_node.free()

	# Regression #3: online game.gd:_ready() calls generate_session_playlist() before PlayerManager.add_player();
	# build_admission_context() must count NetworkManager.connected_players + lobby-bots bots.
	var pm_script := GDScript.new()
	pm_script.source_code = "extends Node\nvar player_presences: Dictionary = {}\n"
	pm_script.reload()
	var pm_node := pm_script.new() as Node
	pm_node.name = "PlayerManager"
	root.add_child(pm_node)

	var nm_script := GDScript.new()
	nm_script.source_code = "extends Node\nvar active_backend: Dictionary = {\"connected_players\": {1: {\"name\": \"Host\"}}}\n"
	nm_script.reload()
	var nm_node := nm_script.new() as Node
	nm_node.name = "NetworkManager"
	root.add_child(nm_node)

	var ml_node := Node.new()
	ml_node.name = "ModLoader"
	root.add_child(ml_node)
	var lb_script := GDScript.new()
	lb_script.source_code = "extends Node\nconst FIRST_ID := 2147483647\nvar bots: Dictionary = {2147483646: 1, 2147483645: 2, 2147483644: 3}\n"
	lb_script.reload()
	var lb_node := lb_script.new() as Node
	lb_node.name = "lobby-bots"
	ml_node.add_child(lb_node)

	var online_ctx: Dictionary = sdk.build_admission_context({"is_local": false})
	expect(int(online_ctx.get("total_players", -1)) == 4, "build_admission_context counts NetworkManager + lobby-bots when player_presences is empty")
	var online_min2: Dictionary = sdk.evaluate_minigame_eligibility({"mod_id": "vg-sim", "admission": {"min_total_players": 2}}, {"is_local": false})
	expect(bool(online_min2.get("eligible", false)), "min_total_players=2 passes before PlayerManager.add_player when host+bots >= 2")
	ml_node.free()
	nm_node.free()
	pm_node.free()

	# Regression #4: dynamic-slot (>= 1000) custom playlist sidecar save & restore across slot shifts
	var sidecar_dir: String = OS.get_user_data_dir().path_join("mpm_sidecar_test_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(sidecar_dir)
	var vanilla_save: String = sidecar_dir.path_join("machine_party_playlist.save")
	var vf := FileAccess.open(vanilla_save, FileAccess.WRITE)
	vf.store_line(JSON.stringify([{"gid": 0, "r": 2}, {"gid": 1002, "r": 3}]))
	vf.close()
	var custom_saved_map: Dictionary = {
		1002: {"mod_id": "voltage-greed", "slot_id": 1002},
		1003: {"mod_id": "bonus-standoff", "slot_id": 1003},
	}
	var session_pl := [
		{"game_identifier": 1002, "total_rounds": 3},
		{"game_identifier": 0, "total_rounds": 2},
	]
	expect(bool(sdk.save_custom_playlist_sidecar(session_pl, custom_saved_map, vanilla_save)), "save_custom_playlist_sidecar succeeds with dynamic slot")
	var session_pl_overwrite := [
		{"game_identifier": 1003, "total_rounds": 1},
	]
	expect(bool(sdk.save_custom_playlist_sidecar(session_pl_overwrite, custom_saved_map, vanilla_save)), "save_custom_playlist_sidecar cleanly overwrites existing sidecar")
	expect(bool(sdk.save_custom_playlist_sidecar(session_pl, custom_saved_map, vanilla_save)), "save_custom_playlist_sidecar restores initial sidecar payload after overwrite")
	# Failed sidecar overwrite (blocked .bak swap) must preserve existing sidecar intact without leaving empty/corrupt file
	var sidecar_json_path: String = sidecar_dir.path_join("mpm_custom_playlist.json")
	var pre_blocker_content: String = FileAccess.get_file_as_string(sidecar_json_path)
	var bak_blocker_nested: String = sidecar_json_path + ".bak/lock_dir"
	DirAccess.make_dir_recursive_absolute(bak_blocker_nested)
	expect(not bool(sdk.save_custom_playlist_sidecar(session_pl_overwrite, custom_saved_map, vanilla_save)), "save_custom_playlist_sidecar returns false when .bak backup swap is blocked")
	expect(FileAccess.get_file_as_string(sidecar_json_path) == pre_blocker_content and not FileAccess.file_exists(sidecar_json_path + ".tmp"), "blocked sidecar overwrite preserves previous sidecar bytes intact")
	DirAccess.remove_absolute(bak_blocker_nested)
	DirAccess.remove_absolute(sidecar_json_path + ".bak")
	# Crash between vanilla save & sidecar commit: primary sidecar missing, paired .bak + vanilla.bak present -> restore both!
	var paired_vanilla_raw: String = FileAccess.get_file_as_string(vanilla_save)
	var v_bak_f := FileAccess.open(vanilla_save + ".bak", FileAccess.WRITE)
	v_bak_f.store_string(paired_vanilla_raw)
	v_bak_f.close()
	var s_bak_f := FileAccess.open(sidecar_json_path + ".bak", FileAccess.WRITE)
	s_bak_f.store_string(pre_blocker_content)
	s_bak_f.close()
	DirAccess.remove_absolute(sidecar_json_path)
	var v_new_f := FileAccess.open(vanilla_save, FileAccess.WRITE)
	v_new_f.store_line(JSON.stringify([{"gid": 0, "r": 1}]))
	v_new_f.close()
	var bak_recovered: Dictionary = sdk.restore_custom_playlist_sidecar_state(custom_saved_map, vanilla_save, [0, 1])
	var bak_entries: Array = bak_recovered.get("entries", []) as Array
	expect(bool(bak_recovered.get("matched", false)) and bak_entries.size() == 2 and int((bak_entries[0] as Dictionary)["gid"]) == 1002 and FileAccess.file_exists(sidecar_json_path) and FileAccess.get_file_as_string(vanilla_save) == paired_vanilla_raw, "restore_custom_playlist_sidecar_state recovers missing primary sidecar + vanilla save from paired .bak backups")
	# Crash AFTER vanilla save overwritten BEFORE sidecar rotated: primary sidecar still intact + vanilla.bak present -> recovers vanilla save!
	var v_bak_f2 := FileAccess.open(vanilla_save + ".bak", FileAccess.WRITE)
	v_bak_f2.store_string(paired_vanilla_raw)
	v_bak_f2.close()
	var v_new_f2 := FileAccess.open(vanilla_save, FileAccess.WRITE)
	v_new_f2.store_line(JSON.stringify([{"gid": 0, "r": 1}]))
	v_new_f2.close()
	var pre_rotate_recovered: Dictionary = sdk.restore_custom_playlist_sidecar_state(custom_saved_map, vanilla_save, [0, 1])
	var pre_rotate_entries: Array = pre_rotate_recovered.get("entries", []) as Array
	expect(bool(pre_rotate_recovered.get("matched", false)) and pre_rotate_entries.size() == 2 and FileAccess.get_file_as_string(vanilla_save) == paired_vanilla_raw and not FileAccess.file_exists(vanilla_save + ".bak"), "restore_custom_playlist_sidecar_state recovers vanilla.bak paired with unrotated primary sidecar")
	var shifted_map: Dictionary = {
		1005: {"mod_id": "voltage-greed", "slot_id": 1005},
	}
	var restored: Array = sdk.restore_custom_playlist_sidecar(shifted_map, vanilla_save, [0, 1])
	expect(restored.size() == 2 and int((restored[0] as Dictionary)["gid"]) == 1005 and int((restored[0] as Dictionary)["r"]) == 3 and int((restored[1] as Dictionary)["gid"]) == 0, "restore_custom_playlist_sidecar remaps mod_id to shifted slot 1005 and preserves order/rounds")
	var restored_state: Dictionary = sdk.restore_custom_playlist_sidecar_state({}, vanilla_save, [0, 1])
	var vf_only_dyn := FileAccess.open(vanilla_save, FileAccess.WRITE)
	vf_only_dyn.store_line(JSON.stringify([{"gid": 1002, "r": 3}]))
	vf_only_dyn.close()
	sdk.save_custom_playlist_sidecar([{"game_identifier": 1002, "total_rounds": 3}], custom_saved_map, vanilla_save)
	restored_state = sdk.restore_custom_playlist_sidecar_state({}, vanilla_save, [0, 1])
	expect(bool(restored_state.get("matched", false)) and (restored_state.get("entries", []) as Array).is_empty(), "matched sidecar with all saved dynamic mods disabled reports matched=true with empty entries")
	# External vanilla overwrite invalidates sidecar
	var vf2 := FileAccess.open(vanilla_save, FileAccess.WRITE)
	vf2.store_line(JSON.stringify([{"gid": 0, "r": 1}]))
	vf2.close()
	var unmatched_state: Dictionary = sdk.restore_custom_playlist_sidecar_state(shifted_map, vanilla_save, [0, 1])
	expect(not bool(unmatched_state.get("matched", true)) and sdk.restore_custom_playlist_sidecar(shifted_map, vanilla_save, [0, 1]).is_empty(), "external vanilla playlist overwrite yields matched=false and empty entries")
	# Vanilla-only save removes sidecar file
	expect(bool(sdk.save_custom_playlist_sidecar([{"game_identifier": 0, "total_rounds": 1}], custom_saved_map, vanilla_save)), "vanilla-only save cleans up sidecar")
	expect(not FileAccess.file_exists(sidecar_dir.path_join("mpm_custom_playlist.json")), "sidecar file removed when no dynamic slots remain")
	# Vanilla-only crash recovery: interrupted commit before first sidecar creation must restore vanilla-only save & clear journal
	var vonly_dir: String = OS.get_user_data_dir().path_join("mpm_vonly_commit_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(vonly_dir)
	var vonly_save: String = vonly_dir.path_join("machine_party_playlist.save")
	var vonly_init: String = "[{\"gid\":0,\"r\":3}]\n"
	var vof := FileAccess.open(vonly_save, FileAccess.WRITE)
	vof.store_string(vonly_init)
	vof.close()
	var vof_bak := FileAccess.open(vonly_save + ".commit.bak", FileAccess.WRITE)
	vof_bak.store_string(vonly_init)
	vof_bak.close()
	var vof_corrupt := FileAccess.open(vonly_save, FileAccess.WRITE)
	vof_corrupt.store_string("[]\n")
	vof_corrupt.close()
	var j_f := FileAccess.open(vonly_dir.path_join("mpm_playlist_commit.json"), FileAccess.WRITE)
	j_f.store_string(JSON.stringify({"version": 1, "had_prev_vanilla": true, "had_prev_sidecar": false}))
	j_f.close()
	var rec_vonly: Dictionary = sdk.restore_custom_playlist_sidecar_state(custom_saved_map, vonly_save, [0, 1])
	var vonly_entries: Array = rec_vonly.get("entries", []) as Array
	expect(bool(rec_vonly.get("matched", false)) and vonly_entries.size() == 1 and int((vonly_entries[0] as Dictionary)["gid"]) == 0 and int((vonly_entries[0] as Dictionary)["r"]) == 3 and FileAccess.get_file_as_string(vonly_save) == vonly_init and not FileAccess.file_exists(vonly_save + ".commit.bak") and not FileAccess.file_exists(vonly_dir.path_join("mpm_playlist_commit.json")), "interrupted vanilla-only-to-custom commit recovers vanilla save and returns matched entries cleanly")
	# Unrecoverable journal (missing .commit.bak) must fail closed without clobbering on commit_custom_playlist_save
	var bad_j := FileAccess.open(vonly_dir.path_join("mpm_playlist_commit.json"), FileAccess.WRITE)
	bad_j.store_string(JSON.stringify({"version": 1, "had_prev_vanilla": true, "had_prev_sidecar": false}))
	bad_j.close()
	expect(not bool(sdk.commit_custom_playlist_save(session_pl, custom_saved_map, vonly_save)), "commit_custom_playlist_save refuses overwriting when an unrecoverable journal exists")
	DirAccess.remove_absolute(vonly_dir.path_join("mpm_playlist_commit.json"))
	DirAccess.remove_absolute(vonly_save)
	DirAccess.remove_absolute(vonly_dir)

	DirAccess.remove_absolute(vanilla_save)
	DirAccess.remove_absolute(sidecar_dir)

	# Event bus round-trip for team_party.state_changed
	var tp_events: Array = []
	var tp_cb := func(p: Dictionary) -> void:
		tp_events.append(bool(p.get("enabled", false)))
	bus.on("team_party.state_changed", tp_cb)
	bus.emit_event("team_party.state_changed", {"enabled": true, "team_count": 2})
	bus.off("team_party.state_changed", tp_cb)
	expect(tp_events == [true], "team_party.state_changed event round-trip works")

	for meta_key in ["_mpm_custom_minigames", "_mpm_custom_minigames_hub", "mpm_core", "mpm_team_party", "mpm_lobby_ui_coordinator_v2"]:
		if Engine.has_meta(meta_key):
			Engine.remove_meta(meta_key)
	hub.clear()
	loader.registries.clear()
	loader._base_scripts.clear()
	loader._v1_scripts.clear()
	loader._kept.clear()
	loader.cleanup_temp_files()
	lobby.free()
	core.free()
	loader.free()
	for uid_rel in [
		"res://main.gd.uid",
		"res://event_bus.gd.uid",
		"res://locale_utils.gd.uid",
		"res://lobby_ui_coordinator.gd.uid",
		"res://minigame_sdk.gd.uid",
		"res://fx_pool.gd.uid",
		"res://hook_chain.gd.uid",
	]:
		if FileAccess.file_exists(uid_rel):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(uid_rel))

	if _failed:
		quit(1)
		return
	print("MPM Core checks passed")
	quit(0)
