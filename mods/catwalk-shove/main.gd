extends Node

## MPML API v2 Entry Point for Catwalk Shove (脆皮钢桥).
## Uses mpm-core Hub v3 dynamic slot allocation (>= 1000) with "both"
## (FFA + team-party, allow_local_couch = false) admission.

const MOD_ID := "catwalk-shove"
const REG_RES_DIR := "res://mods_catwalk_shove/"
const DEFAULT_ROUNDS := 1

var _loader = null
var _mod_dir: String = ""
var _slot_id: int = -1
var _config_script = null
var _meshes_script = null
var _game_script = null
var _official_script: GDScript = null
var _registered_scripts: Dictionary = {}
var _packed_minigame_scene: PackedScene = null
var _icon_texture: Texture2D = null
var _added_playlist_entry: Resource = null


static func _pick_loc(en: String, cn: String, tw: String) -> String:
	var low: String = TranslationServer.get_locale().to_lower()
	if low == "zht" or low.contains("tw") or low.contains("hk") or low.contains("hant") or low.contains("mo"):
		return tw
	if low.begins_with("zh") or low == "zhs":
		return cn
	return en


static func _display_name() -> String:
	return _pick_loc("CATWALK SHOVE", "脆皮钢桥", "脆皮鋼橋")


static func _brief_content() -> String:
	return _pick_loc(
		"7 flush rows of twin steel plates over a molten furnace (1 real, 1 fake per row, no jump needed)! Pure Keyboard:\nWASD / Arrows (free 8-way crossing & feints)  ·  SPACE (vanilla-style power shove, 1.2s CD: blast rivals onto unknown plates, into broken holes, or off the bridge! +$40 if they plummet within 2.5s; +$30 for them if they land on a real plate!). Back rows collapse every 5s — fallers respawn in 1.6s to chase revenge! Supports FFA & team-party.",
		"炼钢炉上方 7 排紧挨平铺的左右双钢板（每排 1 真 1 假，无需跳跃键）！纯键盘操作：\nWASD / 方向键（自由走位、贴边急停假动作、绕洞卡位） · 空格（原版手感强力推搡，冷却 1.2s：正面推人上未知板探路，或侧面推入碎洞/桥外熔炉！2.5s 内推落得 +$40，推进真板反送对手 +$30！）。背后桥面每 5 秒整排塌陷，坠炉 1.6 秒空降复活追击复仇！支持混战与组队。",
		"煉鋼爐上方 7 排緊挨平鋪的左右雙鋼板（每排 1 真 1 假，無需跳躍鍵）！純鍵盤操作：\nWASD / 方向鍵（自由走位、貼邊急停假動作、繞洞卡位） · 空白鍵（原版手感強力推搡，冷卻 1.2s：正面推人上未知板探路，或側面推入碎洞/橋外熔爐！2.5s 內推落得 +$40，推進真板反送對手 +$30！）。背後橋面每 5 秒整排塌陷，墜爐 1.6 秒空降復活追擊復仇！支援混戰與組隊。"
	)


static func _controls_data() -> Array:
	var kb_only := _pick_loc("KEYBOARD · WASD + SPACE", "纯键盘 · WASD + 空格", "純鍵盤 · WASD + 空白鍵")
	return [
		{
			"control_text": _pick_loc("WASD / ARROWS: CROSS & FEINT", "WASD / 方向键: 自由过桥与假动作", "WASD / 方向鍵: 自由過橋與假動作"),
			"controller_text": kb_only,
			"keyboard_icons": ["KeyboardWASD", "KeyboardArrows"],
			"controller_icons": [],
		},
		{
			"control_text": _pick_loc("SPACE: POWER SHOVE RIVAL!", "空格: 原版强力推搡对手!", "空白鍵: 原版強力推搡對手!"),
			"controller_text": kb_only,
			"keyboard_icons": ["KeyboardW"],
			"controller_icons": [],
		},
	]


