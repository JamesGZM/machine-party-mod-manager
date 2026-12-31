extends RefCounted

## Industrial Workshop Stage, 3 Official Server-Rack Punch-In Clock Machines,
## Authentic Machine Party GLB Props (Pallets, Barrels, Trolleys, Wall Lamps, Exhaust Fans, Doors),
## Unified Cold-Gray Disguised Worker Rigs with Zero-Alloc Cosmetic Reveal Swapping,
## Rotating Head Siren Beacon, Local-Only Self-Ping & Teammate Secret Triangle,
## and 256x256 CRT Monochrome Icon for Factory Impostor (冒牌工人).

const TEX_FLOOR_CONCRETE := "res://minigames/dvd_roomba/models/dvd roomba visuals1_dvd roomba floor5.png"
const TEX_FLOOR_TILES := "res://minigames/burn_recycle/models/burn recycle visuals6/burn recycle visuals6_bnr floor tiles.png"
const TEX_BRICK_WALL := "res://minigames/burn_recycle/models/burn recycle visuals6/burn recycle visuals6_burn and recycle brick wall bake.png"
const TEX_PLASTER_NORMAL := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_plaster damaged normal.png"
const TEX_THREADPLATE := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_threadplate albedo.png"
const TEX_DARK_METAL := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_shotgun device metal darkened3.png"
const TEX_HEAVY_RUST := "res://minigames/junk_platform/models/junk platform visuals2/junk platform visuals2_heavy rust2.png"
const TEX_RUST_PAINTED := "res://minigames/junk_platform/models/junk platform visuals2/junk platform visuals2_heavy rust painted2.png"
const TEX_METAL_PLATE := "res://minigames/dvd_roomba/models/dvd roomba visuals1_metal plate1.png"
const TEX_PIPES := "res://minigames/forklift_certified/models/forklift certified visuals1/forklift certified visuals1_fc pipes2.png"
const TEX_CRATE_WOOD := "res://minigames/smoke_break/models/smoke break near final3/smoke break near final3_crate3.png"
const TEX_SERVER_RACK_DIRTY := "res://textures/environment/server_rack_seamless_gradient_dirty.png"
const TEX_DECAL_STAIN := "res://textures/decal stain masked1.png"
const TEX_SCORCH := "res://textures/particles/scorch_01.png"
const TEX_WHITE_SUIT := "res://models/intermission intro2/intermission intro2_main character2_main character white.png"

const GLB_PLAYER := "res://minigames/exploding_collar_race/models/main character2/main character2.glb"
const GLB_SERVER_RACK := "res://minigames/intermission_new/models/intermission server rack temp1/intermission server rack temp1.glb"
const GLB_PALLET := "res://minigames/chisel_gauntlet_multiplayer/models/chisel game pallet1/chisel game pallet1.glb"
const GLB_SPRING := "res://models/manufacture gun prop spring1/manufacture gun prop spring1.glb"
const GLB_WALL_LAMP := "res://models/elevator light2/elevator light2.glb"
const GLB_FAN := "res://minigames/smoke_break/models/smoke break fan1/smoke break fan1.glb"
const GLB_DEBRIS := "res://minigames/junk_platform/models/junk platform debris1/junk platform debris1.glb"
const GLB_MG_PROPS := "res://minigames/manufacture_gun/models/manufacture gun artwork pass2/manufacture gun artwork pass2.glb"
const GLB_CHISEL_ART := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2.glb"
const GLB_WORKLAMP := "res://minigames/manufacture_gun/models/manufacture gun workstation lamp1/manufacture gun workstation lamp1.glb"
const GLB_DINNER_SCENE := "res://minigames/green_pea/models/pea dinner scene4/pea dinner scene4.glb"

const TEX_EYE_OPEN := "res://minigames/exploding_collar_race/models/main character2/main character2_main character eye open.png"
const TEX_EYE_CLOSED := "res://minigames/exploding_collar_race/models/main character2/main character2_eye closed.png"
const TEX_HANDS_BOOTS := "res://minigames/exploding_collar_race/models/main character2/main character2_main character hands boots.png"

const ANIM_IDLE := "res://animations/standing_idle_dynamic.res"
const ANIM_RUN_FALLBACK := "res://minigames/knife_at_the_office/animations/infected_running.res"
const ANIM_SHOVED := "res://minigames/disco_dodge/animations/shoved_main.res"
const ANIM_DEATH := "res://minigames/green_pea/animations/death_1.res"
const ANIM_FALLING := "res://minigames/disco_dodge/animations/falling.res"

const HAT_COSMETICS := [
	{"path": "res://models/character cosmetics/cosmetic_tophat/cosmetic_tophat.glb", "tf": Transform3D(Basis(Vector3(8.158974e-05, -0.037862033, 0.99928296), Vector3(0.019726971, 0.999088, 0.037853032), Vector3(-0.999805, 0.019709742, 0.00082841865)), Vector3(-0.037711527, -0.012129298, 0.0011413771))},
	{"path": "res://models/character cosmetics/cosmetic_traffic cone/cosmetic_traffic cone.glb", "tf": Transform3D(Basis(Vector3(8.235251e-05, 0.01972697, -0.999805), Vector3(-0.037861828, 0.999088, 0.019709704), Vector3(0.99928296, 0.03785286, 0.0008291773)), Vector3(0.003989991, 0.022721278, 0.00048916205))},
	{"path": "res://models/character cosmetics/cosmetic_hard hat/cosmetic_hard hat.glb", "tf": Transform3D(Basis(Vector3(-4.4703484e-08, -1.8626451e-09, 1.0), Vector3(0.1583304, 0.9873862, 9.313226e-09), Vector3(-0.9873862, 0.15833038, -3.7252903e-08)), Vector3(0.073, -0.045, 0.0))},
	{"path": "res://models/character cosmetics/cosmetic_maska helmet/cosmetic_maska helmet.glb", "tf": Transform3D(Basis(Vector3(7.8010664e-05, -0.035887193, 0.94715995), Vector3(0.018698016, 0.94697505, 0.035878647), Vector3(-0.94765496, 0.018681668, 0.00078588596)), Vector3(0.14080398, -0.25333482, -0.0127572995))},
	{"path": "res://models/character cosmetics/cosmetic_beer hat/cosmetic_beer hat.glb", "tf": Transform3D(Basis(Vector3(1.0025692e-06, -1.7719703e-12, 0.974151), Vector3(-1.4175761e-11, 0.974151, 1.7719849e-12), Vector3(-0.974152, -1.4175778e-11, 1.0025702e-06)), Vector3(-0.0142675, -0.0986309, -0.022806684))},
	{"path": "res://models/character cosmetics/cosmetic_cap blade/cosmetic_cap blade.glb", "tf": Transform3D(Basis(Vector3(0.003480548, 0.004266754, 0.956244), Vector3(0.113083966, 0.94953805, -0.0046484363), Vector3(-0.949544, 0.11309913, 0.0029515137)), Vector3(0.084976204, -0.106761985, -0.0011991335))},
	{"path": "res://models/character cosmetics/cosmetic_drill sgt hat/cosmetic_drill sgt hat.glb", "tf": Transform3D(Basis(Vector3(-4.4703484e-08, 1.8626451e-09, 1.0), Vector3(0.10154249, 0.9948314, 3.7252903e-09), Vector3(-0.9948314, 0.10154248, -3.7252903e-08)), Vector3(0.026, -0.018, 0.0))},
	{"path": "res://models/character cosmetics/cosmetic_rubiks cube/cosmetic_rubiks cube.glb", "tf": Transform3D(Basis(Vector3(-0.0005221995, -0.03484504, 0.9993929), Vector3(0.0957382, 0.9947999, 0.034734927), Vector3(-0.995406, 0.095698185, 0.0028165167)), Vector3(-0.042844664, -0.28462917, -0.0064088996))},
]

const HAT_COSMETIC_BY_NAME := {
	"tophat": 0, "traffic_cone": 1, "hard_hat": 2, "maska_helmet": 3,
	"beer_hat": 4, "cap_blade": 5, "drill_sgt_hat": 6, "rubiks_cube": 7,
}

