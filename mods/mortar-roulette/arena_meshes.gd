extends RefCounted

## Underground Heavy-Industrial Mortar Test Pit, Collapsible Weathered Steel Grid Tiles
## Over Molten Furnace Craters, Glowing Gold Bullion Pallets, Official GLB Industrial Props
## & Perimeter Mortar Batteries, Official Standing Worker Rigs + Cosmetics, and 256x256 CRT Icon
## for Mortar Roulette (迫擊砲點名).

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
const TEX_DECAL_STAIN := "res://textures/decal stain masked1.png"
const TEX_DECAL_SCORCH := "res://textures/decals/explosion_mark.png"
const TEX_SCORCH_PARTICLE := "res://textures/particles/scorch_01.png"
const TEX_SMOKE_PARTICLE := "res://textures/particles/smoke/smoke_07.png"

const GLB_PLAYER := "res://minigames/exploding_collar_race/models/main character2/main character2.glb"
const GLB_WALL_LAMP := "res://models/elevator light2/elevator light2.glb"
const GLB_FAN := "res://minigames/smoke_break/models/smoke break fan1/smoke break fan1.glb"
const GLB_DEBRIS := "res://minigames/junk_platform/models/junk platform debris1/junk platform debris1.glb"
const GLB_MG_PROPS := "res://minigames/manufacture_gun/models/manufacture gun artwork pass2/manufacture gun artwork pass2.glb"
const GLB_CHISEL_ART := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2.glb"
const GLB_WORKLAMP := "res://minigames/manufacture_gun/models/manufacture gun workstation lamp1/manufacture gun workstation lamp1.glb"

const TEX_EYE_OPEN := "res://minigames/exploding_collar_race/models/main character2/main character2_main character eye open.png"
const TEX_EYE_CLOSED := "res://minigames/exploding_collar_race/models/main character2/main character2_eye closed.png"
const TEX_HANDS_BOOTS := "res://minigames/exploding_collar_race/models/main character2/main character2_main character hands boots.png"

const ANIM_IDLE := "res://animations/standing_idle_dynamic.res"
const ANIM_RUN_FALLBACK := "res://minigames/knife_at_the_office/animations/infected_running.res"
const ANIM_FALLING := "res://minigames/disco_dodge/animations/falling.res"

const TEX_CRATE_WOOD := "res://minigames/smoke_break/models/smoke break near final3/smoke break near final3_crate3.png"
const TEX_WHITE_SUIT := "res://models/intermission intro2/intermission intro2_main character2_main character white.png"
const GLB_DINNER_SCENE := "res://minigames/green_pea/models/pea dinner scene4/pea dinner scene4.glb"

const SUIT_TEXTURES := [
	"res://modules/character_customization/character_customization_textures/main character painted red.png",
	"res://modules/character_customization/character_customization_textures/main character painted blue.png",
	"res://modules/character_customization/character_customization_textures/main character painted green.png",
	"res://modules/character_customization/character_customization_textures/main character painted yellow.png",
]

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
	metallic: float = 0.22,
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


static func _add_decal(
	parent: Node3D,
	tex: Texture2D,
	pos: Vector3,
	size: Vector3,
	modulate: Color,
	rot_y: float = 0.0
) -> void:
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


static func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int = 18) -> CylinderMesh:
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


