extends RefCounted

## Pre-allocated FX pool for Catwalk Shove (脆皮钢桥) backed by mpm-core's MpmFxPool
## when available. Manages shove shockwaves, snapped-plate scrap shards, molten furnace
## splashes & smoke plumes, jump/landing sparks, finish/trailblazer gold fountains, and
## strictly 2 pooled warm-abyss OmniLight3D lights. Zero runtime allocations after setup().

const TEX_SMOKE := "res://textures/particles/smoke/smoke_07.png"
const TEX_SCORCH := "res://textures/particles/scorch_01.png"
const TEX_HEAVY_RUST := "res://minigames/junk_platform/models/junk platform visuals2/junk platform visuals2_heavy rust2.png"

const SHOVE_RING_POOL_SIZE := 8
const SCRAP_BURST_POOL_SIZE := 8
const FURNACE_SPLASH_POOL_SIZE := 8
const JUMP_DUST_POOL_SIZE := 10
const GOLD_FOUNTAIN_POOL_SIZE := 8
const MAX_ABYSS_LIGHTS := 2

var _initialized: bool = false
var _core_pool = null
var _warmup_frames: int = 0
var _warmup_nodes: Array = []

var _shove_rings: Array = []
var _scrap_bursts: Array = []
var _furnace_splashes: Array = []
var _jump_dusts: Array = []
var _gold_fountains: Array = []
var _abyss_lights: Array = []

var _shove_cursor: int = 0
var _scrap_cursor: int = 0
var _splash_cursor: int = 0
var _dust_cursor: int = 0
var _gold_cursor: int = 0

var _elapsed: float = 0.0
var _flare_timer: float = 0.0
var _flare_duration: float = 0.45
var _flare_pos: Vector3 = Vector3(0.0, -3.4, -8.0)


func _create_mpm_fx_pool():
	if Engine.has_meta(&"mpm_core"):
		var core = Engine.get_meta(&"mpm_core")
		if core is Dictionary:
			var factory = (core as Dictionary).get("create_fx_pool", Callable())
			if factory is Callable and (factory as Callable).is_valid():
				return (factory as Callable).call()
			var mod_node = (core as Dictionary).get("node", null)
			if mod_node != null and mod_node.has_method("create_fx_pool"):
				return mod_node.call("create_fx_pool")
	return null


static func _load_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res = ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	return null


static func _make_unshaded_mat(col: Color, energy: float = 2.0, tex: Texture2D = null, billboard: bool = false, additive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b, 1.0)
		mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


