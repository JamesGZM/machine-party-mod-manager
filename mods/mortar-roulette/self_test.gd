extends RefCounted

## Deterministic headless --self-test for Mortar Roulette (迫擊砲點名).
## Covers adaptive grid geometry (2-8P), 5-round payout table, gold split,
## all-wipe kill-bounty preservation, R2+ crater collapse & R2 forced crater,
## R5 '+' 5-tile cross heavy mortar & self-arm warning, 2-step mouse validation,
## RMB undo & fast-forward restoration, anti-cheat snapshots across all phases,
## directed team dodge hints & friendly-fire shields, CursorManager lifecycle,
## FX pool warmup + max-2 OmniLight3D cap, and full 5-round AI completion.


class MockGameManager extends Node:
	var can_input_switch: bool = true
	var can_set_cursor: bool = true
	var current_input_device: int = 2
	var mouse_blocker: Control = null


class MockCursorManager extends Node:
	var active: bool = false
	var locked: bool = true
	var visible_after_lock: bool = false
	var mouse_visible: bool = false
	var mouse_mode: int = Input.MOUSE_MODE_CONFINED_HIDDEN
	var cursor_image_name: StringName = &"point"

	func is_visible() -> bool:
		return mouse_visible

	func set_locked(v: bool, _trigger: bool = true) -> void:
		locked = v

	func set_active(v: bool) -> void:
		active = v

	func set_cursor(v: bool, _play: bool = false) -> void:
		mouse_visible = v
		mouse_mode = Input.MOUSE_MODE_VISIBLE if v else Input.MOUSE_MODE_CONFINED_HIDDEN

	func set_mouse_mode(m: int) -> void:
		mouse_mode = m
		mouse_visible = (m == Input.MOUSE_MODE_VISIBLE or m == Input.MOUSE_MODE_CONFINED)

	func set_cursor_image(alias: StringName) -> void:
		cursor_image_name = alias


class MockPauseMenu extends Control:
	signal unpaused
	var active: bool = true
	var game_target_cursor_visible: bool = false
	var game_target_cursor_active: bool = false
	var game_target_can_set_cursor: bool = true
	var game_target_cursor_mouse_mode: int = Input.MOUSE_MODE_CONFINED_HIDDEN

	func simulate_resume(cm: Node, gm: Node) -> void:
		active = false
		visible = false
		if gm != null:
			gm.set("can_set_cursor", game_target_can_set_cursor)
		if cm != null:
			cm.call("set_active", true)
			cm.call("set_locked", false, false)
			cm.call("set_cursor", false, false)
			cm.call("set_active", false)
		emit_signal("unpaused")


func _fail(stage: Node3D, msg: String) -> void:
	push_error("MORTAR_ROULETTE_SELF_TEST_FAIL: " + msg)
	stage.get_tree().quit(1)


func _expect(stage: Node3D, cond: bool, msg: String) -> bool:
	if not cond:
		_fail(stage, msg)
		return false
	return true


func _make_roster(count: int, teams: int = 0) -> Array:
	var out: Array = []
	for i in range(count):
		var tid: int = ((i % teams) + 1) if teams >= 2 else 0
		out.append({
			"id": i,
			"network_id": i + 1,
			"nickname": "P%d" % (i + 1),
			"team_id": tid,
			"is_ai": false,
			"customization": [],
		})
	return out