static func build_mortar_roulette_icon() -> Texture2D:
	## 256x256 monochrome (#000 / #e5e5e5) CRT silhouette: angled mortar tube, dropping bomb & target grid.
	var image := Image.new()
	image.load_svg_from_string("""
	<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
	  <rect width="256" height="256" fill="#000"/>
	  <g fill="#e5e5e5">
	    <!-- Perspective 3x3 steel pit grid at bottom -->
	    <polygon points="34,178 222,178 242,232 14,232" fill="none" stroke="#e5e5e5" stroke-width="10" stroke-linejoin="round"/>
	    <line x1="25" y1="204" x2="231" y2="204" stroke="#e5e5e5" stroke-width="7"/>
	    <line x1="94" y1="178" x2="84" y2="232" stroke="#e5e5e5" stroke-width="7"/>
	    <line x1="162" y1="178" x2="172" y2="232" stroke="#e5e5e5" stroke-width="7"/>
	    <!-- Crosshair bullseye on center tile -->
	    <ellipse cx="128" cy="204" rx="28" ry="11" fill="none" stroke="#e5e5e5" stroke-width="7"/>
	    <!-- Dropping mortar bomb centered above bullseye -->
	    <g stroke="#000" stroke-width="8" stroke-linejoin="round">
	      <path d="M128 158 C108 134 108 98 118 76 L138 76 C148 98 148 134 128 158 Z"/>
	      <polygon points="116,74 102,42 122,52 128,34 134,52 154,42 140,74"/>
	    </g>
	    <rect x="112" y="106" width="32" height="10" fill="#000"/>
	    <!-- Blast burst ticks around impact point -->
	    <path d="M58 136 L78 148 L72 156 L50 144 Z M198 136 L206 144 L184 156 L178 148 Z M78 96 L94 110 L86 116 L70 102 Z M178 96 L186 102 L170 116 L162 110 Z"/>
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


static func _build_gold_pallet(
	tile_size: float,
	bullion_body_mat: StandardMaterial3D,
	bullion_cap_mat: StandardMaterial3D,
	glow_ring_mat: StandardMaterial3D,
	cjk_font: Font
) -> Dictionary:
	var root := Node3D.new()
	root.name = "GoldPallet"
	root.visible = false

	# Glowing golden floor trim frame around the pallet
	var halo := MeshInstance3D.new()
	halo.name = "GoldHalo"
	halo.mesh = _torus_mesh(tile_size * 0.34, tile_size * 0.42, 24)
	halo.scale = Vector3(1.0, 0.14, 1.0)
	halo.position = Vector3(0.0, 0.028, 0.0)
	halo.material_override = glow_ring_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)

	# Origin-centered weathered industrial wooden/iron pallet base (zero off-origin GLB drift!)
	var wood_mat := _make_mat(Color(0.58, 0.44, 0.30), 0.08, 0.88, Color.BLACK, 0.0, false, false, TEX_CRATE_WOOD, Vector3(1.0, 1.0, 1.0))
	var iron_straps := _make_mat(Color(0.30, 0.32, 0.35), 0.56, 0.62, Color.BLACK, 0.0, false, false, TEX_DARK_METAL)
	for slat_z in [-0.26, 0.0, 0.26]:
		var slat := MeshInstance3D.new()
		slat.mesh = _box_mesh(Vector3(0.84, 0.045, 0.19))
		slat.position = Vector3(0.0, 0.062, float(slat_z))
		slat.material_override = wood_mat
		root.add_child(slat)
	for runner_x in [-0.32, 0.0, 0.32]:
		var runner := MeshInstance3D.new()
		runner.mesh = _box_mesh(Vector3(0.10, 0.045, 0.74))
		runner.position = Vector3(float(runner_x), 0.024, 0.0)
		runner.material_override = iron_straps
		root.add_child(runner)

	# Stacked brushed-metal beveled bullion bars (reusing bonus-standoff craft)
	var stack := Node3D.new()
	stack.name = "GoldStack"
	stack.position = Vector3(0.0, 0.11, 0.0)
	root.add_child(stack)

	var bar_offsets: Array = [
		Vector3(-0.18, 0.025, 0.10),
		Vector3(0.06, 0.025, 0.11),
		Vector3(-0.08, 0.025, -0.10),
		Vector3(0.16, 0.025, -0.09),
		Vector3(-0.06, 0.095, 0.01),
		Vector3(0.12, 0.095, -0.01),
		Vector3(0.02, 0.165, 0.00),
	]
	for bi in range(bar_offsets.size()):
		var ingot := Node3D.new()
		ingot.position = bar_offsets[bi] as Vector3
		ingot.rotation.y = (float(bi % 3) - 1.0) * 0.18
		var bar_base := MeshInstance3D.new()
		bar_base.mesh = _box_mesh(Vector3(0.24, 0.042, 0.12))
		bar_base.material_override = bullion_body_mat
		ingot.add_child(bar_base)
		var bar_top := MeshInstance3D.new()
		bar_top.mesh = _box_mesh(Vector3(0.17, 0.026, 0.084))
		bar_top.position = Vector3(0.0, 0.032, 0.0)
		bar_top.material_override = bullion_cap_mat
		ingot.add_child(bar_top)
		stack.add_child(ingot)

	var price_lbl := Label3D.new()
	price_lbl.name = "GoldValueLabel"
	price_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	price_lbl.no_depth_test = true
	price_lbl.fixed_size = true
	price_lbl.font_size = 20
	price_lbl.pixel_size = 0.00125
	price_lbl.modulate = Color(1.0, 0.90, 0.34)
	price_lbl.outline_modulate = Color(0.04, 0.02, 0.0)
	price_lbl.outline_size = 8
	if cjk_font != null:
		price_lbl.font = cjk_font
	price_lbl.text = "+$40"
	price_lbl.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(price_lbl)

	return {
		"root": root,
		"stack": stack,
		"halo": halo,
		"label": price_lbl,
	}


static func _build_mortar_battery(
	dark_mat: StandardMaterial3D,
	rust_mat: StandardMaterial3D,
	pipe_mat: StandardMaterial3D,
	hazard_mat: StandardMaterial3D
) -> Node3D:
	var mroot := Node3D.new()
	mroot.name = "PerimeterMortar"

	var base := MeshInstance3D.new()
	base.mesh = _cyl_mesh(0.58, 0.68, 0.16, 12)
	base.position = Vector3(0.0, 0.08, 0.0)
	base.material_override = rust_mat
	mroot.add_child(base)

	var recoil_pivot := Node3D.new()
	recoil_pivot.name = "RecoilPivot"
	recoil_pivot.position = Vector3(0.0, 0.18, 0.0)
	recoil_pivot.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	mroot.add_child(recoil_pivot)

	var barrel := MeshInstance3D.new()
	barrel.mesh = _cyl_mesh(0.22, 0.27, 1.38, 14)
	barrel.position = Vector3(0.0, 0.66, 0.0)
	barrel.material_override = dark_mat
	recoil_pivot.add_child(barrel)

	var collar := MeshInstance3D.new()
	collar.mesh = _cyl_mesh(0.28, 0.28, 0.16, 14)
	collar.position = Vector3(0.0, 1.18, 0.0)
	collar.material_override = hazard_mat
	recoil_pivot.add_child(collar)

	var bore := MeshInstance3D.new()
	bore.mesh = _cyl_mesh(0.16, 0.16, 0.06, 12)
	bore.position = Vector3(0.0, 1.35, 0.0)
	bore.material_override = _make_mat(Color(0.04, 0.04, 0.04), 0.1, 0.95)
	recoil_pivot.add_child(bore)

	for sx in [-0.26, 0.26]:
		var strut := MeshInstance3D.new()
		strut.mesh = _cyl_mesh(0.045, 0.055, 0.92, 8)
		strut.position = Vector3(float(sx), 0.44, 0.28)
		strut.rotation_degrees = Vector3(24.0, 0.0, -float(sx) * 32.0)
		strut.material_override = pipe_mat
		mroot.add_child(strut)

	return mroot


static func build_stage(parent: Node3D, cfg_script, grid_size: int) -> Dictionary:
	preload_stage_assets()
	var ts: float = float(cfg_script.tile_size_for_grid(grid_size))
	var board_span: float = float(grid_size) * ts
	var half_span: float = board_span * 0.5
	var cjk_font: Font = load_cjk_terminal_font()

	var root := Node3D.new()
	root.name = "MortarRoulettePitStage"
	if parent != null:
		parent.add_child(root)

	# Gritty weathered Machine Party industrial materials (nearest-filtered textures + normal maps)
	var floor_tex: String = TEX_FLOOR_CONCRETE if ResourceLoader.exists(TEX_FLOOR_CONCRETE) else TEX_FLOOR_TILES
	var apron_mat := _make_mat(Color(0.54, 0.52, 0.50), 0.14, 0.90, Color.BLACK, 0.0, false, false, floor_tex, Vector3(0.28, 0.28, 0.28), TEX_PLASTER_NORMAL, true, 0.72)
	var brick_wall_mat := _make_mat(Color(0.56, 0.52, 0.50), 0.06, 0.92, Color.BLACK, 0.0, false, false, TEX_BRICK_WALL, Vector3(0.24, 0.24, 0.24), TEX_PLASTER_NORMAL, true, 0.85)
	var tile_mat_a := _make_mat(Color(0.68, 0.70, 0.72), 0.44, 0.66, Color.BLACK, 0.0, false, false, TEX_THREADPLATE, Vector3(0.70, 0.70, 0.70), TEX_PLASTER_NORMAL, true, 0.48)
	var tile_mat_b := _make_mat(Color(0.54, 0.56, 0.58), 0.46, 0.70, Color.BLACK, 0.0, false, false, TEX_METAL_PLATE, Vector3(0.65, 0.65, 0.65), TEX_PLASTER_NORMAL, true, 0.50)
	var rust_mat := _make_mat(Color(0.60, 0.46, 0.38), 0.38, 0.82, Color.BLACK, 0.0, false, false, TEX_HEAVY_RUST, Vector3(0.45, 0.45, 0.45), TEX_PLASTER_NORMAL, true, 0.78)
	var hazard_mat := _make_mat(Color(0.76, 0.52, 0.28), 0.32, 0.76, Color.BLACK, 0.0, false, false, TEX_RUST_PAINTED, Vector3(0.45, 0.45, 0.45), TEX_PLASTER_NORMAL, true, 0.65)
	var dark_metal_mat := _make_mat(Color(0.36, 0.38, 0.42), 0.52, 0.70, Color.BLACK, 0.0, false, false, TEX_DARK_METAL, Vector3(0.45, 0.45, 0.45), "", true)
	var pipe_mat := _make_mat(Color(0.54, 0.50, 0.46), 0.44, 0.66, Color.BLACK, 0.0, false, false, TEX_PIPES, Vector3(1.0, 2.0, 1.0))
	var lava_core_mat := _make_mat(Color(0.95, 0.30, 0.06), 0.05, 0.75, Color(1.0, 0.32, 0.05), 2.35, false, false, TEX_HEAVY_RUST, Vector3(0.65, 0.65, 0.65), "", true)
	var furnace_bed_mat := _make_mat(Color(0.32, 0.12, 0.05), 0.10, 0.90, Color(0.85, 0.24, 0.04), 0.75, false, false, TEX_HEAVY_RUST, Vector3(0.35, 0.35, 0.35), "", true)
	var bullion_body_mat := _make_mat(Color(0.98, 0.78, 0.20), 0.56, 0.24, Color(0.62, 0.42, 0.06), 0.32, false, false, TEX_METAL_PLATE, Vector3(1.0, 1.0, 1.0))
	var bullion_cap_mat := _make_mat(Color(1.0, 0.90, 0.36), 0.64, 0.18, Color(0.74, 0.52, 0.10), 0.38, false, false, TEX_METAL_PLATE, Vector3(1.0, 1.0, 1.0))
	var glow_ring_mat := _make_mat(Color(1.0, 0.82, 0.22, 0.88), 0.0, 0.3, Color(1.0, 0.80, 0.20), 2.2, true, true)
	var wall_lamp_mat := _make_mat(Color(1.0, 0.84, 0.52), 0.1, 0.25, Color(1.0, 0.72, 0.32), 1.35)

	var stain_tex := load_optional(TEX_DECAL_STAIN) as Texture2D
	var scorch_tex := load_optional(TEX_DECAL_SCORCH) as Texture2D

	# 1. Subterranean Molten Furnace Bed below the steel grid
	var furnace_bed := MeshInstance3D.new()
	furnace_bed.name = "SubterraneanFurnaceBed"
	furnace_bed.mesh = _box_mesh(Vector3(board_span + 1.2, 0.24, board_span + 1.2))
	furnace_bed.position = Vector3(0.0, -1.25, 0.0)
	furnace_bed.material_override = furnace_bed_mat
	root.add_child(furnace_bed)

	# Four subterranean pit shaft liners framing the furnace below
	var liner_h: float = 1.25
	var liner_t: float = 0.32
	for lspec in [
		[Vector3(0.0, -0.62, -half_span - liner_t * 0.5), Vector3(board_span + liner_t * 2.0, liner_h, liner_t)],
		[Vector3(0.0, -0.62, half_span + liner_t * 0.5), Vector3(board_span + liner_t * 2.0, liner_h, liner_t)],
		[Vector3(-half_span - liner_t * 0.5, -0.62, 0.0), Vector3(liner_t, liner_h, board_span)],
		[Vector3(half_span + liner_t * 0.5, -0.62, 0.0), Vector3(liner_t, liner_h, board_span)],
	]:
		var liner := MeshInstance3D.new()
		liner.mesh = _box_mesh(lspec[1] as Vector3)
		liner.position = lspec[0] as Vector3
		liner.material_override = dark_metal_mat
		root.add_child(liner)

	# 2. Outer Concrete Test-Pit Apron (4 slabs surrounding the open pit so collapsed craters reveal lava below!)
	var apron_w: float = 8.5
	var total_ext: float = board_span + apron_w * 2.0
	for aspec in [
		[Vector3(0.0, -0.22, -half_span - apron_w * 0.5), Vector3(total_ext, 0.44, apron_w)],
		[Vector3(0.0, -0.22, half_span + apron_w * 0.5), Vector3(total_ext, 0.44, apron_w)],
		[Vector3(-half_span - apron_w * 0.5, -0.22, 0.0), Vector3(apron_w, 0.44, board_span)],
		[Vector3(half_span + apron_w * 0.5, -0.22, 0.0), Vector3(apron_w, 0.44, board_span)],
	]:
		var slab := MeshInstance3D.new()
		slab.mesh = _box_mesh(aspec[1] as Vector3)
		slab.position = aspec[0] as Vector3
		slab.material_override = apron_mat
		root.add_child(slab)

	# Riveted rusted steel pit curb rim around the playable grid
	var curb_t: float = 0.34
	for cspec in [
		[Vector3(0.0, 0.05, -half_span - curb_t * 0.5), Vector3(board_span + curb_t * 2.0, 0.14, curb_t)],
		[Vector3(0.0, 0.05, half_span + curb_t * 0.5), Vector3(board_span + curb_t * 2.0, 0.14, curb_t)],
		[Vector3(-half_span - curb_t * 0.5, 0.05, 0.0), Vector3(curb_t, 0.14, board_span)],
		[Vector3(half_span + curb_t * 0.5, 0.05, 0.0), Vector3(curb_t, 0.14, board_span)],
	]:
		var curb := MeshInstance3D.new()
		curb.mesh = _box_mesh(cspec[1] as Vector3)
		curb.position = cspec[0] as Vector3
		curb.material_override = hazard_mat
		root.add_child(curb)

	# Subtle oil stain & old scorch decals on the concrete pit apron
	if stain_tex != null:
		_add_decal(root, stain_tex, Vector3(-half_span - 1.5, 0.02, -half_span - 1.0), Vector3(2.8, 0.5, 2.6), Color(0.18, 0.16, 0.15, 0.72), 0.5)
		_add_decal(root, stain_tex, Vector3(half_span + 1.6, 0.02, half_span + 0.9), Vector3(2.9, 0.5, 2.5), Color(0.16, 0.15, 0.14, 0.68), 2.1)
	if scorch_tex != null:
		_add_decal(root, scorch_tex, Vector3(half_span + 1.4, 0.02, -half_span - 1.2), Vector3(2.0, 0.5, 2.0), Color(0.20, 0.18, 0.16, 0.55), 1.1)

	# 3. Enclosing Industrial Chamber Walls + Official GLB Lamps, Exhaust Fans, Doors, Barrels, Pallets & Debris
	var wall_z_back: float = -half_span - 2.95
	var wall_x_side: float = half_span + 3.65
	var chamber_w: float = wall_x_side * 2.0 + 2.0
	var chamber_d: float = half_span * 2.0 + 9.0

	var back_wall := MeshInstance3D.new()
	back_wall.name = "BackIndustrialWall"
	back_wall.mesh = _box_mesh(Vector3(chamber_w, 6.8, 0.45))
	back_wall.position = Vector3(0.0, 3.3, wall_z_back)
	back_wall.material_override = brick_wall_mat
	root.add_child(back_wall)

	var left_wall := MeshInstance3D.new()
	left_wall.name = "LeftIndustrialWall"
	left_wall.mesh = _box_mesh(Vector3(0.45, 6.8, chamber_d))
	left_wall.position = Vector3(-wall_x_side, 3.3, 0.8)
	left_wall.material_override = brick_wall_mat
	root.add_child(left_wall)

	var right_wall := MeshInstance3D.new()
	right_wall.name = "RightIndustrialWall"
	right_wall.mesh = _box_mesh(Vector3(0.45, 6.8, chamber_d))
	right_wall.position = Vector3(wall_x_side, 3.3, 0.8)
	right_wall.material_override = brick_wall_mat
	root.add_child(right_wall)

	# Conduit pipes & vertical rust columns along back wall
	for py in [1.15, 3.85]:
		var bpipe := MeshInstance3D.new()
		bpipe.mesh = _cyl_mesh(0.13, 0.13, chamber_w - 0.8, 10)
		bpipe.rotation.z = PI * 0.5
		bpipe.position = Vector3(0.0, float(py), wall_z_back + 0.30)
		bpipe.material_override = pipe_mat
		root.add_child(bpipe)

	for cx in [-half_span - 2.6, 0.0, half_span + 2.6]:
		var pillar := MeshInstance3D.new()
		pillar.mesh = _box_mesh(Vector3(0.56, 6.8, 0.56))
		pillar.position = Vector3(float(cx), 3.3, wall_z_back + 0.18)
		pillar.material_override = rust_mat
		root.add_child(pillar)

	# Official GLB exhaust fans & wall lights along back & side walls
	var fan_nodes: Array = []
	var wall_lamp_packed = load_optional(GLB_WALL_LAMP)
	for fx in [-half_span * 0.58, half_span * 0.58]:
		var shroud := MeshInstance3D.new()
		shroud.mesh = _torus_mesh(0.62, 0.78, 20)
		shroud.rotation.x = PI * 0.5
		shroud.scale = Vector3(1.0, 0.30, 1.0)
		shroud.position = Vector3(float(fx), 2.55, wall_z_back + 0.30)
		shroud.material_override = dark_metal_mat
		root.add_child(shroud)

		var vent_hole := MeshInstance3D.new()
		vent_hole.mesh = _cyl_mesh(0.66, 0.66, 0.05, 16)
		vent_hole.rotation.x = PI * 0.5
		vent_hole.position = Vector3(float(fx), 2.55, wall_z_back + 0.25)
		vent_hole.material_override = _make_mat(Color(0.06, 0.07, 0.08), 0.1, 0.95)
		root.add_child(vent_hole)

		var finst: Node3D = _instantiate_glb_prop(GLB_FAN, "fan_002")
		if finst != null:
			var fmount := Node3D.new()
			fmount.position = Vector3(float(fx), 2.55, wall_z_back + 0.34)
			fmount.scale = Vector3(0.50, 0.50, 0.50)
			root.add_child(fmount)
			# Point fan_002's +Z shaft backwards (-Z) into the brick wall so only centered blades spin inside the shroud
			finst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			fmount.add_child(finst)
			fan_nodes.append(fmount)

		var wfix: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "wall light fixture_001")
		if wfix != null:
			wfix.position = Vector3(float(fx), 3.72, wall_z_back + 0.28)
			wfix.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			wfix.scale = Vector3(0.75, 0.75, 0.75)
			root.add_child(wfix)
			var glow := MeshInstance3D.new()
			glow.mesh = _box_mesh(Vector3(0.48, 0.06, 0.06))
			glow.position = Vector3(float(fx), 3.56, wall_z_back + 0.38)
			glow.material_override = wall_lamp_mat
			root.add_child(glow)
		elif wall_lamp_packed is PackedScene:
			var wl := (wall_lamp_packed as PackedScene).instantiate() as Node3D
			_strip_prop_collisions(wl)
			wl.position = Vector3(float(fx), 3.56, wall_z_back + 0.30)
			wl.scale = Vector3(0.44, 0.44, 0.44)
			root.add_child(wl)

	# Official rusted door, trolley, barrels, stacked pallets & industrial debris around outer apron
	var door_inst: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "door rusted1")
	if door_inst != null:
		door_inst.position = Vector3(-0.92, 0.0, wall_z_back + 0.30)
		door_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		door_inst.scale = Vector3(0.72, 0.72, 0.72)
		root.add_child(door_inst)

	var trolley_inst: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "desk trolley")
	if trolley_inst != null:
		trolley_inst.position = Vector3(-wall_x_side + 1.05, -0.06, -half_span * 0.15)
		trolley_inst.rotation.y = 1.25
		trolley_inst.scale = Vector3(0.56, 0.56, 0.56)
		root.add_child(trolley_inst)

	for bpos in [
		Vector3(-wall_x_side + 1.15, 0.0, half_span * 0.65),
		Vector3(wall_x_side - 1.15, 0.0, -half_span * 0.55),
		Vector3(wall_x_side - 1.35, 0.0, -half_span * 0.20),
	]:
		var brl: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "barrel")
		if brl != null:
			brl.position = bpos as Vector3
			brl.scale = Vector3(0.44, 0.52, 0.44)
			root.add_child(brl)

	var box_bot: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box")
	if box_bot != null:
		box_bot.position = Vector3(-wall_x_side + 1.45, 0.0, half_span * 0.18)
		box_bot.rotation.y = 0.26
		box_bot.scale = Vector3(0.62, 0.62, 0.62)
		root.add_child(box_bot)
	var box_top: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box_010")
	if box_top != null:
		box_top.position = Vector3(-wall_x_side + 1.42, 0.70, half_span * 0.16)
		box_top.rotation.y = -0.30
		box_top.scale = Vector3(0.54, 0.54, 0.54)
		root.add_child(box_top)
	var box_right: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box")
	if box_right != null:
		box_right.position = Vector3(wall_x_side - 1.35, 0.0, half_span * 0.56)
		box_right.rotation.y = -0.24
		box_right.scale = Vector3(0.66, 0.66, 0.66)
		root.add_child(box_right)

	for dspec in [
		[Vector3(-half_span - 1.55, 0.0, half_span + 1.05), 0.45, 0.58],
		[Vector3(half_span + 1.55, 0.0, half_span + 1.15), -0.90, 0.54],
		[Vector3(-half_span * 0.72, 0.0, wall_z_back + 0.95), 1.35, 0.52],
	]:
		var deb: Node3D = _instantiate_full_glb(GLB_DEBRIS)
		if deb != null:
			deb.position = dspec[0] as Vector3
			deb.rotation.y = float(dspec[1])
			var sc: float = float(dspec[2])
			deb.scale = Vector3(sc, sc, sc)
			root.add_child(deb)

	# 4 Heavy Industrial Mortar Batteries at the 4 outer corners pointing toward the center sky
	var mortar_pivots: Array = []
	var m_dist: float = half_span + 1.28
	for mpos in [
		Vector3(-m_dist, 0.0, -m_dist + 0.25),
		Vector3(m_dist, 0.0, -m_dist + 0.25),
		Vector3(-m_dist, 0.0, m_dist - 0.15),
		Vector3(m_dist, 0.0, m_dist - 0.15),
	]:
		var battery: Node3D = _build_mortar_battery(dark_metal_mat, rust_mat, pipe_mat, hazard_mat)
		var vpos: Vector3 = mpos as Vector3
		battery.position = vpos
		battery.rotation.y = atan2(-vpos.x, -vpos.z)
		root.add_child(battery)
		var piv := battery.get_node_or_null("RecoilPivot") as Node3D
		if piv != null:
			mortar_pivots.append(piv)

	# 4. Individual Collapsible Steel Grid Tiles (3x3 or 4x4)
	var tiles: Dictionary = {}
	var tile_gap: float = 0.08
	var plate_w: float = ts - tile_gap
	var border_thick: float = 0.09
	var border_h: float = 0.032

	for gy in range(grid_size):
		for gx in range(grid_size):
			var cell := Vector2i(gx, gy)
			var wpos: Vector3 = cfg_script.cell_to_world(cell, grid_size) as Vector3
			var tile_root := Node3D.new()
			tile_root.name = "Tile_%d_%d" % [gx, gy]
			tile_root.position = wpos
			root.add_child(tile_root)

			# Intact steel treadplate deck
			var intact_node := Node3D.new()
			intact_node.name = "IntactPlate"
			tile_root.add_child(intact_node)

			var plate := MeshInstance3D.new()
			plate.mesh = _box_mesh(Vector3(plate_w, 0.14, plate_w))
			plate.position = Vector3(0.0, -0.07, 0.0)
			plate.material_override = tile_mat_a if ((gx + gy) % 2 == 0) else tile_mat_b
			intact_node.add_child(plate)

			# Recessed dark iron seam bezel + 4 corner rivets
			var rim_b := MeshInstance3D.new()
			rim_b.mesh = _box_mesh(Vector3(plate_w + 0.04, 0.10, plate_w + 0.04))
			rim_b.position = Vector3(0.0, -0.09, 0.0)
			rim_b.material_override = dark_metal_mat
			intact_node.add_child(rim_b)

			var riv_off: float = plate_w * 0.42
			for rx in [-riv_off, riv_off]:
				for rz in [-riv_off, riv_off]:
					var rivet := MeshInstance3D.new()
					rivet.mesh = _cyl_mesh(0.04, 0.045, 0.025, 6)
					rivet.position = Vector3(float(rx), 0.008, float(rz))
					rivet.material_override = rust_mat
					intact_node.add_child(rivet)

			# Collapsed Lava Furnace Crater (visible when tile punches through!)
			var crater_node := Node3D.new()
			crater_node.name = "LavaCrater"
			crater_node.visible = false
			tile_root.add_child(crater_node)

			var jagged_rim_w: float = plate_w * 0.14
			for rspec in [
				[Vector3(0.0, -0.05, -plate_w * 0.5 + jagged_rim_w * 0.5), Vector3(plate_w, 0.16, jagged_rim_w)],
				[Vector3(0.0, -0.05, plate_w * 0.5 - jagged_rim_w * 0.5), Vector3(plate_w, 0.16, jagged_rim_w)],
				[Vector3(-plate_w * 0.5 + jagged_rim_w * 0.5, -0.05, 0.0), Vector3(jagged_rim_w, 0.16, plate_w - jagged_rim_w * 2.0)],
				[Vector3(plate_w * 0.5 - jagged_rim_w * 0.5, -0.05, 0.0), Vector3(jagged_rim_w, 0.16, plate_w - jagged_rim_w * 2.0)],
			]:
				var rim_seg := MeshInstance3D.new()
				rim_seg.mesh = _box_mesh(rspec[1] as Vector3)
				rim_seg.position = rspec[0] as Vector3
				rim_seg.material_override = dark_metal_mat
				crater_node.add_child(rim_seg)

			var inner_pit := MeshInstance3D.new()
			inner_pit.mesh = _box_mesh(Vector3(plate_w * 0.78, 0.10, plate_w * 0.78))
			inner_pit.position = Vector3(0.0, -0.44, 0.0)
			inner_pit.material_override = lava_core_mat
			crater_node.add_child(inner_pit)

			# Broken iron grate bars spanning the molten shaft
			for gb_off in [-plate_w * 0.16, plate_w * 0.16]:
				var gbar := MeshInstance3D.new()
				gbar.mesh = _box_mesh(Vector3(plate_w * 0.76, 0.04, 0.08))
				gbar.position = Vector3(0.0, -0.22, float(gb_off))
				gbar.rotation.y = 0.08 if gb_off > 0.0 else -0.10
				gbar.material_override = dark_metal_mat
				crater_node.add_child(gbar)

			# Tactical Tile Highlight Frame + Floor Tint (green dodge / red bomb / yellow warn / team hint)
			var overlay_root := Node3D.new()
			overlay_root.name = "TileHighlight"
			overlay_root.visible = false
			tile_root.add_child(overlay_root)

			var ov_mat := _make_mat(Color(0.28, 0.96, 0.48, 0.32), 0.0, 0.3, Color(0.28, 0.96, 0.48), 1.6, true, true)
			var border_mat := _make_mat(Color(0.32, 1.0, 0.54, 0.94), 0.0, 0.3, Color(0.32, 1.0, 0.54), 2.4, true, true)

			var tint_quad := MeshInstance3D.new()
			tint_quad.mesh = _box_mesh(Vector3(plate_w * 0.90, 0.014, plate_w * 0.90))
			tint_quad.position = Vector3(0.0, 0.012, 0.0)
			tint_quad.material_override = ov_mat
			tint_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			overlay_root.add_child(tint_quad)

			var edge_span: float = plate_w * 0.94
			var edge_off: float = (edge_span - border_thick) * 0.5
			for espec in [
				[Vector3(0.0, 0.022, -edge_off), Vector3(edge_span, border_h, border_thick)],
				[Vector3(0.0, 0.022, edge_off), Vector3(edge_span, border_h, border_thick)],
				[Vector3(-edge_off, 0.022, 0.0), Vector3(border_thick, border_h, edge_span - border_thick * 2.0)],
				[Vector3(edge_off, 0.022, 0.0), Vector3(border_thick, border_h, edge_span - border_thick * 2.0)],
			]:
				var bar := MeshInstance3D.new()
				bar.mesh = _box_mesh(espec[1] as Vector3)
				bar.position = espec[0] as Vector3
				bar.material_override = border_mat
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				overlay_root.add_child(bar)

			# Pre-allocated Gold Pallet (shown only when this cell is selected as a Gold Pallet tile)
			var gold_res: Dictionary = _build_gold_pallet(ts, bullion_body_mat, bullion_cap_mat, glow_ring_mat, cjk_font)
			tile_root.add_child(gold_res["root"] as Node3D)

			tiles[cell] = {
				"root": tile_root,
				"intact": intact_node,
				"crater": crater_node,
				"overlay": overlay_root,
				"ov_mat": ov_mat,
				"border_mat": border_mat,
				"gold_root": gold_res["root"],
				"gold_stack": gold_res["stack"],
				"gold_halo": gold_res["halo"],
				"gold_label": gold_res["label"],
			}

	# 5. Overhead Industrial Spotlight (Warm Focused Pool + Dark Perimeter Vignette + Real Shadows)
	var lamp_sway := Node3D.new()
	lamp_sway.name = "OverheadPitLamp"
	lamp_sway.position = Vector3(0.0, 9.2 if grid_size <= 3 else 10.4, -0.35)
	root.add_child(lamp_sway)

	var worklamp_packed = load_optional(GLB_WORKLAMP)
	if worklamp_packed is PackedScene:
		var linst := (worklamp_packed as PackedScene).instantiate() as Node3D
		if linst != null:
			linst.scale = Vector3(1.15, 1.15, 1.15)
			_disable_shadows_recursive(linst)
			lamp_sway.add_child(linst)

	var main_spot := SpotLight3D.new()
	main_spot.name = "PitMainSpotlight"
	main_spot.position = Vector3(0.0, -0.25, 0.0)
	main_spot.light_color = Color(1.0, 0.89, 0.70)
	main_spot.light_energy = 42.0 if grid_size <= 3 else 52.0
	main_spot.spot_range = 28.0
	main_spot.spot_angle = 44.0 if grid_size <= 3 else 48.0
	main_spot.spot_angle_attenuation = 0.85
	main_spot.spot_attenuation = 0.75
	main_spot.rotation.x = -PI * 0.5
	main_spot.shadow_enabled = true
	main_spot.shadow_bias = 0.04
	main_spot.shadow_blur = 1.4
	lamp_sway.add_child(main_spot)

	# Subtle cool industrial rim key so metallic edges and dark character silhouettes stay readable
	var cool_key := DirectionalLight3D.new()
	cool_key.name = "IndustrialCoolKey"
	cool_key.light_color = Color(0.68, 0.78, 0.94)
	cool_key.light_energy = 0.52
	cool_key.rotation_degrees = Vector3(-56.0, 32.0, 0.0)
	cool_key.shadow_enabled = false
	root.add_child(cool_key)

	return {
		"root": root,
		"tiles": tiles,
		"lava_mat": lava_core_mat,
		"bullion_mats": [bullion_body_mat, bullion_cap_mat],
		"glow_ring_mat": glow_ring_mat,
		"lamp_sway": lamp_sway,
		"fans": fan_nodes,
		"mortar_pivots": mortar_pivots,
	}


static func _customize_official_rig(
	rig: Node3D,
	slot_index: int,
	accent_color: Color,
	customization: Array
) -> Dictionary:
	var overlay_mats: Array = []
	var eye_mat: StandardMaterial3D = null
	var eye_open_tex: Texture2D = null
	var eye_closed_tex: Texture2D = null
	var sk := rig.get_node_or_null("Armature/Skeleton3D") as Skeleton3D
	if sk != null:
		var char_mesh := sk.get_node_or_null("character mesh") as MeshInstance3D
		if char_mesh != null:
			var suit_mat := StandardMaterial3D.new()
			suit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			# Use neutral white worker coveralls texture so team & player accent colors stay 100% accurate
			var suit_tex = load_optional(TEX_WHITE_SUIT)
			if suit_tex == null:
				suit_tex = load_optional(SUIT_TEXTURES[absi(slot_index) % SUIT_TEXTURES.size()])
			if suit_tex is Texture2D:
				suit_mat.albedo_texture = suit_tex as Texture2D
				suit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			suit_mat.albedo_color = accent_color.lightened(0.18)
			suit_mat.metallic = 0.04
			suit_mat.roughness = 0.80
			char_mesh.set_surface_override_material(0, suit_mat)
			overlay_mats.append(suit_mat)

			var hands_tex = load_optional(TEX_HANDS_BOOTS)
			if hands_tex is Texture2D:
				var hands_mat := StandardMaterial3D.new()
				hands_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				hands_mat.albedo_texture = hands_tex as Texture2D
				hands_mat.roughness = 0.78
				hands_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				char_mesh.set_surface_override_material(1, hands_mat)
				overlay_mats.append(hands_mat)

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
				var hat_attach := BoneAttachment3D.new()
				hat_attach.name = "ModHatAttachment"
				hat_attach.bone_name = "hat"
				hat_attach.bone_idx = sk.find_bone("hat")
				sk.add_child(hat_attach)
				var hat_inst: Node3D = (hat_packed as PackedScene).instantiate() as Node3D
				hat_inst.transform = (hat_cfg as Dictionary)["tf"] as Transform3D
				hat_attach.add_child(hat_inst)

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
				var gl_attach := BoneAttachment3D.new()
				gl_attach.name = "ModGlassesAttachment"
				gl_attach.bone_name = "head"
				gl_attach.bone_idx = sk.find_bone("head")
				sk.add_child(gl_attach)
				var gl_inst: Node3D = (gl_packed as PackedScene).instantiate() as Node3D
				gl_inst.transform = (gl_cfg as Dictionary)["tf"] as Transform3D
				gl_attach.add_child(gl_inst)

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
			lib.add_animation(&"run", dup_r)

		var anim_fall = load_optional(ANIM_FALLING)
		if anim_fall is Animation:
			var dup_f: Animation = (anim_fall as Animation).duplicate()
			dup_f.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"falling", dup_f)

		if not lib.get_animation_list().is_empty():
			ap.add_animation_library(&"mr_anim", lib)
			if ap.has_animation(&"mr_anim/idle"):
				ap.play(&"mr_anim/idle")
				ap.advance(fmod(float(absi(slot_index)) * 0.61 + 0.15, 1.8))

	return {
		"mats": overlay_mats,
		"anim_player": ap,
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open_tex,
		"eye_closed_tex": eye_closed_tex,
	}


static func _build_fallback_character(parent: Node3D, accent_color: Color) -> Array:
	var suit_mat := _make_mat(accent_color.lightened(0.20), 0.08, 0.78)
	var head_mat := _make_mat(Color(0.92, 0.80, 0.66), 0.05, 0.75)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.24
	cap.height = 0.82
	body.mesh = cap
	body.position = Vector3(0.0, 0.46, 0.0)
	body.material_override = suit_mat
	parent.add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.20
	sph.height = 0.40
	head.mesh = sph
	head.position = Vector3(0.0, 1.02, 0.0)
	head.material_override = head_mat
	parent.add_child(head)

	return [suit_mat]


static func build_player_rig(
	parent: Node3D,
	slot_index: int,
	net_id: int,
	world_pos: Vector3,
	accent_color: Color,
	nickname: String,
	customization: Array,
	team_tag: String,
	is_local: bool,
	player_count: int = 4
) -> Dictionary:
	ensure_game_pck_mounted()
	var cjk_font: Font = load_cjk_terminal_font()

	var root := Node3D.new()
	root.name = "MortarPlayer_%d" % net_id
	root.position = world_pos
	if parent != null:
		parent.add_child(root)

	if is_local:
		root.add_to_group(&"mpm_local_player")
		root.set_meta(&"mpm_local_player", true)
		root.set_meta(&"mpm_alive", true)

	# Ground drop shadow + subtle player/team accent foot ring
	var shadow := MeshInstance3D.new()
	shadow.name = "DropShadow"
	shadow.mesh = _cyl_mesh(0.36, 0.36, 0.016, 16)
	shadow.position = Vector3(0.0, 0.012, 0.0)
	shadow.material_override = _make_mat(Color(0.02, 0.02, 0.03, 0.72), 0.0, 0.95, Color.BLACK, 0.0, true, true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

	var foot_ring := MeshInstance3D.new()
	foot_ring.name = "AccentFootRing"
	foot_ring.mesh = _torus_mesh(0.38, 0.45, 20)
	foot_ring.scale = Vector3(1.0, 0.14, 1.0)
	foot_ring.position = Vector3(0.0, 0.022, 0.0)
	foot_ring.material_override = _make_mat(Color(accent_color.r, accent_color.g, accent_color.b, 0.88), 0.0, 0.3, accent_color, 1.4, true, true)
	foot_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(foot_ring)

	var avatar := Node3D.new()
	avatar.name = "Avatar"
	root.add_child(avatar)

	var overlay_mats: Array = []
	var ap: AnimationPlayer = null
	var eye_mat: StandardMaterial3D = null
	var eye_open: Texture2D = null
	var eye_closed: Texture2D = null

	var official_packed = load_optional(GLB_PLAYER)
	if official_packed is PackedScene:
		var inst := (official_packed as PackedScene).instantiate() as Node3D
		inst.name = "OfficialWorkerRig"
		inst.rotation_degrees.y = 180.0
		inst.scale = Vector3(0.32, 0.32, 0.32)
		avatar.add_child(inst)
		var cust_res: Dictionary = _customize_official_rig(inst, slot_index, accent_color, customization)
		overlay_mats = cust_res["mats"] as Array
		ap = cust_res.get("anim_player", null) as AnimationPlayer
		eye_mat = cust_res.get("eye_mat", null) as StandardMaterial3D
		eye_open = cust_res.get("eye_open_tex", null) as Texture2D
		eye_closed = cust_res.get("eye_closed_tex", null) as Texture2D
	else:
		overlay_mats = _build_fallback_character(avatar, accent_color)

	# Crisp screen-consistent fixed-size overhead nameplate + floating status/score popup
	var dense: bool = player_count >= 6
	var px_name: float = 0.00078 if dense else 0.00096
	var px_pop: float = 0.00090 if dense else 0.00112
	var name_y: float = 1.62
	var pop_y: float = 1.96

	var name_lbl := Label3D.new()
	name_lbl.name = "PlayerNameLabel"
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.no_depth_test = true
	name_lbl.fixed_size = true
	name_lbl.font_size = 17
	name_lbl.pixel_size = px_name
	name_lbl.modulate = accent_color.lightened(0.45)
	name_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	name_lbl.outline_size = 7
	if cjk_font != null:
		name_lbl.font = cjk_font
	var prefix: String = "" if team_tag.is_empty() else ("%s " % team_tag)
	name_lbl.text = "%s%s · $0" % [prefix, nickname]
	name_lbl.position = Vector3(0.0, name_y, 0.0)
	root.add_child(name_lbl)

	var popup_lbl := Label3D.new()
	popup_lbl.name = "PlayerPopupLabel"
	popup_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup_lbl.no_depth_test = true
	popup_lbl.fixed_size = true
	popup_lbl.font_size = 20
	popup_lbl.pixel_size = px_pop
	popup_lbl.modulate = Color(1.0, 0.90, 0.32)
	popup_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	popup_lbl.outline_size = 8
	if cjk_font != null:
		popup_lbl.font = cjk_font
	popup_lbl.text = ""
	popup_lbl.position = Vector3(0.0, pop_y, 0.0)
	root.add_child(popup_lbl)

	return {
		"root": root,
		"avatar": avatar,
		"shadow": shadow,
		"foot_ring": foot_ring,
		"name_label": name_lbl,
		"popup_label": popup_lbl,
		"overlay_mats": overlay_mats,
		"anim_player": ap,
		"cur_anim": "idle",
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open,
		"eye_closed_tex": eye_closed,
		"blink_timer": 1.1 + fmod(float(absi(slot_index)) * 0.77, 2.2),
		"drop_in_timer": 0.0,
	}