func setup(parent: Node3D, max_players: int = 8) -> void:
	if parent == null:
		return
	if _initialized:
		if not _shove_rings.is_empty() and is_instance_valid((_shove_rings[0] as Dictionary).get("node", null)):
			return
		clear_all()

	_core_pool = _create_mpm_fx_pool()
	var smoke_tex: Texture2D = _load_tex(TEX_SMOKE)
	var scorch_tex: Texture2D = _load_tex(TEX_SCORCH)
	var rust_tex: Texture2D = _load_tex(TEX_HEAVY_RUST)

	if _core_pool != null and _core_pool.has_method("register_pool"):
		_core_pool.call("register_pool", "cs_fx_anchors", parent, func() -> Node3D:
			var marker := Node3D.new()
			marker.name = "CatwalkPooledAnchor"
			return marker
		, maxi(2, mini(max_players, 8)))

	# 1. Shove shockwave rings + directional spark bursts
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.24
	ring_mesh.outer_radius = 0.36
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 6
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.032, 0.032, 0.22)
	var shove_dirs: Array = [
		Vector3(0.0, 0.22, -1.0),
		Vector3(0.45, 0.38, -0.82),
		Vector3(-0.45, 0.38, -0.82),
		Vector3(0.70, 0.12, -0.55),
		Vector3(-0.70, 0.12, -0.55),
	]
	for si in range(SHOVE_RING_POOL_SIZE):
		var s_root := Node3D.new()
		s_root.name = "ShoveBurst_%d" % si
		s_root.visible = false
		parent.add_child(s_root)

		var r_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.62, 0.18, 0.92), 2.8, null, false, true)
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.rotation.x = PI * 0.5
		ring.material_override = r_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s_root.add_child(ring)

		var sp_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.88, 0.42, 0.95), 3.0)
		var sparks: Array = []
		var sdirs: Array = []
		for di in range(shove_dirs.size()):
			var sp := MeshInstance3D.new()
			sp.mesh = spark_mesh
			sp.material_override = sp_mat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dv: Vector3 = (shove_dirs[di] as Vector3).normalized()
			s_root.add_child(sp)
			sp.look_at_from_position(Vector3.ZERO, dv, Vector3.UP)
			sparks.append(sp)
			sdirs.append(dv)
		_shove_rings.append({
			"node": s_root,
			"ring": ring,
			"ring_mat": r_mat,
			"spark_mat": sp_mat,
			"parts": sparks,
			"dirs": sdirs,
			"timer": 0.0,
			"duration": 0.34,
		})

	# 2. Snapped-plate rusted steel scrap shards + orange hinge sparks
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.28, 0.055, 0.22)
	var ember_mesh := BoxMesh.new()
	ember_mesh.size = Vector3(0.05, 0.05, 0.05)
	var shard_vels: Array = [
		Vector3(-1.3, 1.9, -0.5),
		Vector3(1.4, 2.1, -0.4),
		Vector3(-0.9, 1.4, 0.7),
		Vector3(1.1, 1.6, 0.8),
		Vector3(-0.3, 2.4, -0.9),
		Vector3(0.4, 2.2, 0.9),
	]
	for bi in range(SCRAP_BURST_POOL_SIZE):
		var b_root := Node3D.new()
		b_root.name = "ScrapBurst_%d" % bi
		b_root.visible = false
		parent.add_child(b_root)

		var sh_mat := StandardMaterial3D.new()
		sh_mat.albedo_color = Color(0.56, 0.44, 0.38)
		sh_mat.metallic = 0.55
		sh_mat.roughness = 0.68
		if rust_tex != null:
			sh_mat.albedo_texture = rust_tex
			sh_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var em_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.58, 0.14, 0.95), 3.2)

		var parts: Array = []
		var vels: Array = []
		for pi in range(shard_vels.size()):
			var p := MeshInstance3D.new()
			p.mesh = shard_mesh if pi < 4 else ember_mesh
			p.material_override = sh_mat if pi < 4 else em_mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			b_root.add_child(p)
			parts.append(p)
			vels.append(shard_vels[pi] as Vector3)
		_scrap_bursts.append({
			"node": b_root,
			"em_mat": em_mat,
			"parts": parts,
			"init_vels": vels,
			"vels": vels.duplicate(),
			"timer": 0.0,
			"duration": 0.85,
		})

	# 3. Molten furnace abyss splash (magma sparks + rising smoke_07 puffs + scorch flare)
	var puff_quad := QuadMesh.new()
	puff_quad.size = Vector2(1.45, 1.45)
	var flare_quad := QuadMesh.new()
	flare_quad.size = Vector2(2.6, 2.6)
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.085
	drop_mesh.height = 0.17
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 5
	var splash_vels: Array = [
		Vector3(-1.4, 5.8, -0.8),
		Vector3(1.5, 6.2, -0.6),
		Vector3(-0.7, 6.8, 1.1),
		Vector3(0.9, 5.5, 1.2),
		Vector3(0.0, 7.2, -0.2),
	]
	for fi in range(FURNACE_SPLASH_POOL_SIZE):
		var f_root := Node3D.new()
		f_root.name = "FurnaceSplash_%d" % fi
		f_root.visible = false
		parent.add_child(f_root)

		var flare_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.40, 0.08, 0.90), 3.4, scorch_tex, false, true)
		var flare := MeshInstance3D.new()
		flare.mesh = flare_quad
		flare.rotation.x = -PI * 0.5
		flare.position = Vector3(0.0, 0.12, 0.0)
		flare.material_override = flare_mat
		flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f_root.add_child(flare)

		var smk_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.52, 0.18, 0.78), 1.8, smoke_tex, true, true)
		var puffs: Array = []
		for pi in range(3):
			var pq := MeshInstance3D.new()
			pq.mesh = puff_quad
			pq.material_override = smk_mat
			pq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f_root.add_child(pq)
			puffs.append(pq)

		var drop_mat: StandardMaterial3D = _make_unshaded_mat(Color(1.0, 0.72, 0.22, 0.95), 3.6)
		var drops: Array = []
		for _di in range(splash_vels.size()):
			var dr := MeshInstance3D.new()
			dr.mesh = drop_mesh
			dr.material_override = drop_mat
			dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f_root.add_child(dr)
			drops.append(dr)

		_furnace_splashes.append({
			"node": f_root,
			"flare": flare,
			"flare_mat": flare_mat,
			"smoke_mat": smk_mat,
			"drop_mat": drop_mat,
			"puffs": puffs,
			"drops": drops,
			"init_vels": splash_vels,
			"vels": splash_vels.duplicate(),
			"timer": 0.0,
			"duration": 0.92,
		})

	# 4. Jump / landing dust puffs
	var dust_quad := QuadMesh.new()
	dust_quad.size = Vector2(0.55, 0.55)
	for di in range(JUMP_DUST_POOL_SIZE):
		var d_root := Node3D.new()
		d_root.name = "JumpDust_%d" % di
		d_root.visible = false
		parent.add_child(d_root)
		var d_mat: StandardMaterial3D = _make_unshaded_mat(Color(0.76, 0.72, 0.64, 0.62), 0.35, smoke_tex, true, false)
		var puffs: Array = []
		var dirs: Array = []
		for pi in range(3):
			var p := MeshInstance3D.new()
			p.mesh = dust_quad
			p.material_override = d_mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			d_root.add_child(p)
			puffs.append(p)
			var ang: float = float(pi) * (TAU / 3.0) + 0.4
			dirs.append(Vector3(cos(ang) * 0.75, 0.42, sin(ang) * 0.75))
		_jump_dusts.append({
			"node": d_root,
			"mat": d_mat,
			"parts": puffs,
			"dirs": dirs,
			"timer": 0.0,
			"duration": 0.36,
		})

	# 5. Trailblazer / Finish gold ingot fountain
	var gold_mesh := BoxMesh.new()
	gold_mesh.size = Vector3(0.16, 0.055, 0.085)
	var gold_vels: Array = [
		Vector3(-1.1, 3.8, -0.6),
		Vector3(1.1, 4.1, -0.5),
		Vector3(-0.6, 4.5, 0.8),
		Vector3(0.7, 3.9, 0.9),
		Vector3(0.0, 4.8, 0.0),
	]
	for gi in range(GOLD_FOUNTAIN_POOL_SIZE):
		var g_root := Node3D.new()
		g_root.name = "GoldFountain_%d" % gi
		g_root.visible = false
		parent.add_child(g_root)
		var g_mat := StandardMaterial3D.new()
		g_mat.albedo_color = Color(1.0, 0.82, 0.22)
		g_mat.metallic = 0.88
		g_mat.roughness = 0.22
		g_mat.emission_enabled = true
		g_mat.emission = Color(0.95, 0.70, 0.14)
		g_mat.emission_energy_multiplier = 0.75
		var bars: Array = []
		for _bi in range(gold_vels.size()):
			var b := MeshInstance3D.new()
			b.mesh = gold_mesh
			b.material_override = g_mat
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g_root.add_child(b)
			bars.append(b)
		_gold_fountains.append({
			"node": g_root,
			"parts": bars,
			"init_vels": gold_vels,
			"vels": gold_vels.duplicate(),
			"timer": 0.0,
			"duration": 0.78,
		})

	# 6. Strictly capped 2 pooled warm-ember abyss OmniLight3D lights confined below the catwalk
	#    (illuminates furnace trough, iron undersides & snapped trapdoors without turning upper walls red)
	for li in range(MAX_ABYSS_LIGHTS):
		var lgt := OmniLight3D.new()
		lgt.name = "FurnaceAbyssLight_%d" % li
		lgt.light_color = Color(1.0, 0.44, 0.14) if li == 0 else Color(1.0, 0.38, 0.10)
		lgt.light_energy = 11.5 if li == 0 else 9.0
		lgt.omni_range = 12.2
		lgt.omni_attenuation = 1.65
		lgt.shadow_enabled = false
		lgt.position = Vector3(0.0, -4.3, -5.0 - float(li) * 9.0)
		parent.add_child(lgt)
		_abyss_lights.append(lgt)

	_initialized = true