func _mod_init(loader) -> void:
	_loader = loader
	_mod_dir = str(loader.dir_of(MOD_ID))
	_try_register(loader)


func _mod_ready(loader) -> void:
	_loader = loader
	if _mod_dir.is_empty():
		_mod_dir = str(loader.dir_of(MOD_ID))
	if _packed_minigame_scene == null:
		_try_register(loader)
	else:
		_register_into_hub(loader)
	_ensure_default_playlist_entry()


func _try_register(loader) -> void:
	if _packed_minigame_scene != null:
		return
	_official_script = loader.compile(_mod_dir.path_join("official_minigame.gd"))
	_register_mod_scripts(loader)
	if not _prepare_packed_minigame_scene():
		return
	if _meshes_script != null and _meshes_script.has_method("build_catwalk_shove_icon"):
		_icon_texture = _meshes_script.build_catwalk_shove_icon() as Texture2D

	_register_into_hub(loader)

	if loader.has_method("on_lobby"):
		loader.on_lobby(func(_lobby): _ensure_default_playlist_entry())
	if loader.has_method("on_scene_script"):
		loader.on_scene_script("res://scripts/scenes/game/game.gd", _on_game_entered)
		loader.on_scene_script("res://scenes/local_game/script/local_game.gd", _on_game_entered)

	if loader.has_method("has_api") and bool(loader.call("has_api", "registry")):
		var reg = loader.registry("minigames")
		if reg is Dictionary:
			(reg as Dictionary)[MOD_ID] = REG_RES_DIR + "catwalk_shove_game.gd"

	loader.note("%s: initialized via mpm-core Hub v3 (slot=%d, mode=both, allow_local_couch=false)" % [MOD_ID, _slot_id])


func _register_mod_scripts(loader) -> void:
	var helper_files: Array[String] = [
		"config.gd",
		"arena_meshes.gd",
		"fx_pool.gd",
		"hud_ui.gd",
		"ai_controller.gd",
		"self_test.gd",
		"catwalk_shove_game.gd",
	]
	var use_register_api := false
	if loader.has_method("has_api"):
		use_register_api = bool(loader.call("has_api", "register_script"))
	if use_register_api and loader.has_method("register_script"):
		for rel in helper_files:
			var res_path: String = REG_RES_DIR + rel
			loader.register_script(MOD_ID, rel, res_path)
			_registered_scripts[rel] = ResourceLoader.load(res_path)
	elif loader.has_method("compile"):
		for rel in helper_files:
			var gd = loader.compile(_mod_dir.path_join(rel))
			if gd != null:
				gd.take_over_path(REG_RES_DIR + rel)
				_registered_scripts[rel] = gd
	_config_script = _registered_scripts.get("config.gd", null)
	_meshes_script = _registered_scripts.get("arena_meshes.gd", null)
	_game_script = _registered_scripts.get("catwalk_shove_game.gd", null)


func _prepare_packed_minigame_scene() -> bool:
	if _game_script == null or _official_script == null or _meshes_script == null or _config_script == null:
		_loader.note(MOD_ID + ": missing runtime script, skipping registration")
		return false
	var dummy_root: Node = _official_script.new()
	dummy_root.name = "CatwalkShove"
	var stage: Node3D = _game_script.new()
	stage.name = "Stage"
	dummy_root.add_child(stage)
	stage.owner = dummy_root

	var packed := PackedScene.new()
	var err: int = packed.pack(dummy_root)
	dummy_root.free()
	if err != OK:
		_loader.note(MOD_ID + ": failed to pack CatwalkShove scene, err=" + str(err))
		return false
	_packed_minigame_scene = packed
	return true


