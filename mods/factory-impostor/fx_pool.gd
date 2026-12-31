extends RefCounted

## Pre-allocated FX object pool for Factory Impostor (冒牌工人).
## Integrates with mpm-core.create_fx_pool() (MpmFxPool) when available and pre-warms:
## - Official GLB_SPRING bouncing coil springs (wrong-dummy comic boing)
## - Expanding 2.0s red floor exposure waves around triggered punch-in clocks
## - Pixelated smoke_07 puffs & punch impact bursts
## - Subtle scorch_01 impact floor marks
## - Strictly capped OmniLight3D flashes (max 2 lights total)
## Zero runtime allocations (new / instantiate / queue_free) after setup().

const SPRING_POOL_SIZE := 12
const WAVE_POOL_SIZE := 8
const SMOKE_POOL_SIZE := 16
const SCORCH_POOL_SIZE := 12
const POPUP_POOL_SIZE := 10
const OMNI_LIGHT_MAX := 2

const GLB_SPRING := "res://models/manufacture gun prop spring1/manufacture gun prop spring1.glb"
const TEX_SMOKE := "res://textures/particles/smoke/smoke_07.png"
const TEX_SCORCH := "res://textures/particles/scorch_01.png"

var _initialized: bool = false
var _core_pool = null
var _warmup_frames: int = 0
var _warmup_nodes: Array = []

var _springs: Array = []
var _waves: Array = []
var _smokes: Array = []
var _scorches: Array = []
var _popups: Array = []
var _omni_lights: Array = []

var _spring_cursor: int = 0
var _wave_cursor: int = 0
var _smoke_cursor: int = 0
var _scorch_cursor: int = 0
var _popup_cursor: int = 0
var _light_cursor: int = 0
var _rng := RandomNumberGenerator.new()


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


static func _load_opt(path: String):
	if ResourceLoader.exists(path):
		return load(path)
	return null


static func _strip_collisions(node: Node) -> void:
	for raw_c in node.get_children():
		var c: Node = raw_c as Node
		if c is CollisionObject3D or c is CollisionShape3D:
			node.remove_child(c)
			c.free()
		else:
			_strip_collisions(c)