const GLASSES_COSMETICS := {
	0: {"path": "res://models/character cosmetics/cosmetic_glasses sunglasses/cosmetic_glasses sunglasses.glb", "tf": Transform3D(Basis(Vector3(-0.000494335, -0.00512526, 0.999987), Vector3(-0.0133705, 0.999898, 0.00511819), Vector3(-0.99991, -0.0133678, -0.000562828)), Vector3(0.249448, 0.222335, 6.0644e-05))},
	5: {"path": "res://models/character cosmetics/cosmetic_reading glasses/cosmetic_reading glasses.glb", "tf": Transform3D(Basis(Vector3(0.00952975, -0.0227329, 0.999696), Vector3(-0.141247, 0.989687, 0.0238517), Vector3(-0.989929, -0.141432, 0.00622053)), Vector3(0.253487, 0.231504, -0.0139316))},
}

const GLASSES_COSMETIC_BY_NAME := {
	"sunglasses": 0, "reading_glasses": 5,
}

static var _pck_checked: bool = false
static var _pck_available: bool = false
static var _cjk_font_cache: Font = null
static var _glb_subnode_cache: Dictionary = {}


static func clear_caches() -> void:
	_glb_subnode_cache.clear()


static func _patch_vanilla_missing_uids() -> void:
	var uid_id: int = ResourceUID.text_to_id("uid://bbt22o4ie3o55")
	var tex_path: String = "res://minigames/manufacture_gun/models/manufacture gun artwork pass2/manufacture gun artwork pass2_factory floor4.png"
	if uid_id != ResourceUID.INVALID_ID and not ResourceUID.has_id(uid_id) and ResourceLoader.exists(tex_path):
		ResourceUID.add_id(uid_id, tex_path)


static func ensure_game_pck_mounted() -> bool:
	if _pck_checked:
		return _pck_available
	_pck_checked = true
	if ResourceLoader.exists("res://fonts/Terminal F4.ttf"):
		_pck_available = true
		_patch_vanilla_missing_uids()
		return true
	var pck_path: String = OS.get_environment("MP_PCK_PATH")
	if not pck_path.is_empty() and FileAccess.file_exists(pck_path):
		if ProjectSettings.load_resource_pack(pck_path, false):
			_pck_available = ResourceLoader.exists("res://fonts/Terminal F4.ttf")
			if _pck_available:
				_patch_vanilla_missing_uids()
			return _pck_available
	_pck_available = false
	return false


static func load_optional(path: String):
	if ResourceLoader.exists(path):
		return load(path)
	return null


static func load_terminal_font() -> Font:
	return load_optional("res://fonts/Terminal F4.ttf") as Font


static func load_cjk_terminal_font() -> Font:
	if _cjk_font_cache != null:
		return _cjk_font_cache
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"PingFang TC", "PingFang SC", "Microsoft JhengHei", "Microsoft YaHei",
		"Noto Sans CJK TC", "Noto Sans CJK SC", "Heiti TC", "Helvetica Neue", "Arial",
	])
	var raw: Font = load_terminal_font()
	if raw != null:
		var fv := FontVariation.new()
		fv.base_font = raw
		fv.fallbacks = [sys]
		_cjk_font_cache = fv
		return _cjk_font_cache
	_cjk_font_cache = sys
	return _cjk_font_cache


static func _strip_prop_collisions(node: Node) -> void:
	var children: Array = node.get_children()
	for raw_c in children:
		var c: Node = raw_c as Node
		if c is CollisionObject3D or c is CollisionShape3D:
			node.remove_child(c)
			c.free()
		else:
			_strip_prop_collisions(c)


static func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_root
		_set_owner_recursive(ch, owner_root)


