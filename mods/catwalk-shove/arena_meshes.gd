extends RefCounted

## Industrial Steel Smelting Foundry & Hinged Twin-Plate Catwalk Arena Builder,
## Official Worker Character Rigs with Skeletal Kick/Jump/Victory Pose Modifier,
## and 256x256 Monochrome CRT Icon for Catwalk Shove (脆皮钢桥).

const TEX_THREADPLATE := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_threadplate albedo.png"
const TEX_THREADPLATE_NORM := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_threadplate normal.png"
const TEX_HEAVY_RUST := "res://minigames/junk_platform/models/junk platform visuals2/junk platform visuals2_heavy rust2.png"
const TEX_RUST_PAINTED := "res://minigames/junk_platform/models/junk platform visuals2/junk platform visuals2_heavy rust painted2.png"
const TEX_PIPES := "res://minigames/forklift_certified/models/forklift certified visuals1/forklift certified visuals1_fc pipes2.png"
const TEX_SHREDDER := "res://minigames/escalator_pit/models/escalator pit art11/escalator pit art11_shredder6.png"
const TEX_DARK_METAL := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_shotgun device metal darkened3.png"
const TEX_METAL_PLATE := "res://minigames/dvd_roomba/models/dvd roomba visuals1_metal plate1.png"
const TEX_BRICK_WALL := "res://minigames/burn_recycle/models/burn recycle visuals6/burn recycle visuals6_burn and recycle brick wall bake.png"
const TEX_WALL_PANEL_A := "res://minigames/green_pea/models/pea dinner scene4/pea dinner scene4_metal wall panel3.png"
const TEX_WALL_PANEL_B := "res://minigames/green_pea/models/pea dinner scene4/pea dinner scene4_metal wall panel4.png"
const TEX_PLASTER_NORMAL := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2_plaster damaged normal.png"
const TEX_SEAWALL_RUST := "res://minigames/train_race/models/train race visuals1/train race visuals1_seawall heavy rust1 darker.png"
const TEX_DECAL_SCORCH := "res://textures/decals/explosion_mark.png"
const TEX_DECAL_STAIN := "res://textures/decal stain masked1.png"

const GLB_WALL_LAMP := "res://models/elevator light2/elevator light2.glb"
const GLB_FAN := "res://minigames/smoke_break/models/smoke break fan1/smoke break fan1.glb"
const GLB_PALLET := "res://minigames/chisel_gauntlet_multiplayer/models/chisel game pallet1/chisel game pallet1.glb"
const GLB_DEBRIS := "res://minigames/junk_platform/models/junk platform debris1/junk platform debris1.glb"
const GLB_MG_PROPS := "res://minigames/manufacture_gun/models/manufacture gun artwork pass2/manufacture gun artwork pass2.glb"
const GLB_CHISEL_ART := "res://minigames/chisel_gauntlet_multiplayer/models/chisel gauntlet art2/chisel gauntlet art2.glb"
const GLB_DINNER_SCENE := "res://minigames/green_pea/models/pea dinner scene4/pea dinner scene4.glb"
const GLB_WORKLAMP := "res://minigames/manufacture_gun/models/manufacture gun workstation lamp1/manufacture gun workstation lamp1.glb"

const GLB_PLAYER := "res://minigames/exploding_collar_race/models/main character2/main character2.glb"
const ANIM_IDLE := "res://animations/standing_idle_dynamic.res"
const ANIM_SHOVED := "res://minigames/disco_dodge/animations/shoved_main.res"
const ANIM_FALLING := "res://minigames/disco_dodge/animations/falling.res"
const ANIM_DEATH := "res://minigames/green_pea/animations/death_1.res"
const ANIM_RUN_FALLBACK := "res://minigames/knife_at_the_office/animations/infected_running.res"
const TEX_EYE_OPEN := "res://minigames/exploding_collar_race/models/main character2/main character2_main character eye open.png"
const TEX_EYE_CLOSED := "res://minigames/exploding_collar_race/models/main character2/main character2_eye closed.png"
const TEX_HANDS_BOOTS := "res://minigames/exploding_collar_race/models/main character2/main character2_main character hands boots.png"

const POSE_IDLE := 0
const POSE_JUMP := 1
const POSE_KICK := 2
const POSE_STUN := 3
const POSE_FALL := 4
const POSE_CHEER := 5


