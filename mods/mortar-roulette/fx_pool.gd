extends RefCounted

## Pre-allocated FX object pool for Mortar Roulette (迫擊砲點名).
## Integrates with mpm-core.create_fx_pool() when available and pre-warms
## all mortar shells (with owner color & floating short-name labels),
## ground targeting crosshairs, explosion bursts, permanent scorch decals,
## flying gold bullion ingots, friendly-fire shield sparks, jump/teammate arcs,
## and strictly capped OmniLight3D flashes (max 2 lights total).
## Zero runtime allocations (new / instantiate / queue_free) after setup().

const SHELL_POOL_SIZE := 12
const RETICLE_POOL_SIZE := 16
const EXPLOSION_SCENE_POOL_SIZE := 8
const BLAST_CELL_POOL_SIZE := 16
const SCORCH_DECAL_POOL_SIZE := 24
const GOLD_FLY_POOL_SIZE := 12
const SHIELD_SPARK_POOL_SIZE := 8
const JUMP_ARC_DOTS := 10
const TEAMMATE_ARROW_SLOTS := 6
const TEAMMATE_ARROW_DOTS := 7
const OMNI_LIGHT_MAX := 2

const SCENE_EXPLOSION := "res://prefabs/managed_effects/mine_explosion.tscn"
const TEX_EXPLOSION_MARK := "res://textures/decals/explosion_mark.png"
const TEX_SCORCH := "res://textures/particles/scorch_01.png"
const TEX_SMOKE := "res://textures/particles/smoke/smoke_07.png"

var _initialized: bool = false
var _core_pool = null
var _warmup_frames: int = 0
var _warmup_nodes: Array = []

var _shells: Array = []
var _reticles: Array = []
var _explosion_fx: Array = []
var _blast_cells: Array = []
var _scorch_decals: Array = []
var _gold_ingots: Array = []
var _shield_sparks: Array = []
var _omni_lights: Array = []

var _jump_arc_root: Node3D = null
var _jump_arc_dots: Array = []
var _jump_land_ring: MeshInstance3D = null
var _jump_arc_mat: StandardMaterial3D = null

var _teammate_arrows: Array = []

var _shell_cursor: int = 0
var _exp_cursor: int = 0
var _blast_cursor: int = 0
var _decal_cursor: int = 0
var _gold_cursor: int = 0
var _spark_cursor: int = 0
var _light_cursor: int = 0

var _elapsed: float = 0.0
var _active_blast_light_timer: float = 0.0
var _crater_light_positions: Array = []


func _create_mpm_fx_pool():
	if Engine.has_meta(&"mpm_core"):
		var core = Engine.get_meta(&"mpm_core")
		if core is Dictionary:
			var mod_node = (core as Dictionary).get("node", null)
			if mod_node != null and mod_node.has_method("create_fx_pool"):
				return mod_node.call("create_fx_pool")
	return null


static func _load_opt(path: String):
	if ResourceLoader.exists(path):
		return load(path)
	return null


static func _make_unshaded_mat(col: Color, energy: float = 2.4, additive: bool = false, tex: Texture2D = null, billboard: bool = false) -> StandardMaterial3D:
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


static func _collect_particles_recursive(node: Node, out: Array) -> void:
	if node is GPUParticles3D:
		var gp := node as GPUParticles3D
		gp.emitting = false
		if gp.name == "Upsmoke" or gp.name == "CircleSmoke":
			gp.amount = maxi(4, int(gp.amount / 2))
		out.append(gp)
	elif node is CPUParticles3D:
		var cp := node as CPUParticles3D
		cp.emitting = false
		out.append(cp)
	for ch in node.get_children():
		_collect_particles_recursive(ch, out)