static func _compute_local_aabb(node: Node, xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var has_box: bool = false
	var acc := AABB()
	var cur: Transform3D = xform
	if node is Node3D:
		cur = xform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		acc = cur * (node as MeshInstance3D).mesh.get_aabb()
		has_box = true
	for ch in node.get_children():
		var cb: AABB = _compute_local_aabb(ch, cur)
		if cb.size != Vector3.ZERO:
			if not has_box:
				acc = cb
				has_box = true
			else:
				acc = acc.merge(cb)
	return acc


static func _wrap_grounded_origin(inst: Node3D, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	var holder := Node3D.new()
	var box: AABB = _compute_local_aabb(inst)
	if box.size != Vector3.ZERO:
		var cx: float = box.position.x + box.size.x * 0.5
		var cz: float = box.position.z + box.size.z * 0.5
		var min_y: float = box.position.y
		inst.position -= Vector3(cx, min_y, cz)
	holder.add_child(inst)
	holder.scale = scale_vec
	return holder


static func _preload_glb_subnodes(glb_path: String, node_names: Array) -> void:
	var missing: Array = []
	for raw_n in node_names:
		var nm: String = str(raw_n)
		if not _glb_subnode_cache.has(glb_path + "::" + nm):
			missing.append(nm)
	if missing.is_empty():
		return
	var packed = load_optional(glb_path)
	if not (packed is PackedScene):
		for raw_m in missing:
			_glb_subnode_cache[glb_path + "::" + str(raw_m)] = null
		return
	var scene_inst: Node = (packed as PackedScene).instantiate()
	for raw_m in missing:
		var m_name: String = str(raw_m)
		var out_pack: PackedScene = null
		var found := scene_inst.find_child(m_name, true, false)
		if found is Node3D:
			var clone := (found as Node3D).duplicate() as Node3D
			if clone != null:
				_strip_prop_collisions(clone)
				clone.position = Vector3.ZERO
				clone.rotation = Vector3.ZERO
				clone.scale = Vector3.ONE
				_set_owner_recursive(clone, clone)
				var ps := PackedScene.new()
				if ps.pack(clone) == OK:
					out_pack = ps
				clone.free()
		_glb_subnode_cache[glb_path + "::" + m_name] = out_pack
	scene_inst.free()


static func _instantiate_glb_prop(glb_path: String, node_name: String) -> Node3D:
	var key: String = glb_path + "::" + node_name
	if not _glb_subnode_cache.has(key):
		_preload_glb_subnodes(glb_path, [node_name])
	var cached = _glb_subnode_cache.get(key, null)
	if cached is PackedScene:
		var inst := (cached as PackedScene).instantiate() as Node3D
		if inst != null:
			_strip_prop_collisions(inst)
			return inst
	return null


static func _instantiate_full_glb(glb_path: String) -> Node3D:
	var packed = load_optional(glb_path)
	if packed is PackedScene:
		var inst := (packed as PackedScene).instantiate() as Node3D
		if inst != null:
			_strip_prop_collisions(inst)
			return inst
	return null


static func _make_mat(
	albedo: Color,
	metallic: float = 0.20,
	roughness: float = 0.84,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0,
	alpha: bool = false,
	unshaded: bool = false,
	tex_path: String = "",
	uv_scale: Vector3 = Vector3.ONE,
	normal_path: String = "",
	triplanar: bool = false,
	normal_scale: float = 0.72,
	nearest_mip: bool = true
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if not tex_path.is_empty():
		var tex = load_optional(tex_path)
		if tex is Texture2D:
			mat.albedo_texture = tex as Texture2D
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if nearest_mip else BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat.uv1_scale = uv_scale
	if not normal_path.is_empty():
		var ntex = load_optional(normal_path)
		if ntex is Texture2D:
			mat.normal_enabled = true
			mat.normal_texture = ntex as Texture2D
			mat.normal_scale = normal_scale
	if triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
	return mat


static func _add_decal(parent: Node3D, tex: Texture2D, pos: Vector3, size: Vector3, modulate: Color, rot_y: float = 0.0) -> void:
	if tex == null or parent == null:
		return
	var decal := Decal.new()
	decal.texture_albedo = tex
	decal.size = size
	decal.modulate = modulate
	decal.upper_fade = 0.25
	decal.lower_fade = 0.25
	decal.position = pos
	decal.rotation.y = rot_y
	parent.add_child(decal)


static func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int = 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	return m


static func _torus_mesh(inner_r: float, outer_r: float, segs: int = 24) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = segs
	m.ring_segments = 6
	return m


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_recursive(ch)


static func build_factory_impostor_icon() -> Texture2D:
	## 256x256 monochrome (#000 / #e5e5e5) CRT silhouette: 3 identical faceless clone workers,
	## center one flashing a rotating alarm beacon & suspicious eye glare beside a punch clock.
	var image := Image.new()
	image.load_svg_from_string("""
	<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
	  <rect width="256" height="256" fill="#000"/>
	  <g fill="#e5e5e5">
	    <!-- Left clone dummy -->
	    <circle cx="52" cy="116" r="21"/>
	    <path d="M22 214 L28 148 Q52 138 76 148 L82 214 Z"/>
	    <!-- Right clone dummy -->
	    <circle cx="204" cy="116" r="21"/>
	    <path d="M174 214 L180 148 Q204 138 228 148 L234 214 Z"/>
	    <!-- Center impostor worker -->
	    <circle cx="128" cy="106" r="26" stroke="#000" stroke-width="6"/>
	    <path d="M90 222 L98 142 Q128 130 158 142 L166 222 Z" stroke="#000" stroke-width="6"/>
	    <!-- Suspicious eyes slit on center mask -->
	    <rect x="112" y="100" width="12" height="7" fill="#000"/>
	    <rect x="132" y="100" width="12" height="7" fill="#000"/>
	    <!-- Spinning alarm siren beacon above center worker -->
	    <rect x="114" y="62" width="28" height="12" rx="3"/>
	    <path d="M118 62 L122 42 Q128 36 134 42 L138 62 Z"/>
	    <!-- Siren light rays -->
	    <path d="M128 16 L133 32 L123 32 Z"/>
	    <path d="M84 36 L104 48 L99 56 L79 44 Z"/>
	    <path d="M172 36 L177 44 L157 56 L152 48 Z"/>
	    <path d="M72 68 L96 66 L96 74 L72 76 Z"/>
	    <path d="M184 68 L184 76 L160 74 L160 66 Z"/>
	  </g>
	</svg>""")
	return ImageTexture.create_from_image(image)


static func preload_stage_assets() -> void:
	ensure_game_pck_mounted()
	_patch_vanilla_missing_uids()
	_preload_glb_subnodes(GLB_MG_PROPS, ["door rusted1", "desk trolley"])
	_preload_glb_subnodes(GLB_CHISEL_ART, ["barrel", "wall light fixture_001"])
	_preload_glb_subnodes(GLB_DINNER_SCENE, ["cardboard box", "cardboard box_010"])
	_preload_glb_subnodes(GLB_FAN, ["fan_002"])


static func _build_punch_clock(
	clock_info: Dictionary,
	dark_mat: StandardMaterial3D,
	rust_mat: StandardMaterial3D,
	cjk_font: Font
) -> Dictionary:
	var cid: int = int(clock_info["id"])
	var cpos: Vector3 = clock_info["pos"] as Vector3
	var cyaw: float = float(clock_info["yaw"])
	var clabel: String = str(clock_info.get("label", "A"))

	var root := Node3D.new()
	root.name = "PunchClock_%d" % cid
	root.position = cpos
	root.rotation.y = cyaw

	# Authentic scaled intermission server rack temp1.glb as industrial punch-clock terminal
	# Verified AABB: size=(1.325, 5.430, 2.122), front screen faces +X -> rotate -90 deg Y to face +Z camera!
	var rack_inst: Node3D = _instantiate_full_glb(GLB_SERVER_RACK)
	if rack_inst != null:
		var rack_wrap: Node3D = _wrap_grounded_origin(rack_inst, Vector3(0.40, 0.34, 0.36))
		rack_wrap.rotation.y = -PI * 0.5
		root.add_child(rack_wrap)
	else:
		var body := MeshInstance3D.new()
		body.mesh = _box_mesh(Vector3(0.76, 1.84, 0.54))
		body.position = Vector3(0.0, 0.92, 0.0)
		body.material_override = _make_mat(Color(0.36, 0.39, 0.42), 0.46, 0.72, Color.BLACK, 0.0, false, false, TEX_SERVER_RACK_DIRTY)
		root.add_child(body)

	# Riveted iron plinth base for clear grounded silhouette
	var plinth := MeshInstance3D.new()
	plinth.mesh = _box_mesh(Vector3(0.88, 0.08, 0.68))
	plinth.position = Vector3(0.0, 0.04, 0.0)
	plinth.material_override = dark_mat
	root.add_child(plinth)

	# Front glowing punch-card reader screen & slot facing the camera (+Z)
	var screen_mat := _make_mat(Color(0.24, 0.28, 0.26), 0.10, 0.40, Color(0.18, 0.22, 0.20), 0.35)
	var screen_mi := MeshInstance3D.new()
	screen_mi.name = "ClockScreen"
	screen_mi.mesh = _box_mesh(Vector3(0.60, 0.44, 0.04))
	screen_mi.position = Vector3(0.0, 1.28, 0.29)
	screen_mi.material_override = screen_mat
	root.add_child(screen_mi)

	var slot_mi := MeshInstance3D.new()
	slot_mi.mesh = _box_mesh(Vector3(0.34, 0.07, 0.06))
	slot_mi.position = Vector3(0.0, 0.92, 0.29)
	slot_mi.material_override = rust_mat
	root.add_child(slot_mi)

	# Subtle detective tell: sparks/flickers on card-slot when ANY real player is actively clocking in!
	var spark_mat := _make_mat(Color(1.0, 0.94, 0.42, 0.95), 0.0, 0.2, Color(1.0, 0.90, 0.30), 4.2, true, true)
	var work_spark := MeshInstance3D.new()
	work_spark.name = "ClockWorkSpark"
	var sp_box := BoxMesh.new()
	sp_box.size = Vector3(0.46, 0.16, 0.14)
	work_spark.mesh = sp_box
	work_spark.position = Vector3(0.0, 0.94, 0.34)
	work_spark.material_override = spark_mat
	work_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	work_spark.visible = false
	root.add_child(work_spark)

	# Top industrial rotating warning beacon dome
	var beacon_base := MeshInstance3D.new()
	beacon_base.mesh = _cyl_mesh(0.18, 0.22, 0.10, 14)
	beacon_base.position = Vector3(0.0, 1.90, 0.0)
	beacon_base.material_override = dark_mat
	root.add_child(beacon_base)

	var beacon_mat := _make_mat(Color(0.32, 0.34, 0.36), 0.12, 0.32, Color(0.30, 0.28, 0.24), 0.20)
	var beacon_dome := MeshInstance3D.new()
	beacon_dome.name = "BeaconDome"
	var dome_mesh := CylinderMesh.new()
	dome_mesh.top_radius = 0.13
	dome_mesh.bottom_radius = 0.16
	dome_mesh.height = 0.26
	dome_mesh.radial_segments = 14
	beacon_dome.mesh = dome_mesh
	beacon_dome.position = Vector3(0.0, 2.08, 0.0)
	beacon_dome.material_override = beacon_mat
	root.add_child(beacon_dome)

	# Rotating twin siren light-wedges (visible only when lit or red-alerting!)
	var beam_pivot := Node3D.new()
	beam_pivot.name = "BeaconBeamPivot"
	beam_pivot.position = Vector3(0.0, 2.08, 0.0)
	beam_pivot.visible = false
	root.add_child(beam_pivot)

	var beam_mat := _make_mat(Color(1.0, 0.78, 0.20, 0.32), 0.0, 0.2, Color(1.0, 0.76, 0.18), 2.1, true, true)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for bdir in [-1.0, 1.0]:
		var wedge := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = 0.24
		cone.height = 0.92
		cone.radial_segments = 10
		wedge.mesh = cone
		wedge.rotation.z = PI * 0.5 * float(bdir)
		wedge.position = Vector3(float(bdir) * 0.50, 0.0, 0.0)
		wedge.material_override = beam_mat
		wedge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam_pivot.add_child(wedge)

	# Floor interaction zone ring (radius 1.62m matching forgiving CLOCK_INTERACT_RADIUS = 1.65m)
	var ring_mat := _make_mat(Color(0.55, 0.58, 0.62, 0.24), 0.0, 0.3, Color(0.55, 0.58, 0.62), 0.5, true, true)
	var zone_ring := MeshInstance3D.new()
	zone_ring.name = "ClockZoneRing"
	zone_ring.mesh = _torus_mesh(1.54, 1.64, 34)
	zone_ring.scale = Vector3(1.0, 0.12, 1.0)
	zone_ring.position = Vector3(0.0, 0.020, 0.0)
	zone_ring.material_override = ring_mat
	zone_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(zone_ring)

	# Crisp overhead clock status tag (e.g. "A · +$45" / "ALERT!")
	var tag_lbl := Label3D.new()
	tag_lbl.name = "ClockTagLabel"
	tag_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag_lbl.no_depth_test = true
	tag_lbl.fixed_size = true
	tag_lbl.font_size = 18
	tag_lbl.pixel_size = 0.00105
	tag_lbl.modulate = Color(0.70, 0.74, 0.78)
	tag_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	tag_lbl.outline_size = 9
	if cjk_font != null:
		tag_lbl.font = cjk_font
	tag_lbl.text = clabel
	tag_lbl.position = Vector3(0.0, 2.92, 0.0)
	root.add_child(tag_lbl)

	# Focused warm down-pool Spotlight directly over each punch clock (toggled/tinted when active/overtime)
	var clock_spot := SpotLight3D.new()
	clock_spot.name = "ClockSpot_%d" % cid
	clock_spot.position = Vector3(0.0, 5.4, 0.2)
	clock_spot.rotation.x = -PI * 0.5
	clock_spot.light_color = Color(1.0, 0.80, 0.34)
	clock_spot.light_energy = 1.2
	clock_spot.spot_range = 9.5
	clock_spot.spot_angle = 30.0
	clock_spot.spot_attenuation = 1.15
	clock_spot.shadow_enabled = false
	root.add_child(clock_spot)

	return {
		"id": cid,
		"label": clabel,
		"root": root,
		"screen_mat": screen_mat,
		"beacon_mat": beacon_mat,
		"beam_pivot": beam_pivot,
		"beam_mat": beam_mat,
		"ring_mat": ring_mat,
		"zone_ring": zone_ring,
		"work_spark": work_spark,
		"tag_lbl": tag_lbl,
		"spot": clock_spot,
	}


static func _build_workstation_prop(
	station: Dictionary,
	dark_mat: StandardMaterial3D,
	rust_mat: StandardMaterial3D,
	wood_mat: StandardMaterial3D
) -> Node3D:
	var kind: String = str(station["kind"])
	var spos: Vector3 = station["pos"] as Vector3
	var syaw: float = float(station["yaw"])

	var root := Node3D.new()
	root.name = "Station_" + kind
	root.position = spos
	root.rotation.y = syaw

	if kind == "trolley":
		var tr: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "desk trolley")
		if tr != null:
			var tw: Node3D = _wrap_grounded_origin(tr, Vector3(0.32, 0.32, 0.32))
			tw.rotation.y = PI * 0.5
			root.add_child(tw)
		else:
			var deck := MeshInstance3D.new()
			deck.mesh = _box_mesh(Vector3(1.45, 0.86, 0.82))
			deck.position = Vector3(0.0, 0.43, 0.0)
			deck.material_override = rust_mat
			root.add_child(deck)
	elif kind == "pallet_crates" or kind == "pallet_low":
		# Grounded weathered wooden industrial slat pallet + iron runners + official cardboard box props
		for slat_z in [-0.30, 0.0, 0.30]:
			var slat := MeshInstance3D.new()
			slat.mesh = _box_mesh(Vector3(1.10, 0.055, 0.22))
			slat.position = Vector3(0.0, 0.11, float(slat_z))
			slat.material_override = wood_mat
			root.add_child(slat)
		for runner_x in [-0.42, 0.0, 0.42]:
			var runner := MeshInstance3D.new()
			runner.mesh = _box_mesh(Vector3(0.11, 0.08, 0.88))
			runner.position = Vector3(float(runner_x), 0.04, 0.0)
			runner.material_override = dark_mat
			root.add_child(runner)
		var b1: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box")
		if b1 != null:
			var w1: Node3D = _wrap_grounded_origin(b1, Vector3(0.42, 0.40, 0.42))
			w1.position = Vector3(-0.20, 0.14, 0.02)
			w1.rotation.y = 0.22
			root.add_child(w1)
		else:
			var cb := MeshInstance3D.new()
			cb.mesh = _box_mesh(Vector3(0.48, 0.44, 0.44))
			cb.position = Vector3(-0.18, 0.36, 0.0)
			cb.material_override = wood_mat
			root.add_child(cb)
		if kind == "pallet_crates":
			var b2: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box_010")
			if b2 != null:
				var w2: Node3D = _wrap_grounded_origin(b2, Vector3(0.36, 0.36, 0.36))
				w2.position = Vector3(0.24, 0.14, -0.06)
				w2.rotation.y = -0.30
				root.add_child(w2)
	elif kind == "barrels":
		for boff in [Vector3(-0.28, 0.0, -0.10), Vector3(0.26, 0.0, 0.12), Vector3(0.08, 0.0, -0.26)]:
			var brl: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "barrel")
			if brl != null:
				var wb: Node3D = _wrap_grounded_origin(brl, Vector3(0.34, 0.38, 0.34))
				wb.position = boff as Vector3
				root.add_child(wb)
			else:
				var cyl := MeshInstance3D.new()
				cyl.mesh = _cyl_mesh(0.22, 0.22, 0.72, 12)
				cyl.position = (boff as Vector3) + Vector3(0.0, 0.36, 0.0)
				cyl.material_override = rust_mat
				root.add_child(cyl)
	else: # electrical_crate
		var cab := MeshInstance3D.new()
		cab.mesh = _box_mesh(Vector3(1.06, 0.84, 0.80))
		cab.position = Vector3(0.0, 0.42, 0.0)
		cab.material_override = dark_mat
		root.add_child(cab)
		var trim := MeshInstance3D.new()
		trim.mesh = _box_mesh(Vector3(0.92, 0.12, 0.84))
		trim.position = Vector3(0.0, 0.76, 0.0)
		trim.material_override = rust_mat
		root.add_child(trim)
		var b2: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box_010")
		if b2 != null:
			var w2: Node3D = _wrap_grounded_origin(b2, Vector3(0.38, 0.36, 0.38))
			w2.position = Vector3(0.18, 0.84, -0.04)
			w2.rotation.y = -0.28
			root.add_child(w2)

	return root


static func build_stage(parent: Node3D, layout: Dictionary) -> Dictionary:
	preload_stage_assets()
	var hx: float = float(layout["half_x"])
	var hz: float = float(layout["half_z"])
	var floor_w: float = hx * 2.0
	var floor_d: float = hz * 2.0
	var cjk_font: Font = load_cjk_terminal_font()

	var root := Node3D.new()
	root.name = "FactoryImpostorWorkshop"
	if parent != null:
		parent.add_child(root)

	# Gritty pixelated Machine Party industrial workshop materials
	var floor_tex: String = TEX_FLOOR_CONCRETE if ResourceLoader.exists(TEX_FLOOR_CONCRETE) else TEX_FLOOR_TILES
	var floor_mat := _make_mat(Color(0.56, 0.56, 0.58), 0.18, 0.74, Color.BLACK, 0.0, false, false, floor_tex, Vector3(0.32, 0.32, 0.32), TEX_PLASTER_NORMAL, true, 0.68)
	var aisle_mat := _make_mat(Color(0.42, 0.44, 0.48), 0.38, 0.68, Color.BLACK, 0.0, false, false, TEX_THREADPLATE, Vector3(0.55, 0.55, 0.55), TEX_PLASTER_NORMAL, true, 0.48)
	var brick_wall_mat := _make_mat(Color(0.52, 0.49, 0.48), 0.06, 0.92, Color.BLACK, 0.0, false, false, TEX_BRICK_WALL, Vector3(0.24, 0.24, 0.24), TEX_PLASTER_NORMAL, true, 0.85)
	var dark_metal_mat := _make_mat(Color(0.32, 0.34, 0.38), 0.54, 0.68, Color.BLACK, 0.0, false, false, TEX_DARK_METAL, Vector3(0.45, 0.45, 0.45), "", true)
	var rust_mat := _make_mat(Color(0.58, 0.44, 0.34), 0.38, 0.82, Color.BLACK, 0.0, false, false, TEX_HEAVY_RUST, Vector3(0.45, 0.45, 0.45), TEX_PLASTER_NORMAL, true, 0.75)
	var hazard_mat := _make_mat(Color(0.76, 0.56, 0.24), 0.28, 0.78, Color.BLACK, 0.0, false, false, TEX_RUST_PAINTED, Vector3(0.45, 0.45, 0.45), TEX_PLASTER_NORMAL, true, 0.60)
	var pipe_mat := _make_mat(Color(0.52, 0.49, 0.46), 0.44, 0.64, Color.BLACK, 0.0, false, false, TEX_PIPES, Vector3(1.0, 2.0, 1.0))
	var wood_mat := _make_mat(Color(0.58, 0.45, 0.32), 0.08, 0.88, Color.BLACK, 0.0, false, false, TEX_CRATE_WOOD, Vector3(1.0, 1.0, 1.0))
	var wall_lamp_mat := _make_mat(Color(1.0, 0.86, 0.58), 0.08, 0.25, Color(1.0, 0.76, 0.38), 1.45)

	var stain_tex := load_optional(TEX_DECAL_STAIN) as Texture2D
	var scorch_tex := load_optional(TEX_SCORCH) as Texture2D

	# 1. Main Concrete Workshop Floor + Outer Margin + Central Steel Treadplate Aisle Runner
	var main_floor := MeshInstance3D.new()
	main_floor.name = "WorkshopConcreteFloor"
	main_floor.mesh = _box_mesh(Vector3(floor_w + 10.0, 0.40, floor_d + 10.0))
	main_floor.position = Vector3(0.0, -0.20, 0.0)
	main_floor.material_override = floor_mat
	root.add_child(main_floor)

	var center_aisle := MeshInstance3D.new()
	center_aisle.name = "CenterTreadplateAisle"
	center_aisle.mesh = _box_mesh(Vector3(floor_w - 1.2, 0.022, 1.65))
	center_aisle.position = Vector3(0.0, 0.004, 0.0)
	center_aisle.material_override = aisle_mat
	root.add_child(center_aisle)

	# Perimeter low rusted steel safety curbs marking the walkable workshop floor
	var curb_t: float = 0.26
	for cspec in [
		[Vector3(0.0, 0.09, -hz - curb_t * 0.5), Vector3(floor_w + curb_t * 2.0, 0.18, curb_t)],
		[Vector3(0.0, 0.09, hz + curb_t * 0.5), Vector3(floor_w + curb_t * 2.0, 0.18, curb_t)],
		[Vector3(-hx - curb_t * 0.5, 0.09, 0.0), Vector3(curb_t, 0.18, floor_d)],
		[Vector3(hx + curb_t * 0.5, 0.09, 0.0), Vector3(curb_t, 0.18, floor_d)],
	]:
		var curb := MeshInstance3D.new()
		curb.mesh = _box_mesh(cspec[1] as Vector3)
		curb.position = cspec[0] as Vector3
		curb.material_override = hazard_mat
		root.add_child(curb)

	# Oil stains & aged workshop floor wear decals
	if stain_tex != null:
		for dpos in [
			[Vector3(-hx * 0.35, 0.02, -hz * 0.18), Vector3(2.8, 0.4, 2.4), 0.4],
			[Vector3(hx * 0.40, 0.02, hz * 0.16), Vector3(2.6, 0.4, 2.5), 1.9],
			[Vector3(0.4, 0.02, hz * 0.58), Vector3(2.4, 0.4, 2.2), 2.7],
		]:
			var da: Array = dpos as Array
			_add_decal(root, stain_tex, da[0] as Vector3, da[1] as Vector3, Color(0.14, 0.14, 0.15, 0.62), float(da[2]))
	if scorch_tex != null:
		_add_decal(root, scorch_tex, Vector3(-hx * 0.50, 0.02, hz * 0.30), Vector3(1.8, 0.4, 1.8), Color(0.16, 0.15, 0.14, 0.48), 0.8)

	# 2. Enclosing Industrial Brick Walls (North, West, East) + Exhaust Fans + Wall Lamps + Service Doors
	var wall_z_back: float = -hz - 0.52
	var wall_x_side: float = hx + 0.52
	var chamber_w: float = wall_x_side * 2.0 + 1.2
	var chamber_d: float = floor_d + 4.0

	var back_wall := MeshInstance3D.new()
	back_wall.name = "NorthBrickWall"
	back_wall.mesh = _box_mesh(Vector3(chamber_w, 6.4, 0.48))
	back_wall.position = Vector3(0.0, 3.1, wall_z_back)
	back_wall.material_override = brick_wall_mat
	root.add_child(back_wall)

	var left_wall := MeshInstance3D.new()
	left_wall.name = "WestBrickWall"
	left_wall.mesh = _box_mesh(Vector3(0.48, 6.4, chamber_d))
	left_wall.position = Vector3(-wall_x_side, 3.1, 0.8)
	left_wall.material_override = brick_wall_mat
	root.add_child(left_wall)

	var right_wall := MeshInstance3D.new()
	right_wall.name = "EastBrickWall"
	right_wall.mesh = _box_mesh(Vector3(0.48, 6.4, chamber_d))
	right_wall.position = Vector3(wall_x_side, 3.1, 0.8)
	right_wall.material_override = brick_wall_mat
	root.add_child(right_wall)

	# Overhead steel conduit pipes & structural rusted columns
	for py in [1.35, 3.75]:
		var bpipe := MeshInstance3D.new()
		bpipe.mesh = _cyl_mesh(0.12, 0.12, chamber_w - 0.8, 10)
		bpipe.rotation.z = PI * 0.5
		bpipe.position = Vector3(0.0, float(py), wall_z_back + 0.30)
		bpipe.material_override = pipe_mat
		root.add_child(bpipe)

	for cx in [-hx * 0.96, 0.0, hx * 0.96]:
		var pillar := MeshInstance3D.new()
		pillar.mesh = _box_mesh(Vector3(0.52, 6.4, 0.52))
		pillar.position = Vector3(float(cx), 3.1, wall_z_back + 0.22)
		pillar.material_override = rust_mat
		root.add_child(pillar)

	# Exhaust fans & wall lamps on north & side walls
	var fan_nodes: Array = []
	var wall_lamp_packed = load_optional(GLB_WALL_LAMP)
	for fx in [-hx * 0.54, hx * 0.54]:
		var shroud := MeshInstance3D.new()
		shroud.mesh = _torus_mesh(0.60, 0.76, 20)
		shroud.rotation.x = PI * 0.5
		shroud.scale = Vector3(1.0, 0.30, 1.0)
		shroud.position = Vector3(float(fx), 2.55, wall_z_back + 0.30)
		shroud.material_override = dark_metal_mat
		root.add_child(shroud)

		var vent_hole := MeshInstance3D.new()
		vent_hole.mesh = _cyl_mesh(0.64, 0.64, 0.05, 14)
		vent_hole.rotation.x = PI * 0.5
		vent_hole.position = Vector3(float(fx), 2.55, wall_z_back + 0.25)
		vent_hole.material_override = _make_mat(Color(0.04, 0.05, 0.06), 0.1, 0.95)
		root.add_child(vent_hole)

		var finst: Node3D = _instantiate_glb_prop(GLB_FAN, "fan_002")
		if finst != null:
			var fmount := Node3D.new()
			fmount.position = Vector3(float(fx), 2.55, wall_z_back + 0.34)
			fmount.scale = Vector3(0.48, 0.48, 0.48)
			root.add_child(fmount)
			finst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			fmount.add_child(finst)
			fan_nodes.append(fmount)

		var wfix: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "wall light fixture_001")
		if wfix != null:
			wfix.position = Vector3(float(fx), 3.75, wall_z_back + 0.28)
			wfix.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			wfix.scale = Vector3(0.72, 0.72, 0.72)
			root.add_child(wfix)
			var glow := MeshInstance3D.new()
			glow.mesh = _box_mesh(Vector3(0.46, 0.06, 0.06))
			glow.position = Vector3(float(fx), 3.60, wall_z_back + 0.38)
			glow.material_override = wall_lamp_mat
			root.add_child(glow)
		elif wall_lamp_packed is PackedScene:
			var wl := (wall_lamp_packed as PackedScene).instantiate() as Node3D
			_strip_prop_collisions(wl)
			wl.position = Vector3(float(fx), 3.60, wall_z_back + 0.30)
			wl.scale = Vector3(0.42, 0.42, 0.42)
			root.add_child(wl)

	# Side-wall industrial lamps
	for sx_sign in [-1.0, 1.0]:
		if wall_lamp_packed is PackedScene:
			for sz in [-hz * 0.32, hz * 0.32]:
				var sl := (wall_lamp_packed as PackedScene).instantiate() as Node3D
				_strip_prop_collisions(sl)
				sl.position = Vector3(float(sx_sign) * (wall_x_side - 0.28), 3.15, float(sz))
				sl.rotation.y = -PI * 0.5 * float(sx_sign)
				sl.scale = Vector3(0.38, 0.38, 0.38)
				root.add_child(sl)

	# Official rusted service doors standing upright along north wall (where replacement NPC dummies walk in!)
	for dx in [-hx * 0.32, hx * 0.32]:
		var door_inst: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "door rusted1")
		if door_inst != null:
			door_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			if door_inst is MeshInstance3D:
				var dmi := door_inst as MeshInstance3D
				var base_mat: Material = dmi.get_active_material(0)
				if base_mat is StandardMaterial3D:
					var dmat := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dmat.albedo_color = Color(0.56, 0.54, 0.52)
					dmi.set_surface_override_material(0, dmat)
			var dw: Node3D = _wrap_grounded_origin(door_inst, Vector3(0.62, 0.62, 0.62))
			dw.position = Vector3(float(dx), 0.0, wall_z_back + 0.30)
			root.add_child(dw)

	# Subtle floor corner debris outside main walking lanes
	for dspec in [
		[Vector3(-hx + 0.55, 0.0, hz - 0.45), 0.6, 0.42],
		[Vector3(hx - 0.55, 0.0, hz - 0.45), -0.9, 0.42],
	]:
		var deb: Node3D = _instantiate_full_glb(GLB_DEBRIS)
		if deb != null:
			var dd: Array = dspec as Array
			var sc: float = float(dd[2])
			var dwrap: Node3D = _wrap_grounded_origin(deb, Vector3(sc, sc, sc))
			dwrap.position = dd[0] as Vector3
			dwrap.rotation.y = float(dd[1])
			root.add_child(dwrap)

	# 3. Build the 3 Industrial Punch-In Clock Machines
	var clock_nodes: Array = []
	for raw_c in (layout["clocks"] as Array):
		var cn: Dictionary = _build_punch_clock(raw_c as Dictionary, dark_metal_mat, rust_mat, cjk_font)
		root.add_child(cn["root"] as Node3D)
		clock_nodes.append(cn)

	# 4. Build the 5 Industrial Workstation Props
	for raw_s in (layout["stations"] as Array):
		var sn: Node3D = _build_workstation_prop(raw_s as Dictionary, dark_metal_mat, rust_mat, wood_mat)
		root.add_child(sn)

	# 5. Overhead Focused Factory Spotlights (Dark Perimeter Vignette + Real Shadows + Overtime Dimming)
	var lamp_sway := Node3D.new()
	lamp_sway.name = "OverheadFactoryLamp"
	lamp_sway.position = Vector3(0.0, 10.6 if hx < 8.0 else 12.2, -0.25)
	root.add_child(lamp_sway)

	var worklamp_packed = load_optional(GLB_WORKLAMP)
	if worklamp_packed is PackedScene:
		var linst := (worklamp_packed as PackedScene).instantiate() as Node3D
		if linst != null:
			linst.scale = Vector3(1.20, 1.20, 1.20)
			_disable_shadows_recursive(linst)
			lamp_sway.add_child(linst)

	var main_spot := SpotLight3D.new()
	main_spot.name = "WorkshopMainSpotlight"
	main_spot.position = Vector3(0.0, -0.25, 0.0)
	main_spot.light_color = Color(0.95, 0.93, 0.86)
	main_spot.light_energy = 46.0 if hx < 8.0 else 62.0
	main_spot.spot_range = 32.0 if hx < 8.0 else 38.0
	main_spot.spot_angle = 58.0 if hx < 8.0 else 62.0
	main_spot.spot_angle_attenuation = 1.15
	main_spot.spot_attenuation = 0.78
	main_spot.rotation.x = -PI * 0.5
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.04
	main_spot.shadow_blur = 1.4
	lamp_sway.add_child(main_spot)

	var fill_key := DirectionalLight3D.new()
	fill_key.name = "IndustrialRimKey"
	fill_key.light_color = Color(0.66, 0.76, 0.92)
	fill_key.light_energy = 0.56
	fill_key.rotation_degrees = Vector3(-56.0, 28.0, 0.0)
	fill_key.shadow_enabled = false
	root.add_child(fill_key)

	return {
		"root": root,
		"clocks": clock_nodes,
		"lamp_sway": lamp_sway,
		"main_spot": main_spot,
		"main_spot_base_energy": main_spot.light_energy,
		"fill_key": fill_key,
		"wall_lamp_mat": wall_lamp_mat,
		"fans": fan_nodes,
	}