class CatwalkPoseModifier extends SkeletonModifier3D:
	## Procedural SkeletonModifier3D for main character2.glb.
	## Skeleton local space: +X = forward, +Y = up, +Z = right.
	var pose_state: int = 0
	var pose_blend: float = 0.0
	var action_phase: float = 0.0

	var _bones_cached: bool = false
	var _spine_idx: int = -1
	var _chest_idx: int = -1
	var _head_idx: int = -1
	var _upper_arm_r_idx: int = -1
	var _forearm_r_idx: int = -1
	var _hand_r_idx: int = -1
	var _upper_arm_l_idx: int = -1
	var _forearm_l_idx: int = -1
	var _hand_l_idx: int = -1
	var _thigh_r_idx: int = -1
	var _shin_r_idx: int = -1
	var _foot_r_idx: int = -1
	var _thigh_l_idx: int = -1
	var _shin_l_idx: int = -1
	var _foot_l_idx: int = -1

	func set_pose(next_state: int, phase_val: float, dt: float) -> void:
		action_phase = phase_val
		if next_state == 0 or next_state == 3 or next_state == 4:
			if dt <= 0.0:
				pose_blend = 0.0
				pose_state = next_state
			else:
				pose_blend = move_toward(pose_blend, 0.0, dt * 14.0)
				if pose_blend <= 0.005:
					pose_state = next_state
		else:
			pose_state = next_state
			if dt <= 0.0:
				pose_blend = 1.0
			else:
				pose_blend = move_toward(pose_blend, 1.0, dt * 18.0)

	func _find_bone_pair(sk: Skeleton3D, dot_name: String, under_name: String) -> int:
		var idx: int = sk.find_bone(dot_name)
		if idx < 0:
			idx = sk.find_bone(under_name)
		return idx

	func _cache_bones(sk: Skeleton3D) -> void:
		if _bones_cached or sk == null:
			return
		_bones_cached = true
		_spine_idx = sk.find_bone("spine")
		_chest_idx = sk.find_bone("chest")
		_head_idx = sk.find_bone("head")
		_upper_arm_r_idx = _find_bone_pair(sk, "upper_arm.R", "upper_arm_R")
		_forearm_r_idx = _find_bone_pair(sk, "forearm.R", "forearm_R")
		_hand_r_idx = _find_bone_pair(sk, "hand.R", "hand_R")
		_upper_arm_l_idx = _find_bone_pair(sk, "upper_arm.L", "upper_arm_L")
		_forearm_l_idx = _find_bone_pair(sk, "forearm.L", "forearm_L")
		_hand_l_idx = _find_bone_pair(sk, "hand.L", "hand_L")
		_thigh_r_idx = _find_bone_pair(sk, "thigh.R", "thigh_R")
		_shin_r_idx = _find_bone_pair(sk, "shin.R", "shin_R")
		_foot_r_idx = _find_bone_pair(sk, "foot.R", "foot_R")
		_thigh_l_idx = _find_bone_pair(sk, "thigh.L", "thigh_L")
		_shin_l_idx = _find_bone_pair(sk, "shin.L", "shin_L")
		_foot_l_idx = _find_bone_pair(sk, "foot.L", "foot_L")

	func _rotate_bone_global(sk: Skeleton3D, idx: int, axis_sk: Vector3, angle_rad: float) -> void:
		if idx < 0 or absf(angle_rad) < 0.0005:
			return
		var gpose: Transform3D = sk.get_bone_global_pose(idx)
		gpose.basis = Basis(Quaternion(axis_sk.normalized(), angle_rad)) * gpose.basis
		sk.set_bone_global_pose(idx, gpose)

	func _aim_limb_segment(sk: Skeleton3D, idx: int, child_idx: int, desired_dir_sk: Vector3, blend: float) -> void:
		if idx < 0 or child_idx < 0 or blend <= 0.001:
			return
		var target_n: Vector3 = desired_dir_sk.normalized()
		if target_n.length_squared() < 0.0001:
			return
		var p_pose: Transform3D = sk.get_bone_global_pose(idx)
		var c_pose: Transform3D = sk.get_bone_global_pose(child_idx)
		var cur_dir: Vector3 = (c_pose.origin - p_pose.origin).normalized()
		if cur_dir.length_squared() < 0.0001:
			return
		var dot_val: float = clampf(cur_dir.dot(target_n), -1.0, 1.0)
		var full_q: Quaternion = Quaternion.IDENTITY
		if dot_val < -0.998:
			var ortho: Vector3 = Vector3.UP.cross(cur_dir)
			if ortho.length_squared() < 0.001:
				ortho = Vector3.RIGHT.cross(cur_dir)
			full_q = Quaternion(ortho.normalized(), PI)
		elif dot_val < 0.9999:
			full_q = Quaternion(cur_dir, target_n)
		var q_blend: Quaternion = Quaternion.IDENTITY.slerp(full_q, clampf(blend, 0.0, 1.0))
		p_pose.basis = Basis(q_blend) * p_pose.basis
		sk.set_bone_global_pose(idx, p_pose)

	func _process_modification() -> void:
		var sk: Skeleton3D = get_skeleton()
		if sk == null:
			return
		_cache_bones(sk)
		if pose_blend <= 0.005:
			return
		var w: float = clampf(pose_blend, 0.0, 1.0)
		if pose_state == 2:
			# Machine Party two-handed power shove thrust: forward torso lunge + both arms blasted straight ahead!
			var shove_ext: float = sin(clampf(action_phase, 0.0, 1.0) * PI)
			var s: float = maxf(0.55, shove_ext) * w
			_rotate_bone_global(sk, _spine_idx, Vector3.BACK, -0.34 * s)
			_rotate_bone_global(sk, _chest_idx, Vector3.BACK, -0.28 * s)
			_rotate_bone_global(sk, _head_idx, Vector3.BACK, 0.24 * s)
			_aim_limb_segment(sk, _upper_arm_r_idx, _forearm_r_idx, Vector3(0.95, 0.14, 0.16), 0.98 * s)
			_aim_limb_segment(sk, _forearm_r_idx, _hand_r_idx, Vector3(0.98, 0.12, 0.06), 0.98 * s)
			_aim_limb_segment(sk, _upper_arm_l_idx, _forearm_l_idx, Vector3(0.95, 0.14, -0.16), 0.98 * s)
			_aim_limb_segment(sk, _forearm_l_idx, _hand_l_idx, Vector3(0.98, 0.12, -0.06), 0.98 * s)
			_aim_limb_segment(sk, _thigh_r_idx, _shin_r_idx, Vector3(0.42, -0.90, 0.08), 0.65 * s)
			_aim_limb_segment(sk, _thigh_l_idx, _shin_l_idx, Vector3(-0.32, -0.94, -0.08), 0.65 * s)
		elif pose_state == 1:
			# Discrete athletic hop across gap: forward lean + raised arms + tucked knees
			_rotate_bone_global(sk, _spine_idx, Vector3.BACK, -0.24 * w)
			_rotate_bone_global(sk, _chest_idx, Vector3.BACK, -0.18 * w)
			_aim_limb_segment(sk, _upper_arm_r_idx, _forearm_r_idx, Vector3(0.72, 0.52, 0.45), 0.88 * w)
			_aim_limb_segment(sk, _forearm_r_idx, _hand_r_idx, Vector3(0.84, 0.54, 0.16), 0.88 * w)
			_aim_limb_segment(sk, _upper_arm_l_idx, _forearm_l_idx, Vector3(0.72, 0.52, -0.45), 0.88 * w)
			_aim_limb_segment(sk, _forearm_l_idx, _hand_l_idx, Vector3(0.84, 0.54, -0.16), 0.88 * w)
			_aim_limb_segment(sk, _thigh_r_idx, _shin_r_idx, Vector3(0.68, -0.52, 0.12), 0.82 * w)
			_aim_limb_segment(sk, _shin_r_idx, _foot_r_idx, Vector3(-0.35, -0.92, 0.08), 0.82 * w)
			_aim_limb_segment(sk, _thigh_l_idx, _shin_l_idx, Vector3(0.45, -0.68, -0.12), 0.78 * w)
		elif pose_state == 5:
			# Victory finish cheer: both arms high in a V swaying happily
			var wave: float = sin(action_phase * 7.0) * 0.18
			_rotate_bone_global(sk, _chest_idx, Vector3.BACK, 0.14 * w)
			_aim_limb_segment(sk, _upper_arm_r_idx, _forearm_r_idx, Vector3(0.20, 0.90, 0.40 + wave), 0.94 * w)
			_aim_limb_segment(sk, _forearm_r_idx, _hand_r_idx, Vector3(0.14, 0.96, 0.24 + wave), 0.94 * w)
			_aim_limb_segment(sk, _upper_arm_l_idx, _forearm_l_idx, Vector3(0.20, 0.90, -0.40 - wave), 0.94 * w)
			_aim_limb_segment(sk, _forearm_l_idx, _hand_l_idx, Vector3(0.14, 0.96, -0.24 - wave), 0.94 * w)


const SUIT_TEXTURES := [
	"res://modules/character_customization/character_customization_textures/main character painted red.png",
	"res://modules/character_customization/character_customization_textures/main character painted blue.png",
	"res://modules/character_customization/character_customization_textures/main character painted green.png",
	"res://modules/character_customization/character_customization_textures/main character painted yellow.png",
	"res://modules/character_customization/character_customization_textures/main character painted purple.png",
	"res://models/intermission intro2/intermission intro2_main character2_main character white.png",
]

const HAT_COSMETICS := [
	{"path": "res://models/character cosmetics/cosmetic_hard hat/cosmetic_hard hat.glb", "tf": Transform3D(Basis(Vector3(-4.4703484e-08, -1.8626451e-09, 1.0), Vector3(0.1583304, 0.9873862, 9.313226e-09), Vector3(-0.9873862, 0.15833038, -3.7252903e-08)), Vector3(0.073, -0.045, 0.0))},
	{"path": "res://models/character cosmetics/cosmetic_traffic cone/cosmetic_traffic cone.glb", "tf": Transform3D(Basis(Vector3(8.235251e-05, 0.01972697, -0.999805), Vector3(-0.037861828, 0.999088, 0.019709704), Vector3(0.99928296, 0.03785286, 0.0008291773)), Vector3(0.003989991, 0.022721278, 0.00048916205))},
	{"path": "res://models/character cosmetics/cosmetic_maska helmet/cosmetic_maska helmet.glb", "tf": Transform3D(Basis(Vector3(7.8010664e-05, -0.035887193, 0.94715995), Vector3(0.018698016, 0.94697505, 0.035878647), Vector3(-0.94765496, 0.018681668, 0.00078588596)), Vector3(0.14080398, -0.25333482, -0.0127572995))},
	{"path": "res://models/character cosmetics/cosmetic_tophat/cosmetic_tophat.glb", "tf": Transform3D(Basis(Vector3(8.158974e-05, -0.037862033, 0.99928296), Vector3(0.019726971, 0.999088, 0.037853032), Vector3(-0.999805, 0.019709742, 0.00082841865)), Vector3(-0.037711527, -0.012129298, 0.0011413771))},
	{"path": "res://models/character cosmetics/cosmetic_beer hat/cosmetic_beer hat.glb", "tf": Transform3D(Basis(Vector3(1.0025692e-06, -1.7719703e-12, 0.974151), Vector3(-1.4175761e-11, 0.974151, 1.7719849e-12), Vector3(-0.974152, -1.4175778e-11, 1.0025702e-06)), Vector3(-0.0142675, -0.0986309, -0.022806684))},
	{"path": "res://models/character cosmetics/cosmetic_cap blade/cosmetic_cap blade.glb", "tf": Transform3D(Basis(Vector3(0.003480548, 0.004266754, 0.956244), Vector3(0.113083966, 0.94953805, -0.0046484363), Vector3(-0.949544, 0.11309913, 0.0029515137)), Vector3(0.084976204, -0.106761985, -0.0011991335))},
	{"path": "res://models/character cosmetics/cosmetic_drill sgt hat/cosmetic_drill sgt hat.glb", "tf": Transform3D(Basis(Vector3(-4.4703484e-08, 1.8626451e-09, 1.0), Vector3(0.10154249, 0.9948314, 3.7252903e-09), Vector3(-0.9948314, 0.10154248, -3.7252903e-08)), Vector3(0.026, -0.018, 0.0))},
	{"path": "res://models/character cosmetics/cosmetic_rubiks cube/cosmetic_rubiks cube.glb", "tf": Transform3D(Basis(Vector3(-0.0005221995, -0.03484504, 0.9993929), Vector3(0.0957382, 0.9947999, 0.034734927), Vector3(-0.995406, 0.095698185, 0.0028165167)), Vector3(-0.042844664, -0.28462917, -0.0064088996))},
]

