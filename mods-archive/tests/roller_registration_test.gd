extends SceneTree

class Loader:
	extends RefCounted
	var available := false
	var replacement := GDScript.new()
	var _regs: Dictionary = {}
	var _kept: Array = []
	func dir_of(id): return ProjectSettings.globalize_path("res://mods").path_join(str(id))
	func registry(name: String) -> Dictionary:
		if not _regs.has(name):
			_regs[name] = {}
		return _regs[name]
	func has_api(name) -> bool:
		return name in ["registry", "register_script", "override_script_rel", "compile"]
	func compile(path):
		if path.ends_with("official_minigame.gd"):
			if not available: return null
			var wrapper := GDScript.new()
			wrapper.source_code = FileAccess.get_file_as_string(path)
			if wrapper.reload() != OK: return null
			_kept.append(wrapper)
			return wrapper
		var src := FileAccess.get_file_as_string(path)
		if src.is_empty(): return null
		var gd := GDScript.new()
		gd.source_code = src
		if gd.reload() != OK: return null
		_kept.append(gd)
		return gd
	func register_script(id: String, rel: String, res_id: String) -> bool:
		var gd = compile(dir_of(id).path_join(rel))
		if gd == null: return false
		gd.take_over_path(res_id)
		return true
	func override_script_rel(_id, path, _rel):
		if path.ends_with("playlist_handler.gd"):
			replacement.source_code = 'extends "res://scenes/lobby/components/playlist_handler.gd"\nfunc _ready(): listed = true\n'
			if replacement.reload() != OK: return false
			replacement.take_over_path(path)
			return true
		return false
	func on_node_added(callback):
		Engine.get_main_loop().node_added.connect(callback)
	func note(_message): pass

func _initialize(): call_deferred("_run")

func _run():
	var base := load("res://scenes/lobby/components/playlist_handler.gd") as GDScript
	var stock: Node = base.new()
	stock.rounds = 4
	var scene := PackedScene.new()
	scene.pack(stock)
	stock.free()
	var loader := Loader.new()
	var core = loader.compile(loader.dir_of("mpm-core").path_join("main.gd")).new()
	root.add_child(core)
	core._mod_init(loader)
	var mod = loader.compile(loader.dir_of("roller-carnival").path_join("main.gd")).new()
	root.add_child(mod)
	mod._mod_init(loader)
	if mod._packed_minigame_scene != null: return fail("unavailable wrapper registered")
	loader.available = true
	core._mod_ready(loader)
	mod._mod_ready(loader)
	var packed = load(mod.TARGET_SCENE_PATH)
	if packed == null or packed != mod._packed_minigame_scene: return fail("no scene after ready")
	var level = packed.instantiate()
	if not level.has_node("Stage"): return fail("missing playable stage")
	level.free()

	var cached = scene.instantiate()
	root.add_child(cached)
	if not cached.listed or cached.rounds != 4: return fail("cached handler did not use override with original settings")
	Engine.remove_meta(&"mpm_core")
	Engine.remove_meta(&"_mpm_custom_minigames")
	Engine.remove_meta(&"_mpm_custom_minigames_hub")
	cached.free()
	mod.free()
	core.free()
	print("Roller registration checks passed")
	quit()

func fail(message):
	push_error(message)
	quit(1)