static func build_player_cosmetics(slot_index: int, customization: Array, park_parent: Node3D) -> Dictionary:
	## Pre-instantiates each human player's real hat & glasses ONCE at match start.
	## Reparented onto whichever actor reveals that player (KO / wrong-punch alarm / end reveal) -> ZERO runtime allocs!
	ensure_game_pck_mounted()
	var hat_node: Node3D = null
	var glasses_node: Node3D = null
	var has_custom: bool = not customization.is_empty()

	var hat_cfg = null
	if has_custom:
		var hat_name: String = str(customization[0]).strip_edges().to_lower()
		if HAT_COSMETIC_BY_NAME.has(hat_name):
			hat_cfg = HAT_COSMETICS[int(HAT_COSMETIC_BY_NAME[hat_name])]
	else:
		hat_cfg = HAT_COSMETICS[absi(slot_index) % HAT_COSMETICS.size()]
	if hat_cfg is Dictionary:
		var hat_packed = load_optional(str((hat_cfg as Dictionary)["path"]))
		if hat_packed is PackedScene:
			hat_node = (hat_packed as PackedScene).instantiate() as Node3D
			if hat_node != null:
				hat_node.name = "PlayerHat_%d" % slot_index
				hat_node.transform = (hat_cfg as Dictionary)["tf"] as Transform3D
				hat_node.visible = false
				if park_parent != null:
					park_parent.add_child(hat_node)

	var gl_cfg = null
	if has_custom and customization.size() >= 2:
		var gl_name: String = str(customization[1]).strip_edges().to_lower()
		if GLASSES_COSMETIC_BY_NAME.has(gl_name):
			gl_cfg = GLASSES_COSMETICS[int(GLASSES_COSMETIC_BY_NAME[gl_name])]
	elif GLASSES_COSMETICS.has(absi(slot_index) % 8):
		gl_cfg = GLASSES_COSMETICS[absi(slot_index) % 8]
	if gl_cfg is Dictionary:
		var gl_packed = load_optional(str((gl_cfg as Dictionary)["path"]))
		if gl_packed is PackedScene:
			glasses_node = (gl_packed as PackedScene).instantiate() as Node3D
			if glasses_node != null:
				glasses_node.name = "PlayerGlasses_%d" % slot_index
				glasses_node.transform = (gl_cfg as Dictionary)["tf"] as Transform3D
				glasses_node.visible = false
				if park_parent != null:
					park_parent.add_child(glasses_node)

	return {
		"hat_node": hat_node,
		"glasses_node": glasses_node,
	}