const HAT_COSMETIC_BY_NAME := {
	"hard_hat": 0, "traffic_cone": 1, "maska_helmet": 2, "tophat": 3,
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
		"PingFang SC", "PingFang TC", "Microsoft YaHei", "Microsoft JhengHei",
		"Noto Sans CJK SC", "Noto Sans CJK TC", "Heiti SC", "Helvetica Neue", "Arial",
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
		var c := raw_c as Node
		if c is CollisionObject3D or c is CollisionShape3D:
			node.remove_child(c)
			c.free()
		else:
			_strip_prop_collisions(c)


static func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_root
		_set_owner_recursive(ch, owner_root)


static func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_recursive(ch)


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


static func preload_stage_assets() -> void:
	ensure_game_pck_mounted()
	_patch_vanilla_missing_uids()
	_preload_glb_subnodes(GLB_MG_PROPS, ["door rusted1", "pipe wall", "radiator pipes", "cargo door", "desk trolley"])
	_preload_glb_subnodes(GLB_CHISEL_ART, ["barrel", "railing", "wall light fixture_001"])
	_preload_glb_subnodes(GLB_DINNER_SCENE, ["cardboard box", "cardboard box_010", "shelf"])


static func _make_mat(
	albedo: Color,
	metallic: float = 0.30,
	roughness: float = 0.80,
	emission: Color = Color.BLACK,
	emission_energy: float = 0.0,
	alpha: bool = false,
	unshaded: bool = false,
	tex_path: String = "",
	uv_scale: Vector3 = Vector3.ONE,
	normal_path: String = "",
	triplanar: bool = false,
	normal_scale: float = 0.72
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
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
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


static func _add_decal(parent: Node3D, tex: Texture2D, pos: Vector3, size: Vector3, modulate: Color, rot_y: float = 0.0) -> void:
	if tex == null or parent == null:
		return
	var d := Decal.new()
	d.texture_albedo = tex
	d.size = size
	d.modulate = modulate
	d.upper_fade = 0.25
	d.lower_fade = 0.25
	d.position = pos
	d.rotation.y = rot_y
	parent.add_child(d)


static func build_catwalk_shove_icon() -> Texture2D:
	## 256x256 monochrome (#000 / #e5e5e5) CRT silhouette: worker kicking rival off hinged steel bridge plates over furnace flames.
	var image := Image.new()
	image.load_svg_from_string("""
	<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="256" height="256">
	  <rect width="256" height="256" fill="#000"/>
	  <g fill="#e5e5e5">
	    <!-- Left solid steel plate -->
	    <rect x="18" y="138" width="96" height="20" rx="2"/>
	    <!-- Right snapping hinged twin flaps folding downward -->
	    <polygon points="130,142 174,174 162,190 120,156"/>
	    <polygon points="236,142 192,174 204,190 246,156"/>
	    <!-- Kicking worker silhouette on left plate -->
	    <circle cx="62" cy="58" r="18"/>
	    <path d="M46 82h28l10 38-18 6-14-24-8 36H28l10-48z"/>
	    <!-- Extended kicking boot -->
	    <polygon points="68,94 126,78 132,96 74,112"/>
	    <!-- Impact starburst -->
	    <polygon points="138,70 148,80 162,74 152,88 164,98 148,96 142,108 136,94 124,90 136,82"/>
	    <!-- Victim tumbling backward off snapped plate -->
	    <circle cx="196" cy="76" r="16"/>
	    <path d="M174 96l34-6 18 32-16 8-12-20-16 24-16-8z"/>
	    <!-- Molten furnace flames at bottom -->
	    <path d="M16 244c16-30 28-14 40-36 12 22 24 10 36-26 14 26 24 18 36-22 14 28 24 14 36-28 14 30 28 14 40-26 12 24 24 16 36 38v22H16z"/>
	  </g>
	</svg>""")
	return ImageTexture.create_from_image(image)


static func build_stage(parent: Node3D, cfg, bridge_rows: int) -> Dictionary:
	preload_stage_assets()
	var root := Node3D.new()
	root.name = "CatwalkFoundryStage"
	if parent != null:
		parent.add_child(root)

	var cjk_font: Font = load_cjk_terminal_font()
	var finish_row: int = int(cfg.finish_row_index(bridge_rows))
	var start_z: float = float(cfg.row_center_z(0, bridge_rows))
	var finish_z: float = float(cfg.row_center_z(finish_row, bridge_rows))
	var mid_z: float = (start_z + finish_z) * 0.5
	var total_span_z: float = absf(finish_z - start_z) + 12.0

	# Authentic Machine Party gritty weathered industrial materials (zero neon plastic!)
	var threadplate_mat := _make_mat(Color(0.68, 0.70, 0.68), 0.36, 0.72, Color.BLACK, 0.0, false, false, TEX_THREADPLATE, Vector3(0.65, 0.65, 0.65), TEX_THREADPLATE_NORM, true, 0.76)
	var heavy_rust_mat := _make_mat(Color(0.64, 0.58, 0.54), 0.34, 0.84, Color.BLACK, 0.0, false, false, TEX_HEAVY_RUST, Vector3(0.45, 0.45, 0.45), TEX_PLASTER_NORMAL, true, 0.78)
	var rust_painted_mat := _make_mat(Color(0.58, 0.56, 0.54), 0.32, 0.82, Color.BLACK, 0.0, false, false, TEX_RUST_PAINTED, Vector3(0.55, 0.55, 0.55), TEX_PLASTER_NORMAL, true, 0.65)
	var dark_metal_mat := _make_mat(Color(0.46, 0.48, 0.50), 0.42, 0.76, Color.BLACK, 0.0, false, false, TEX_DARK_METAL, Vector3(0.50, 0.50, 0.50), "", true)
	var pipes_mat := _make_mat(Color(0.62, 0.60, 0.56), 0.38, 0.72, Color.BLACK, 0.0, false, false, TEX_PIPES, Vector3(1.0, 2.2, 1.0))
	var brick_wall_mat := _make_mat(Color(0.74, 0.72, 0.70), 0.04, 0.92, Color.BLACK, 0.0, false, false, TEX_BRICK_WALL, Vector3(0.26, 0.26, 0.26), TEX_PLASTER_NORMAL, true, 0.85)
	var metal_wall_a_mat := _make_mat(Color(0.70, 0.72, 0.70), 0.24, 0.84, Color.BLACK, 0.0, false, false, TEX_WALL_PANEL_A, Vector3(1.2, 1.2, 1.0), TEX_PLASTER_NORMAL, false, 0.55)
	var metal_wall_b_mat := _make_mat(Color(0.66, 0.68, 0.66), 0.26, 0.84, Color.BLACK, 0.0, false, false, TEX_WALL_PANEL_B, Vector3(1.0, 1.0, 1.0), TEX_PLASTER_NORMAL, false, 0.55)
	var shredder_mat := _make_mat(Color(0.44, 0.40, 0.38), 0.46, 0.78, Color.BLACK, 0.0, false, false, TEX_SHREDDER, Vector3(0.32, 0.32, 0.32), "", true)
	var hazard_amber_mat := _make_mat(Color(0.76, 0.58, 0.22), 0.34, 0.68, Color.BLACK, 0.0, false, false, TEX_METAL_PLATE)
	var brass_gate_mat := _make_mat(Color(0.68, 0.56, 0.28), 0.46, 0.58, Color.BLACK, 0.0, false, false, TEX_METAL_PLATE, Vector3(0.8, 0.8, 0.8), TEX_PLASTER_NORMAL, true, 0.60)
	# Subdued dark smoky molten steel pit (textured slag + dark ember glow, NEVER blinding neon!)
	var molten_mat := _make_mat(Color(0.56, 0.22, 0.08), 0.14, 0.74, Color(0.84, 0.26, 0.05), 0.68, false, false, TEX_SHREDDER, Vector3(0.24, 0.24, 0.24), "", true)
	var molten_core_mat := _make_mat(Color(0.84, 0.36, 0.10), 0.08, 0.62, Color(0.96, 0.36, 0.06), 1.18, false, false, TEX_HEAVY_RUST, Vector3(0.20, 0.20, 0.20), "", true)
	var wall_lamp_mat := _make_mat(Color(0.96, 0.88, 0.68), 0.1, 0.25, Color(0.95, 0.82, 0.52), 1.10)

	var stain_tex := load_optional(TEX_DECAL_STAIN) as Texture2D
	var scorch_tex := load_optional(TEX_DECAL_SCORCH) as Texture2D

	# ------------------------------------------------------------------
	# 1. Cold-Gray Industrial Overhead Key Lighting (real-time shadows matching official Machine Party)
	# ------------------------------------------------------------------
	var key_light := DirectionalLight3D.new()
	key_light.name = "ColdIndustrialKeyLight"
	key_light.light_color = Color(0.78, 0.86, 0.96)
	key_light.light_energy = 1.05
	key_light.rotation_degrees = Vector3(-52.0, 24.0, 0.0)
	key_light.shadow_enabled = true
	key_light.shadow_bias = 0.04
	key_light.shadow_blur = 1.4
	root.add_child(key_light)

	# Overhead cool-neutral industrial spotlight pool tracking the active bridge center
	var catwalk_spot := SpotLight3D.new()
	catwalk_spot.name = "OverheadCatwalkSpot"
	catwalk_spot.light_color = Color(0.88, 0.91, 0.95)
	catwalk_spot.light_energy = 15.5
	catwalk_spot.spot_range = 24.0
	catwalk_spot.spot_angle = 74.0
	catwalk_spot.spot_angle_attenuation = 0.72
	catwalk_spot.spot_attenuation = 0.95
	catwalk_spot.position = Vector3(0.0, 8.8, -5.0)
	catwalk_spot.rotation.x = -PI * 0.5
	catwalk_spot.shadow_enabled = true
	catwalk_spot.shadow_bias = 0.04
	catwalk_spot.shadow_blur = 1.3
	root.add_child(catwalk_spot)

	# ------------------------------------------------------------------
	# 2. Molten Steel Smelting Abyss Below the Bridge (y = -8.4m)
	# ------------------------------------------------------------------
	var pit_y: float = float(cfg.FURNACE_FLOOR_Y)
	var furnace_root := Node3D.new()
	furnace_root.name = "MoltenFurnacePit"
	root.add_child(furnace_root)

	var lava_bed := MeshInstance3D.new()
	lava_bed.name = "MoltenPool"
	lava_bed.mesh = _box_mesh(Vector3(22.0, 0.4, total_span_z + 16.0))
	lava_bed.position = Vector3(0.0, pit_y, mid_z)
	lava_bed.material_override = molten_mat
	lava_bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	furnace_root.add_child(lava_bed)

	# Recessed glowing smelting channels beneath the twin bridge lanes (textured dark-ember glow)
	for vx in [-1.62, 0.0, 1.62]:
		var vein := MeshInstance3D.new()
		vein.mesh = _box_mesh(Vector3(0.88 if absf(float(vx)) < 0.1 else 0.74, 0.10, total_span_z + 10.0))
		vein.position = Vector3(float(vx), pit_y + 0.22, mid_z)
		vein.material_override = molten_core_mat
		vein.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		furnace_root.add_child(vein)

	# Heavy dark steel furnace grates & slag girders over the smelting trough
	for rib_i in range(12):
		var rz: float = start_z + 3.0 - float(rib_i) * 3.1
		var rib := MeshInstance3D.new()
		rib.mesh = _box_mesh(Vector3(18.0, 0.55, 0.62))
		rib.position = Vector3(0.0, pit_y + 0.46, rz)
		rib.material_override = shredder_mat
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		furnace_root.add_child(rib)

	# ------------------------------------------------------------------
	# 3. Foundry Hall Side Walls (alternating weathered metal panels & brick),
	#    Maintenance Balconies & Official Baked Industrial GLBs
	# ------------------------------------------------------------------
	var wall_x: float = 8.4
	var fan_nodes: Array = []
	var fan_packed = load_optional(GLB_FAN)
	var debris_packed = load_optional(GLB_DEBRIS)
	var bay_step: float = 5.0

	for sx in [-1.0, 1.0]:
		# Visible industrial steel maintenance balcony along side walls (grounds all side props!)
		var ledge := MeshInstance3D.new()
		ledge.mesh = _box_mesh(Vector3(2.8, 0.55, total_span_z + 14.0))
		ledge.position = Vector3(float(sx) * (wall_x - 1.4), -1.15, mid_z)
		ledge.material_override = threadplate_mat
		root.add_child(ledge)

		var ledge_trim := MeshInstance3D.new()
		ledge_trim.mesh = _box_mesh(Vector3(0.24, 0.62, total_span_z + 14.0))
		ledge_trim.position = Vector3(float(sx) * (wall_x - 2.75), -1.12, mid_z)
		ledge_trim.material_override = heavy_rust_mat
		root.add_child(ledge_trim)

		# Longitudinal heavy steel conduit pipes
		for py in [1.15, 3.65, -0.35]:
			var pipe := MeshInstance3D.new()
			pipe.mesh = _cyl_mesh(0.18, 0.18, total_span_z + 12.0, 10)
			pipe.rotation.x = PI * 0.5
			pipe.position = Vector3(float(sx) * (wall_x - 0.58), float(py), mid_z)
			pipe.material_override = pipes_mat
			root.add_child(pipe)

		# Segmented industrial wall bays (matching bonus-standoff's weathered metal & brick rhythm)
		for bay_i in range(7):
			var bz: float = start_z + 2.5 - float(bay_i) * bay_step
			var wall_bay := MeshInstance3D.new()
			wall_bay.mesh = _box_mesh(Vector3(0.65, 22.0, bay_step))
			wall_bay.position = Vector3(float(sx) * wall_x, 1.0, bz - bay_step * 0.5)
			if bay_i % 2 == 1:
				wall_bay.material_override = brick_wall_mat
			else:
				wall_bay.material_override = metal_wall_a_mat if (bay_i % 4 == 0) else metal_wall_b_mat
			root.add_child(wall_bay)

			var col_pil := MeshInstance3D.new()
			col_pil.mesh = _box_mesh(Vector3(0.88, 22.0, 0.88))
			col_pil.position = Vector3(float(sx) * (wall_x - 0.48), 1.0, bz)
			col_pil.material_override = heavy_rust_mat
			root.add_child(col_pil)

			# Vertical steel strut supporting balcony down into furnace pit
			var strut := MeshInstance3D.new()
			strut.mesh = _box_mesh(Vector3(0.42, 7.6, 0.42))
			strut.position = Vector3(float(sx) * (wall_x - 2.45), -5.0, bz)
			strut.material_override = dark_metal_mat
			root.add_child(strut)

			if bay_i % 2 == 0 and fan_packed is PackedScene:
				var fshroud := MeshInstance3D.new()
				fshroud.mesh = _torus_mesh(0.84, 1.04, 20)
				fshroud.rotation.z = PI * 0.5
				fshroud.position = Vector3(float(sx) * (wall_x - 0.48), 1.90, bz - bay_step * 0.5)
				fshroud.material_override = dark_metal_mat
				root.add_child(fshroud)

				var fmount := Node3D.new()
				fmount.position = Vector3(float(sx) * (wall_x - 0.50), 1.90, bz - bay_step * 0.5)
				fmount.rotation_degrees.y = -90.0 if float(sx) < 0.0 else 90.0
				fmount.scale = Vector3(0.66, 0.66, 0.66)
				root.add_child(fmount)
				var finst := (fan_packed as PackedScene).instantiate() as Node3D
				_strip_prop_collisions(finst)
				_disable_shadows_recursive(finst)
				var fan_mesh := finst.get_node_or_null("fan_002") as MeshInstance3D
				if fan_mesh != null:
					fan_mesh.position = Vector3(-0.034, 0.021, 0.0)
				var blade_mat := _make_mat(Color(0.56, 0.58, 0.62), 0.45, 0.56, Color.BLACK, 0.0, false, false, TEX_METAL_PLATE)
				for fc in finst.get_children():
					if fc is MeshInstance3D:
						(fc as MeshInstance3D).material_override = blade_mat
				fmount.add_child(finst)
				fan_nodes.append(finst)

			# Official Chisel Gauntlet wall cage lamp fixture with warm-white industrial tube
			var wall_fix: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "wall light fixture_001")
			if wall_fix != null:
				wall_fix.position = Vector3(float(sx) * (wall_x - 0.56), 3.18, bz - bay_step * 0.5)
				wall_fix.rotation_degrees = Vector3(0.0, 0.0 if float(sx) < 0.0 else 180.0, 0.0)
				wall_fix.scale = Vector3(0.85, 0.85, 0.85)
				root.add_child(wall_fix)
			var glow_tube := MeshInstance3D.new()
			glow_tube.mesh = _box_mesh(Vector3(0.08, 0.09, 0.62))
			glow_tube.position = Vector3(float(sx) * (wall_x - 0.68), 3.02, bz - bay_step * 0.5)
			glow_tube.material_override = wall_lamp_mat
			glow_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(glow_tube)

			# Grounded official Machine Party props sitting cleanly on top of the balcony (y = -0.88)
			if bay_i % 3 == 0:
				var barrel: Node3D = _instantiate_glb_prop(GLB_CHISEL_ART, "barrel")
				if barrel != null:
					barrel.position = Vector3(float(sx) * (wall_x - 1.55), -0.88, bz - 1.6)
					barrel.scale = Vector3(0.46, 0.56, 0.46)
					root.add_child(barrel)
				var cbox: Node3D = _instantiate_glb_prop(GLB_DINNER_SCENE, "cardboard box")
				if cbox != null:
					cbox.position = Vector3(float(sx) * (wall_x - 1.60), -0.88, bz - 3.2)
					cbox.rotation.y = 0.28 * float(sx)
					cbox.scale = Vector3(0.62, 0.62, 0.62)
					root.add_child(cbox)
			elif bay_i % 3 == 1:
				var trolley: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "desk trolley")
				if trolley != null:
					trolley.position = Vector3(float(sx) * (wall_x - 1.55), -0.96, bz - 2.3)
					trolley.rotation.y = (PI * 0.5 if float(sx) < 0.0 else -PI * 0.5) + 0.16
					trolley.scale = Vector3(0.56, 0.56, 0.56)
					root.add_child(trolley)
			elif debris_packed is PackedScene:
				var dinst := (debris_packed as PackedScene).instantiate() as Node3D
				_strip_prop_collisions(dinst)
				dinst.position = Vector3(float(sx) * (wall_x - 1.45), -0.82, bz - 2.1)
				dinst.rotation.y = float(bay_i) * 0.9
				dinst.scale = Vector3(0.52, 0.52, 0.52)
				root.add_child(dinst)

	# Far back foundry bulkhead wall behind Finish Gate
	var far_wall := MeshInstance3D.new()
	far_wall.mesh = _box_mesh(Vector3(24.0, 24.0, 1.0))
	far_wall.position = Vector3(0.0, 2.0, finish_z - 7.5)
	far_wall.material_override = metal_wall_b_mat
	root.add_child(far_wall)

	var far_door: Node3D = _instantiate_glb_prop(GLB_MG_PROPS, "cargo door")
	if far_door != null:
		far_door.position = Vector3(0.0, 0.0, finish_z - 6.6)
		far_door.scale = Vector3(0.85, 0.85, 0.85)
		root.add_child(far_door)

	# Under-deck steel support I-beams (flush below bridge rim, NO side guardrails blocking shove-offs!)
	for gx in [-2.74, 2.74]:
		var girder := MeshInstance3D.new()
		girder.mesh = _box_mesh(Vector3(0.24, 0.34, total_span_z - 6.5))
		girder.position = Vector3(float(gx), -0.34, mid_z)
		girder.material_override = heavy_rust_mat
		root.add_child(girder)

	# High suspension gantries & outer side cables (wide at x=+-3.85 clear of sideways shove-off arcs)
	for gan_i in range(4):
		var gz: float = start_z - 1.5 - float(gan_i) * 6.0
		var overhead_beam := MeshInstance3D.new()
		overhead_beam.mesh = _box_mesh(Vector3(16.0, 0.42, 0.42))
		overhead_beam.position = Vector3(0.0, 11.0, gz)
		overhead_beam.material_override = dark_metal_mat
		overhead_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(overhead_beam)
		for sx in [-3.85, 3.85]:
			var cable := MeshInstance3D.new()
			cable.mesh = _cyl_mesh(0.055, 0.055, 11.5, 8)
			cable.position = Vector3(float(sx), 5.2, gz)
			cable.material_override = dark_metal_mat
			cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cable)

	# ------------------------------------------------------------------
	# 4. Row 0: Start Deck Platform (collapses at t=6.5s!)
	# ------------------------------------------------------------------
	var row_visuals: Array = []
	var start_root := Node3D.new()
	start_root.name = "StartDeckRow0"
	start_root.position = Vector3(0.0, 0.0, start_z)
	root.add_child(start_root)

	var start_top := MeshInstance3D.new()
	start_top.mesh = _box_mesh(Vector3(float(cfg.START_WIDTH), 0.28, float(cfg.START_DEPTH)))
	start_top.position = Vector3(0.0, -0.14, 0.0)
	start_top.material_override = threadplate_mat
	start_root.add_child(start_top)

	var start_warn_mat := _make_mat(Color(0.86, 0.62, 0.16), 0.25, 0.55, Color(0.86, 0.45, 0.06), 0.25)
	var start_edge := MeshInstance3D.new()
	start_edge.mesh = _box_mesh(Vector3(float(cfg.START_WIDTH) + 0.12, 0.08, 0.22))
	start_edge.position = Vector3(0.0, 0.01, -float(cfg.START_DEPTH) * 0.5 + 0.11)
	start_edge.material_override = start_warn_mat
	start_root.add_child(start_edge)

	if stain_tex != null:
		_add_decal(start_root, stain_tex, Vector3(-1.4, 0.02, 0.2), Vector3(2.2, 0.4, 1.8), Color(0.18, 0.16, 0.14, 0.52), 0.3)
	if scorch_tex != null:
		_add_decal(start_root, scorch_tex, Vector3(1.6, 0.02, -0.2), Vector3(1.8, 0.4, 1.8), Color(0.18, 0.15, 0.14, 0.48), 1.2)

	row_visuals.append({
		"row_root": start_root,
		"base_pos": start_root.position,
		"warn_mats": [start_warn_mat],
		"plates": [],
	})

	# ------------------------------------------------------------------
	# 5. Rows 1..bridge_rows: Flush Continuous Hinged Twin Steel Plates (Zero Tripping Gap!)
	#    Separated visually by weathered yellow-black painted hazard stripes.
	# ------------------------------------------------------------------
	var pw: float = float(cfg.PLATE_WIDTH)
	var pd: float = float(cfg.PLATE_DEPTH)
	var pt: float = float(cfg.PLATE_THICKNESS)
	var half_w: float = (pw - 0.08) * 0.5
	var paint_black_mat := _make_mat(Color(0.14, 0.14, 0.15), 0.28, 0.80, Color.BLACK, 0.0, false, false, TEX_DARK_METAL)

	for r in range(1, bridge_rows + 1):
		var rz: float = float(cfg.row_center_z(r, bridge_rows))
		var row_node := Node3D.new()
		row_node.name = "BridgeRow_%d" % r
		row_node.position = Vector3(0.0, 0.0, rz)
		root.add_child(row_node)

		# Under-deck steel cross-tie beam positioned along the row seam (keeps broken trapdoor holes unobstructed!)
		var cross_bar := MeshInstance3D.new()
		cross_bar.mesh = _box_mesh(Vector3(5.6, 0.16, 0.20))
		cross_bar.position = Vector3(0.0, -pt - 0.08, pd * 0.5)
		cross_bar.material_override = dark_metal_mat
		row_node.add_child(cross_bar)

		# Row number stencil on outer edge below deck level
		for side_sign in [-1.0, 1.0]:
			var num_lbl := Label3D.new()
			num_lbl.text = "0%d" % r
			num_lbl.font_size = 20
			num_lbl.pixel_size = 0.0080
			num_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			num_lbl.modulate = Color(0.78, 0.72, 0.58)
			num_lbl.outline_modulate = Color.BLACK
			num_lbl.outline_size = 5
			if cjk_font != null:
				num_lbl.font = cjk_font
			num_lbl.position = Vector3(float(side_sign) * 3.12, -0.05, 0.0)
			row_node.add_child(num_lbl)

		var plates_arr: Array = []
		var row_warn_mats: Array = []
		for side_idx in range(2):
			var px: float = -float(cfg.LANE_HALF_X) if side_idx == 0 else float(cfg.LANE_HALF_X)
			var plate_root := Node3D.new()
			plate_root.name = "Plate_R%d_%s" % [r, "L" if side_idx == 0 else "R"]
			plate_root.position = Vector3(px, 0.0, 0.0)
			row_node.add_child(plate_root)

			# Slim industrial status LED material (unlit iron -> emerald safe -> pulsing red collapse)
			var led_mat := _make_mat(Color(0.24, 0.26, 0.28), 0.48, 0.62, Color.BLACK, 0.0)
			row_warn_mats.append(led_mat)

			# Flush recessed outer iron support frame (keeps top flat at y=0.0!)
			for fz in [-pd * 0.5 + 0.045, pd * 0.5 - 0.045]:
				var rail_fb := MeshInstance3D.new()
				rail_fb.mesh = _box_mesh(Vector3(pw, pt, 0.09))
				rail_fb.position = Vector3(0.0, -pt * 0.5, float(fz))
				rail_fb.material_override = heavy_rust_mat
				plate_root.add_child(rail_fb)

				# Weathered yellow-black hazard paint stripe marking row divider (zero physical bump)
				for seg_i in range(6):
					var stripe := MeshInstance3D.new()
					stripe.mesh = _box_mesh(Vector3((pw - 0.16) / 6.0, 0.012, 0.065))
					var sx_off: float = -pw * 0.5 + 0.08 + ((float(seg_i) + 0.5) * (pw - 0.16) / 6.0)
					stripe.position = Vector3(sx_off, 0.008, float(fz))
					stripe.material_override = hazard_amber_mat if ((seg_i + r) % 2 == 0) else paint_black_mat
					plate_root.add_child(stripe)

				# Slim industrial status LED bar inset just inside the hazard paint line
				var led_strip := MeshInstance3D.new()
				led_strip.mesh = _box_mesh(Vector3(pw - 0.26, 0.018, 0.045))
				led_strip.position = Vector3(0.0, 0.012, float(fz) * 0.88)
				led_strip.material_override = led_mat
				plate_root.add_child(led_strip)

			# Outer cliff edge yellow-black warning paint & inner lane center divider paint
			for hx in [-pw * 0.5 + 0.04, pw * 0.5 - 0.04]:
				var hinge_bar := MeshInstance3D.new()
				hinge_bar.mesh = _cyl_mesh(0.048, 0.048, pd - 0.04, 10)
				hinge_bar.rotation.x = PI * 0.5
				hinge_bar.position = Vector3(float(hx), -pt * 0.55, 0.0)
				hinge_bar.material_override = dark_metal_mat
				plate_root.add_child(hinge_bar)

				for seg_z in range(5):
					var edge_st := MeshInstance3D.new()
					edge_st.mesh = _box_mesh(Vector3(0.065, 0.012, (pd - 0.18) / 5.0))
					var sz_off: float = -pd * 0.5 + 0.09 + ((float(seg_z) + 0.5) * (pd - 0.18) / 5.0)
					edge_st.position = Vector3(float(hx), 0.008, sz_off)
					edge_st.material_override = hazard_amber_mat if (seg_z % 2 == 0) else paint_black_mat
					plate_root.add_child(edge_st)

				var side_led := MeshInstance3D.new()
				side_led.mesh = _box_mesh(Vector3(0.045, 0.018, pd - 0.26))
				side_led.position = Vector3(float(hx) * 0.89, 0.012, 0.0)
				side_led.material_override = led_mat
				plate_root.add_child(side_led)

			# Left hinged steel flap (flush at y=0, folds downward when fake plate breaks!)
			var left_pivot := Node3D.new()
			left_pivot.name = "LeftFlapPivot"
			left_pivot.position = Vector3(-pw * 0.5 + 0.04, -pt * 0.5, 0.0)
			plate_root.add_child(left_pivot)

			var left_flap := MeshInstance3D.new()
			left_flap.mesh = _box_mesh(Vector3(half_w, pt, pd - 0.14))
			left_flap.position = Vector3(half_w * 0.5, 0.0, 0.0)
			left_flap.material_override = threadplate_mat
			left_pivot.add_child(left_flap)

			var seam_l := MeshInstance3D.new()
			seam_l.mesh = _box_mesh(Vector3(0.05, pt + 0.01, pd - 0.18))
			seam_l.position = Vector3(half_w - 0.025, 0.006, 0.0)
			seam_l.material_override = rust_painted_mat
			left_pivot.add_child(seam_l)

			# Right hinged steel flap (flush at y=0)
			var right_pivot := Node3D.new()
			right_pivot.name = "RightFlapPivot"
			right_pivot.position = Vector3(pw * 0.5 - 0.04, -pt * 0.5, 0.0)
			plate_root.add_child(right_pivot)

			var right_flap := MeshInstance3D.new()
			right_flap.mesh = _box_mesh(Vector3(half_w, pt, pd - 0.14))
			right_flap.position = Vector3(-half_w * 0.5, 0.0, 0.0)
			right_flap.material_override = threadplate_mat
			right_pivot.add_child(right_flap)

			var seam_r := MeshInstance3D.new()
			seam_r.mesh = _box_mesh(Vector3(0.05, pt + 0.01, pd - 0.18))
			seam_r.position = Vector3(-half_w + 0.025, 0.006, 0.0)
			seam_r.material_override = rust_painted_mat
			right_pivot.add_child(seam_r)

			plates_arr.append({
				"plate_root": plate_root,
				"base_pos": plate_root.position,
				"left_pivot": left_pivot,
				"right_pivot": right_pivot,
				"rim_mat": led_mat,
				"hinge_angle": 0.0,
			})

		row_visuals.append({
			"row_root": row_node,
			"base_pos": row_node.position,
			"warn_mats": row_warn_mats,
			"plates": plates_arr,
		})

	# ------------------------------------------------------------------
	# 6. Weathered Industrial Vault Finish Gate Deck (Row bridge_rows + 1)
	# ------------------------------------------------------------------
	var finish_root := Node3D.new()
	finish_root.name = "FinishGoldenGate"
	finish_root.position = Vector3(0.0, 0.0, finish_z)
	root.add_child(finish_root)

	var fin_deck := MeshInstance3D.new()
	fin_deck.mesh = _box_mesh(Vector3(float(cfg.FINISH_WIDTH), 0.34, float(cfg.FINISH_DEPTH)))
	fin_deck.position = Vector3(0.0, -0.17, 0.0)
	fin_deck.material_override = threadplate_mat
	finish_root.add_child(fin_deck)

	if stain_tex != null:
		_add_decal(finish_root, stain_tex, Vector3(-1.5, 0.02, 0.2), Vector3(2.4, 0.4, 2.0), Color(0.20, 0.18, 0.16, 0.56), 0.5)
	if scorch_tex != null:
		_add_decal(finish_root, scorch_tex, Vector3(1.4, 0.02, -0.1), Vector3(2.0, 0.4, 2.0), Color(0.18, 0.16, 0.15, 0.50), 1.7)

	var fin_trim := MeshInstance3D.new()
	fin_trim.mesh = _box_mesh(Vector3(float(cfg.FINISH_WIDTH) + 0.16, 0.07, 0.24))
	fin_trim.position = Vector3(0.0, 0.02, float(cfg.FINISH_DEPTH) * 0.5 - 0.12)
	fin_trim.material_override = brass_gate_mat
	finish_root.add_child(fin_trim)

	# Heavy weathered rusted steel & muted brass victory gate arch
	for gx in [-2.95, 2.95]:
		var pillar := MeshInstance3D.new()
		pillar.mesh = _box_mesh(Vector3(0.56, 4.1, 0.56))
		pillar.position = Vector3(float(gx), 2.05, -0.25)
		pillar.material_override = heavy_rust_mat
		finish_root.add_child(pillar)

		var pillar_band := MeshInstance3D.new()
		pillar_band.mesh = _box_mesh(Vector3(0.64, 0.34, 0.64))
		pillar_band.position = Vector3(float(gx), 2.85, -0.25)
		pillar_band.material_override = brass_gate_mat
		finish_root.add_child(pillar_band)

		var base_pl := MeshInstance3D.new()
		base_pl.mesh = _box_mesh(Vector3(0.84, 0.42, 0.84))
		base_pl.position = Vector3(float(gx), 0.21, -0.25)
		base_pl.material_override = dark_metal_mat
		finish_root.add_child(base_pl)

	var arch_top := MeshInstance3D.new()
	arch_top.mesh = _box_mesh(Vector3(6.8, 0.72, 0.68))
	arch_top.position = Vector3(0.0, 4.05, -0.25)
	arch_top.material_override = brass_gate_mat
	finish_root.add_child(arch_top)

	var beacon_mat := _make_mat(Color(0.92, 0.66, 0.16), 0.20, 0.32, Color(0.95, 0.58, 0.10), 1.15)
	for bx in [-2.55, 0.0, 2.55]:
		var b_base := MeshInstance3D.new()
		b_base.mesh = _cyl_mesh(0.24, 0.28, 0.14, 12)
		b_base.position = Vector3(float(bx), 4.46, -0.25)
		b_base.material_override = dark_metal_mat
		finish_root.add_child(b_base)

		var b_node := MeshInstance3D.new()
		b_node.mesh = _cyl_mesh(0.18, 0.20, 0.24, 12)
		b_node.position = Vector3(float(bx), 4.62, -0.25)
		b_node.material_override = beacon_mat
		finish_root.add_child(b_node)

	var fin_sign := Label3D.new()
	fin_sign.name = "FinishGateSign"
	fin_sign.text = cfg.pick_loc("FINISH GATE", "终点金门", "終點金門")
	fin_sign.font_size = 40
	fin_sign.pixel_size = 0.0110
	fin_sign.modulate = Color(0.96, 0.90, 0.66)
	fin_sign.outline_modulate = Color(0.04, 0.03, 0.02)
	fin_sign.outline_size = 10
	if cjk_font != null:
		fin_sign.font = cjk_font
	fin_sign.position = Vector3(0.0, 4.05, 0.14)
	finish_root.add_child(fin_sign)

	return {
		"root": root,
		"row_visuals": row_visuals,
		"catwalk_spot": catwalk_spot,
		"finish_beacon_mat": beacon_mat,
		"molten_mat": molten_mat,
		"molten_core_mat": molten_core_mat,
		"fans": fan_nodes,
		"hazard_amber_mat": hazard_amber_mat,
	}