func warmup_in_frustum(focus_pos: Vector3) -> void:
	if not _initialized:
		return
	if _core_pool != null and _core_pool.has_method("warmup"):
		_core_pool.call("warmup")
	_warmup_nodes.clear()
	_warmup_frames = 2
	var wp: Vector3 = focus_pos + Vector3(0.0, 0.8, -2.0)
	for arr in [_shove_rings, _scrap_bursts, _furnace_splashes, _jump_dusts, _gold_fountains]:
		if (arr as Array).is_empty():
			continue
		var item: Dictionary = (arr as Array)[0] as Dictionary
		var n := item.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			n.position = wp
			n.scale = Vector3(0.001, 0.001, 0.001)
			n.visible = true
			_warmup_nodes.append(n)


func update_furnace_lights(focus_z: float) -> void:
	if not _initialized or _abyss_lights.size() < 2:
		return
	var pulse_a: float = 11.2 + sin(_elapsed * 3.6) * 1.6
	var pulse_b: float = 9.0 + cos(_elapsed * 4.2 + 1.1) * 1.4
	var l0 := _abyss_lights[0] as OmniLight3D
	var l1 := _abyss_lights[1] as OmniLight3D
	if l0 != null and is_instance_valid(l0):
		l0.position = Vector3(-0.6 + sin(_elapsed * 0.9) * 0.5, -4.3, focus_z - 2.2)
		l0.light_energy = pulse_a
	if l1 != null and is_instance_valid(l1):
		if _flare_timer > 0.0:
			var frac: float = _flare_timer / maxf(0.01, _flare_duration)
			l1.position = _flare_pos
			l1.light_color = Color(1.0, 0.54, 0.18)
			l1.light_energy = lerpf(pulse_b, 20.0, frac)
		else:
			l1.position = Vector3(0.7 + cos(_elapsed * 0.8) * 0.5, -4.5, focus_z - 9.0)
			l1.light_color = Color(1.0, 0.38, 0.10)
			l1.light_energy = pulse_b


