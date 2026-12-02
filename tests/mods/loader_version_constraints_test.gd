extends SceneTree

var failures: Array[String] = []


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var bootstrap_path: String = ProjectSettings.globalize_path("res://mpm_bootstrap.gd")
	var boot_script: GDScript = load(bootstrap_path)
	expect(boot_script != null, "mpm_bootstrap.gd should load")
	if boot_script == null:
		_finish()
		return

	var loader: Node = boot_script.new()
	expect(loader.loader_version() == "7", "loader_version should be 7")
	expect(loader.api_version() == 2, "api_version should be 2")

	# Direct unit checks for numeric version comparator.
	expect(loader._compare_numeric_versions("0.2.0", "0.2.0") == 0, "equal versions compare 0")
	expect(loader._compare_numeric_versions("v1.0", "1.0.0") == 0, "trailing-zero and v prefix normalization")
	expect(loader._compare_numeric_versions("V0.2.10", "v0.2.2") == 1, "numeric segment order 10 > 2")
	expect(loader._compare_numeric_versions("0.1.9", "0.2.0") == -1, "0.1.9 < 0.2.0")
	expect(loader._compare_numeric_versions("invalid", "0.2.0") == -999, "non-numeric returns -999")
	expect(loader._compare_numeric_versions("", "0.2.0") == -999, "empty string returns -999")
	expect(loader._compare_numeric_versions("0.2.0-rc1", "0.2.0") == -999, "suffix rejected by numeric comparator")

	# Exercise _discover_and_init_mods against temporary mods directory.
	var test_mods_dir: String = ProjectSettings.globalize_path("res://test_mods")
	loader.mods_root = test_mods_dir
	loader._discover_and_init_mods()

	# Healthy mods must load cleanly.
	expect(loader.has_mod("mpm-core"), "mpm-core should load")
	expect(loader.has_mod("healthy-string-req"), "string requires + requireVersions in range should load")
	expect(loader.has_mod("healthy-obj-req"), "object-form requires in range should load")
	expect(loader.has_mod("healthy-sibling"), "healthy sibling mod should still load despite skipped mods")

	# Incompatible mods must be skipped.
	expect(not loader.has_mod("too-new-api"), "mod requiring minLoaderApi 99 should be skipped")
	expect(not loader.has_mod("dep-on-skipped-api"), "mod depending on skipped minLoaderApi mod should be skipped")
	expect(not loader.has_mod("min-ver-fail"), "mod failing requireVersions minVersion should be skipped")
	expect(not loader.has_mod("max-ver-fail"), "mod failing requireVersions maxVersion should be skipped")
	expect(not loader.has_mod("obj-min-fail"), "mod failing object-form minVersion should be skipped")
	expect(not loader.has_mod("obj-max-fail"), "mod failing object-form maxVersion should be skipped")

	# Verify user://modloader.log captures explicit skip diagnostics.
	var log_text: String = FileAccess.get_file_as_string("user://modloader.log")
	expect(log_text.contains("skipped mod too-new-api: requires loader API >= 99 (current 2)"), "log should explain minLoaderApi skip")
	expect(log_text.contains("skipped mod min-ver-fail:") and log_text.contains("minVersion 0.3.0"), "log should explain requireVersions minVersion skip")
	expect(log_text.contains("skipped mod max-ver-fail:") and log_text.contains("maxVersion 0.1.9"), "log should explain requireVersions maxVersion skip")
	expect(log_text.contains("skipped mod obj-min-fail:") and log_text.contains("minVersion 0.2.1"), "log should explain object-form minVersion skip")
	expect(log_text.contains("skipped mod obj-max-fail:") and log_text.contains("maxVersion 0.1.0"), "log should explain object-form maxVersion skip")
	expect(log_text.contains("skipped mod dep-on-skipped-api: missing dependency too-new-api"), "log should explain skipped dependency")

	# Exercise fail-closed validation on malformed manifest fields without blocking healthy siblings.
	var bad_mods_dir: String = ProjectSettings.globalize_path("res://test_mods_malformed")
	DirAccess.make_dir_recursive_absolute(bad_mods_dir)
	var write_mod := func(folder: String, manifest: Dictionary) -> void:
		var mdir: String = bad_mods_dir.path_join(folder)
		DirAccess.make_dir_recursive_absolute(mdir)
		var mf := FileAccess.open(mdir.path_join("mod.json"), FileAccess.WRITE)
		mf.store_string(JSON.stringify(manifest))
		mf.close()
		var sf := FileAccess.open(mdir.path_join("main.gd"), FileAccess.WRITE)
		sf.store_string("extends Node\n")
		sf.close()

	write_mod.call("mpm-core", {"id": "mpm-core", "version": "0.2.0", "entry": "main.gd", "priority": -100})
	write_mod.call("bad-api-float", {"id": "bad-api-float", "version": "0.1.0", "entry": "main.gd", "minLoaderApi": 2.5})
	write_mod.call("bad-api-zero", {"id": "bad-api-zero", "version": "0.1.0", "entry": "main.gd", "minLoaderApi": 0})
	write_mod.call("bad-api-neg", {"id": "bad-api-neg", "version": "0.1.0", "entry": "main.gd", "minLoaderApi": -1})
	write_mod.call("bad-api-str", {"id": "bad-api-str", "version": "0.1.0", "entry": "main.gd", "minLoaderApi": "2"})
	write_mod.call("bad-requires-type", {"id": "bad-requires-type", "version": "0.1.0", "entry": "main.gd", "requires": "mpm-core"})
	write_mod.call("bad-reqver-type", {"id": "bad-reqver-type", "version": "0.1.0", "entry": "main.gd", "requireVersions": ["0.2.0"]})
	write_mod.call("bad-reqver-entry", {"id": "bad-reqver-entry", "version": "0.1.0", "entry": "main.gd", "requires": ["mpm-core"], "requireVersions": {"mpm-core": "0.2.0"}})
	write_mod.call("bad-reqver-null", {"id": "bad-reqver-null", "version": "0.1.0", "entry": "main.gd", "requires": ["mpm-core"], "requireVersions": {"mpm-core": {"minVersion": null}}})
	write_mod.call("bad-obj-empty-max", {"id": "bad-obj-empty-max", "version": "0.1.0", "entry": "main.gd", "requires": [{"id": "mpm-core", "maxVersion": ""}]})
	write_mod.call("healthy-after-bad", {"id": "healthy-after-bad", "version": "0.1.0", "entry": "main.gd", "minLoaderApi": 2, "requires": ["mpm-core"]})

	var loader_bad: Node = boot_script.new()
	loader_bad.mods_root = bad_mods_dir
	loader_bad._discover_and_init_mods()

	expect(loader_bad.has_mod("mpm-core"), "mpm-core should load in malformed suite")
	expect(loader_bad.has_mod("healthy-after-bad"), "healthy sibling should load alongside malformed manifests")
	for bad_id in ["bad-api-float", "bad-api-zero", "bad-api-neg", "bad-api-str", "bad-requires-type", "bad-reqver-type", "bad-reqver-entry", "bad-reqver-null", "bad-obj-empty-max"]:
		expect(not loader_bad.has_mod(bad_id), "malformed mod %s must be skipped" % bad_id)

	var bad_log: String = FileAccess.get_file_as_string("user://modloader.log")
	expect(bad_log.contains("skipped mod bad-api-float: invalid minLoaderApi"), "log should reject fractional minLoaderApi")
	expect(bad_log.contains("skipped mod bad-api-zero: invalid minLoaderApi"), "log should reject zero minLoaderApi")
	expect(bad_log.contains("skipped mod bad-requires-type: invalid requires"), "log should reject non-array requires")
	expect(bad_log.contains("skipped mod bad-reqver-entry: invalid requireVersions"), "log should reject non-object requireVersions entry")
	expect(bad_log.contains("skipped mod bad-reqver-null: invalid requireVersions"), "log should reject null minVersion")
	expect(not bad_log.contains("<null>"), "log must never stringify null as <null>")

	for meta in loader_bad.mods:
		var mod_node = meta.get("node")
		if mod_node is Node and is_instance_valid(mod_node):
			(mod_node as Node).free()
	loader_bad.free()

	# Clean up dynamically instantiated mod nodes before freeing loader.
	for meta in loader.mods:
		var mod_node = meta.get("node")
		if mod_node is Node and is_instance_valid(mod_node):
			(mod_node as Node).free()
	loader.free()
	_finish()


func _finish() -> void:
	if failures.is_empty():
		print("Loader version constraint checks passed")
		quit(0)
	else:
		for f in failures:
			push_error("FAIL: " + f)
		quit(1)