static func _setup_official_worker_rig(rig: Node3D, actor_id: int, disguise_gray: Color) -> Dictionary:
	var suit_mat: StandardMaterial3D = null
	var eye_mat: StandardMaterial3D = null
	var eye_open_tex: Texture2D = null
	var eye_closed_tex: Texture2D = null
	var hat_attach: BoneAttachment3D = null
	var head_attach: BoneAttachment3D = null

	var sk := rig.get_node_or_null("Armature/Skeleton3D") as Skeleton3D
	if sk != null:
		var char_mesh := sk.get_node_or_null("character mesh") as MeshInstance3D
		if char_mesh != null:
			suit_mat = StandardMaterial3D.new()
			suit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var suit_tex = load_optional(TEX_WHITE_SUIT)
			if suit_tex is Texture2D:
				suit_mat.albedo_texture = suit_tex as Texture2D
				suit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			suit_mat.albedo_color = disguise_gray
			suit_mat.metallic = 0.05
			suit_mat.roughness = 0.82
			char_mesh.set_surface_override_material(0, suit_mat)

			var hands_tex = load_optional(TEX_HANDS_BOOTS)
			if hands_tex is Texture2D:
				var hands_mat := StandardMaterial3D.new()
				hands_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				hands_mat.albedo_texture = hands_tex as Texture2D
				hands_mat.roughness = 0.80
				hands_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				char_mesh.set_surface_override_material(1, hands_mat)

			var raw_open = load_optional(TEX_EYE_OPEN)
			var raw_closed = load_optional(TEX_EYE_CLOSED)
			if raw_open is Texture2D:
				eye_open_tex = raw_open as Texture2D
			if raw_closed is Texture2D:
				eye_closed_tex = raw_closed as Texture2D
			if eye_open_tex != null:
				eye_mat = StandardMaterial3D.new()
				eye_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				eye_mat.albedo_texture = eye_open_tex
				eye_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				char_mesh.set_surface_override_material(2, eye_mat)

		var hat_idx: int = sk.find_bone("hat")
		if hat_idx >= 0:
			hat_attach = BoneAttachment3D.new()
			hat_attach.name = "HatBoneAttach"
			hat_attach.bone_name = "hat"
			hat_attach.bone_idx = hat_idx
			sk.add_child(hat_attach)
		var head_idx: int = sk.find_bone("head")
		if head_idx >= 0:
			head_attach = BoneAttachment3D.new()
			head_attach.name = "HeadBoneAttach"
			head_attach.bone_name = "head"
			head_attach.bone_idx = head_idx
			sk.add_child(head_attach)

	var ap := rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap != null:
		var lib := AnimationLibrary.new()
		var anim_idle = load_optional(ANIM_IDLE)
		if anim_idle is Animation:
			var dup_i: Animation = (anim_idle as Animation).duplicate()
			dup_i.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"idle", dup_i)

		var anim_run: Animation = null
		for raw_name in ap.get_animation_list():
			var aname: String = str(raw_name).to_lower()
			if aname == "running" or aname.ends_with("/running") or aname.contains("run"):
				var cand := ap.get_animation(raw_name)
				if cand is Animation:
					anim_run = cand
					break
		if anim_run == null:
			var fb_run = load_optional(ANIM_RUN_FALLBACK)
			if fb_run is Animation:
				anim_run = fb_run as Animation
		if anim_run != null:
			var dup_r: Animation = anim_run.duplicate()
			dup_r.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"walk", dup_r)

		var anim_shove = load_optional(ANIM_SHOVED)
		if anim_shove is Animation:
			var dup_s: Animation = (anim_shove as Animation).duplicate()
			dup_s.loop_mode = Animation.LOOP_NONE
			lib.add_animation(&"punch", dup_s)

		var anim_death = load_optional(ANIM_DEATH)
		if anim_death is Animation:
			var dup_d: Animation = (anim_death as Animation).duplicate()
			dup_d.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"death", dup_d)

		var anim_fall = load_optional(ANIM_FALLING)
		if anim_fall is Animation:
			var dup_f: Animation = (anim_fall as Animation).duplicate()
			dup_f.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"falling", dup_f)

		if not lib.get_animation_list().is_empty():
			ap.add_animation_library(&"fi_anim", lib)
			if ap.has_animation(&"fi_anim/idle"):
				ap.play(&"fi_anim/idle")
				ap.advance(fmod(float(absi(actor_id)) * 0.57 + 0.13, 2.2))

	return {
		"suit_mat": suit_mat,
		"anim_player": ap,
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open_tex,
		"eye_closed_tex": eye_closed_tex,
		"hat_attach": hat_attach,
		"head_attach": head_attach,
	}