func trigger_shove_burst(world_pos: Vector3, yaw_rad: float = 0.0) -> void:
	if not _initialized or _shove_rings.is_empty():
		return
	var entry: Dictionary = _shove_rings[_shove_cursor % _shove_rings.size()] as Dictionary
	_shove_cursor += 1
	var node := entry["node"] as Node3D
	if node != null and is_instance_valid(node):
		node.position = world_pos + Vector3(0.0, 0.85, 0.0)
		node.rotation = Vector3(0.0, yaw_rad, 0.0)
		node.scale = Vector3.ONE
		node.visible = true
	entry["timer"] = float(entry["duration"])


func trigger_plate_snap(world_pos: Vector3) -> void:
	if not _initialized or _scrap_bursts.is_empty():
		return
	var entry: Dictionary = _scrap_bursts[_scrap_cursor % _scrap_bursts.size()] as Dictionary
	_scrap_cursor += 1
	var node := entry["node"] as Node3D
	if node != null and is_instance_valid(node):
		node.position = world_pos + Vector3(0.0, 0.05, 0.0)
		node.scale = Vector3.ONE
		node.visible = true
	var parts: Array = entry["parts"] as Array
	var init_vels: Array = entry["init_vels"] as Array
	var vels: Array = entry["vels"] as Array
	for i in range(parts.size()):
		var p := parts[i] as Node3D
		if p != null and is_instance_valid(p):
			p.position = Vector3((float(i % 3) - 1.0) * 0.35, 0.0, (float(i % 2) - 0.5) * 0.45)
			p.rotation = Vector3(float(i) * 0.5, float(i) * 0.7, 0.2)
			p.scale = Vector3.ONE
		vels[i] = init_vels[i]
	entry["timer"] = float(entry["duration"])
	_flare_pos = Vector3(world_pos.x, -2.4, world_pos.z)
	_flare_timer = 0.38
	_flare_duration = 0.38