static func _make_unshaded_mat(col: Color, energy: float = 2.2, additive: bool = false, tex: Texture2D = null, billboard: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b, 1.0)
	mat.emission_energy_multiplier = energy
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func setup(parent: Node3D, headless_light: bool = false, cjk_font: Font = null) -> void:
	if parent == null:
		return
	if _initialized:
		if not _waves.is_empty() and is_instance_valid((_waves[0] as Dictionary).get("node", null)):
			return
		clear_all()

	_rng.seed = 20261231
	_core_pool = _create_mpm_fx_pool()
	if _core_pool != null and _core_pool.has_method("register_pool"):
		_core_pool.call("register_pool", "fi_fx_markers", parent, func() -> Node3D:
			var marker := Node3D.new()
			marker.name = "FIPooledMarker"
			return marker
		, 2)
		if _core_pool.has_method("warmup"):
			_core_pool.call("warmup", "fi_fx_markers")

	var smoke_tex := _load_opt(TEX_SMOKE) as Texture2D
	var scorch_tex := _load_opt(TEX_SCORCH) as Texture2D
	var spring_packed = null if headless_light else _load_opt(GLB_SPRING)

	# 1. Pre-allocated Bouncing Springs (GLB_SPRING for wrong-dummy comic boing!)
	var fb_spring_mesh := TorusMesh.new()
	fb_spring_mesh.inner_radius = 0.08
	fb_spring_mesh.outer_radius = 0.14
	fb_spring_mesh.rings = 14
	fb_spring_mesh.ring_segments = 6
	var fb_spring_mat := StandardMaterial3D.new()
	fb_spring_mat.albedo_color = Color(0.76, 0.78, 0.82)
	fb_spring_mat.metallic = 0.85
	fb_spring_mat.roughness = 0.28

	for si in range(SPRING_POOL_SIZE):
		var s_root := Node3D.new()
		s_root.name = "DummySpring_%d" % si
		s_root.visible = false
		parent.add_child(s_root)

		if spring_packed is PackedScene:
			var sp_inst := (spring_packed as PackedScene).instantiate() as Node3D
			if sp_inst != null:
				_strip_collisions(sp_inst)
				sp_inst.scale = Vector3(0.36, 0.36, 0.36)
				s_root.add_child(sp_inst)
		else:
			for ci in range(3):
				var coil := MeshInstance3D.new()
				coil.mesh = fb_spring_mesh
				coil.position = Vector3(0.0, float(ci) * 0.09, 0.0)
				coil.material_override = fb_spring_mat
				s_root.add_child(coil)

		_springs.append({
			"node": s_root,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"spin": Vector3.ZERO,
			"timer": 0.0,
			"duration": 1.15,
		})

	# 2. Pre-allocated Expanding 2.0s Red Clock-In Exposure Waves
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.86
	ring_mesh.outer_radius = 1.00
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 6

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.96
	disc_mesh.bottom_radius = 0.96
	disc_mesh.height = 0.015
	disc_mesh.radial_segments = 28

	for wi in range(WAVE_POOL_SIZE):
		var w_root := Node3D.new()
		w_root.name = "ClockRedWave_%d" % wi
		w_root.visible = false
		parent.add_child(w_root)

		var ring_mat := _make_unshaded_mat(Color(1.0, 0.16, 0.14, 0.92), 2.8, true)
		var disc_mat := _make_unshaded_mat(Color(1.0, 0.12, 0.10, 0.24), 1.6, true)

		var outer_mi := MeshInstance3D.new()
		outer_mi.mesh = ring_mesh
		outer_mi.scale = Vector3(1.0, 0.14, 1.0)
		outer_mi.position = Vector3(0.0, 0.032, 0.0)
		outer_mi.material_override = ring_mat
		outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w_root.add_child(outer_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.mesh = disc_mesh
		inner_mi.position = Vector3(0.0, 0.022, 0.0)
		inner_mi.material_override = disc_mat
		inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w_root.add_child(inner_mi)

		_waves.append({
			"node": w_root,
			"ring_mat": ring_mat,
			"disc_mat": disc_mat,
			"timer": 0.0,
			"duration": 2.0,
			"max_radius": 3.4,
			"base_color": Color(1.0, 0.16, 0.14, 1.0),
		})

	# 3. Pre-allocated Smoke & Punch Burst Billboards (smoke_07.png)
	var quad_mesh := QuadMesh.new()
	quad_mesh.size = Vector2(0.85, 0.85)
	for smi in range(SMOKE_POOL_SIZE):
		var sm_mat := _make_unshaded_mat(Color(0.92, 0.92, 0.90, 0.85), 1.2, false, smoke_tex, true)
		var sm_mi := MeshInstance3D.new()
		sm_mi.name = "SmokePuff_%d" % smi
		sm_mi.mesh = quad_mesh
		sm_mi.material_override = sm_mat
		sm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sm_mi.visible = false
		parent.add_child(sm_mi)

		_smokes.append({
			"node": sm_mi,
			"mat": sm_mat,
			"pos": Vector3.ZERO,
			"vel": Vector3.ZERO,
			"timer": 0.0,
			"duration": 0.55,
			"start_scale": 0.45,
			"end_scale": 1.35,
			"base_color": Color(0.95, 0.90, 0.82, 1.0),
		})

	# 4. Pre-allocated Floor Impact Scorch Marks (scorch_01.png)
	var scorch_mesh := PlaneMesh.new()
	scorch_mesh.size = Vector2(1.15, 1.15)
	for dci in range(SCORCH_POOL_SIZE):
		var dc_mat := _make_unshaded_mat(Color(0.10, 0.09, 0.09, 0.55), 0.0, false, scorch_tex, false)
		dc_mat.emission_enabled = false
		var dc_mi := MeshInstance3D.new()
		dc_mi.name = "ImpactScorch_%d" % dci
		dc_mi.mesh = scorch_mesh
		dc_mi.material_override = dc_mat
		dc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dc_mi.visible = false
		parent.add_child(dc_mi)

		_scorches.append({
			"node": dc_mi,
			"mat": dc_mat,
			"timer": 0.0,
			"duration": 4.5,
		})

	# 5. Pre-allocated Floating 3D Score / Comedy Popups (+$45, +$80, BOING!, CAUGHT!)
	for pi in range(POPUP_POOL_SIZE):
		var lbl := Label3D.new()
		lbl.name = "FloatingPopup_%d" % pi
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.fixed_size = true
		lbl.font_size = 22
		lbl.pixel_size = 0.00122
		lbl.modulate = Color(1.0, 0.90, 0.30)
		lbl.outline_modulate = Color(0.02, 0.02, 0.02)
		lbl.outline_size = 9
		if cjk_font != null:
			lbl.font = cjk_font
		lbl.text = ""
		lbl.visible = false
		parent.add_child(lbl)
		_popups.append({
			"node": lbl,
			"pos": Vector3.ZERO,
			"timer": 0.0,
			"duration": 1.15,
			"base_color": Color(1.0, 0.90, 0.30, 1.0),
		})

	# 6. Strictly Capped OmniLight3D Pool (max 2 lights total across all alerts/impacts!)
	for li in range(OMNI_LIGHT_MAX):
		var om := OmniLight3D.new()
		om.name = "PooledAlertLight_%d" % li
		om.light_color = Color(1.0, 0.18, 0.14)
		om.light_energy = 0.0
		om.omni_range = 5.5
		om.omni_attenuation = 1.4
		om.shadow_enabled = false
		om.visible = false
		parent.add_child(om)

		_omni_lights.append({
			"light": om,
			"timer": 0.0,
			"duration": 1.0,
			"peak_energy": 4.5,
			"strobe": false,
		})

	_initialized = true


func warmup_in_frustum(center_pos: Vector3) -> void:
	if not _initialized:
		return
	_warmup_nodes.clear()
	_warmup_frames = 2
	for arr in [_springs, _waves, _smokes, _scorches]:
		if not (arr as Array).is_empty():
			var rec: Dictionary = (arr as Array)[0] as Dictionary
			var n := rec.get("node", null) as Node3D
			if n != null and is_instance_valid(n):
				n.position = center_pos + Vector3(0.0, 0.25, 0.0)
				n.scale = Vector3(0.04, 0.04, 0.04)
				n.visible = true
				_warmup_nodes.append(n)


func _cancel_warmup_if_active() -> void:
	if _warmup_frames <= 0:
		return
	_warmup_frames = 0
	for raw_n in _warmup_nodes:
		var n := raw_n as Node3D
		if n != null and is_instance_valid(n):
			n.visible = false
			n.scale = Vector3.ONE
	_warmup_nodes.clear()


func _spawn_light(pos: Vector3, col: Color, energy: float, dur: float, strobe: bool = false) -> void:
	if _omni_lights.is_empty():
		return
	var slot: Dictionary = _omni_lights[_light_cursor % _omni_lights.size()] as Dictionary
	_light_cursor += 1
	var om := slot["light"] as OmniLight3D
	if om == null or not is_instance_valid(om):
		return
	om.position = pos
	om.light_color = col
	om.light_energy = energy
	om.visible = true
	slot["timer"] = dur
	slot["duration"] = maxf(0.05, dur)
	slot["peak_energy"] = energy
	slot["strobe"] = strobe


func trigger_clock_alert_wave(world_pos: Vector3, duration: float = 2.0, col: Color = Color(1.0, 0.16, 0.14, 1.0)) -> void:
	if not _initialized:
		return
	_cancel_warmup_if_active()
	# Launch 2 staggered red radar rings so the 2.0s exposure wave reads unmistakably from 55 deg overhead!
	for i in range(2):
		if _waves.is_empty():
			break
		var w: Dictionary = _waves[_wave_cursor % _waves.size()] as Dictionary
		_wave_cursor += 1
		var n := w["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		n.position = Vector3(world_pos.x, 0.0, world_pos.z)
		n.scale = Vector3(0.45, 1.0, 0.45)
		n.visible = true
		w["duration"] = maxf(0.4, duration - float(i) * 0.45)
		w["timer"] = float(w["duration"])
		w["max_radius"] = 3.8 if i == 0 else 2.7
		w["base_color"] = col
	_spawn_light(world_pos + Vector3(0.0, 1.85, 0.0), Color(col.r, col.g, col.b), 6.5, duration, true)


func trigger_punch_hit_real(world_pos: Vector3, knock_dir: Vector3, accent_col: Color) -> void:
	if not _initialized:
		return
	_cancel_warmup_if_active()
	# Impact smoke & colorful confetti-like reveal puff
	for i in range(5):
		if _smokes.is_empty():
			break
		var sm: Dictionary = _smokes[_smoke_cursor % _smokes.size()] as Dictionary
		_smoke_cursor += 1
		var n := sm["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		var ang: float = float(i) * (TAU / 5.0) + _rng.randf_range(-0.3, 0.3)
		var spd: float = _rng.randf_range(1.2, 2.6)
		var pos := world_pos + Vector3(cos(ang) * 0.22, 0.85 + _rng.randf_range(-0.15, 0.25), sin(ang) * 0.22)
		n.position = pos
		n.scale = Vector3(0.55, 0.55, 0.55)
		n.visible = true
		sm["pos"] = pos
		sm["vel"] = Vector3(cos(ang) * spd + knock_dir.x * 1.4, _rng.randf_range(1.4, 2.8), sin(ang) * spd + knock_dir.z * 1.4)
		sm["duration"] = _rng.randf_range(0.45, 0.70)
		sm["timer"] = float(sm["duration"])
		sm["start_scale"] = 0.55
		sm["end_scale"] = 1.55
		sm["base_color"] = accent_col.lightened(0.30) if (i % 2 == 0) else Color(1.0, 0.88, 0.42, 1.0)

	# Expanding golden-orange catch impact ring + floor scorch mark
	if not _waves.is_empty():
		var w: Dictionary = _waves[_wave_cursor % _waves.size()] as Dictionary
		_wave_cursor += 1
		var wn := w["node"] as Node3D
		if wn != null and is_instance_valid(wn):
			wn.position = Vector3(world_pos.x, 0.0, world_pos.z)
			wn.scale = Vector3(0.4, 1.0, 0.4)
			wn.visible = true
			w["duration"] = 0.55
			w["timer"] = 0.55
			w["max_radius"] = 1.45
			w["base_color"] = Color(1.0, 0.72, 0.20, 1.0)

	if not _scorches.is_empty():
		var sc: Dictionary = _scorches[_scorch_cursor % _scorches.size()] as Dictionary
		_scorch_cursor += 1
		var sn := sc["node"] as MeshInstance3D
		if sn != null and is_instance_valid(sn):
			sn.position = Vector3(world_pos.x, 0.014, world_pos.z)
			sn.rotation.y = _rng.randf_range(0.0, TAU)
			sn.visible = true
			sc["duration"] = 4.5
			sc["timer"] = 4.5

	_spawn_light(world_pos + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.74, 0.28), 7.5, 0.45, false)


func trigger_wrong_dummy_springs(dummy_pos: Vector3, attacker_pos: Vector3) -> void:
	if not _initialized:
		return
	_cancel_warmup_if_active()
	# Pop 4 bouncing GLB_SPRING coils out of the innocent mechanical dummy!
	for i in range(4):
		if _springs.is_empty():
			break
		var sp: Dictionary = _springs[_spring_cursor % _springs.size()] as Dictionary
		_spring_cursor += 1
		var n := sp["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var ang: float = float(i) * (TAU / 4.0) + _rng.randf_range(-0.32, 0.32)
		var start_p := dummy_pos + Vector3(cos(ang) * 0.16, 0.95, sin(ang) * 0.16)
		n.position = start_p
		n.rotation = Vector3(_rng.randf_range(-0.4, 0.4), ang, _rng.randf_range(-0.4, 0.4))
		n.scale = Vector3.ONE
		n.visible = true
		sp["pos"] = start_p
		sp["vel"] = Vector3(cos(ang) * _rng.randf_range(1.6, 2.8), _rng.randf_range(3.2, 4.6), sin(ang) * _rng.randf_range(1.6, 2.8))
		sp["spin"] = Vector3(_rng.randf_range(-7.0, 7.0), _rng.randf_range(-6.0, 6.0), _rng.randf_range(-7.0, 7.0))
		sp["duration"] = 1.25
		sp["timer"] = 1.25

	# Comic dust puffs around dummy
	for i in range(3):
		if _smokes.is_empty():
			break
		var sm: Dictionary = _smokes[_smoke_cursor % _smokes.size()] as Dictionary
		_smoke_cursor += 1
		var n := sm["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		var ang: float = float(i) * (TAU / 3.0) + 0.5
		var p := dummy_pos + Vector3(cos(ang) * 0.25, 0.92, sin(ang) * 0.25)
		n.position = p
		n.visible = true
		sm["pos"] = p
		sm["vel"] = Vector3(cos(ang) * 1.1, 1.3, sin(ang) * 1.1)
		sm["duration"] = 0.50
		sm["timer"] = 0.50
		sm["start_scale"] = 0.45
		sm["end_scale"] = 1.20
		sm["base_color"] = Color(0.84, 0.86, 0.90, 1.0)

	# Red siren strobe light centered over the exposed attacker
	_spawn_light(attacker_pos + Vector3(0.0, 2.1, 0.0), Color(1.0, 0.14, 0.10), 6.2, 2.6, true)


func trigger_popup(world_pos: Vector3, text: String, col: Color, duration: float = 1.25) -> void:
	if not _initialized or _popups.is_empty() or text.is_empty():
		return
	_cancel_warmup_if_active()
	var rec: Dictionary = _popups[_popup_cursor % _popups.size()] as Dictionary
	_popup_cursor += 1
	var lbl := rec["node"] as Label3D
	if lbl == null or not is_instance_valid(lbl):
		return
	var start_p := world_pos + Vector3(0.0, 1.85, 0.0)
	lbl.position = start_p
	lbl.text = text
	lbl.modulate = col
	lbl.visible = true
	rec["pos"] = start_p
	rec["timer"] = duration
	rec["duration"] = maxf(0.2, duration)
	rec["base_color"] = col


func trigger_whiff_puff(world_pos: Vector3, fwd: Vector3) -> void:
	if not _initialized or _smokes.is_empty():
		return
	_cancel_warmup_if_active()
	var sm: Dictionary = _smokes[_smoke_cursor % _smokes.size()] as Dictionary
	_smoke_cursor += 1
	var n := sm["node"] as MeshInstance3D
	if n == null or not is_instance_valid(n):
		return
	var p := world_pos + fwd * 0.65 + Vector3(0.0, 0.86, 0.0)
	n.position = p
	n.visible = true
	sm["pos"] = p
	sm["vel"] = fwd * 1.4 + Vector3(0.0, 0.45, 0.0)
	sm["duration"] = 0.28
	sm["timer"] = 0.28
	sm["start_scale"] = 0.35
	sm["end_scale"] = 0.80
	sm["base_color"] = Color(0.82, 0.84, 0.88, 0.72)


func tick(dt: float) -> void:
	if not _initialized:
		return
	if _core_pool != null and _core_pool.has_method("tick"):
		_core_pool.call("tick", dt)

	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames <= 0:
			for raw_n in _warmup_nodes:
				var n := raw_n as Node3D
				if n != null and is_instance_valid(n):
					n.visible = false
					n.scale = Vector3.ONE
			_warmup_nodes.clear()
		return

	# 1. Springs physics + ground bounce
	for raw_sp in _springs:
		var sp: Dictionary = raw_sp as Dictionary
		var t: float = float(sp["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		sp["timer"] = t
		var n := sp["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		if t <= 0.0:
			n.visible = false
			continue
		var vel: Vector3 = (sp["vel"] as Vector3) + Vector3(0.0, -11.5 * dt, 0.0)
		var pos: Vector3 = (sp["pos"] as Vector3) + vel * dt
		if pos.y < 0.06:
			pos.y = 0.06
			vel.y = absf(vel.y) * 0.56
			vel.x *= 0.78
			vel.z *= 0.78
		sp["vel"] = vel
		sp["pos"] = pos
		n.position = pos
		var spin: Vector3 = sp["spin"] as Vector3
		n.rotation += spin * dt
		var frac: float = t / maxf(0.05, float(sp["duration"]))
		var sc: float = clampf(frac * 3.5, 0.1, 1.0)
		n.scale = Vector3(sc, sc, sc)

	# 2. Red exposure waves
	for raw_w in _waves:
		var w: Dictionary = raw_w as Dictionary
		var t: float = float(w["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		w["timer"] = t
		var n := w["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		if t <= 0.0:
			n.visible = false
			continue
		var dur: float = maxf(0.05, float(w["duration"]))
		var prog: float = 1.0 - (t / dur)
		var rad: float = lerpf(0.55, float(w["max_radius"]), sqrt(prog))
		n.scale = Vector3(rad, 1.0, rad)
		var alpha: float = (1.0 - prog) * (1.0 - prog * 0.35)
		var bc: Color = w["base_color"] as Color
		var rmat := w["ring_mat"] as StandardMaterial3D
		var dmat := w["disc_mat"] as StandardMaterial3D
		if rmat != null:
			rmat.albedo_color = Color(bc.r, bc.g, bc.b, alpha * 0.92)
			rmat.emission = Color(bc.r, bc.g, bc.b, 1.0)
		if dmat != null:
			dmat.albedo_color = Color(bc.r, bc.g, bc.b, alpha * 0.24)
			dmat.emission = Color(bc.r, bc.g, bc.b, 1.0)

	# 3. Smoke puffs
	for raw_sm in _smokes:
		var sm: Dictionary = raw_sm as Dictionary
		var t: float = float(sm["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		sm["timer"] = t
		var n := sm["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		if t <= 0.0:
			n.visible = false
			continue
		var dur: float = maxf(0.05, float(sm["duration"]))
		var prog: float = 1.0 - (t / dur)
		var vel: Vector3 = (sm["vel"] as Vector3) * pow(0.18, dt)
		var pos: Vector3 = (sm["pos"] as Vector3) + vel * dt
		sm["vel"] = vel
		sm["pos"] = pos
		n.position = pos
		var sc: float = lerpf(float(sm["start_scale"]), float(sm["end_scale"]), prog)
		n.scale = Vector3(sc, sc, sc)
		var mat := sm["mat"] as StandardMaterial3D
		if mat != null:
			var bc: Color = sm["base_color"] as Color
			mat.albedo_color = Color(bc.r, bc.g, bc.b, (1.0 - prog) * 0.85)
			mat.emission = Color(bc.r, bc.g, bc.b, 1.0)

	# 4. Floor scorch decals
	for raw_dc in _scorches:
		var dc: Dictionary = raw_dc as Dictionary
		var t: float = float(dc["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		dc["timer"] = t
		var n := dc["node"] as MeshInstance3D
		if n == null or not is_instance_valid(n):
			continue
		if t <= 0.0:
			n.visible = false
			continue
		var mat := dc["mat"] as StandardMaterial3D
		if mat != null:
			var alpha: float = clampf(t / maxf(0.1, float(dc["duration"])), 0.0, 1.0) * 0.55
			mat.albedo_color = Color(0.10, 0.09, 0.09, alpha)

	# 5. Floating 3D popups rising cleanly & fading out
	for raw_p in _popups:
		var rec: Dictionary = raw_p as Dictionary
		var t: float = float(rec["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		rec["timer"] = t
		var lbl := rec["node"] as Label3D
		if lbl == null or not is_instance_valid(lbl):
			continue
		if t <= 0.0:
			lbl.visible = false
			continue
		var dur: float = maxf(0.2, float(rec["duration"]))
		var prog: float = 1.0 - (t / dur)
		var pos: Vector3 = (rec["pos"] as Vector3) + Vector3(0.0, dt * lerpf(1.7, 0.45, prog), 0.0)
		rec["pos"] = pos
		lbl.position = pos
		var bc: Color = rec["base_color"] as Color
		var alpha: float = clampf((1.0 - prog) * 3.0, 0.0, 1.0)
		lbl.modulate = Color(bc.r, bc.g, bc.b, alpha)
		lbl.outline_modulate = Color(0.02, 0.02, 0.02, alpha)

	# 6. Strictly capped OmniLight3D lights (max 2)
	for raw_ol in _omni_lights:
		var ol: Dictionary = raw_ol as Dictionary
		var t: float = float(ol["timer"])
		if t <= 0.0:
			continue
		t = maxf(0.0, t - dt)
		ol["timer"] = t
		var om := ol["light"] as OmniLight3D
		if om == null or not is_instance_valid(om):
			continue
		if t <= 0.0:
			om.visible = false
			om.light_energy = 0.0
			continue
		var frac: float = t / maxf(0.05, float(ol["duration"]))
		var peak: float = float(ol["peak_energy"])
		if bool(ol["strobe"]):
			var pulse: float = 0.35 + 0.65 * absf(sin(t * 14.0))
			om.light_energy = peak * pulse * clampf(frac * 2.5, 0.25, 1.0)
		else:
			om.light_energy = peak * frac


func clear_all() -> void:
	_cancel_warmup_if_active()
	for arr in [_springs, _waves, _smokes, _scorches, _popups]:
		for raw_item in (arr as Array):
			var n = (raw_item as Dictionary).get("node", null)
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
		(arr as Array).clear()
	for raw_ol in _omni_lights:
		var om = (raw_ol as Dictionary).get("light", null)
		if om != null and is_instance_valid(om):
			(om as Node).queue_free()
	_omni_lights.clear()
	if _core_pool != null and _core_pool.has_method("clear"):
		_core_pool.call("clear")
	_core_pool = null
	_initialized = false
	_spring_cursor = 0
	_wave_cursor = 0
	_smoke_cursor = 0
	_scorch_cursor = 0
	_popup_cursor = 0
	_light_cursor = 0
