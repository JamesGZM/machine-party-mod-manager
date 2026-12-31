extends RefCounted

## Deterministic headless --self-test and 4-scene screenshot staging
## (4P FFA, 8P FFA, 2v2 Team, Climax Power-Shove Into Snapped Fake Plate)
## for Catwalk Shove (脆皮钢桥) — Continuous WASD + Space Power Shove.


func _fail(stage: Node3D, msg: String) -> void:
	push_error("CATWALK_SHOVE_SELF_TEST_FAIL: " + msg)
	stage.get_tree().quit(1)


func _expect(stage: Node3D, cond: bool, msg: String) -> bool:
	if not cond:
		_fail(stage, msg)
		return false
	return true


func stage_screenshot_scene(stage: Node3D, scene_tag: String, team_mode: bool) -> void:
	var cfg = stage.C
	var tag: String = scene_tag
	if tag.is_empty():
		tag = "team" if team_mode else ("8p" if stage._player_order.size() >= 7 else "4p")

	stage._phase = stage.PH_RACE
	stage._phase_timer = 0.0
	stage._you_marker_timer = 0.0
	stage._race_elapsed = 10.8
	if stage._hud != null:
		stage._hud.set_countdown("", false)

	var br: int = stage._bridge_rows
	var fin_r: int = stage._finish_row
	var nids: Array = stage._player_order

	if tag == "climax":
		# High-drama freeze-frame: Local Player on Row 3 Right front-left corner lunging in
		# two-handed Machine Party POWER SHOVE toward Row 4 Left; Row 4 Left FAKE plate snaps
		# open along center hinge with flying scrap & Bot 1 plunges headfirst into the furnace!
		for r in range(1, br + 1):
			var ri: Dictionary = stage._rows_state[r] as Dictionary
			ri["safe_side"] = 1
		(stage._rows_state[0] as Dictionary)["warn_state"] = int(cfg.ROW_COLLAPSED)
		(stage._rows_state[0] as Dictionary)["collapse_anim"] = 1.0
		(stage._rows_state[1] as Dictionary)["warn_state"] = int(cfg.ROW_WARNING)
		(stage._rows_state[2] as Dictionary)["revealed_safe"] = 0
		(stage._rows_state[3] as Dictionary)["revealed_safe"] = 1
		(stage._rows_state[4] as Dictionary)["safe_side"] = 1
		(stage._rows_state[4] as Dictionary)["revealed_safe"] = 1
		(stage._rows_state[4] as Dictionary)["broken_left"] = true

		# Local player lunging forward-left in full two-handed shove extension
		var p0: Dictionary = stage._players[int(nids[0])] as Dictionary
		var r3_c: Vector3 = cfg.plate_center(3, 1, br) as Vector3
		p0["row"] = 3
		p0["side"] = 1
		p0["state"] = int(cfg.ST_RUN)
		p0["pos"] = Vector3(0.42, 0.0, r3_c.z - 0.65)
		p0["vel"] = Vector3(-1.4, 0.0, -2.0)
		p0["yaw"] = 0.62
		p0["shove_anim_timer"] = 0.16
		p0["shove_cd"] = 0.95
		p0["score"] = 100
		p0["popup_text"] = cfg.pick_loc("MEAT-SHIELD +$40!", "肉垫探路 +$40!", "肉墊探路 +$40!")
		p0["popup_color"] = Color(1.0, 0.86, 0.22)
		p0["popup_timer"] = 1.5

		# Victim tumbling headfirst through snapped Row 4 Left trapdoor toward molten abyss!
		if nids.size() >= 2:
			var p1: Dictionary = stage._players[int(nids[1])] as Dictionary
			var snap_c: Vector3 = cfg.plate_center(4, 0, br) as Vector3
			p1["row"] = 4
			p1["side"] = 0
			p1["state"] = int(cfg.ST_FALLING)
			p1["state_timer"] = 0.36
			p1["from_pos"] = snap_c
			p1["pos"] = Vector3(snap_c.x, -0.34, snap_c.z)
			p1["yaw"] = 0.45
			p1["score"] = 30
			p1["popup_text"] = cfg.pick_loc("AAAHHH!", "啊——!", "啊——!")
			p1["popup_color"] = Color(1.0, 0.36, 0.18)
			p1["popup_timer"] = 1.3

		# Bot 2 sprinting straight onto revealed Row 4 Right safe plate, Bot 3 trailing on Row 3 Right
		if nids.size() >= 3:
			var p2: Dictionary = stage._players[int(nids[2])] as Dictionary
			var r4_r: Vector3 = cfg.plate_center(4, 1, br) as Vector3
			p2["row"] = 4
			p2["side"] = 1
			p2["state"] = int(cfg.ST_RUN)
			p2["pos"] = Vector3(r4_r.x + 0.35, 0.0, r4_r.z + 0.35)
			p2["vel"] = Vector3(0.0, 0.0, -4.4)
			p2["yaw"] = 0.0
			p2["score"] = 60
		if nids.size() >= 4:
			var p3: Dictionary = stage._players[int(nids[3])] as Dictionary
			p3["row"] = 3
			p3["side"] = 1
			p3["state"] = int(cfg.ST_RUN)
			p3["pos"] = Vector3(r3_c.x + 0.55, 0.0, r3_c.z + 0.55)
			p3["vel"] = Vector3(-0.3, 0.0, -3.5)
			p3["yaw"] = 0.12
			p3["score"] = 30

		stage._cam_focus_z = (p0["pos"] as Vector3).z
		stage._set_banner_local(
			cfg.pick_loc(
				"%s SHOVED %s INTO THE FURNACE! (+$40)" % [str(p0["nickname"]), str((stage._players[int(nids[1])] as Dictionary)["nickname"])],
				"%s 一把推飞 %s 探路! (+$40 肉垫探路!)" % [str(p0["nickname"]), str((stage._players[int(nids[1])] as Dictionary)["nickname"])],
				"%s 一把推飛 %s 探路! (+$40 肉墊探路!)" % [str(p0["nickname"]), str((stage._players[int(nids[1])] as Dictionary)["nickname"])]
			),
			Color(1.0, 0.78, 0.22),
			3.0
		)
		stage._animate_visuals(0.0)
		if stage._fx_pool != null:
			var shove_fx_pos: Vector3 = (p0["pos"] as Vector3) + Vector3(-0.35, 0.0, -0.45)
			var snap_pos: Vector3 = cfg.plate_center(4, 0, br) as Vector3
			stage._fx_pool.trigger_shove_burst(shove_fx_pos, 0.62)
			stage._fx_pool.trigger_plate_snap(snap_pos)
			stage._fx_pool.trigger_furnace_splash(snap_pos)
			stage._fx_pool.trigger_gold_fountain(p0["pos"] as Vector3)
			stage._fx_pool.tick(0.08)
		stage._animate_visuals(0.04)
		return

	if tag == "8p":
		# 8P FFA: workers crowding and weaving continuously across flush twin plates with zero clipping!
		(stage._rows_state[0] as Dictionary)["warn_state"] = int(cfg.ROW_COLLAPSED)
		(stage._rows_state[0] as Dictionary)["collapse_anim"] = 1.0
		(stage._rows_state[1] as Dictionary)["warn_state"] = int(cfg.ROW_WARNING)
		(stage._rows_state[2] as Dictionary)["revealed_safe"] = 0
		(stage._rows_state[2] as Dictionary)["broken_right"] = true
		(stage._rows_state[3] as Dictionary)["revealed_safe"] = 1
		(stage._rows_state[3] as Dictionary)["broken_left"] = true
		(stage._rows_state[4] as Dictionary)["revealed_safe"] = 0

		for i in range(nids.size()):
			var nid: int = int(nids[i])
			var p: Dictionary = stage._players[nid] as Dictionary
			if i < 6:
				p["row"] = 3
				p["side"] = 1
				p["state"] = int(cfg.ST_RUN)
				p["pos"] = cfg.slot_world_pos(3, 1, i, br) as Vector3
				p["vel"] = Vector3(0.0, 0.0, -3.8 if i % 2 == 0 else -1.6)
				p["yaw"] = 0.20 if i == 0 else (-0.15 if i % 2 == 1 else 0.05)
				p["score"] = 30 * ((i + 1) % 3)
				if i == 0:
					p["spawn_shield"] = 0.65
			elif i == 6:
				p["row"] = 4
				p["side"] = 0
				p["state"] = int(cfg.ST_RUN)
				p["pos"] = cfg.slot_world_pos(4, 0, 0, br) as Vector3
				p["vel"] = Vector3(0.0, 0.0, -4.4)
				p["score"] = 90
				p["popup_text"] = cfg.pick_loc("TRAILBLAZER +$30!", "开路先锋 +$30!", "開路先鋒 +$30!")
				p["popup_color"] = Color(0.42, 1.0, 0.56)
				p["popup_timer"] = 1.4
			else:
				# Diagonal corner crossover right across the flush seam from Row 3 Right -> Row 4 Left!
				var border_z: float = float(cfg.row_z_min(3, br))
				p["row"] = 4
				p["side"] = 0
				p["state"] = int(cfg.ST_RUN)
				p["pos"] = Vector3(-0.08, 0.0, border_z - 0.14)
				p["vel"] = Vector3(-2.6, 0.0, -3.4)
				p["yaw"] = 0.65
				p["score"] = 60
		stage._cam_focus_z = float(cfg.row_center_z(3, br))
		stage._set_banner_local(cfg.pick_loc("8-PLAYER STEEL BRIDGE CHAOS!", "8 人挤爆脆皮钢桥 · 推搡抢位!", "8 人擠爆脆皮鋼橋 · 推搡搶位!"), Color(1.0, 0.84, 0.28), 3.0)
		stage._animate_visuals(0.0)
		stage._animate_visuals(0.04)
		return

	if tag == "team":
		# 2v2 Team Showdown near rows 5-7 & Finish Golden Gate with +15% teammate speed boost + 8s sprint!
		stage._race_elapsed = 25.4
		stage._finish_countdown_active = true
		stage._finish_countdown = 6.2
		for r in range(0, 4):
			(stage._rows_state[r] as Dictionary)["warn_state"] = int(cfg.ROW_COLLAPSED)
			(stage._rows_state[r] as Dictionary)["collapse_anim"] = 1.0
		(stage._rows_state[4] as Dictionary)["warn_state"] = int(cfg.ROW_WARNING)
		(stage._rows_state[5] as Dictionary)["revealed_safe"] = 0
		(stage._rows_state[5] as Dictionary)["broken_right"] = true
		(stage._rows_state[6] as Dictionary)["revealed_safe"] = 1
		(stage._rows_state[7] as Dictionary)["revealed_safe"] = 0

		if nids.size() >= 4:
			var r1: Dictionary = stage._players[int(nids[0])] as Dictionary
			r1["row"] = 6
			r1["side"] = 1
			r1["state"] = int(cfg.ST_RUN)
			r1["pos"] = cfg.slot_world_pos(6, 1, 1, br) as Vector3
			r1["vel"] = Vector3(-1.4, 0.0, -5.0)
			r1["yaw"] = 0.28
			r1["score"] = 70

			var r2: Dictionary = stage._players[int(nids[1])] as Dictionary
			r2["row"] = fin_r
			r2["side"] = 0
			r2["state"] = int(cfg.ST_FINISHED)
			r2["finish_rank"] = 1
			r2["pos"] = cfg.slot_world_pos(fin_r, 0, 2, br) as Vector3
			r2["yaw"] = PI
			r2["score"] = 180
			r2["popup_text"] = cfg.pick_loc("#1 +$120!", "第1名 +$120!", "第1名 +$120!")
			r2["popup_color"] = Color(1.0, 0.90, 0.28)
			r2["popup_timer"] = 1.6

			var b1: Dictionary = stage._players[int(nids[2])] as Dictionary
			b1["row"] = 6
			b1["side"] = 1
			b1["state"] = int(cfg.ST_STUNNED)
			b1["pos"] = cfg.slot_world_pos(6, 1, 5, br) as Vector3
			b1["score"] = 60
			b1["popup_text"] = cfg.pick_loc("SHOVED!", "被推飞!", "被推飛!")
			b1["popup_color"] = Color(1.0, 0.42, 0.24)
			b1["popup_timer"] = 1.2

			var b2: Dictionary = stage._players[int(nids[3])] as Dictionary
			b2["row"] = 7
			b2["side"] = 0
			b2["state"] = int(cfg.ST_RUN)
			b2["pos"] = cfg.slot_world_pos(7, 0, 1, br) as Vector3
			b2["vel"] = Vector3(0.0, 0.0, -4.5)
			b2["score"] = 90

			stage._cam_focus_z = float(cfg.row_center_z(6, br))
			stage._set_banner_local(cfg.pick_loc("RED FINISHED #1! TEAM +15% SPEED!", "红队率先冲线! 队友获得 +15% 疾跑!", "紅隊率先衝線! 隊友獲得 +15% 疾跑!"), Color(1.0, 0.42, 0.36), 3.0)
			stage._animate_visuals(0.0)
			if stage._fx_pool != null:
				stage._fx_pool.trigger_gold_fountain(r2["pos"] as Vector3)
				stage._fx_pool.tick(0.06)
			stage._animate_visuals(0.04)
		return

	# Default: 4P FFA active mid-race showcasing flush yellow-black striped twin plates + continuous running!
	(stage._rows_state[0] as Dictionary)["warn_state"] = int(cfg.ROW_COLLAPSED)
	(stage._rows_state[0] as Dictionary)["collapse_anim"] = 1.0
	(stage._rows_state[1] as Dictionary)["warn_state"] = int(cfg.ROW_WARNING)
	(stage._rows_state[2] as Dictionary)["revealed_safe"] = 0
	(stage._rows_state[2] as Dictionary)["broken_right"] = true
	(stage._rows_state[3] as Dictionary)["revealed_safe"] = 1

	for i in range(nids.size()):
		var nid: int = int(nids[i])
		var p: Dictionary = stage._players[nid] as Dictionary
		if i == 0:
			var c3r: Vector3 = cfg.plate_center(3, 1, br) as Vector3
			p["row"] = 3
			p["side"] = 1
			p["state"] = int(cfg.ST_RUN)
			p["pos"] = Vector3(c3r.x - 0.35, 0.0, c3r.z - 0.25)
			p["vel"] = Vector3(0.0, 0.0, -3.6)
			p["yaw"] = 0.14
			p["score"] = 60
		elif i == 1:
			var c3r2: Vector3 = cfg.plate_center(3, 1, br) as Vector3
			p["row"] = 3
			p["side"] = 1
			p["state"] = int(cfg.ST_RUN)
			p["pos"] = Vector3(c3r2.x - 0.10, 0.0, c3r2.z - 0.92)
			p["vel"] = Vector3(0.0, 0.0, -1.8)
			p["yaw"] = -0.10
			p["score"] = 30
		elif i == 2:
			var c4l: Vector3 = cfg.plate_center(4, 0, br) as Vector3
			p["row"] = 4
			p["side"] = 0
			p["state"] = int(cfg.ST_RUN)
			p["pos"] = Vector3(c4l.x + 0.45, 0.0, c4l.z + 0.50)
			p["vel"] = Vector3(-1.5, 0.0, -4.1)
			p["yaw"] = 0.36
			p["score"] = 40
		else:
			p["row"] = 2
			p["side"] = 0
			p["state"] = int(cfg.ST_RUN)
			p["pos"] = cfg.slot_world_pos(2, 0, 1, br) as Vector3
			p["vel"] = Vector3(1.2, 0.0, -4.0)
			p["yaw"] = -0.30
			p["score"] = 0

	stage._cam_focus_z = float(cfg.row_center_z(3, br))
	stage._set_banner_local(cfg.pick_loc("BACK ROW COLLAPSING — RUN OR SHOVE!", "后排钢桥塌陷中 — 快冲或把人推去探路!", "後排鋼橋塌陷中 — 快衝或把人推去探路!"), Color(1.0, 0.78, 0.26), 3.0)
	stage._animate_visuals(0.0)
	stage._animate_visuals(0.04)