func setup(parent: Node3D, cjk_font: Font = null, tile_size: float = 2.08, headless_light: bool = false) -> void:
	if parent == null:
		return
	if _initialized:
		if not _shells.is_empty() and is_instance_valid((_shells[0] as Dictionary).get("node", null)):
			return
		clear_all()

	_core_pool = _create_mpm_fx_pool()
	if _core_pool != null and _core_pool.has_method("register_pool"):
		_core_pool.call("register_pool", "mr_fx_markers", parent, func() -> Node3D:
			var marker := Node3D.new()
			marker.name = "MRPooledMarker"
			return marker
		, 2)

	var scorch_tex := _load_opt(TEX_SCORCH) as Texture2D
	var smoke_tex := _load_opt(TEX_SMOKE) as Texture2D
	var mark_tex := _load_opt(TEX_EXPLOSION_MARK) as Texture2D

	# 1. Pre-allocated Falling 3D Mortar Shells (painted with owner accent + owner short-name tag + laser drop guide)
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.14
	body_mesh.bottom_radius = 0.17
	body_mesh.height = 0.52
	body_mesh.radial_segments = 12

	var nose_mesh := CylinderMesh.new()
	nose_mesh.top_radius = 0.17
	nose_mesh.bottom_radius = 0.03
	nose_mesh.height = 0.24
	nose_mesh.radial_segments = 12

	var fin_mesh := BoxMesh.new()
	fin_mesh.size = Vector3(0.42, 0.22, 0.04)

	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.178
	band_mesh.bottom_radius = 0.178
	band_mesh.height = 0.14
	band_mesh.radial_segments = 12

	var guide_mesh := BoxMesh.new()
	guide_mesh.size = Vector3(0.032, 1.0, 0.032)

	var dark_body_mat := StandardMaterial3D.new()
	dark_body_mat.albedo_color = Color(0.20, 0.22, 0.24)
	dark_body_mat.metallic = 0.55
	dark_body_mat.roughness = 0.52

	for si in range(SHELL_POOL_SIZE):
		var s_root := Node3D.new()
		s_root.name = "MortarShell_%d" % si
		s_root.visible = false
		parent.add_child(s_root)

		var band_mat := _make_unshaded_mat(Color(1.0, 0.30, 0.24, 1.0), 1.8)
		var line_mat := _make_unshaded_mat(Color(1.0, 0.28, 0.20, 0.62), 2.2)

		var body_pivot := Node3D.new()
		body_pivot.name = "ShellBodyPivot"
		s_root.add_child(body_pivot)

		var b_mi := MeshInstance3D.new()
		b_mi.mesh = body_mesh
		b_mi.position = Vector3(0.0, 0.34, 0.0)
		b_mi.material_override = dark_body_mat
		body_pivot.add_child(b_mi)

		var n_mi := MeshInstance3D.new()
		n_mi.mesh = nose_mesh
		n_mi.position = Vector3(0.0, 0.02, 0.0)
		n_mi.material_override = band_mat
		body_pivot.add_child(n_mi)

		var band_mi := MeshInstance3D.new()
		band_mi.mesh = band_mesh
		band_mi.position = Vector3(0.0, 0.32, 0.0)
		band_mi.material_override = band_mat
		body_pivot.add_child(band_mi)

		for fin_rot in [0.0, PI * 0.5]:
			var f_mi := MeshInstance3D.new()
			f_mi.mesh = fin_mesh
			f_mi.position = Vector3(0.0, 0.64, 0.0)
			f_mi.rotation.y = float(fin_rot)
			f_mi.material_override = dark_body_mat
			body_pivot.add_child(f_mi)

		var drop_line := MeshInstance3D.new()
		drop_line.name = "DropLaser"
		drop_line.mesh = guide_mesh
		drop_line.material_override = line_mat
		drop_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s_root.add_child(drop_line)

		var tag_lbl := Label3D.new()
		tag_lbl.name = "ShellOwnerTag"
		tag_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag_lbl.no_depth_test = true
		tag_lbl.fixed_size = true
		tag_lbl.font_size = 18
		tag_lbl.pixel_size = 0.00118
		tag_lbl.modulate = Color(1.0, 0.88, 0.42)
		tag_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
		tag_lbl.outline_size = 8
		if cjk_font != null:
			tag_lbl.font = cjk_font
		tag_lbl.position = Vector3(0.0, 1.05, 0.0)
		s_root.add_child(tag_lbl)

		_shells.append({
			"node": s_root,
			"body": body_pivot,
			"drop_line": drop_line,
			"tag_lbl": tag_lbl,
			"band_mat": band_mat,
			"line_mat": line_mat,
			"target_pos": Vector3.ZERO,
			"start_y": 8.6,
			"timer": 0.0,
			"duration": 0.80,
		})

	# 2. Pre-allocated Ground Targeting Crosshair Reticles (per targeted tile during PH_INCOMING)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = tile_size * 0.34
	ring_mesh.outer_radius = tile_size * 0.42
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 6

	var tick_mesh := BoxMesh.new()
	tick_mesh.size = Vector3(tile_size * 0.72, 0.022, 0.065)

	var dot_mesh := CylinderMesh.new()
	dot_mesh.top_radius = tile_size * 0.10
	dot_mesh.bottom_radius = tile_size * 0.10
	dot_mesh.height = 0.020
	dot_mesh.radial_segments = 14

	for ri in range(RETICLE_POOL_SIZE):
		var r_root := Node3D.new()
		r_root.name = "TargetReticle_%d" % ri
		r_root.visible = false
		parent.add_child(r_root)

		var r_mat := _make_unshaded_mat(Color(1.0, 0.18, 0.14, 0.94), 2.8)

		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring_mesh
		ring_mi.scale = Vector3(1.0, 0.16, 1.0)
		ring_mi.position = Vector3(0.0, 0.032, 0.0)
		ring_mi.material_override = r_mat
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r_root.add_child(ring_mi)

		for rot_a in [0.0, PI * 0.5]:
			var tick := MeshInstance3D.new()
			tick.mesh = tick_mesh
			tick.position = Vector3(0.0, 0.034, 0.0)
			tick.rotation.y = float(rot_a)
			tick.material_override = r_mat
			tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r_root.add_child(tick)

		var center_dot := MeshInstance3D.new()
		center_dot.mesh = dot_mesh
		center_dot.position = Vector3(0.0, 0.030, 0.0)
		center_dot.material_override = r_mat
		center_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r_root.add_child(center_dot)

		var stack_lbl := Label3D.new()
		stack_lbl.name = "ReticleLabel"
		stack_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		stack_lbl.no_depth_test = true
		stack_lbl.fixed_size = true
		stack_lbl.font_size = 18
		stack_lbl.pixel_size = 0.00112
		stack_lbl.modulate = Color(1.0, 0.42, 0.28)
		stack_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
		stack_lbl.outline_size = 8
		if cjk_font != null:
			stack_lbl.font = cjk_font
		stack_lbl.position = Vector3(0.0, 0.34, 0.0)
		r_root.add_child(stack_lbl)

		_reticles.append({
			"node": r_root,
			"mat": r_mat,
			"label": stack_lbl,
		})

	# 3. Pre-allocated Official Explosion Particle Scenes + Fiery Blast Cell Billboards
	if not headless_light:
		var exp_packed = _load_opt(SCENE_EXPLOSION)
		if exp_packed is PackedScene:
			for ei in range(EXPLOSION_SCENE_POOL_SIZE):
				var inst = (exp_packed as PackedScene).instantiate()
				if inst is Node3D:
					var n3 := inst as Node3D
					n3.name = "MineExplosionFx_%d" % ei
					if n3.get_script() != null:
						n3.set_script(null)
					var emitters: Array = []
					_collect_particles_recursive(n3, emitters)
					n3.position = Vector3(0.0, -40.0, 0.0)
					n3.visible = false
					parent.add_child(n3)
					_explosion_fx.append({"node": n3, "emitters": emitters, "timer": 0.0})
				elif inst is Node:
					(inst as Node).queue_free()

	var scorch_quad_mesh := QuadMesh.new()
	scorch_quad_mesh.size = Vector2(tile_size * 1.24, tile_size * 1.24)
	var plume_quad_mesh := QuadMesh.new()
	plume_quad_mesh.size = Vector2(tile_size * 1.18, tile_size * 1.18)
	var ash_quad_mesh := QuadMesh.new()
	ash_quad_mesh.size = Vector2(tile_size * 1.02, tile_size * 1.02)
	var shock_ring_mesh := TorusMesh.new()
	shock_ring_mesh.inner_radius = tile_size * 0.30
	shock_ring_mesh.outer_radius = tile_size * 0.44
	shock_ring_mesh.rings = 22
	shock_ring_mesh.ring_segments = 6

	for bi in range(BLAST_CELL_POOL_SIZE):
		var b_root := Node3D.new()
		b_root.name = "BlastCell_%d" % bi
		b_root.visible = false
		parent.add_child(b_root)

		var s_mat := _make_unshaded_mat(Color(1.0, 0.36, 0.08, 0.88), 2.4, true, scorch_tex, false)
		var p_mat := _make_unshaded_mat(Color(1.0, 0.48, 0.14, 0.78), 2.0, true, smoke_tex, true)
		var ash_mat := _make_unshaded_mat(Color(0.24, 0.16, 0.12, 0.76), 0.25, false, smoke_tex, true)
		var ring_mat := _make_unshaded_mat(Color(1.0, 0.26, 0.08, 0.92), 2.8, true, null, false)

		var g_quad := MeshInstance3D.new()
		g_quad.mesh = scorch_quad_mesh
		g_quad.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		g_quad.position = Vector3(0.0, 0.07, 0.0)
		g_quad.material_override = s_mat
		g_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(g_quad)

		var ash_plume := MeshInstance3D.new()
		ash_plume.mesh = ash_quad_mesh
		ash_plume.position = Vector3(0.0, tile_size * 0.56, 0.0)
		ash_plume.material_override = ash_mat
		ash_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(ash_plume)

		var plume := MeshInstance3D.new()
		plume.mesh = plume_quad_mesh
		plume.position = Vector3(0.0, tile_size * 0.42, 0.0)
		plume.material_override = p_mat
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(plume)

		var shock := MeshInstance3D.new()
		shock.mesh = shock_ring_mesh
		shock.scale = Vector3(1.0, 0.14, 1.0)
		shock.position = Vector3(0.0, 0.09, 0.0)
		shock.material_override = ring_mat
		shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b_root.add_child(shock)

		_blast_cells.append({
			"node": b_root,
			"s_mat": s_mat,
			"p_mat": p_mat,
			"c_mat": ring_mat,
			"ash_mat": ash_mat,
			"plume": plume,
			"ash": ash_plume,
			"core": shock,
			"timer": 0.0,
			"duration": 0.72,
			"is_cross": false,
		})

	# 4. Pre-allocated Permanent Ground Scorch Decals (explosion_mark.png)
	for di in range(SCORCH_DECAL_POOL_SIZE):
		var dec := Decal.new()
		dec.name = "ScorchDecal_%d" % di
		dec.size = Vector3(tile_size * 1.15, 0.45, tile_size * 1.15)
		if mark_tex != null:
			dec.texture_albedo = mark_tex
		dec.modulate = Color(0.14, 0.11, 0.10, 0.92)
		dec.upper_fade = 0.30
		dec.lower_fade = 0.30
		dec.position = Vector3(0.0, -40.0, 0.0)
		dec.visible = false
		parent.add_child(dec)
		_scorch_decals.append(dec)

	# 5. Pre-allocated Flying Gold Bullion Ingots
	var ingot_mesh := BoxMesh.new()
	ingot_mesh.size = Vector3(0.20, 0.075, 0.10)
	var ingot_mat := StandardMaterial3D.new()
	ingot_mat.albedo_color = Color(1.0, 0.84, 0.24)
	ingot_mat.metallic = 0.86
	ingot_mat.roughness = 0.22
	ingot_mat.emission_enabled = true
	ingot_mat.emission = Color(0.92, 0.68, 0.12)
	ingot_mat.emission_energy_multiplier = 0.55

	for gi in range(GOLD_FLY_POOL_SIZE):
		var g_mi := MeshInstance3D.new()
		g_mi.name = "FlyingGold_%d" % gi
		g_mi.mesh = ingot_mesh
		g_mi.material_override = ingot_mat
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g_mi.visible = false
		parent.add_child(g_mi)
		_gold_ingots.append({
			"node": g_mi,
			"from": Vector3.ZERO,
			"to": Vector3.ZERO,
			"timer": 0.0,
			"duration": 0.65,
		})

	# 6. Pre-allocated Friendly-Fire Shield Deflect Spark Bursts
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.04, 0.04, 0.22)
	var shield_ring_mesh := TorusMesh.new()
	shield_ring_mesh.inner_radius = 0.45
	shield_ring_mesh.outer_radius = 0.58
	shield_ring_mesh.rings = 20
	shield_ring_mesh.ring_segments = 6

	for fsi in range(SHIELD_SPARK_POOL_SIZE):
		var fs_root := Node3D.new()
		fs_root.name = "FriendlyShieldFx_%d" % fsi
		fs_root.visible = false
		parent.add_child(fs_root)
		var fs_mat := _make_unshaded_mat(Color(0.38, 0.88, 1.0, 0.94), 3.0)
		var sring := MeshInstance3D.new()
		sring.mesh = shield_ring_mesh
		sring.scale = Vector3(1.0, 0.25, 1.0)
		sring.position = Vector3(0.0, 0.55, 0.0)
		sring.material_override = fs_mat
		sring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fs_root.add_child(sring)
		var parts: Array = []
		var dirs: Array = []
		for pi in range(6):
			var a: float = float(pi) * (TAU / 6.0)
			var dir := Vector3(cos(a), 0.72, sin(a)).normalized()
			var sp := MeshInstance3D.new()
			sp.mesh = spark_mesh
			sp.material_override = fs_mat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fs_root.add_child(sp)
			sp.look_at_from_position(Vector3(0.0, 0.55, 0.0), Vector3(0.0, 0.55, 0.0) + dir, Vector3.UP)
			parts.append(sp)
			dirs.append(dir)
		_shield_sparks.append({
			"node": fs_root,
			"ring": sring,
			"mat": fs_mat,
			"parts": parts,
			"dirs": dirs,
			"timer": 0.0,
			"duration": 0.55,
		})

	# 7. Local Step-1 Parabolic Jump Arc Preview + Team-Mode Teammate Dashed Dodge Arrows
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.075
	bead_mesh.height = 0.15
	bead_mesh.radial_segments = 8
	bead_mesh.rings = 5

	_jump_arc_root = Node3D.new()
	_jump_arc_root.name = "LocalJumpArcPreview"
	_jump_arc_root.visible = false
	parent.add_child(_jump_arc_root)
	_jump_arc_mat = _make_unshaded_mat(Color(0.32, 0.98, 0.56, 0.90), 2.4)
	for ji in range(JUMP_ARC_DOTS):
		var jb := MeshInstance3D.new()
		jb.mesh = bead_mesh
		jb.material_override = _jump_arc_mat
		jb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_jump_arc_root.add_child(jb)
		_jump_arc_dots.append(jb)

	var land_ring_mesh := TorusMesh.new()
	land_ring_mesh.inner_radius = 0.42
	land_ring_mesh.outer_radius = 0.50
	land_ring_mesh.rings = 20
	land_ring_mesh.ring_segments = 6
	_jump_land_ring = MeshInstance3D.new()
	_jump_land_ring.mesh = land_ring_mesh
	_jump_land_ring.scale = Vector3(1.0, 0.16, 1.0)
	_jump_land_ring.material_override = _jump_arc_mat
	_jump_land_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jump_arc_root.add_child(_jump_land_ring)

	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.085, 0.025, 0.22)
	for tai in range(TEAMMATE_ARROW_SLOTS):
		var t_root := Node3D.new()
		t_root.name = "TeammateDodgeArrow_%d" % tai
		t_root.visible = false
		parent.add_child(t_root)
		var t_mat := _make_unshaded_mat(Color(0.36, 0.78, 1.0, 0.62), 1.6)
		var tdots: Array = []
		for tdi in range(TEAMMATE_ARROW_DOTS):
			var td := MeshInstance3D.new()
			td.mesh = dash_mesh
			td.material_override = t_mat
			td.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			t_root.add_child(td)
			tdots.append(td)
		var tring := MeshInstance3D.new()
		tring.mesh = land_ring_mesh
		tring.scale = Vector3(0.88, 0.15, 0.88)
		tring.material_override = t_mat
		tring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t_root.add_child(tring)
		_teammate_arrows.append({
			"node": t_root,
			"mat": t_mat,
			"dots": tdots,
			"ring": tring,
		})

	# 8. Strictly Capped OmniLight3D Pool (MAX 2 lights: shared by blast flashes & molten crater glow)
	for li in range(OMNI_LIGHT_MAX):
		var lgt := OmniLight3D.new()
		lgt.name = "PitPooledLight_%d" % li
		lgt.light_color = Color(1.0, 0.42, 0.12)
		lgt.light_energy = 0.0
		lgt.omni_range = 6.5
		lgt.shadow_enabled = false
		lgt.visible = false
		parent.add_child(lgt)
		_omni_lights.append({
			"node": lgt,
			"timer": 0.0,
			"duration": 0.45,
			"peak": 7.5,
		})

	_initialized = true