func trigger_furnace_splash(world_pos: Vector3) -> void:
	if not _initialized or _furnace_splashes.is_empty():
		return
	var entry: Dictionary = _furnace_splashes[_splash_cursor % _furnace_splashes.size()] as Dictionary
	_splash_cursor += 1
	var node := entry["node"] as Node3D
	if node != null and is_instance_valid(node):
		node.position = Vector3(world_pos.x, -7.8, world_pos.z)
		node.scale = Vector3.ONE
		node.visible = true
	var drops: Array = entry["drops"] as Array
	var init_vels: Array = entry["init_vels"] as Array
	var vels: Array = entry["vels"] as Array
	for i in range(drops.size()):
		var dr := drops[i] as Node3D
		if dr != null and is_instance_valid(dr):
			dr.position = Vector3.ZERO
			dr.scale = Vector3.ONE
		vels[i] = init_vels[i]
	var puffs: Array = entry["puffs"] as Array
	for pi in range(puffs.size()):
		var pq := puffs[pi] as Node3D
		if pq != null and is_instance_valid(pq):
			pq.position = Vector3((float(pi) - 1.0) * 0.45, 0.4, (float(pi % 2) - 0.5) * 0.35)
			pq.scale = Vector3(0.5, 0.5, 0.5)
	entry["timer"] = float(entry["duration"])
	_flare_pos = Vector3(world_pos.x, -4.6, world_pos.z)
	_flare_timer = 0.52
	_flare_duration = 0.52


func trigger_jump_dust(world_pos: Vector3, tint: Color = Color(0.76, 0.72, 0.64, 0.62)) -> void:
	if not _initialized or _jump_dusts.is_empty():
		return
	var entry: Dictionary = _jump_dusts[_dust_cursor % _jump_dusts.size()] as Dictionary
	_dust_cursor += 1
	var node := entry["node"] as Node3D
	if node != null and is_instance_valid(node):
		node.position = world_pos + Vector3(0.0, 0.14, 0.0)
		node.scale = Vector3.ONE
		node.visible = true
	var mat := entry["mat"] as StandardMaterial3D
	if mat != null:
		mat.albedo_color = tint
	entry["timer"] = float(entry["duration"])


func trigger_gold_fountain(world_pos: Vector3) -> void:
	if not _initialized or _gold_fountains.is_empty():
		return
	var entry: Dictionary = _gold_fountains[_gold_cursor % _gold_fountains.size()] as Dictionary
	_gold_cursor += 1
	var node := entry["node"] as Node3D
	if node != null and is_instance_valid(node):
		node.position = world_pos + Vector3(0.0, 0.95, 0.0)
		node.scale = Vector3.ONE
		node.visible = true
	var parts: Array = entry["parts"] as Array
	var init_vels: Array = entry["init_vels"] as Array
	var vels: Array = entry["vels"] as Array
	for i in range(parts.size()):
		var p := parts[i] as Node3D
		if p != null and is_instance_valid(p):
			p.position = Vector3.ZERO
			p.rotation = Vector3(0.2, float(i) * 0.9, 0.3)
			p.scale = Vector3.ONE
		vels[i] = init_vels[i]
	entry["timer"] = float(entry["duration"])