func run_self_tests(stage: Node3D) -> void:
	stage._load_helpers()
	var cfg = stage.C

	# ------------------------------------------------------------------
	# 1. Adaptive Bridge Length (6 vs 7), Anti-Streak <= 4, Flush Geometry & 8-Slot Bounds
	# ------------------------------------------------------------------
	if not _expect(stage, int(cfg.bridge_rows_for_count(2)) == 6 and int(cfg.bridge_rows_for_count(3)) == 6, "2-3 players must use 6 bridge rows"):
		return
	if not _expect(stage, int(cfg.bridge_rows_for_count(4)) == 7 and int(cfg.bridge_rows_for_count(8)) == 7, "4-8 players must use 7 bridge rows"):
		return
	if not _expect(stage, is_equal_approx(float(cfg.PLATE_WIDTH), float(cfg.LANE_HALF_X) * 2.0) and is_equal_approx(float(cfg.PLATE_DEPTH), float(cfg.ROW_STEP_Z)), "Twin steel plates must lie flush edge-to-edge and row-to-row with zero gaps"):
		return

	var test_rng := RandomNumberGenerator.new()
	for s_i in range(40):
		test_rng.seed = 1000 + s_i * 37
		var sides: Array = cfg.generate_safe_sides(7, test_rng) as Array
		if not _expect(stage, sides.size() == 7, "generate_safe_sides must produce 7 rows"):
			return
		var streak: int = 1
		for k in range(1, sides.size()):
			if int(sides[k]) == int(sides[k - 1]):
				streak += 1
				if not _expect(stage, streak <= 4, "safe_sides must never exceed 4 consecutive identical sides"):
					return
			else:
				streak = 1

	var offsets: Array = cfg.PLATE_SLOT_OFFSETS as Array
	if not _expect(stage, offsets.size() == 8, "Plate must define 8 respawn slots"):
		return
	for i in range(8):
		var pi: Vector3 = offsets[i] as Vector3
		for j in range(i + 1, 8):
			var pj: Vector3 = offsets[j] as Vector3
			if not _expect(stage, pi.distance_to(pj) >= 0.60, "Plate slots %d & %d must be >= 0.60m apart" % [i, j]):
				return

	# ------------------------------------------------------------------
	# 2. Continuous WASD Movement (4.6 m/s), Outer-Edge Guard Damping & 0.32m Diagonal Support
	# ------------------------------------------------------------------
	var roster_4p := [
		{"id": 0, "network_id": 1, "nickname": "P1", "team_id": 0, "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "P2", "team_id": 0, "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "P3", "team_id": 0, "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "P4", "team_id": 0, "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_LEFT)
	stage.set_row_safe_side_for_test(2, cfg.SIDE_RIGHT)

	# Anti-cheat snapshot check BEFORE revealing Row 1
	var snap0: Dictionary = stage.get_network_snapshot_for_test()
	var r1_pub: Dictionary = (snap0["rows"] as Array)[1] as Dictionary
	if not _expect(stage, not r1_pub.has("safe_side") and int(r1_pub["revealed_safe"]) == -1, "Network snapshot must NEVER leak safe_side on unrevealed rows"):
		return

	# Move P1 smoothly onto Row 1 Left (real) via WASD W (-Z) -> reveals safe & awards +$30 Trailblazer once
	stage.place_player_for_test(1, Vector3(-1.30, 0.0, -1.00), 0.0)
	stage.set_player_input_for_test(1, Vector2(0.0, -1.0), false)
	for _w1 in range(12): # 0.6s -> ~2.5m forward onto Row 1 Left
		stage.step_simulation(0.05)
	var p1_s: Dictionary = stage.get_player_state(1)
	if not _expect(stage, int(p1_s["row"]) == 1 and int(p1_s["score"]) == 30 and int(stage.get_row_state(1)["revealed_safe"]) == int(cfg.SIDE_LEFT), "Walking onto unknown real plate must reveal safe side and grant +$30 Trailblazer"):
		return
	if not _expect(stage, (p1_s["vel"] as Vector3).length() >= 4.4 and (p1_s["vel"] as Vector3).length() <= 4.7, "Continuous WASD running speed must settle at 4.6 m/s"):
		return

	# Outer-edge guard damping: walking voluntarily straight toward -X outer cliff on Row 1 Left must NOT slip off!
	stage.set_player_input_for_test(1, Vector2(-1.0, 0.0), false)
	for _w2 in range(25): # 1.25s holding A toward left abyss
		stage.step_simulation(0.05)
	p1_s = stage.get_player_state(1)
	if not _expect(stage, int(p1_s["state"]) == int(cfg.ST_RUN) and absf((p1_s["pos"] as Vector3).x) <= float(cfg.OUTER_EDGE_WALK_CLAMP_X) + 0.02, "Voluntary walking toward outer bridge edge must be damped & clamped safely inside bridge"):
		return

	# Forgiving 0.32m diagonal support: break Row 1 Right & Row 2 Left, then cross diagonally through shared corner!
	(stage._rows_state[1] as Dictionary)["broken_right"] = true
	(stage._rows_state[2] as Dictionary)["broken_left"] = true
	(stage._rows_state[2] as Dictionary)["revealed_safe"] = int(cfg.SIDE_RIGHT)
	var seam_z: float = float(cfg.row_z_min(1, stage._bridge_rows)) # border between Row 1 and Row 2
	# Even straddling 0.20m into the broken corner (-0.20, seam_z - 0.20) stays supported by 0.32m foot radius!
	stage.place_player_for_test(1, Vector3(-0.20, 0.0, seam_z - 0.20), -0.78)
	stage.set_player_input_for_test(1, Vector2(1.0, -1.0).normalized(), false)
	for _wd in range(10):
		stage.step_simulation(0.05)
	p1_s = stage.get_player_state(1)
	if not _expect(stage, int(p1_s["state"]) == int(cfg.ST_RUN) and int(p1_s["row"]) == 2 and (p1_s["pos"] as Vector3).x > 0.3, "Diagonal crossing between adjacent real plates must stay supported via 0.32m radius without falling into cracks"):
		return

	# ------------------------------------------------------------------
	# 3. Fake Plate 0.15s Tremble Fuse -> Hinge Snap -> Fall -> 1.6s Respawn + 0.8s Shield
	# ------------------------------------------------------------------
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_RIGHT) # Row 1 Left is FAKE!
	var fake_c: Vector3 = cfg.plate_center(1, cfg.SIDE_LEFT, stage._bridge_rows) as Vector3
	stage.place_player_for_test(1, fake_c, 0.0)
	(stage._players[1] as Dictionary)["score"] = 30
	stage.step_simulation(0.05) # triggers 0.15s fuse!
	if not _expect(stage, float(stage.get_row_state(1)["fuse_left"]) > 0.0 and not bool(stage.get_row_state(1)["broken_left"]) and int(stage.get_player_state(1)["state"]) == int(cfg.ST_RUN), "Stepping on fake plate must start 0.15s tremble fuse before snapping"):
		return
	for _fs in range(4): # +0.20s -> snaps open!
		stage.step_simulation(0.05)
	var r1_brk: Dictionary = stage.get_row_state(1)
	if not _expect(stage, bool(r1_brk["broken_left"]) and int(r1_brk["revealed_safe"]) == int(cfg.SIDE_RIGHT) and int(stage.get_player_state(1)["state"]) == int(cfg.ST_FALLING), "After 0.15s fuse, fake plate must snap open, reveal opposite plate safe, and drop player"):
		return
	for _rp in range(34): # 1.70s -> chute respawn with 0.8s shield keeping $30!
		stage.step_simulation(0.05)
	p1_s = stage.get_player_state(1)
	if not _expect(stage, int(p1_s["state"]) == int(cfg.ST_RUN) and int(p1_s["score"]) == 30 and float(p1_s["spawn_shield"]) > 0.5, "1.6s chute respawn must restore ST_RUN, retain $30 score, and grant 0.8s spawn shield"):
		return

	# ------------------------------------------------------------------
	# 4. Vanilla-Feel Space Power Shove (1.55m / 110deg Cone, 7.8 m/s Slide, 0.55s Stun,
	#    2.5s Attribution +$40 Front Fake Plate, +$40 Side Cliff Bypass, +$30 Real Boost)
	# ------------------------------------------------------------------
	# Case A: Front shove pushes P2 across border onto FAKE Row 1 Left -> +$40 Meat-Shield!
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_RIGHT) # Row 1 Left is FAKE!
	stage.place_player_for_test(1, Vector3(-1.30, 0.0, -0.50), 0.0) # facing -Z
	stage.place_player_for_test(2, Vector3(-1.30, 0.0, -1.25), 0.0) # 0.75m ahead in cone
	stage.place_player_for_test(3, Vector3(-1.30, 0.0, +0.40), 0.0) # behind P1 -> must NOT be hit!
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	var p2_sh: Dictionary = stage.get_player_state(2)
	var p3_sh: Dictionary = stage.get_player_state(3)
	if not _expect(stage, int(p2_sh["state"]) == int(cfg.ST_STUNNED) and (p2_sh["shove_vel"] as Vector3).length() > 6.5 and float(stage.get_player_state(1)["shove_cd"]) > 1.0, "Space shove must stun enemy in 1.55m/110deg cone with 7.8 m/s slide impulse and 1.2s CD"):
		return
	if not _expect(stage, int(p3_sh["state"]) == int(cfg.ST_RUN), "Space shove must NOT hit players behind the shover"):
		return
	for _sa in range(16): # 0.80s: P2 slides onto Row 1 Left fake plate -> 0.15s fuse -> drops -> P1 +$40!
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(1)["score"]) == 40 and int(stage.get_player_state(1)["shove_kills"]) == 1 and int(stage.get_player_state(2)["state"]) == int(cfg.ST_FALLING), "Shoving rival forward onto fake plate must credit +$40 Meat-Shield within 2.5s window"):
		return

	# Case B: Sideways shove ignores outer-edge guard damping and launches rival straight off side cliff -> +$40!
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_LEFT)
	(stage._rows_state[1] as Dictionary)["revealed_safe"] = int(cfg.SIDE_LEFT)
	(stage._rows_state[1] as Dictionary)["trailblazer_claimed"] = true
	var r1_l: Vector3 = cfg.plate_center(1, cfg.SIDE_LEFT, stage._bridge_rows) as Vector3
	stage.place_player_for_test(3, Vector3(-0.75, 0.0, r1_l.z), PI * 0.5) # facing -X (left cliff!)
	stage.place_player_for_test(4, Vector3(-1.55, 0.0, r1_l.z), 0.0) # 0.80m to the left
	stage.set_player_input_for_test(3, Vector2(-1.0, 0.0), true)
	stage.step_simulation(0.05)
	for _sb in range(14): # 0.70s sideways slide straight off x = -2.60 cliff!
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(4)["state"]) == int(cfg.ST_FALLING) and int(stage.get_player_state(3)["score"]) == 40 and int(stage.get_player_state(3)["shove_kills"]) == 1, "Sideways power shove must ignore outer-edge guard damping, launch rival off bridge edge, and credit +$40"):
		return

	# Case C: Front shove onto unrevealed REAL plate -> victim survives & earns +$30 Trailblazer!
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_LEFT) # Row 1 Left is REAL!
	stage.place_player_for_test(1, Vector3(-1.30, 0.0, -0.50), 0.0)
	stage.place_player_for_test(2, Vector3(-1.30, 0.0, -1.25), 0.0)
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	for _sc in range(14): # 0.70s -> P2 slides onto Row 1 Left real plate and recovers from 0.55s stun!
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(2)["state"]) == int(cfg.ST_RUN) and int(stage.get_player_state(2)["score"]) == 30 and int(stage.get_player_state(1)["score"]) == 0, "Shoving rival onto unrevealed real plate must reward victim +$30 Trailblazer and recover after 0.55s"):
		return

	# ------------------------------------------------------------------
	# 5. 5.0s Back-Row Collapse Push & Safe Auto-Respawn on Row 1
	# ------------------------------------------------------------------
	stage.setup_headless_match(roster_4p, false, 20261231, false)
	stage.enter_race_for_test()
	stage.set_row_safe_side_for_test(1, cfg.SIDE_RIGHT)
	for _c_i in range(105): # 5.25s -> Row 0 WARNING
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_row_state(0)["warn_state"]) == int(cfg.ROW_WARNING), "Row 0 must enter ROW_WARNING at t=5.0s"):
		return
	for _c_j in range(28): # +1.4s = 6.65s -> Row 0 COLLAPSED -> drops stranded players!
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_row_state(0)["warn_state"]) == int(cfg.ROW_COLLAPSED) and int(stage.get_player_state(1)["state"]) == int(cfg.ST_FALLING), "Row 0 collapse at 6.5s must drop stranded players"):
		return
	for _c_k in range(34): # +1.7s -> chute respawn safely on Row 1 Right!
		stage.step_simulation(0.05)
	var p1_resp: Dictionary = stage.get_player_state(1)
	if not _expect(stage, int(p1_resp["state"]) == int(cfg.ST_RUN) and int(p1_resp["row"]) == 1 and int(p1_resp["side"]) == int(cfg.SIDE_RIGHT), "After Row 0 collapses, chute respawn must land safely on Row 1 safe plate"):
		return

	# ------------------------------------------------------------------
	# 6. Finish Bonuses (120/90/65/45), 8.0s Countdown, Team Immunity & +15% Speed Boost
	# ------------------------------------------------------------------
	var roster_team := [
		{"id": 0, "network_id": 1, "nickname": "R1", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "R2", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "team_id": 2, "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "team_id": 2, "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster_team, true, 20261231, false)
	stage.enter_race_for_test()
	stage.place_player_for_test(1, Vector3(0.0, 0.0, -0.30), 0.0)
	stage.place_player_for_test(2, Vector3(0.0, 0.0, -1.00), 0.0) # Teammate right in cone!
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(2)["state"]) == int(cfg.ST_RUN), "Team mode must NEVER shove teammates inside shove cone"):
		return

	# Move R1 across Finish Line -> +$120, 8.0s countdown, R2 gets +15% speed (5.29 m/s)!
	var fin_edge: float = float(cfg.finish_line_z(stage._bridge_rows))
	stage.place_player_for_test(1, Vector3(0.0, 0.0, fin_edge + 0.25), 0.0)
	stage.set_player_input_for_test(1, Vector2(0.0, -1.0), false)
	for _rf in range(6):
		stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(1)["state"]) == int(cfg.ST_FINISHED) and int(stage.get_player_state(1)["score"]) == 120 and stage._finish_countdown_active, "1st finisher must earn +$120 and trigger 8.0s final sprint countdown"):
		return
	stage.set_row_safe_side_for_test(1, cfg.SIDE_LEFT)
	stage.place_player_for_test(2, Vector3(-1.30, 0.0, -0.50), 0.0)
	stage.set_player_input_for_test(2, Vector2(0.0, -1.0), false)
	for _rb in range(8):
		stage.step_simulation(0.05)
	var r2_spd: float = (stage.get_player_state(2)["vel"] as Vector3).length()
	if not _expect(stage, r2_spd >= float(cfg.MOVE_SPEED) * 1.12, "Teammate finishing must grant +15%% move speed boost (got %.2f m/s)" % r2_spd):
		return
	if not _expect(stage, int(cfg.finish_bonus_for_rank(2)) == 90 and int(cfg.finish_bonus_for_rank(3)) == 65 and int(cfg.finish_bonus_for_rank(4)) == 45 and int(cfg.finish_bonus_for_rank(8)) == 45, "Finish placement bonuses must match 120/90/65/45"):
		return

	# ------------------------------------------------------------------
	# 7. Full Continuous Bot Simulation Across 2P, 4P FFA, 8P FFA & 2v2 Team (<= 48s)
	# ------------------------------------------------------------------
	for mode_cfg in [
		{"name": "2P_FFA", "players": 2, "teams": 0},
		{"name": "4P_FFA", "players": 4, "teams": 0},
		{"name": "8P_FFA", "players": 8, "teams": 0},
		{"name": "2v2_TEAM", "players": 4, "teams": 2},
	]:
		var m_roster: Array = []
		var cnt: int = int(mode_cfg["players"])
		var tcnt: int = int(mode_cfg["teams"])
		for pi in range(cnt):
			m_roster.append({
				"id": pi,
				"network_id": pi + 1,
				"nickname": "Bot%d" % (pi + 1),
				"team_id": ((pi % tcnt) + 1) if tcnt > 0 else 0,
				"is_ai": true,
				"customization": [],
			})
		stage.setup_headless_match(m_roster, tcnt > 0, 20261231 + cnt * 13, true)
		var steps: int = 0
		while stage._phase != stage.PH_ENDED and steps < 1100:
			stage.step_simulation(0.05)
			steps += 1
		if not _expect(stage, stage._phase == stage.PH_ENDED and float(stage._srv_time) <= 48.0, "Full AI %s match must complete cleanly within 48s (ended=%s t=%.2fs)" % [str(mode_cfg["name"]), str(stage._phase == stage.PH_ENDED), float(stage._srv_time)]):
			return

	# ------------------------------------------------------------------
	# 8. Pure-Keyboard Contract & FX Pool 2-Light Cap
	# ------------------------------------------------------------------
	if not _expect(stage, not stage.has_method("_set_cursor_visible") and not stage.has_method("_resolve_world_mouse_pick"), "Catwalk Shove must be pure-keyboard with no mouse-pick or visible cursor hooks"):
		return
	var fx_cls = stage._load_script_res(stage.FX_POOL_RES, "fx_pool.gd")
	if not _expect(stage, fx_cls != null, "fx_pool.gd must load cleanly"):
		return
	var fx_root := Node3D.new()
	stage.add_child(fx_root)
	var fxp = fx_cls.new()
	fxp.setup(fx_root, 8)
	if not _expect(stage, (fxp._abyss_lights as Array).size() == 2, "Pooled furnace abyss OmniLight3D count must be strictly capped at 2"):
		return
	for k in range(8):
		var pos := Vector3(float(k % 2) * 3.0 - 1.5, 0.0, -float(k + 1) * 2.2)
		fxp.trigger_shove_burst(pos, 0.0)
		fxp.trigger_plate_snap(pos)
		fxp.trigger_furnace_splash(pos)
		fxp.trigger_jump_dust(pos)
		fxp.trigger_gold_fountain(pos)
	fxp.update_furnace_lights(-8.0)
	fxp.tick(0.05)
	fxp.clear_all()
	fx_root.free()

	print("CATWALK_SHOVE_SELF_TEST_PASSED")
	stage.get_tree().quit(0)