func warmup_in_frustum(focus_pos: Vector3) -> void:
	if not _initialized:
		return
	_warmup_nodes.clear()
	_warmup_frames = 2
	var wp: Vector3 = focus_pos + Vector3(0.0, 0.35, 0.0)
	for arr in [_shells, _reticles, _blast_cells, _gold_ingots, _shield_sparks]:
		if (arr as Array).is_empty():
			continue
		var item: Dictionary = (arr as Array)[0] as Dictionary
		var n := item.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			n.position = wp
			n.scale = Vector3(0.001, 0.001, 0.001)
			n.visible = true
			_warmup_nodes.append(n)
	if not _scorch_decals.is_empty():
		var wd := _scorch_decals[0] as Decal
		if wd != null and is_instance_valid(wd):
			wd.position = wp
			wd.scale = Vector3(0.01, 0.01, 0.01)
			wd.visible = true
			_warmup_nodes.append(wd)
	if not _explosion_fx.is_empty():
		var ex: Dictionary = _explosion_fx[0] as Dictionary
		var en := ex["node"] as Node3D
		if en != null and is_instance_valid(en):
			en.position = wp
			en.scale = Vector3(0.001, 0.001, 0.001)
			en.visible = true
			ex["timer"] = 0.06
			for em in ex["emitters"] as Array:
				if em is GPUParticles3D:
					(em as GPUParticles3D).restart()
					(em as GPUParticles3D).emitting = true
				elif em is CPUParticles3D:
					(em as CPUParticles3D).restart()
					(em as CPUParticles3D).emitting = true