static func _customize_official_rig(rig: Node3D, slot_index: int, accent_color: Color, customization: Array, team_id: int = 0) -> Dictionary:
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
			var tex_idx: int = (team_id - 1) if (team_id >= 1 and team_id <= 4) else (absi(slot_index) % SUIT_TEXTURES.size())
			var suit_tex = load_optional(SUIT_TEXTURES[tex_idx])
			if suit_tex is Texture2D:
				suit_mat.albedo_texture = suit_tex as Texture2D
				suit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			# Preserve authentic weathered Machine Party jumpsuit textures without neon tint blowout
			suit_mat.albedo_color = Color.WHITE if (tex_idx < 5) else accent_color.lightened(0.20)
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

	var pose_mod: CatwalkPoseModifier = null
	if sk != null:
		pose_mod = CatwalkPoseModifier.new()
		pose_mod.name = "CatwalkPoseModifier"
		sk.add_child(pose_mod)

	var ap := rig.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap != null:
		var lib := AnimationLibrary.new()
		var idle_a = load_optional(ANIM_IDLE)
		if idle_a is Animation:
			var dup_i: Animation = (idle_a as Animation).duplicate()
			dup_i.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"idle", dup_i)
		var shoved_a = load_optional(ANIM_SHOVED)
		if shoved_a is Animation:
			var dup_s: Animation = (shoved_a as Animation).duplicate()
			dup_s.loop_mode = Animation.LOOP_NONE
			lib.add_animation(&"shoved", dup_s)
		var fall_a = load_optional(ANIM_FALLING)
		if fall_a is Animation:
			var dup_f: Animation = (fall_a as Animation).duplicate()
			dup_f.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"falling", dup_f)
		var death_a = load_optional(ANIM_DEATH)
		if death_a is Animation:
			var dup_d: Animation = (death_a as Animation).duplicate()
			dup_d.loop_mode = Animation.LOOP_NONE
			lib.add_animation(&"death", dup_d)
		# Check built-in running animation from main character2.glb
		var run_anim: Animation = null
		for raw_aname in ap.get_animation_list():
			var an: String = str(raw_aname).to_lower()
			if an == "running" or an.ends_with("/running"):
				run_anim = ap.get_animation(raw_aname)
				break
		if run_anim == null:
			var fb_run = load_optional(ANIM_RUN_FALLBACK)
			if fb_run is Animation:
				run_anim = fb_run as Animation
		if run_anim != null:
			var dup_r: Animation = run_anim.duplicate()
			dup_r.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(&"run", dup_r)
		if not lib.get_animation_list().is_empty():
			ap.add_animation_library(&"cs", lib)
			if lib.has_animation(&"idle"):
				ap.play(&"cs/idle")
				ap.advance(fmod(float(absi(slot_index)) * 0.67 + 0.15, 1.9))

	return {
		"mats": overlay_mats,
		"skeleton": sk,
		"anim_player": ap,
		"pose_modifier": pose_mod,
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open_tex,
		"eye_closed_tex": eye_closed_tex,
	}