func _register_into_hub(loader) -> void:
	var spec := {
		"mod_id": MOD_ID,
		"scene_path": "",
		"packed_scene": _packed_minigame_scene,
		"icon_texture": _icon_texture,
		"default_rounds": DEFAULT_ROUNDS,
		"display_name": Callable(self, "_display_name"),
		"brief_content": Callable(self, "_brief_content"),
		"controls_data": Callable(self, "_controls_data"),
		"admission": {
			"mode_support": "both",
			"auto_ffa_fallback": true,
			"min_teams": 2,
			"max_teams": 4,
			"min_total_players": 2,
			"min_players_per_team": 1,
			"allow_local_couch": false,
		},
	}
	if _slot_id > 0:
		spec["slot_id"] = _slot_id
	if Engine.has_meta(&"mpm_core"):
		var core = Engine.get_meta(&"mpm_core")
		if core is Dictionary:
			var sdk = (core as Dictionary).get("minigame_sdk", null)
			if sdk != null and sdk.has_method("register_minigame"):
				var res = sdk.register_minigame(spec, loader)
				if res is Dictionary and bool((res as Dictionary).get("ok", false)):
					_slot_id = int((res as Dictionary).get("slot_id", -1))
					return
	# Fallback if mpm-core is absent in isolated unit test
	var custom_map: Dictionary = {}
	if loader != null and loader.has_method("registry"):
		var raw = loader.registry("custom_minigames")
		if raw is Dictionary:
			custom_map = raw as Dictionary
	if _slot_id <= 0:
		_slot_id = 1000
		while custom_map.has(_slot_id):
			_slot_id += 1
	spec["slot_id"] = _slot_id
	custom_map[_slot_id] = spec
	Engine.set_meta("_mpm_custom_minigames", custom_map)


func _get_globals_node() -> Node:
	if get_tree() == null or get_tree().root == null:
		return null
	return get_tree().root.get_node_or_null("Globals")


func _ensure_default_playlist_entry() -> void:
	if _packed_minigame_scene == null or _slot_id <= 0:
		return
	var glb := _get_globals_node()
	if glb == null:
		return
	var default_pl = glb.get("default_playlist")
	if default_pl is Array:
		var has_slot := false
		for item in default_pl:
			if item != null and int(item.get("game_identifier")) == _slot_id:
				has_slot = true
				break
		if not has_slot and ResourceLoader.exists("res://scripts/resources/minigame_list_resource.gd"):
			var mlr_script = ResourceLoader.load("res://scripts/resources/minigame_list_resource.gd")
			if mlr_script != null:
				var mlr: Resource = mlr_script.new() as Resource
				mlr.set("game_identifier", _slot_id)
				mlr.set("total_rounds", DEFAULT_ROUNDS)
				default_pl.append(mlr)
				_added_playlist_entry = mlr


func _on_game_entered(game_node: Node) -> void:
	if game_node == null or _packed_minigame_scene == null:
		return
	_ensure_default_playlist_entry()


func _exit_tree() -> void:
	var glb := _get_globals_node()
	if glb != null and _added_playlist_entry != null:
		var default_pl = glb.get("default_playlist")
		if default_pl is Array:
			(default_pl as Array).erase(_added_playlist_entry)
	_added_playlist_entry = null
	if Engine.has_meta(&"mpm_core"):
		var core = Engine.get_meta(&"mpm_core")
		if core is Dictionary:
			var sdk = (core as Dictionary).get("minigame_sdk", null)
			if sdk != null and sdk.has_method("unregister_minigame"):
				sdk.unregister_minigame(MOD_ID, _loader)
	if Engine.has_meta("_mpm_custom_minigames") and _slot_id > 0:
		var custom_map = Engine.get_meta("_mpm_custom_minigames")
		if custom_map is Dictionary:
			(custom_map as Dictionary).erase(_slot_id)
			if (custom_map as Dictionary).is_empty():
				Engine.remove_meta("_mpm_custom_minigames")
	_registered_scripts.clear()
	_config_script = null
	_meshes_script = null
	_game_script = null
	_official_script = null
	_packed_minigame_scene = null
	_icon_texture = null