func set_crater_light_positions(positions: Array) -> void:
	_crater_light_positions = positions.duplicate()


func update_local_jump_arc(visible: bool, from_pos: Vector3, to_pos: Vector3, locked: bool) -> void:
	if _jump_arc_root == null or not is_instance_valid(_jump_arc_root):
		return
	_jump_arc_root.visible = visible
	if not visible:
		return
	var col := Color(0.24, 1.0, 0.52, 0.96) if locked else Color(0.42, 0.94, 0.62, 0.72)
	if _jump_arc_mat != null:
		_jump_arc_mat.albedo_color = col
		_jump_arc_mat.emission = Color(col.r, col.g, col.b, 1.0)
		_jump_arc_mat.emission_energy_multiplier = 2.6 if locked else 1.8
	var dist: float = from_pos.distance_to(to_pos)
	var arc_h: float = clampf(0.55 + dist * 0.22, 0.55, 1.35)
	for i in range(_jump_arc_dots.size()):
		var dot := _jump_arc_dots[i] as MeshInstance3D
		if dot == null or not is_instance_valid(dot):
			continue
		if dist < 0.15:
			dot.visible = false
			continue
		dot.visible = true
		var t: float = float(i + 1) / float(_jump_arc_dots.size() + 1)
		var p: Vector3 = from_pos.lerp(to_pos, t)
		p.y = 0.14 + sin(t * PI) * arc_h
		dot.position = p
		var sc: float = 0.80 + 0.35 * sin(_elapsed * 7.0 - float(i) * 0.55)
		dot.scale = Vector3(sc, sc, sc)
	if _jump_land_ring != null and is_instance_valid(_jump_land_ring):
		_jump_land_ring.position = Vector3(to_pos.x, 0.04, to_pos.z)
		var rsc: float = 1.0 + 0.06 * sin(_elapsed * 10.0)
		_jump_land_ring.scale = Vector3(rsc, 0.16, rsc)