static func _build_fallback_worker(slot_index: int, accent_color: Color) -> Dictionary:
	var body_root := Node3D.new()
	body_root.name = "FallbackWorker"
	var suit_mat := _make_mat(accent_color.lightened(0.22), 0.08, 0.78)
	var head_mat := _make_mat(Color(0.92, 0.78, 0.64), 0.05, 0.75)

	var torso := MeshInstance3D.new()
	torso.mesh = _box_mesh(Vector3(0.38, 0.56, 0.26))
	torso.position = Vector3(0.0, 0.72, 0.0)
	torso.material_override = suit_mat
	body_root.add_child(torso)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	head.mesh = sm
	head.position = Vector3(0.0, 1.18, 0.0)
	head.material_override = head_mat
	body_root.add_child(head)

	var hat_mat := _make_mat(Color(0.94, 0.68, 0.12) if slot_index % 2 == 0 else Color(0.18, 0.18, 0.22), 0.22, 0.62)
	var hat := MeshInstance3D.new()
	hat.mesh = _cyl_mesh(0.16, 0.22, 0.18, 12)
	hat.position = Vector3(0.0, 1.38, 0.0)
	hat.material_override = hat_mat
	body_root.add_child(hat)

	return {"node": body_root, "mats": [suit_mat]}


static func build_player_rig(
	parent: Node3D,
	slot_index: int,
	net_id: int,
	accent_color: Color,
	nickname: String,
	customization: Array,
	team_tag: String,
	is_local: bool,
	player_count: int = 4,
	team_id: int = 0
) -> Dictionary:
	ensure_game_pck_mounted()
	var cjk_font: Font = load_cjk_terminal_font()

	var root := Node3D.new()
	root.name = "CatwalkPlayer_%d" % net_id
	if parent != null:
		parent.add_child(root)

	if is_local:
		root.add_to_group(&"mpm_local_player")
		root.set_meta(&"mpm_local_player", true)

	# Ground shadow disc
	var shadow := MeshInstance3D.new()
	shadow.name = "FootShadow"
	shadow.mesh = _cyl_mesh(0.32, 0.32, 0.014, 14)
	shadow.position = Vector3(0.0, 0.012, 0.0)
	shadow.material_override = _make_mat(Color(0.02, 0.02, 0.03, 0.65), 0.0, 0.95, Color.BLACK, 0.0, true, true)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

	# Subtle industrial foot ring: shown in team mode (team color) & for local YOU in FFA (no neon clutter!)
	var show_foot_ring: bool = (team_id > 0) or is_local
	var ring_col: Color = accent_color if team_id > 0 else Color(0.96, 0.78, 0.28)
	var foot_ring_mat := _make_mat(Color(ring_col.r, ring_col.g, ring_col.b, 0.68), 0.1, 0.5, ring_col, 0.35, true, true)
	var foot_ring := MeshInstance3D.new()
	foot_ring.name = "FootCollarRing"
	foot_ring.mesh = _torus_mesh(0.32, 0.38, 22)
	foot_ring.scale = Vector3(1.0, 0.14, 1.0)
	foot_ring.position = Vector3(0.0, 0.025, 0.0)
	foot_ring.material_override = foot_ring_mat
	foot_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foot_ring.visible = show_foot_ring
	root.add_child(foot_ring)

	# Spawn shield ring (glows bright cyan during 0.8s post-respawn immunity)
	var shield_mat := _make_mat(Color(0.34, 0.92, 1.0, 0.85), 0.0, 0.2, Color(0.34, 0.92, 1.0), 2.4, true, true)
	var shield_ring := MeshInstance3D.new()
	shield_ring.name = "SpawnShieldRing"
	shield_ring.mesh = _torus_mesh(0.40, 0.48, 22)
	shield_ring.scale = Vector3(1.0, 0.20, 1.0)
	shield_ring.position = Vector3(0.0, 0.18, 0.0)
	shield_ring.material_override = shield_mat
	shield_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield_ring.visible = false
	root.add_child(shield_ring)

	# Character body pivot (handles jump lean, kick lunge, and furnace tumble!)
	var body_root := Node3D.new()
	body_root.name = "BodyRoot"
	root.add_child(body_root)

	var char_mats: Array = []
	var sk: Skeleton3D = null
	var ap: AnimationPlayer = null
	var pose_mod: CatwalkPoseModifier = null
	var eye_mat: StandardMaterial3D = null
	var eye_open_tex: Texture2D = null
	var eye_closed_tex: Texture2D = null

	var official_packed = load_optional(GLB_PLAYER)
	if official_packed is PackedScene:
		var inst := (official_packed as PackedScene).instantiate() as Node3D
		inst.name = "OfficialWorkerRig"
		# main character2.glb natively faces -Z (straight down our catwalk toward Finish Gate!)
		inst.rotation_degrees.y = 0.0
		inst.scale = Vector3(0.34, 0.34, 0.34)
		body_root.add_child(inst)
		var res: Dictionary = _customize_official_rig(inst, slot_index, accent_color, customization, team_id)
		char_mats = res["mats"] as Array
		sk = res.get("skeleton", null) as Skeleton3D
		ap = res.get("anim_player", null) as AnimationPlayer
		pose_mod = res.get("pose_modifier", null) as CatwalkPoseModifier
		eye_mat = res.get("eye_mat", null) as StandardMaterial3D
		eye_open_tex = res.get("eye_open_tex", null) as Texture2D
		eye_closed_tex = res.get("eye_closed_tex", null) as Texture2D
	else:
		var fb: Dictionary = _build_fallback_worker(slot_index, accent_color)
		body_root.add_child(fb["node"] as Node3D)
		char_mats = fb["mats"] as Array

	# Staggered fixed-size overhead nameplate (higher on -Z front slots, lower on +Z back slots so 8P never overlaps!)
	var dense: bool = player_count >= 5
	var slot_staggers: Array = [0.28, 0.14, 0.14, 0.04, -0.06, 0.04, -0.10, -0.10]
	var y_stagger: float = float(slot_staggers[posmod(slot_index, 8)]) if dense else (0.14 if (slot_index % 2 == 1) else 0.0)
	var name_lbl := Label3D.new()
	name_lbl.name = "PlayerNameLabel"
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.no_depth_test = true
	name_lbl.fixed_size = true
	name_lbl.font_size = 15 if dense else 16
	name_lbl.pixel_size = 0.00090 if dense else 0.00105
	name_lbl.modulate = accent_color.lightened(0.42)
	name_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	name_lbl.outline_size = 6
	if cjk_font != null:
		name_lbl.font = cjk_font
	var prefix: String = "" if team_tag.is_empty() else ("%s " % team_tag)
	name_lbl.text = "%s%s $0" % [prefix, nickname]
	name_lbl.position = Vector3(0.0, 1.56 + y_stagger, 0.0)
	root.add_child(name_lbl)

	# Overhead floating comedy popup (+$30 开路先锋 / +$40 肉垫探路 / STUNNED!)
	var pop_lbl := Label3D.new()
	pop_lbl.name = "PopupLabel"
	pop_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop_lbl.no_depth_test = true
	pop_lbl.fixed_size = true
	pop_lbl.font_size = 18 if dense else 20
	pop_lbl.pixel_size = 0.00110 if dense else 0.00128
	pop_lbl.modulate = Color(1.0, 0.88, 0.28)
	pop_lbl.outline_modulate = Color(0.02, 0.02, 0.02)
	pop_lbl.outline_size = 7
	if cjk_font != null:
		pop_lbl.font = cjk_font
	pop_lbl.text = ""
	pop_lbl.position = Vector3(0.0, 1.94 + y_stagger, 0.0)
	root.add_child(pop_lbl)

	return {
		"root": root,
		"body_root": body_root,
		"shadow": shadow,
		"foot_ring": foot_ring,
		"foot_ring_enabled": show_foot_ring,
		"foot_ring_mat": foot_ring_mat,
		"shield_ring": shield_ring,
		"name_label": name_lbl,
		"popup_label": pop_lbl,
		"char_mats": char_mats,
		"skeleton": sk,
		"anim_player": ap,
		"pose_modifier": pose_mod,
		"eye_mat": eye_mat,
		"eye_open_tex": eye_open_tex,
		"eye_closed_tex": eye_closed_tex,
		"cur_anim": "idle",
		"blink_timer": 1.0 + fmod(float(absi(slot_index)) * 0.79, 2.2),
		"base_name_y": 1.56 + y_stagger,
		"base_pop_y": 1.94 + y_stagger,
	}