static func build_actor_rig(parent: Node3D, actor_id: int, world_pos: Vector3, disguise_gray: Color) -> Dictionary:
	## Builds ONE identical cold-gray faceless factory worker rig (used equally for humans & NPCs!).
	ensure_game_pck_mounted()
	var cjk_font: Font = load_cjk_terminal_font()

	var root := Node3D.new()
	root.name = "WorkshopActor_%d" % actor_id
	root.position = world_pos
	if parent != null:
		parent.add_child(root)

	# Grounded drop shadow
	var shadow := MeshInstance3D.new()
	shadow.name = "DropShadow"
	shadow.mesh = _cyl_mesh(0.32, 0.32, 0.015, 14)
	shadow.position = Vector3(0.0, 0.010, 0.0)
	shadow.material_override = _make_mat(Color(0.02, 0.02, 0.03, 0.72), 0.0, 0.95, Color.BLACK, 0.0, true, true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

	# Strictly LOCAL-ONLY self ring + forward punch-aim chevron (ALWAYS visible ONLY on local client while alive!)
	var local_ring_mat := _make_mat(Color(0.26, 0.98, 0.50, 0.86), 0.0, 0.3, Color(0.26, 1.0, 0.52), 2.1, true, true)
	var local_foot_ring := Node3D.new()
	local_foot_ring.name = "LocalFootRing"
	local_foot_ring.visible = false
	root.add_child(local_foot_ring)

	var ring_torus := MeshInstance3D.new()
	ring_torus.mesh = _torus_mesh(0.40, 0.48, 22)
	ring_torus.scale = Vector3(1.0, 0.14, 1.0)
	ring_torus.position = Vector3(0.0, 0.022, 0.0)
	ring_torus.material_override = local_ring_mat
	ring_torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	local_foot_ring.add_child(ring_torus)

	var aim_arrow := MeshInstance3D.new()
	var aim_cone := CylinderMesh.new()
	aim_cone.top_radius = 0.0
	aim_cone.bottom_radius = 0.15
	aim_cone.height = 0.28
	aim_cone.radial_segments = 3
	aim_arrow.mesh = aim_cone
	aim_arrow.rotation.x = PI * 0.5
	aim_arrow.position = Vector3(0.0, 0.028, 0.64)
	aim_arrow.material_override = local_ring_mat
	aim_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	local_foot_ring.add_child(aim_arrow)

	# Local-only subtle 100-deg / 1.65m punch hitbox fan preview (brightens when ANY worker is in strike range!)
	var fan_mat := _make_mat(Color(0.28, 1.0, 0.54, 0.13), 0.0, 0.3, Color(0.28, 1.0, 0.54), 1.4, true, true)
	fan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fan_mesh := ArrayMesh.new()
	var fan_verts := PackedVector3Array()
	var fan_segs: int = 10
	var fan_r: float = 1.62
	var half_a: float = deg_to_rad(50.0)
	for fi in range(fan_segs):
		var a0: float = lerpf(-half_a, half_a, float(fi) / float(fan_segs))
		var a1: float = lerpf(-half_a, half_a, float(fi + 1) / float(fan_segs))
		fan_verts.append(Vector3(0.0, 0.018, 0.0))
		fan_verts.append(Vector3(sin(a0) * fan_r, 0.018, cos(a0) * fan_r))
		fan_verts.append(Vector3(sin(a1) * fan_r, 0.018, cos(a1) * fan_r))
	var fan_arrays: Array = []
	fan_arrays.resize(Mesh.ARRAY_MAX)
	fan_arrays[Mesh.ARRAY_VERTEX] = fan_verts
	fan_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fan_arrays)
	var punch_fan := MeshInstance3D.new()
	punch_fan.name = "LocalPunchFan"
	punch_fan.mesh = fan_mesh
	punch_fan.material_override = fan_mat
	punch_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	local_foot_ring.add_child(punch_fan)

	# Strictly LOCAL-ONLY emerald overhead self-pip (so you NEVER lose yourself even behind props or in 26-clone crowds!)
	var self_tri_mat := _make_mat(Color(0.28, 1.0, 0.54, 0.96), 0.0, 0.2, Color(0.28, 1.0, 0.54), 2.8, true, true)
	self_tri_mat.no_depth_test = true
	var local_self_tri := MeshInstance3D.new()
	local_self_tri.name = "LocalSelfTri"
	var self_tri_mesh := CylinderMesh.new()
	self_tri_mesh.top_radius = 0.14
	self_tri_mesh.bottom_radius = 0.0
	self_tri_mesh.height = 0.22
	self_tri_mesh.radial_segments = 4
	local_self_tri.mesh = self_tri_mesh
	local_self_tri.position = Vector3(0.0, 1.72, 0.0)
	local_self_tri.material_override = self_tri_mat
	local_self_tri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	local_self_tri.visible = false
	root.add_child(local_self_tri)

	# Local-only unmistakable golden clock-in outer progress ring + overhead countdown text!
	var clock_ring_mat := _make_mat(Color(1.0, 0.86, 0.20, 0.92), 0.0, 0.25, Color(1.0, 0.84, 0.18), 2.8, true, true)
	var local_clock_ring := MeshInstance3D.new()
	local_clock_ring.name = "LocalClockRing"
	local_clock_ring.mesh = _torus_mesh(0.56, 0.68, 24)
	local_clock_ring.scale = Vector3(1.0, 0.14, 1.0)
	local_clock_ring.position = Vector3(0.0, 0.032, 0.0)
	local_clock_ring.material_override = clock_ring_mat
	local_clock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	local_clock_ring.visible = false
	root.add_child(local_clock_ring)

	var local_clock_lbl := Label3D.new()
	local_clock_lbl.name = "LocalClockProgressLabel"
	local_clock_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	local_clock_lbl.no_depth_test = true
	local_clock_lbl.fixed_size = true
	local_clock_lbl.font_size = 18
	local_clock_lbl.pixel_size = 0.00108
	local_clock_lbl.modulate = Color(1.0, 0.92, 0.34)
	local_clock_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	local_clock_lbl.outline_size = 8
	if cjk_font != null:
		local_clock_lbl.font = cjk_font
	local_clock_lbl.text = ""
	local_clock_lbl.position = Vector3(0.0, 2.08, 0.0)
	local_clock_lbl.visible = false
	root.add_child(local_clock_lbl)

	var avatar := Node3D.new()
	avatar.name = "Avatar"
	root.add_child(avatar)

	var suit_mat: StandardMaterial3D = null
	var ap: AnimationPlayer = null
	var eye_mat: StandardMaterial3D = null
	var eye_open: Texture2D = null
	var eye_closed: Texture2D = null
	var hat_attach: Node3D = null
	var head_attach: Node3D = null

	var official_packed = load_optional(GLB_PLAYER)
	if official_packed is PackedScene:
		var inst := (official_packed as PackedScene).instantiate() as Node3D
		inst.name = "OfficialWorkerRig"
		inst.rotation_degrees.y = 180.0
		inst.scale = Vector3(0.32, 0.32, 0.32)
		avatar.add_child(inst)
		var res: Dictionary = _setup_official_worker_rig(inst, actor_id, disguise_gray)
		suit_mat = res.get("suit_mat", null) as StandardMaterial3D
		ap = res.get("anim_player", null) as AnimationPlayer
		eye_mat = res.get("eye_mat", null) as StandardMaterial3D
		eye_open = res.get("eye_open_tex", null) as Texture2D
		eye_closed = res.get("eye_closed_tex", null) as Texture2D
		hat_attach = res.get("hat_attach", null) as Node3D
		head_attach = res.get("head_attach", null) as Node3D
	else:
		suit_mat = _make_mat(disguise_gray, 0.08, 0.80)
		var head_mat := _make_mat(Color(0.86, 0.86, 0.88), 0.05, 0.78)
		var body_mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.22
		cap.height = 0.80
		body_mi.mesh = cap
		body_mi.position = Vector3(0.0, 0.45, 0.0)
		body_mi.material_override = suit_mat
		avatar.add_child(body_mi)
		var head_mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.19
		sph.height = 0.38
		head_mi.mesh = sph
		head_mi.position = Vector3(0.0, 1.00, 0.0)
		head_mi.material_override = head_mat
		avatar.add_child(head_mi)
		hat_attach = Node3D.new()
		hat_attach.position = Vector3(0.0, 1.18, 0.0)
		avatar.add_child(hat_attach)
		head_attach = Node3D.new()
		head_attach.position = Vector3(0.0, 1.02, 0.0)
		avatar.add_child(head_attach)

	# Local-only anti-lost Shift/Tab chest pinpoint glow (invisible to all other players!)
	var ping_mat := _make_mat(Color(0.36, 0.96, 1.0, 0.96), 0.0, 0.2, Color(0.36, 0.96, 1.0), 3.6, true, true)
	ping_mat.no_depth_test = true
	var ping_dot := MeshInstance3D.new()
	ping_dot.name = "LocalChestPingDot"
	var p_sph := SphereMesh.new()
	p_sph.radius = 0.14
	p_sph.height = 0.28
	ping_dot.mesh = p_sph
	ping_dot.position = Vector3(0.0, 1.04, 0.0)
	ping_dot.material_override = ping_mat
	ping_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ping_dot.visible = false
	avatar.add_child(ping_dot)

	# Forward punch-glove flash (brief comedic glove extension during 0.30s punch lunge!)
	var glove_mat := _make_mat(Color(0.95, 0.32, 0.24), 0.10, 0.65, Color(0.95, 0.28, 0.18), 0.55)
	var punch_glove := MeshInstance3D.new()
	punch_glove.name = "PunchGlove"
	var g_sph := SphereMesh.new()
	g_sph.radius = 0.17
	g_sph.height = 0.34
	punch_glove.mesh = g_sph
	punch_glove.position = Vector3(0.18, 0.88, 0.68)
	punch_glove.material_override = glove_mat
	punch_glove.visible = false
	avatar.add_child(punch_glove)

	# Rotating Head Red Alarm Siren Beacon (shown ONLY for 3.0s when actor punched an innocent NPC dummy!)
	var siren_root := Node3D.new()
	siren_root.name = "WrongPunchAlarmSiren"
	siren_root.position = Vector3(0.0, 1.66, 0.0)
	siren_root.visible = false
	root.add_child(siren_root)

	var siren_collar := MeshInstance3D.new()
	siren_collar.mesh = _cyl_mesh(0.16, 0.18, 0.08, 12)
	siren_collar.material_override = _make_mat(Color(0.16, 0.18, 0.20), 0.5, 0.5)
	siren_root.add_child(siren_collar)

	var siren_dome_mat := _make_mat(Color(1.0, 0.14, 0.12), 0.05, 0.20, Color(1.0, 0.12, 0.10), 3.6)
	var siren_dome := MeshInstance3D.new()
	siren_dome.mesh = _cyl_mesh(0.12, 0.14, 0.24, 12)
	siren_dome.position = Vector3(0.0, 0.14, 0.0)
	siren_dome.material_override = siren_dome_mat
	siren_root.add_child(siren_dome)

	var siren_spin := Node3D.new()
	siren_spin.name = "SirenBeamSpin"
	siren_spin.position = Vector3(0.0, 0.16, 0.0)
	siren_root.add_child(siren_spin)

	var siren_beam_mat := _make_mat(Color(1.0, 0.14, 0.10, 0.38), 0.0, 0.2, Color(1.0, 0.14, 0.10), 2.8, true, true)
	siren_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for sdir in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.025
		bc.bottom_radius = 0.22
		bc.height = 0.84
		bc.radial_segments = 10
		beam.mesh = bc
		beam.rotation.z = PI * 0.5 * float(sdir)
		beam.position = Vector3(float(sdir) * 0.46, 0.0, 0.0)
		beam.material_override = siren_beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		siren_spin.add_child(beam)

	# Local-only Teammate Secret Overhead Triangle (shown ONLY on local client for living teammates!)
	var tm_tri_mat := _make_mat(Color(0.32, 0.78, 1.0, 0.96), 0.0, 0.2, Color(0.32, 0.78, 1.0), 2.6, true, true)
	tm_tri_mat.no_depth_test = true
	var tm_tri := MeshInstance3D.new()
	tm_tri.name = "TeammateSecretTri"
	var tri_mesh := CylinderMesh.new()
	tri_mesh.top_radius = 0.13
	tri_mesh.bottom_radius = 0.0
	tri_mesh.height = 0.20
	tri_mesh.radial_segments = 3
	tm_tri.mesh = tri_mesh
	tm_tri.position = Vector3(0.0, 1.72, 0.0)
	tm_tri.material_override = tm_tri_mat
	tm_tri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tm_tri.visible = false
	root.add_child(tm_tri)

	# Overhead Revealed Nameplate (STRICTLY HIDDEN while disguised; shown ONLY when exposed / KO / PH_ENDED!)
	var name_lbl := Label3D.new()
	name_lbl.name = "RevealedNameLabel"
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.no_depth_test = true
	name_lbl.fixed_size = true
	name_lbl.font_size = 19
	name_lbl.pixel_size = 0.00105
	name_lbl.modulate = Color(1.0, 0.90, 0.38)
	name_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	name_lbl.outline_size = 8
	if cjk_font != null:
		name_lbl.font = cjk_font
	name_lbl.text = ""
	name_lbl.position = Vector3(0.0, 1.98, 0.0)
	name_lbl.visible = false
	root.add_child(name_lbl)

	return {
		"actor_id": actor_id,
		"root": root,
		"avatar": avatar,
		"shadow": shadow,
		"suit_mat": suit_mat,
		"anim_player": ap,
		"cur_anim": "idle",
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open,
		"eye_closed_tex": eye_closed,
		"blink_timer": 1.1 + fmod(float(absi(actor_id)) * 0.73, 2.4),
		"hat_attach": hat_attach,
		"head_attach": head_attach,
		"attached_cosmetic_nid": 0,
		"local_foot_ring": local_foot_ring,
		"punch_fan": punch_fan,
		"fan_mat": fan_mat,
		"local_self_tri": local_self_tri,
		"local_clock_ring": local_clock_ring,
		"clock_ring_mat": clock_ring_mat,
		"local_clock_lbl": local_clock_lbl,
		"ping_dot": ping_dot,
		"punch_glove": punch_glove,
		"siren_root": siren_root,
		"siren_spin": siren_spin,
		"siren_dome_mat": siren_dome_mat,
		"tm_tri": tm_tri,
		"tm_tri_mat": tm_tri_mat,
		"name_label": name_lbl,
	}