func tick(dt: float) -> void:
	if not _initialized:
		return
	_elapsed += dt
	if _flare_timer > 0.0:
		_flare_timer = maxf(0.0, _flare_timer - dt)
	if _core_pool != null and _core_pool.has_method("tick"):
		_core_pool.call("tick", dt)

	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames > 0:
			return
		for raw_wn in _warmup_nodes:
			var wn := raw_wn as Node3D
			if wn != null and is_instance_valid(wn):
				wn.position = Vector3.ZERO
				wn.scale = Vector3.ONE
				wn.visible = false
		_warmup_nodes.clear()

	# 1. Tick shove shockwaves
	for raw_sr in _shove_rings:
		var sr: Dictionary = raw_sr as Dictionary
		var t: float = float(sr["timer"])
		var n := sr["node"] as Node3D
		if t <= 0.0:
			if n != null and is_instance_valid(n) and n.visible:
				n.visible = false
			continue
		t = maxf(0.0, t - dt)
		sr["timer"] = t
		var dur: float = maxf(0.01, float(sr["duration"]))
		var frac: float = 1.0 - (t / dur)
		var alpha: float = clampf(t / dur, 0.0, 1.0)
		var r_mat := sr["ring_mat"] as StandardMaterial3D
		var sp_mat := sr["spark_mat"] as StandardMaterial3D
		if r_mat != null:
			r_mat.albedo_color.a = alpha * 0.92
		if sp_mat != null:
			sp_mat.albedo_color.a = alpha * 0.95
		var ring := sr["ring"] as Node3D
		if ring != null and is_instance_valid(ring):
			var rsc: float = lerpf(0.6, 2.5, frac)
			ring.scale = Vector3(rsc, rsc, rsc)
			ring.position = Vector3(0.0, 0.0, -frac * 0.95)
		var parts: Array = sr["parts"] as Array
		var dirs: Array = sr["dirs"] as Array
		for i in range(parts.size()):
			var sp := parts[i] as Node3D
			if sp != null and is_instance_valid(sp):
				sp.position = (dirs[i] as Vector3) * (0.18 + frac * 1.45)
				var sc: float = lerpf(1.1, 0.25, frac)
				sp.scale = Vector3(sc, sc, sc)
		if t <= 0.0 and n != null and is_instance_valid(n):
			n.visible = false

	# 2. Tick snapped-plate scrap shards
	for raw_sb in _scrap_bursts:
		var sb: Dictionary = raw_sb as Dictionary
		var t: float = float(sb["timer"])
		var n := sb["node"] as Node3D
		if t <= 0.0:
			if n != null and is_instance_valid(n) and n.visible:
				n.visible = false
			continue
		t = maxf(0.0, t - dt)
		sb["timer"] = t
		var dur: float = maxf(0.01, float(sb["duration"]))
		var em_mat := sb["em_mat"] as StandardMaterial3D
		if em_mat != null:
			em_mat.albedo_color.a = clampf(t / dur * 1.2, 0.0, 1.0)
		var parts: Array = sb["parts"] as Array
		var vels: Array = sb["vels"] as Array
		for i in range(parts.size()):
			var p := parts[i] as Node3D
			var v: Vector3 = (vels[i] as Vector3) + Vector3(0.0, -14.0 * dt, 0.0)
			vels[i] = v
			if p != null and is_instance_valid(p):
				p.position += v * dt
				p.rotation.x += dt * (8.0 + float(i) * 2.0)
				p.rotation.z += dt * (6.0 + float(i) * 1.5)
		if t <= 0.0 and n != null and is_instance_valid(n):
			n.visible = false

	# 3. Tick molten furnace splashes
	for raw_fs in _furnace_splashes:
		var fs: Dictionary = raw_fs as Dictionary
		var t: float = float(fs["timer"])
		var n := fs["node"] as Node3D
		if t <= 0.0:
			if n != null and is_instance_valid(n) and n.visible:
				n.visible = false
			continue
		t = maxf(0.0, t - dt)
		fs["timer"] = t
		var dur: float = maxf(0.01, float(fs["duration"]))
		var frac: float = 1.0 - (t / dur)
		var alpha: float = clampf(t / dur, 0.0, 1.0)
		var f_mat := fs["flare_mat"] as StandardMaterial3D
		var s_mat := fs["smoke_mat"] as StandardMaterial3D
		var d_mat := fs["drop_mat"] as StandardMaterial3D
		if f_mat != null:
			f_mat.albedo_color.a = alpha * 0.90
		if s_mat != null:
			s_mat.albedo_color.a = alpha * 0.78
		if d_mat != null:
			d_mat.albedo_color.a = alpha * 0.95
		var flare := fs["flare"] as Node3D
		if flare != null and is_instance_valid(flare):
			var flsc: float = lerpf(0.6, 2.2, frac)
			flare.scale = Vector3(flsc, flsc, flsc)
		var puffs: Array = fs["puffs"] as Array
		for pi in range(puffs.size()):
			var pq := puffs[pi] as Node3D
			if pq != null and is_instance_valid(pq):
				pq.position.y += dt * (3.6 + float(pi) * 0.8)
				var psc: float = lerpf(0.65, 2.4, frac)
				pq.scale = Vector3(psc, psc, psc)
		var drops: Array = fs["drops"] as Array
		var vels: Array = fs["vels"] as Array
		for di in range(drops.size()):
			var dr := drops[di] as Node3D
			var v: Vector3 = (vels[di] as Vector3) + Vector3(0.0, -13.5 * dt, 0.0)
			vels[di] = v
			if dr != null and is_instance_valid(dr):
				dr.position += v * dt
		if t <= 0.0 and n != null and is_instance_valid(n):
			n.visible = false

	# 4. Tick jump dust puffs
	for raw_jd in _jump_dusts:
		var jd: Dictionary = raw_jd as Dictionary
		var t: float = float(jd["timer"])
		var n := jd["node"] as Node3D
		if t <= 0.0:
			if n != null and is_instance_valid(n) and n.visible:
				n.visible = false
			continue
		t = maxf(0.0, t - dt)
		jd["timer"] = t
		var dur: float = maxf(0.01, float(jd["duration"]))
		var frac: float = 1.0 - (t / dur)
		var mat := jd["mat"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf(t / dur * 0.65, 0.0, 1.0)
		var parts: Array = jd["parts"] as Array
		var dirs: Array = jd["dirs"] as Array
		for i in range(parts.size()):
			var p := parts[i] as Node3D
			if p != null and is_instance_valid(p):
				p.position = (dirs[i] as Vector3) * (0.10 + frac * 0.65)
				var sc: float = lerpf(0.45, 1.15, frac)
				p.scale = Vector3(sc, sc, sc)
		if t <= 0.0 and n != null and is_instance_valid(n):
			n.visible = false

	# 5. Tick gold fountains
	for raw_gf in _gold_fountains:
		var gf: Dictionary = raw_gf as Dictionary
		var t: float = float(gf["timer"])
		var n := gf["node"] as Node3D
		if t <= 0.0:
			if n != null and is_instance_valid(n) and n.visible:
				n.visible = false
			continue
		t = maxf(0.0, t - dt)
		gf["timer"] = t
		var parts: Array = gf["parts"] as Array
		var vels: Array = gf["vels"] as Array
		for i in range(parts.size()):
			var p := parts[i] as Node3D
			var v: Vector3 = (vels[i] as Vector3) + Vector3(0.0, -11.5 * dt, 0.0)
			vels[i] = v
			if p != null and is_instance_valid(p):
				p.position += v * dt
				p.rotation.y += dt * 11.0
				p.rotation.x += dt * 7.0
		if t <= 0.0 and n != null and is_instance_valid(n):
			n.visible = false


func clear_all() -> void:
	for arr in [_shove_rings, _scrap_bursts, _furnace_splashes, _jump_dusts, _gold_fountains]:
		for item in arr:
			var n := (item as Dictionary).get("node", null) as Node
			if n != null and is_instance_valid(n):
				n.queue_free()
		arr.clear()
	for raw_l in _abyss_lights:
		var lgt := raw_l as Node
		if lgt != null and is_instance_valid(lgt):
			lgt.queue_free()
	_abyss_lights.clear()
	if _core_pool != null and _core_pool.has_method("clear"):
		_core_pool.call("clear")
	_core_pool = null
	_warmup_frames = 0
	_warmup_nodes.clear()
	_flare_timer = 0.0
	_initialized = false