func update_teammate_arrows(entries: Array) -> void:
	for idx in range(_teammate_arrows.size()):
		var slot: Dictionary = _teammate_arrows[idx] as Dictionary
		var t_root := slot["node"] as Node3D
		if t_root == null or not is_instance_valid(t_root):
			continue
		if idx >= entries.size():
			t_root.visible = false
			continue
		var info: Dictionary = entries[idx] as Dictionary
		var from_p: Vector3 = info.get("from", Vector3.ZERO) as Vector3
		var to_p: Vector3 = info.get("to", Vector3.ZERO) as Vector3
		var col: Color = info.get("color", Color(0.36, 0.78, 1.0, 0.62)) as Color
		t_root.visible = true
		var mat := slot["mat"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(col.r, col.g, col.b, 0.62)
			mat.emission = Color(col.r, col.g, col.b, 1.0)
		var dots: Array = slot["dots"] as Array
		var flat_diff := Vector3(to_p.x - from_p.x, 0.0, to_p.z - from_p.z)
		var yaw: float = atan2(flat_diff.x, flat_diff.z) if flat_diff.length_squared() > 0.01 else 0.0
		for di in range(dots.size()):
			var dmi := dots[di] as MeshInstance3D
			if flat_diff.length() < 0.18:
				dmi.visible = false
				continue
			dmi.visible = true
			var t: float = float(di + 1) / float(dots.size() + 1)
			var p: Vector3 = from_p.lerp(to_p, t)
			p.y = 0.08 + sin(t * PI) * 0.35
			dmi.position = p
			dmi.rotation.y = yaw
		var tring := slot["ring"] as MeshInstance3D
		if tring != null:
			tring.position = Vector3(to_p.x, 0.035, to_p.z)


func hide_incoming_visuals() -> void:
	for raw_s in _shells:
		var s: Dictionary = raw_s as Dictionary
		s["timer"] = 0.0
		var sn := s["node"] as Node3D
		if sn != null and is_instance_valid(sn):
			sn.visible = false
	for raw_r in _reticles:
		var rn := (raw_r as Dictionary)["node"] as Node3D
		if rn != null and is_instance_valid(rn):
			rn.visible = false


func _finish_warmup_now() -> void:
	if _warmup_frames <= 0 and _warmup_nodes.is_empty():
		return
	_warmup_frames = 0
	for raw_wn in _warmup_nodes:
		var wn := raw_wn as Node3D
		if wn != null and is_instance_valid(wn):
			wn.position = Vector3(0.0, -40.0, 0.0)
			wn.scale = Vector3.ONE
			wn.visible = false
	_warmup_nodes.clear()


func launch_incoming_shells(shell_specs: Array, reticle_specs: Array, duration: float = 0.80) -> void:
	if not _initialized:
		return
	_finish_warmup_now()
	hide_incoming_visuals()
	var dur: float = maxf(0.15, duration)
	for i in range(mini(shell_specs.size(), _shells.size())):
		var spec: Dictionary = shell_specs[i] as Dictionary
		var entry: Dictionary = _shells[i] as Dictionary
		var s_root := entry["node"] as Node3D
		if s_root == null or not is_instance_valid(s_root):
			continue
		var tpos: Vector3 = spec.get("pos", Vector3.ZERO) as Vector3
		var col: Color = spec.get("color", Color(1.0, 0.30, 0.24)) as Color
		var owner_tag: String = str(spec.get("label", ""))
		var start_y: float = float(spec.get("start_y", 8.6))
		entry["target_pos"] = tpos
		entry["start_y"] = start_y
		entry["duration"] = dur
		entry["timer"] = dur
		var band_mat := entry["band_mat"] as StandardMaterial3D
		if band_mat != null:
			band_mat.albedo_color = col
			band_mat.emission = col
		var line_mat := entry["line_mat"] as StandardMaterial3D
		if line_mat != null:
			line_mat.albedo_color = Color(col.r, col.g, col.b, 0.62)
			line_mat.emission = col
		var tag_lbl := entry["tag_lbl"] as Label3D
		if tag_lbl != null:
			tag_lbl.text = owner_tag
			tag_lbl.modulate = col.lightened(0.35)
			tag_lbl.position.y = float(spec.get("tag_y", 1.05))
		s_root.scale = Vector3.ONE
		s_root.position = Vector3(tpos.x, start_y, tpos.z)
		s_root.visible = true
		_update_shell_pose(entry, 0.0)

	for ri in range(mini(reticle_specs.size(), _reticles.size())):
		var rspec: Dictionary = reticle_specs[ri] as Dictionary
		var rentry: Dictionary = _reticles[ri] as Dictionary
		var r_root := rentry["node"] as Node3D
		if r_root == null or not is_instance_valid(r_root):
			continue
		var rpos: Vector3 = rspec.get("pos", Vector3.ZERO) as Vector3
		var rcol: Color = rspec.get("color", Color(1.0, 0.18, 0.14, 0.94)) as Color
		var rtxt: String = str(rspec.get("label", ""))
		var rmat := rentry["mat"] as StandardMaterial3D
		if rmat != null:
			rmat.albedo_color = Color(rcol.r, rcol.g, rcol.b, 0.94)
			rmat.emission = Color(rcol.r, rcol.g, rcol.b, 1.0)
			rmat.emission_energy_multiplier = 3.2 if bool(rspec.get("stacked", false)) else 2.5
		var rlbl := rentry["label"] as Label3D
		if rlbl != null:
			rlbl.text = rtxt
			rlbl.modulate = Color(1.0, 0.92, 0.45) if bool(rspec.get("stacked", false)) else rcol.lightened(0.35)
			rlbl.position.y = 0.44
		r_root.scale = Vector3.ONE
		r_root.position = Vector3(rpos.x, 0.0, rpos.z)
		r_root.visible = true


func set_incoming_progress(frac: float) -> void:
	if not _initialized:
		return
	var f: float = clampf(frac, 0.0, 1.0)
	for raw_s in _shells:
		var s: Dictionary = raw_s as Dictionary
		var sn := s["node"] as Node3D
		if sn == null or not is_instance_valid(sn) or not sn.visible:
			continue
		var dur: float = maxf(0.05, float(s["duration"]))
		s["timer"] = dur * (1.0 - f)
		_update_shell_pose(s, f)


func _update_shell_pose(entry: Dictionary, frac: float) -> void:
	var s_root := entry["node"] as Node3D
	if s_root == null or not is_instance_valid(s_root):
		return
	var tpos: Vector3 = entry["target_pos"] as Vector3
	var start_y: float = float(entry["start_y"])
	# Gravity-accelerated drop curve (slow reveal near top, plummet fast onto target!)
	var eased: float = frac * frac * 0.72 + frac * 0.28
	var cur_y: float = lerpf(start_y, 0.14, eased)
	s_root.position = Vector3(tpos.x, cur_y, tpos.z)
	var body := entry["body"] as Node3D
	if body != null:
		body.rotation.y = frac * TAU * 1.5
	var dline := entry["drop_line"] as MeshInstance3D
	if dline != null:
		var h: float = maxf(0.08, cur_y)
		dline.position = Vector3(0.0, -h * 0.5, 0.0)
		dline.scale = Vector3(1.0, h, 1.0)


func trigger_explosion(world_pos: Vector3, is_cross: bool = false, stamp_decal: bool = true, use_particle_burst: bool = true) -> void:
	if not _initialized:
		return
	_finish_warmup_now()
	if not _blast_cells.is_empty():
		var bc: Dictionary = _blast_cells[_blast_cursor % _blast_cells.size()] as Dictionary
		_blast_cursor += 1
		var bn := bc["node"] as Node3D
		if bn != null and is_instance_valid(bn):
			bn.position = Vector3(world_pos.x, 0.0, world_pos.z)
			bn.scale = Vector3.ONE * (1.16 if is_cross else 1.0)
			bn.visible = true
		bc["duration"] = 0.85 if is_cross else 0.72
		bc["timer"] = float(bc["duration"])
		bc["is_cross"] = is_cross

	if use_particle_burst and not _explosion_fx.is_empty():
		var ex: Dictionary = _explosion_fx[_exp_cursor % _explosion_fx.size()] as Dictionary
		_exp_cursor += 1
		var en := ex["node"] as Node3D
		if en != null and is_instance_valid(en):
			en.position = Vector3(world_pos.x, 0.22, world_pos.z)
			var sc: float = 0.20 if is_cross else 0.18
			en.scale = Vector3(sc, sc, sc)
			en.visible = true
		ex["timer"] = 1.65
		for em in ex["emitters"] as Array:
			if em is GPUParticles3D:
				(em as GPUParticles3D).restart()
				(em as GPUParticles3D).emitting = true
			elif em is CPUParticles3D:
				(em as CPUParticles3D).restart()
				(em as CPUParticles3D).emitting = true

	if stamp_decal and not _scorch_decals.is_empty():
		var dec := _scorch_decals[_decal_cursor % _scorch_decals.size()] as Decal
		_decal_cursor += 1
		if dec != null and is_instance_valid(dec):
			dec.scale = Vector3.ONE
			dec.position = Vector3(world_pos.x, 0.04, world_pos.z)
			dec.rotation_degrees.y = float((_decal_cursor * 67) % 360)
			dec.visible = true

	if use_particle_burst:
		_trigger_blast_light(world_pos, 9.0 if is_cross else 7.2, 0.55)


func _trigger_blast_light(world_pos: Vector3, peak: float, dur: float) -> void:
	if _omni_lights.is_empty():
		return
	var slot: Dictionary = _omni_lights[_light_cursor % _omni_lights.size()] as Dictionary
	_light_cursor += 1
	var lgt := slot["node"] as OmniLight3D
	if lgt != null and is_instance_valid(lgt):
		lgt.position = Vector3(world_pos.x, 1.10, world_pos.z)
		lgt.light_color = Color(1.0, 0.52, 0.16)
		lgt.light_energy = peak
		lgt.omni_range = 7.2
		lgt.visible = true
	slot["peak"] = peak
	slot["duration"] = dur
	slot["timer"] = dur
	_active_blast_light_timer = maxf(_active_blast_light_timer, dur)


func trigger_gold_fly(from_pos: Vector3, to_pos: Vector3) -> void:
	if not _initialized or _gold_ingots.is_empty():
		return
	_finish_warmup_now()
	var entry: Dictionary = _gold_ingots[_gold_cursor % _gold_ingots.size()] as Dictionary
	_gold_cursor += 1
	entry["from"] = from_pos + Vector3(0.0, 0.25, 0.0)
	entry["to"] = to_pos + Vector3(0.0, 1.05, 0.0)
	entry["timer"] = float(entry["duration"])
	var n := entry["node"] as Node3D
	if n != null and is_instance_valid(n):
		n.position = entry["from"] as Vector3
		n.scale = Vector3.ONE
		n.visible = true


func trigger_friendly_shield(world_pos: Vector3, team_col: Color) -> void:
	if not _initialized or _shield_sparks.is_empty():
		return
	_finish_warmup_now()
	var entry: Dictionary = _shield_sparks[_spark_cursor % _shield_sparks.size()] as Dictionary
	_spark_cursor += 1
	var n := entry["node"] as Node3D
	if n != null and is_instance_valid(n):
		n.position = world_pos
		n.scale = Vector3.ONE
		n.visible = true
	var mat := entry["mat"] as StandardMaterial3D
	if mat != null:
		var c: Color = team_col.lightened(0.28)
		mat.albedo_color = Color(c.r, c.g, c.b, 0.94)
		mat.emission = c
	entry["timer"] = float(entry["duration"])


func reset_decals() -> void:
	for raw_d in _scorch_decals:
		var dec := raw_d as Decal
		if dec != null and is_instance_valid(dec):
			dec.visible = false
			dec.position = Vector3(0.0, -40.0, 0.0)


func tick(dt: float) -> void:
	if not _initialized:
		return
	_elapsed += dt
	if _warmup_frames > 0:
		_warmup_frames -= 1
		if _warmup_frames > 0:
			return
		_finish_warmup_now()

	# Tick falling mortar shells
	for raw_s in _shells:
		var s: Dictionary = raw_s as Dictionary
		var t: float = float(s["timer"])
		var sn := s["node"] as Node3D
		if t <= 0.0:
			if sn != null and is_instance_valid(sn) and sn.visible:
				sn.visible = false
			continue
		t = maxf(0.0, t - dt)
		s["timer"] = t
		var dur: float = maxf(0.05, float(s["duration"]))
		var frac: float = 1.0 - (t / dur)
		_update_shell_pose(s, frac)
		if t <= 0.0 and sn != null and is_instance_valid(sn):
			sn.visible = false

	# Pulse visible target reticles
	var pulse: float = 1.0 + 0.08 * sin(_elapsed * 16.0)
	for raw_r in _reticles:
		var rn := (raw_r as Dictionary)["node"] as Node3D
		if rn != null and is_instance_valid(rn) and rn.visible:
			rn.scale = Vector3(pulse, 1.0, pulse)

	# Tick official particle explosions
	for raw_ex in _explosion_fx:
		var ex: Dictionary = raw_ex as Dictionary
		var t_ex: float = float(ex["timer"])
		if t_ex > 0.0:
			t_ex = maxf(0.0, t_ex - dt)
			ex["timer"] = t_ex
			if t_ex <= 0.0:
				var en := ex["node"] as Node3D
				if en != null and is_instance_valid(en):
					en.visible = false
					en.position = Vector3(0.0, -40.0, 0.0)

	# Tick fiery blast cell billboards
	for raw_bc in _blast_cells:
		var bc: Dictionary = raw_bc as Dictionary
		var t_bc: float = float(bc["timer"])
		var bn := bc["node"] as Node3D
		if t_bc <= 0.0:
			if bn != null and is_instance_valid(bn) and bn.visible:
				bn.visible = false
			continue
		t_bc = maxf(0.0, t_bc - dt)
		bc["timer"] = t_bc
		var dur: float = maxf(0.05, float(bc["duration"]))
		var frac: float = 1.0 - (t_bc / dur)
		var alpha: float = clampf((t_bc / dur) * 1.25, 0.0, 1.0)
		var s_mat := bc["s_mat"] as StandardMaterial3D
		var p_mat := bc["p_mat"] as StandardMaterial3D
		var c_mat := bc["c_mat"] as StandardMaterial3D
		var ash_mat := bc.get("ash_mat", null) as StandardMaterial3D
		if s_mat != null:
			s_mat.albedo_color.a = alpha * 0.88
		if p_mat != null:
			p_mat.albedo_color.a = alpha * 0.78
		if ash_mat != null:
			ash_mat.albedo_color.a = alpha * 0.72
		if c_mat != null:
			c_mat.albedo_color.a = clampf((1.0 - frac * 1.4), 0.0, 1.0)
		var plume := bc["plume"] as Node3D
		if plume != null:
			plume.position.y = 0.50 + frac * 1.15
			var psc: float = 0.70 + frac * 0.72
			plume.scale = Vector3(psc, psc, psc)
		var ash := bc.get("ash", null) as Node3D
		if ash != null:
			ash.position.y = 0.68 + frac * 1.45
			var asc: float = 0.80 + frac * 0.85
			ash.scale = Vector3(asc, asc, asc)
		var core := bc["core"] as Node3D
		if core != null:
			var csc: float = lerpf(0.60, 1.32, minf(frac * 2.2, 1.0))
			core.scale = Vector3(csc, 0.14, csc)
		if t_bc <= 0.0 and bn != null and is_instance_valid(bn):
			bn.visible = false

	# Tick flying gold ingots
	for raw_g in _gold_ingots:
		var gs: Dictionary = raw_g as Dictionary
		var t_g: float = float(gs["timer"])
		var gn := gs["node"] as Node3D
		if t_g <= 0.0:
			if gn != null and is_instance_valid(gn) and gn.visible:
				gn.visible = false
			continue
		t_g = maxf(0.0, t_g - dt)
		gs["timer"] = t_g
		var dur: float = maxf(0.05, float(gs["duration"]))
		var frac: float = 1.0 - (t_g / dur)
		if gn != null and is_instance_valid(gn):
			var arc_y: float = sin(frac * PI) * 0.95
			gn.position = (gs["from"] as Vector3).lerp(gs["to"] as Vector3, frac) + Vector3(0.0, arc_y, 0.0)
			gn.rotation.y += dt * 10.0
			if t_g <= 0.0:
				gn.visible = false

	# Tick friendly-fire deflect sparks
	for raw_fs in _shield_sparks:
		var fs: Dictionary = raw_fs as Dictionary
		var t_fs: float = float(fs["timer"])
		var fn := fs["node"] as Node3D
		if t_fs <= 0.0:
			if fn != null and is_instance_valid(fn) and fn.visible:
				fn.visible = false
			continue
		t_fs = maxf(0.0, t_fs - dt)
		fs["timer"] = t_fs
		var dur: float = maxf(0.05, float(fs["duration"]))
		var frac: float = 1.0 - (t_fs / dur)
		var mat := fs["mat"] as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf((t_fs / dur) * 1.2, 0.0, 1.0)
		var sring := fs["ring"] as Node3D
		if sring != null:
			var rsc: float = 0.85 + frac * 0.95
			sring.scale = Vector3(rsc, 0.25, rsc)
		var parts: Array = fs["parts"] as Array
		var dirs: Array = fs["dirs"] as Array
		for i in range(parts.size()):
			var pn := parts[i] as Node3D
			var d: Vector3 = dirs[i] as Vector3
			if pn != null and is_instance_valid(pn):
				pn.position = Vector3(0.0, 0.55, 0.0) + d * (0.15 + frac * 0.95)
		if t_fs <= 0.0 and fn != null and is_instance_valid(fn):
			fn.visible = false

	# Tick capped OmniLight3D pool (blast flashes take priority; otherwise emit subtle molten crater underglow)
	if _active_blast_light_timer > 0.0:
		_active_blast_light_timer = maxf(0.0, _active_blast_light_timer - dt)
	for li in range(_omni_lights.size()):
		var fl: Dictionary = _omni_lights[li] as Dictionary
		var t_l: float = float(fl["timer"])
		var lgt := fl["node"] as OmniLight3D
		if lgt == null or not is_instance_valid(lgt):
			continue
		if t_l > 0.0:
			t_l = maxf(0.0, t_l - dt)
			fl["timer"] = t_l
			lgt.light_energy = float(fl["peak"]) * (t_l / maxf(0.05, float(fl["duration"])))
			lgt.visible = t_l > 0.0
		elif li < _crater_light_positions.size():
			var cpos: Vector3 = _crater_light_positions[li] as Vector3
			lgt.position = Vector3(cpos.x, 0.48, cpos.z)
			lgt.light_color = Color(1.0, 0.34, 0.08)
			lgt.omni_range = 3.4
			lgt.light_energy = 2.1 + 0.35 * sin(_elapsed * 4.5 + float(li) * 2.1)
			lgt.visible = true
		else:
			lgt.light_energy = 0.0
			lgt.visible = false


func clear_all() -> void:
	for arr in [_shells, _reticles, _explosion_fx, _blast_cells, _gold_ingots, _shield_sparks, _omni_lights, _teammate_arrows]:
		for item in arr:
			var n := (item as Dictionary).get("node", null) as Node
			if n != null and is_instance_valid(n):
				n.queue_free()
		arr.clear()
	for raw_d in _scorch_decals:
		var d := raw_d as Node
		if d != null and is_instance_valid(d):
			d.queue_free()
	_scorch_decals.clear()
	if _jump_arc_root != null and is_instance_valid(_jump_arc_root):
		_jump_arc_root.queue_free()
	_jump_arc_root = null
	_jump_arc_dots.clear()
	_jump_land_ring = null
	_jump_arc_mat = null
	_crater_light_positions.clear()
	if _core_pool != null and _core_pool.has_method("clear"):
		_core_pool.call("clear")
	_core_pool = null
	_warmup_frames = 0
	_warmup_nodes.clear()
	_initialized = false