func run_self_tests(stage: Node3D) -> void:
	stage._load_helpers()
	var cfg = stage.C

	# ------------------------------------------------------------------
	# 1. Adaptive Grid Density (2-3P 3x3 w/ 1 pre-crater, 4-5P 3x3, 6-8P 4x4 w/ 2 gold)
	# ------------------------------------------------------------------
	for n in [2, 3]:
		stage.setup_headless_match(_make_roster(n), false, 20261231, false)
		if not _expect(stage, stage._grid_size == 3 and stage._craters.size() == 1 and stage._gold_cells.size() == 1, "%dP must use 3x3 with 1 pre-crater and 1 gold pallet" % n):
			return
		var pre_c: Vector2i = (stage._craters.keys()[0]) as Vector2i
		if not _expect(stage, cfg.corner_cells(3).has(pre_c) and not stage._gold_cells.has(pre_c), "%dP pre-crater must be a corner and never overlap gold pallet" % n):
			return

	for n in [4, 5]:
		stage.setup_headless_match(_make_roster(n), false, 20261231, false)
		if not _expect(stage, stage._grid_size == 3 and stage._craters.is_empty() and stage._gold_cells.size() == 1, "%dP must use full 3x3 with 0 pre-craters and 1 gold pallet" % n):
			return

	for n in [6, 8]:
		stage.setup_headless_match(_make_roster(n), false, 20261231, false)
		if not _expect(stage, stage._grid_size == 4 and stage._craters.is_empty() and stage._gold_cells.size() == 2, "%dP must use full 4x4 with 2 gold pallets" % n):
			return
		if not _expect(stage, stage._gold_cells[0] != stage._gold_cells[1], "%dP gold pallets must occupy 2 distinct cells" % n):
			return

	# Check cell <-> world round-trip & 52-degree pitch camera framing
	for gs in [3, 4]:
		for gy in range(gs):
			for gx in range(gs):
				var c := Vector2i(gx, gy)
				var wp: Vector3 = cfg.cell_to_world(c, gs) as Vector3
				if not _expect(stage, cfg.world_to_cell(wp, gs) == c, "cell_to_world/world_to_cell round-trip failed for %s on %dx%d" % [str(c), gs, gs]):
					return
		var cam_p: Dictionary = cfg.camera_pose_for_grid(gs) as Dictionary
		var cpos: Vector3 = cam_p["pos"] as Vector3
		var clook: Vector3 = cam_p["look_at"] as Vector3
		var pitch_deg: float = rad_to_deg(atan2(cpos.y - clook.y, cpos.z - clook.z))
		if not _expect(stage, pitch_deg >= 48.0 and pitch_deg <= 56.0, "%dx%d camera pitch must be near 52 deg (got %.1f)" % [gs, gs, pitch_deg]):
			return

	# ------------------------------------------------------------------
	# 2. R1 Standard Scoring, Gold Split, Kill Bounty, Self-Bomb Guard, Anti-Cheat Snapshots
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage.begin_round_for_test(0, 5.0)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))

	# Self-bomb rejection (cannot target own Step 1 dodge cell)
	if not _expect(stage, not stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(0, 0), true), "Host must reject self-bomb when bomb_cell == move_cell"):
		return

	# Valid 2-step submission for all 4 players:
	# - P1 dodges to (0,0), bombs (2,2) where P4 lands -> P1 survives (+30) + kills P4 (+50) = +80
	# - P2 & P3 both dodge to Gold Pallet (1,1) and survive -> each gets +30 survive + 40/2 gold = +50
	# - P4 dodges to (2,2), bombs (2,0) (empty) -> P4 gets blasted by P1 -> $0 this round!
	if not _expect(stage, stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(2, 2), true), "P1 valid lock must succeed"):
		return
	if not _expect(stage, stage.submit_full_choice_for_test(2, Vector2i(1, 1), Vector2i(0, 2), true), "P2 valid lock must succeed"):
		return
	if not _expect(stage, stage.submit_full_choice_for_test(3, Vector2i(1, 1), Vector2i(0, 1), true), "P3 valid lock must succeed"):
		return
	if not _expect(stage, stage.submit_full_choice_for_test(4, Vector2i(2, 2), Vector2i(2, 0), true), "P4 valid lock must succeed"):
		return

	# No-op undo clicks must not send redundant RPCs or bump _local_submit_seq
	stage._reset_local_pick_state()
	var seq_before_noop: int = stage._local_submit_seq
	stage._handle_local_undo_to_step(1)
	if not _expect(stage, stage._local_submit_seq == seq_before_noop, "Clicking Chip 0 while already unpicked at Step 1 must be a no-op"):
		return
	stage._local_step = 2
	stage._local_move_cell = Vector2i(0, 0)
	stage._local_bomb_cell = Vector2i(-1, -1)
	stage._local_locked = false
	stage._handle_local_undo_to_step(2)
	if not _expect(stage, stage._local_submit_seq == seq_before_noop, "Clicking Chip 1 while already unlocked at Step 2 must be a no-op"):
		return
	stage._reset_local_pick_state()

	# Anti-cheat Check A: PH_CHOOSE snapshot NEVER leaks move_cell or bomb_cell
	var snap_choose: Dictionary = stage.get_network_snapshot_for_test()
	var sc_p1: Dictionary = (snap_choose["players"] as Dictionary)[1] as Dictionary
	if not _expect(stage, not sc_p1.has("move_cell") and not sc_p1.has("bomb_cell") and bool(sc_p1["locked_in"]), "PH_CHOOSE snapshot must NEVER leak move_cell or bomb_cell"):
		return

	# Fast-forward + Undo/Re-pick restores deadline cleanly
	stage.step_simulation(0.05) # triggers CHOOSE_FAST_FORWARD (0.45s)
	if not _expect(stage, stage._choose_fast_forwarded and stage._phase_timer <= 0.46, "All-locked must trigger CHOOSE_FAST_FORWARD"):
		return
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(-1, -1), false) # RMB unlock
	if not _expect(stage, not stage._choose_fast_forwarded and stage._phase_timer > 4.0 and not bool(stage.get_player_state(1)["locked_in"]), "Unlocking before countdown ends must cancel fast-forward and restore deadline"):
		return
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(2, 2), true)

	# Anti-cheat Check B: PH_DASH exposes move_cell, STILL hides bomb_cell
	stage.advance_to_dash_for_test()
	var snap_dash: Dictionary = stage.get_network_snapshot_for_test()
	var sd_p1: Dictionary = (snap_dash["players"] as Dictionary)[1] as Dictionary
	if not _expect(stage, sd_p1.has("move_cell") and (sd_p1["move_cell"] as Vector2i) == Vector2i(0, 0) and not sd_p1.has("bomb_cell"), "PH_DASH snapshot must expose move_cell but still hide bomb_cell"):
		return

	# Anti-cheat Check C: PH_INCOMING exposes bomb_cell
	stage.advance_to_incoming_for_test()
	var snap_inc: Dictionary = stage.get_network_snapshot_for_test()
	var si_p1: Dictionary = (snap_inc["players"] as Dictionary)[1] as Dictionary
	if not _expect(stage, si_p1.has("bomb_cell") and (si_p1["bomb_cell"] as Vector2i) == Vector2i(2, 2), "PH_INCOMING snapshot must expose bomb_cell"):
		return

	# Impact Resolution Check
	stage.advance_to_impact_for_test()
	var p1: Dictionary = stage.get_player_state(1)
	var p2: Dictionary = stage.get_player_state(2)
	var p3: Dictionary = stage.get_player_state(3)
	var p4: Dictionary = stage.get_player_state(4)
	if not _expect(stage, int(p1["total_gold"]) == 80 and int(p1["kills_total"]) == 1, "P1 must earn +30 survive +50 kill = $80 (got %d)" % int(p1["total_gold"])):
		return
	if not _expect(stage, int(p2["total_gold"]) == 50 and int(p3["total_gold"]) == 50, "P2 & P3 splitting R1 gold pallet must each earn +30 + 40/2 = $50 (got %d, %d)" % [int(p2["total_gold"]), int(p3["total_gold"])]):
		return
	if not _expect(stage, int(p4["total_gold"]) == 0 and bool(p4["round_blasted"]) and int(p4["blasted_total"]) == 1, "Blasted P4 must earn $0 with round_blasted=true"):
		return

	# ------------------------------------------------------------------
	# 3. Round 2 Stacked Crater Collapse + Forced R2 Crater Guarantee
	# ------------------------------------------------------------------
	stage.begin_round_for_test(1, 5.0)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))
	# P1 & P2 both bomb (1,1) -> stacked >= 2 punches permanent lava crater!
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true)
	stage.submit_full_choice_for_test(2, Vector2i(0, 2), Vector2i(1, 1), true)
	stage.submit_full_choice_for_test(3, Vector2i(2, 0), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(4, Vector2i(2, 2), Vector2i(0, 1), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	if not _expect(stage, stage._craters.has(Vector2i(1, 1)) and stage._new_craters_this_round.has(Vector2i(1, 1)), "R2 stacked >=2 shells on (1,1) must collapse (1,1) into permanent lava crater"):
		return
	# Verify cratered cell cannot be picked as dodge or bomb next round
	stage.begin_round_for_test(2, 5.0)
	if not _expect(stage, not stage.submit_step1_for_test(1, Vector2i(1, 1)), "Cratered cell (1,1) must be rejected for Step 1 dodge"):
		return
	if not _expect(stage, not stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true), "Cratered cell (1,1) must be rejected for Step 2 bomb"):
		return
	# Also verify R2 forced crater when 0 cells have >=2 shells
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage.begin_round_for_test(1, 5.0)
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(2, 0), true)
	stage.submit_full_choice_for_test(2, Vector2i(0, 1), Vector2i(2, 1), true)
	stage.submit_full_choice_for_test(3, Vector2i(0, 2), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(4, Vector2i(1, 0), Vector2i(1, 2), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	if not _expect(stage, stage._craters.size() == 1 and stage._new_craters_this_round.size() == 1, "R2 with no stacked shells must still force 1 crater collapse"):
		return

	# ------------------------------------------------------------------
	# 4. Round 4 Double Vault & All-Wipe Kill-Bounty Preservation
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(2), false, 20261231, false)
	stage._craters.clear()
	stage.begin_round_for_test(3, 5.0) # R4 Double Vault (+50 survive, +80 gold, +80 kill)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))
	# Mutual blast -> All-Wipe! No survival/gold points, ONLY kill bounties (+80 each)
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(2, Vector2i(2, 2), Vector2i(0, 0), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	if not _expect(stage, stage._round_all_wiped and int(stage.get_player_state(1)["total_gold"]) == 80 and int(stage.get_player_state(2)["total_gold"]) == 80, "R4 mutual all-wipe must set _round_all_wiped and award ONLY R4 kill bounty ($80 each)"):
		return

	# ------------------------------------------------------------------
	# 5. Round 5 '+' 5-Tile Cross Heavy Mortar + Side-Arm Self-Hit Detection
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage._craters.clear()
	stage.begin_round_for_test(4, 5.0) # R5 Cross Mortar (+60 survive, +100 gold, +100 kill)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(0, 0))
	# Check cross_cells & side-arm self-warning
	var cross_center: Array[Vector2i] = cfg.cross_cells(Vector2i(1, 1), 3)
	if not _expect(stage, cross_center.size() == 5, "R5 cross at (1,1) must cover 5 cells"):
		return
	if not _expect(stage, stage._is_r5_cross_side_arm_self_hit(Vector2i(1, 0), Vector2i(1, 1)), "R5 side-arm self-hit detector must flag (1,0) when bombing center (1,1)"):
		return
	if not _expect(stage, not stage._is_r5_cross_side_arm_self_hit(Vector2i(0, 0), Vector2i(1, 1)), "R5 diagonal (0,0) must stay safe from cross centered at (1,1)"):
		return
	# P1 hides safely at corner gold (0,0) and drops cross on (1,1) hitting P2(1,1), P3(1,2), P4(2,1) -> triple kill!
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true)
	stage.submit_full_choice_for_test(2, Vector2i(1, 1), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(3, Vector2i(1, 2), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(4, Vector2i(2, 1), Vector2i(2, 2), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	var r5_p1: Dictionary = stage.get_player_state(1)
	if not _expect(stage, int(r5_p1["total_gold"]) == 460 and int(r5_p1["round_kills"]) == 3 and bool(stage.get_player_state(2)["round_blasted"]) and bool(stage.get_player_state(3)["round_blasted"]) and bool(stage.get_player_state(4)["round_blasted"]), "R5 cross triple-kill + survive + gold must yield 60+100+300=460 (got %d, kills=%d)" % [int(r5_p1["total_gold"]), int(r5_p1["round_kills"])]):
		return

	# ------------------------------------------------------------------
	# 6. Team Mode: Directed Teammate Dodge Hints & Friendly-Fire Shield
	# ------------------------------------------------------------------
	var roster_2v2: Array = [
		{"id": 0, "network_id": 1, "nickname": "A1", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "team_id": 2, "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "team_id": 2, "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster_2v2, true, 20261231, false)
	stage.begin_round_for_test(0, 5.0)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))
	stage._last_sent_teammate_hints.clear()
	stage.submit_step1_for_test(2, Vector2i(1, 1))
	# Hint from A2 (Team 1) must ONLY go to A1 (Team 1), NEVER to B1/B2 (Team 2)!
	var hint_ok: bool = (stage._last_sent_teammate_hints.size() == 1 and int((stage._last_sent_teammate_hints[0] as Dictionary)["to"]) == 1)
	if not _expect(stage, hint_ok and stage._teammate_move_hints.get(2, Vector2i(-1, -1)) == Vector2i(1, 1), "Teammate dodge hint must dispatch ONLY to same team and populate local hint map"):
		return
	# Disconnecting teammate during PH_CHOOSE must clear stale dodge arrow for same-team peers
	stage._last_sent_teammate_hints.clear()
	stage.player_disconnected(2)
	var disc_cleared: bool = (
		stage._last_sent_teammate_hints.size() == 1
		and int((stage._last_sent_teammate_hints[0] as Dictionary)["to"]) == 1
		and ((stage._last_sent_teammate_hints[0] as Dictionary)["cell"] as Vector2i) == Vector2i(-1, -1)
		and not stage._teammate_move_hints.has(2)
	)
	if not _expect(stage, disc_cleared, "Disconnecting teammate in PH_CHOOSE must notify same team with (-1,-1) clear hint"):
		return
	# Re-init clean 2v2 round for friendly-fire shield verification
	stage.setup_headless_match(roster_2v2, true, 20261231, false)
	stage.begin_round_for_test(0, 5.0)
	stage._gold_cells.clear()
	stage._gold_cells.append(Vector2i(1, 1))
	stage.submit_step1_for_test(2, Vector2i(1, 1))
	# Friendly fire test: A1 accidentally bombs A2 on (1,1); B1/B2 bomb elsewhere -> A2 gets Friendly Shield (survives + gets Gold!)
	stage.submit_full_choice_for_test(1, Vector2i(0, 0), Vector2i(1, 1), true)
	stage.submit_full_choice_for_test(2, Vector2i(1, 1), Vector2i(2, 2), true)
	stage.submit_full_choice_for_test(3, Vector2i(0, 2), Vector2i(2, 0), true)
	stage.submit_full_choice_for_test(4, Vector2i(2, 0), Vector2i(0, 1), true)
	stage.advance_to_dash_for_test()
	stage.advance_to_incoming_for_test()
	stage.advance_to_impact_for_test()
	var a2: Dictionary = stage.get_player_state(2)
	if not _expect(stage, not bool(a2["round_blasted"]) and bool(a2["round_shielded"]) and int(a2["total_gold"]) == 70, "Friendly-fire shell on teammate A2 must trigger Friendly Shield (+30 survive +40 gold = 70, not blasted)"):
		return

	# ------------------------------------------------------------------
	# 7. FX Pool Warmup, Replay Safety & Strict OmniLight3D <= 2 Cap
	# ------------------------------------------------------------------
	var fx_cls = stage._load_script_res(stage.FX_POOL_RES, "fx_pool.gd")
	var fx_holder := Node3D.new()
	stage.add_child(fx_holder)
	var fxp = fx_cls.new()
	fxp.setup(fx_holder, null, 2.08, true)
	if not _expect(stage, fxp._omni_lights.size() == 2 and fxp._teammate_arrows.size() == 6 and int(fx_cls.EXPLOSION_SCENE_POOL_SIZE) == 8, "FX pool must enforce OmniLight3D==2, 6 teammate arrow slots, and 8 explosion scene slots"):
		fxp.clear_all()
		fx_holder.free()
		return
	fxp.warmup_in_frustum(Vector3.ZERO)
	fxp.tick(0.016)
	var warmed_vis: bool = (fxp._shells[0]["node"] as Node3D).visible and (fxp._reticles[0]["node"] as Node3D).visible and (fxp._blast_cells[0]["node"] as Node3D).visible
	fxp.tick(0.016)
	var warmed_hidden: bool = (not (fxp._shells[0]["node"] as Node3D).visible) and (not (fxp._blast_cells[0]["node"] as Node3D).visible)
	# Regression: triggering real FX during active warmup must cancel warmup and keep slot 0 visible!
	fxp.warmup_in_frustum(Vector3.ZERO)
	fxp.launch_incoming_shells([{"pos": Vector3.ZERO, "color": Color.RED, "label": "P1"}], [{"pos": Vector3.ZERO, "color": Color.RED, "label": "x2", "stacked": true}], 0.80)
	fxp.trigger_explosion(Vector3.ZERO, true, true, true)
	var exp_cur_after_direct: int = fxp._exp_cursor
	var light_cur_after_direct: int = fxp._light_cursor
	var blast_cur_after_direct: int = fxp._blast_cursor
	fxp.trigger_explosion(Vector3(2.0, 0.0, 0.0), true, true, false)
	var arm_no_starve: bool = (fxp._blast_cursor == blast_cur_after_direct + 1 and fxp._exp_cursor == exp_cur_after_direct and fxp._light_cursor == light_cur_after_direct)
	fxp.tick(0.05)
	fxp.tick(0.05)
	var live_survives_warmup: bool = (fxp._shells[0]["node"] as Node3D).visible and (fxp._blast_cells[0]["node"] as Node3D).visible
	fxp.trigger_gold_fly(Vector3.ZERO, Vector3(1.0, 0.0, 1.0))
	fxp.trigger_friendly_shield(Vector3(1.0, 0.0, 0.0), Color.CYAN)
	fxp.tick(0.05)
	fxp.clear_all()
	fx_holder.free()
	if not _expect(stage, warmed_vis and warmed_hidden and live_survives_warmup and arm_no_starve, "FX pool warmup must reset cleanly, preserve mid-warmup triggers, and keep cross arms from starving direct explosion/light slots"):
		return

	# ------------------------------------------------------------------
	# 8. CursorManager Save/Restore & PauseMenu Safety
	# ------------------------------------------------------------------
	var mock_gm := MockGameManager.new()
	mock_gm.name = "GameManager"
	var mock_cm := MockCursorManager.new()
	mock_cm.name = "CursorManager"
	var mock_pm := MockPauseMenu.new()
	mock_pm.name = "PauseMenu"
	mock_pm.active = false
	stage.get_tree().root.add_child(mock_gm)
	stage.get_tree().root.add_child(mock_cm)
	stage.get_tree().root.add_child(mock_pm)
	stage._allow_headless_cursor_for_test = true
	stage._set_cursor_visible(true)
	var cursor_acquired_ok: bool = (mock_cm.mouse_visible and mock_cm.active and not mock_cm.locked and not mock_gm.can_set_cursor and int(mock_gm.current_input_device) == 1)
	stage._set_cursor_icon("invalid")
	var cursor_icon_ok: bool = (mock_cm.cursor_image_name == &"invalid")
	stage._set_cursor_visible(false)
	var cursor_restored_ok: bool = (not mock_cm.mouse_visible and mock_cm.locked and mock_gm.can_set_cursor and int(mock_gm.current_input_device) == 2 and not Engine.has_meta(stage.CURSOR_META_KEY))
	stage._allow_headless_cursor_for_test = false
	mock_pm.free()
	mock_cm.free()
	mock_gm.free()
	if not _expect(stage, cursor_acquired_ok and cursor_icon_ok and cursor_restored_ok, "CursorManager acquire/icon/restore lifecycle failed (acq=%s icon=%s rest=%s)" % [str(cursor_acquired_ok), str(cursor_icon_ok), str(cursor_restored_ok)]):
		return

	# ------------------------------------------------------------------
	# 9. Full 5-Round AI Match Completion (4P FFA & 8P FFA)
	# ------------------------------------------------------------------
	for count_ai in [4, 8]:
		var ai_roster: Array = _make_roster(count_ai)
		for raw_r in ai_roster:
			(raw_r as Dictionary)["is_ai"] = true
		stage.setup_headless_match(ai_roster, false, 20261231 + count_ai, true)
		var steps: int = 0
		while stage._phase != stage.PH_ENDED and steps < 4000:
			stage.step_simulation(0.05)
			steps += 1
		var total_sim_sec: float = float(steps) * 0.05
		if not _expect(stage, stage._phase == stage.PH_ENDED and stage._round_idx == 4 and stage._final_scores.size() == count_ai and total_sim_sec >= 24.0 and total_sim_sec <= 65.0, "%dP AI match must complete all 5 rounds in compact pacing (phase=%d r=%d sec=%.1f)" % [count_ai, stage._phase, stage._round_idx, total_sim_sec]):
			return

	print("MORTAR_ROULETTE_SELF_TEST_PASSED")
	stage.get_tree().quit(0)
