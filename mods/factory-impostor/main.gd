extends Node

## MPML API v2 Entry Point for Factory Impostor (冒牌工人 / 混水摸鱼).
## Uses mpm-core Hub v3 dynamic slot allocation (>= 1000) with "both"
## (FFA + team-party, allow_local_couch = false) admission.

const MOD_ID := "factory-impostor"
const REG_RES_DIR := "res://mods_factory_impostor/"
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
	return _pick_loc("FACTORY IMPOSTOR", "冒牌工人", "冒牌工人")


static func _brief_content() -> String:
	return _pick_loc(
		"Blend into 14–18 identical gray factory dummies (~60s)! WASD to walk like a strict 90° robot — stand still beside a lit Punch Clock for 1.2s to auto clock-in (+$45, red beacon exposes the machine!), and FREEZE during Boss Inspections! Press SPACE to punch a rival (+$80 & blow their hat/name!). Punch a dummy by mistake and a 3s spinning red siren exposes YOU! Knocked-out players secretly hijack a new dummy after 2.5s. Final 15s: Blackout 2× Overtime!",
		"混进 14–18 个一模一样的灰衣机械假人中（约 60 秒）！WASD 模仿死板 90° 机器人走位——靠近亮黄灯打卡机站定 1.2 秒自动偷分（+$45，红灯波纹立刻暴露现场！），听到「厂长查岗」立刻立正别动！按 空格 一拳干飞鬼鬼祟祟的真人（+$80 爆帽爆大名），打错假人自己头顶狂闪 3 秒红警报灯！被揍 2.5 秒后秘密附身新假人复活，最后 15 秒停电 2× 双倍加班！",
		"混進 14–18 個一模一樣的灰衣機械假人中（約 60 秒）！WASD 模仿死板 90° 機器人走位——靠近亮黃燈打卡機站定 1.2 秒自動偷分（+$45，紅燈波紋立刻暴露現場！），聽到「廠長查崗」立刻立正別動！按 空白鍵 一拳打飛鬼鬼祟祟的真人（+$80 爆帽爆大名），打錯假人自己頭頂狂閃 3 秒紅警報燈！被揍 2.5 秒後秘密附身新假人復活，最後 15 秒停電 2× 雙倍加班！"
	)


static func _controls_data() -> Array:
	return [
		{
			"control_text": _pick_loc("WASD / ARROWS: WALK (STAND 1.2s AT LIT CLOCK, FREEZE ON INSPECTION)", "WASD / 方向键: 走位（亮灯打卡机旁站 1.2s 自动打卡，查岗立刻停步）", "WASD / 方向鍵: 走位（亮燈打卡機旁站 1.2s 自動打卡，查崗立刻停步）"),
			"controller_text": _pick_loc("LEFT STICK: WALK & AUTO CLOCK-IN", "左摇杆: 走位与自动打卡", "左搖桿: 走位與自動打卡"),
			"keyboard_icons": ["KeyboardWASD", "KeyboardArrows"],
			"controller_icons": ["ControllerAnalog"],
		},
		{
			"control_text": _pick_loc("SPACE: PUNCH SUSPECT   ·   SHIFT / TAB: LOCAL SELF-PING", "空格: 挥拳揪出真人   ·   SHIFT / TAB: 本机定位微光", "空白鍵: 揮拳揪出真人   ·   SHIFT / TAB: 本機定位微光"),
			"controller_text": _pick_loc("SOUTH BUTTON: PUNCH   ·   L1 / R1: SELF-PING", "A/× 键: 挥拳   ·   LB / RB: 本机微光", "A/× 鍵: 揮拳   ·   LB / RB: 本機微光"),
			"keyboard_icons": [],
			"controller_icons": ["ControllerFaceSouth"],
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
	if _meshes_script != null and _meshes_script.has_method("build_factory_impostor_icon"):
		_icon_texture = _meshes_script.build_factory_impostor_icon() as Texture2D

	_register_into_hub(loader)

	if loader.has_method("on_lobby"):
		loader.on_lobby(func(_lobby): _ensure_default_playlist_entry())
	if loader.has_method("on_scene_script"):
		loader.on_scene_script("res://scripts/scenes/game/game.gd", _on_game_entered)
		loader.on_scene_script("res://scenes/local_game/script/local_game.gd", _on_game_entered)

	if loader.has_method("has_api") and bool(loader.call("has_api", "registry")):
		var reg = loader.registry("minigames")
		if reg is Dictionary:
			(reg as Dictionary)[MOD_ID] = REG_RES_DIR + "factory_impostor_game.gd"

	loader.note("%s: initialized via mpm-core Hub v3 (slot=%d, mode=both, allow_local_couch=false)" % [MOD_ID, _slot_id])


func _register_mod_scripts(loader) -> void:
	var helper_files: Array[String] = [
		"config.gd",
		"arena_meshes.gd",
		"fx_pool.gd",
		"hud_ui.gd",
		"ai_controller.gd",
		"self_test.gd",
		"factory_impostor_game.gd",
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
	_game_script = _registered_scripts.get("factory_impostor_game.gd", null)


func _prepare_packed_minigame_scene() -> bool:
	if _game_script == null or _official_script == null or _meshes_script == null or _config_script == null:
		_loader.note(MOD_ID + ": missing runtime script, skipping registration")
		return false
	var dummy_root: Node = _official_script.new()
	dummy_root.name = "FactoryImpostor"
	var stage: Node3D = _game_script.new()
	stage.name = "Stage"
	dummy_root.add_child(stage)
	stage.owner = dummy_root

	var packed := PackedScene.new()
	var err: int = packed.pack(dummy_root)
	dummy_root.free()
	if err != OK:
		_loader.note(MOD_ID + ": failed to pack FactoryImpostor scene, err=" + str(err))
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
