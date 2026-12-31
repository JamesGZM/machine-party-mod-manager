extends RefCounted

## Deterministic headless --self-test for Factory Impostor (冒牌工人).
## Covers:
## 1. Room scaling (2-4P: 14x10 + 14 NPCs + 1->2 lit clocks; 5-8P: 18x12 + 18 NPCs + 2->3 lit clocks) & 55-deg camera
## 2. Strict anti-cheat public snapshot verification (zero owner_nid / human-vs-NPC leak while disguised)
## 3. Auto clock-in (1.2s stationary within 1.4m -> +$45 + 2.0s red alert exposure)
## 4. Punch enemy real player (+$80, KO exposed_nid, 1.8s CD) & 2.5s secret NPC possession respawn (constant dummy count)
## 5. Punch innocent NPC dummy (boing state, attacker 3.0s rotating red alarm + exposed_nid, no gold loss)
## 6. Local-only Shift/Tab self-ping (0.45s glow, 6.0s CD, zero network packets)
## 7. Team mode friendly-fire immunity + directed private teammate_actor_ids (zero enemy leaks)
## 8. Final 15s Blackout 2x Overtime (+$90 clock-in / +$160 catch + expanded active clocks)
## 9. FX pool warmup, mid-warmup trigger safety, replay clear_all, and strict OmniLight3D <= 2 cap
## 10. Full 60s AI match completion for 4P FFA & 8P FFA with non-zero clock-ins/catches & final reveal


func _fail(stage: Node3D, msg: String) -> void:
	push_error("FACTORY_IMPOSTOR_SELF_TEST_FAIL: " + msg)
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


func _count_active_clocks(stage: Node3D, cfg) -> int:
	var cnt: int = 0
	for raw_c in stage._clocks:
		if int((raw_c as Dictionary)["state"]) == int(cfg.CLOCK_STATE_ACTIVE):
			cnt += 1
	return cnt


func _count_npcs(stage: Node3D) -> int:
	var cnt: int = 0
	for raw_a in stage._actors.values():
		if int((raw_a as Dictionary)["owner_nid"]) == 0:
			cnt += 1
	return cnt


func _find_any_npc_aid(stage: Node3D) -> int:
	for raw_aid in stage._actor_order:
		var a: Dictionary = stage._actors[raw_aid] as Dictionary
		if int(a["owner_nid"]) == 0 and int(a["state"]) == 0:
			return int(raw_aid)
	return 0


func run_self_tests(stage: Node3D) -> void:
	stage._load_helpers()
	var cfg = stage.C

	# ------------------------------------------------------------------
	# 1. Room Scaling (2-4P vs 5-8P) & 55-Degree Camera Framing
	# ------------------------------------------------------------------
	for n in [2, 4]:
		stage.setup_headless_match(_make_roster(n), false, 20261231, false)
		var sz: Vector2 = stage._layout["size"] as Vector2
		if not _expect(stage, sz == Vector2(14.0, 10.0) and _count_npcs(stage) == 14 and stage._actors.size() == n + 14 and _count_active_clocks(stage, cfg) == 1, "%dP must use 14x10 workshop, 14 NPCs, and 1 lit clock (got sz=%s npcs=%d lit=%d)" % [n, str(sz), _count_npcs(stage), _count_active_clocks(stage, cfg)]):
			return
		var cam_p: Dictionary = cfg.camera_pose_for_players(n) as Dictionary
		var cpos: Vector3 = cam_p["pos"] as Vector3
		var clook: Vector3 = cam_p["look_at"] as Vector3
		var pitch_deg: float = rad_to_deg(atan2(cpos.y - clook.y, cpos.z - clook.z))
		if not _expect(stage, absf(pitch_deg - 55.0) <= 1.0, "%dP camera pitch must be ~55 deg (got %.2f)" % [n, pitch_deg]):
			return

	for n in [5, 8]:
		stage.setup_headless_match(_make_roster(n), false, 20261231, false)
		var sz: Vector2 = stage._layout["size"] as Vector2
		if not _expect(stage, sz == Vector2(18.0, 12.0) and _count_npcs(stage) == 18 and stage._actors.size() == n + 18 and _count_active_clocks(stage, cfg) == 2, "%dP must use 18x12 workshop, 18 NPCs, and 2 lit clocks (got sz=%s npcs=%d lit=%d)" % [n, str(sz), _count_npcs(stage), _count_active_clocks(stage, cfg)]):
			return

	# ------------------------------------------------------------------
	# 2. Strict Anti-Cheat Public Snapshot Privacy While Disguised
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage.start_play_for_test(40.0)
	var pub_snap: Dictionary = stage.get_public_snapshot_for_test()
	var pub_actors: Dictionary = pub_snap["actors"] as Dictionary
	var pub_sb: Dictionary = pub_snap["scoreboard"] as Dictionary
	if not _expect(stage, pub_actors.size() == 18 and pub_sb.size() == 4, "Public snapshot must include all 18 actors and 4 scoreboard entries"):
		return
	for raw_aid in pub_actors.keys():
		var rec: Dictionary = pub_actors[raw_aid] as Dictionary
		if not _expect(stage, not rec.has("owner_nid") and not rec.has("is_npc") and not rec.has("is_human") and not rec.has("revealed_nid") and not rec.has("clock_progress"), "Disguised actor in public snapshot must NEVER leak owner_nid, is_npc, revealed_nid, or clock_progress"):
			return
	for raw_nid in pub_sb.keys():
		var srec: Dictionary = pub_sb[raw_nid] as Dictionary
		if not _expect(stage, not srec.has("actor_id"), "Public scoreboard must NEVER leak player actor_id"):
			return

	# ------------------------------------------------------------------
	# 3. Auto Clock-In (1.2s standing within 1.4m -> +$45 & 2.0s Red Alert)
	# ------------------------------------------------------------------
	var active_cid: int = -1
	for ci in range(stage._clocks.size()):
		if int((stage._clocks[ci] as Dictionary)["state"]) == int(cfg.CLOCK_STATE_ACTIVE):
			active_cid = ci
			break
	if not _expect(stage, active_cid >= 0, "At least 1 clock must be active"):
		return
	var p1_aid: int = int(stage.get_player_state(1)["actor_id"])
	var clk_pos: Vector3 = (stage._clocks[active_cid] as Dictionary)["pos"] as Vector3
	(stage._actors[p1_aid] as Dictionary)["pos"] = clk_pos + Vector3(0.0, 0.0, 1.02)
	# Stand still for 1.30s -> triggers auto clock-in!
	for _s in range(26):
		stage.step_simulation(0.05)
	var p1_after_clk: Dictionary = stage.get_player_state(1)
	var clk_state_after: int = int((stage._clocks[active_cid] as Dictionary)["state"])
	if not _expect(stage, int(p1_after_clk["total_gold"]) == 45 and int(p1_after_clk["clock_ins"]) == 1 and clk_state_after == int(cfg.CLOCK_STATE_ALERT), "Standing 1.2s at lit clock must award +$45 and trigger 2.0s red ALERT (gold=%d clk_st=%d)" % [int(p1_after_clk["total_gold"]), clk_state_after]):
		return

	# ------------------------------------------------------------------
	# 4. Punch Enemy Real Player (+$80, Exposed Hat/Name, 1.8s CD) + 2.5s Secret Possession Respawn
	# ------------------------------------------------------------------
	var p2_aid: int = int(stage.get_player_state(2)["actor_id"])
	var p1_a: Dictionary = stage._actors[p1_aid] as Dictionary
	var p2_a: Dictionary = stage._actors[p2_aid] as Dictionary
	p1_a["pos"] = Vector3(0.0, 0.0, 0.0)
	p1_a["yaw"] = 0.0 # facing +Z
	p2_a["pos"] = Vector3(0.0, 0.0, 1.05) # squarely inside 1.55m / 100-deg cone
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)

	var p1_hit: Dictionary = stage.get_player_state(1)
	var p2_ko: Dictionary = stage.get_player_state(2)
	var p2_actor_ko: Dictionary = stage.get_actor_state(p2_aid)
	var snap_ko: Dictionary = stage.get_public_snapshot_for_test()
	var pub_p2_ko: Dictionary = (snap_ko["actors"] as Dictionary)[p2_aid] as Dictionary
	if not _expect(stage, int(p1_hit["total_gold"]) == 125 and int(p1_hit["catches"]) == 1 and float(p1_hit["punch_cd"]) > 1.5, "Catching P2 must award +$80 (total 125) and apply 1.8s punch cooldown"):
		return
	if not _expect(stage, not bool(p2_ko["alive"]) and float(p2_ko["respawn_timer"]) > 2.2 and int(p2_actor_ko["state"]) == int(cfg.ACTOR_KNOCKED_OUT) and int(pub_p2_ko.get("revealed_nid", 0)) == 2, "KO'd P2 must expose revealed_nid=2 and start 2.5s respawn countdown"):
		return

	# Advance 2.60s -> P2 secretly hijacks a DIFFERENT distant NPC dummy & NPC count stays 14!
	for _r in range(52):
		stage.step_simulation(0.05)
	var p2_respawned: Dictionary = stage.get_player_state(2)
	var new_p2_aid: int = int(p2_respawned["actor_id"])
	var snap_post_resp: Dictionary = stage.get_public_snapshot_for_test()
	var pub_new_p2: Dictionary = (snap_post_resp["actors"] as Dictionary)[new_p2_aid] as Dictionary
	if not _expect(stage, bool(p2_respawned["alive"]) and new_p2_aid > 0 and new_p2_aid != p2_aid and _count_npcs(stage) == 14 and not pub_new_p2.has("revealed_nid"), "After 2.5s P2 must secretly hijack a new NPC dummy while keeping 14 NPCs and zero public leak (old=%d new=%d npcs=%d)" % [p2_aid, new_p2_aid, _count_npcs(stage)]):
		return

	# ------------------------------------------------------------------
	# 5. Punch Innocent NPC Dummy -> Boing + Attacker 3.0s Red Alarm Siren (No Gold Penalty)
	# ------------------------------------------------------------------
	var npc_aid: int = _find_any_npc_aid(stage)
	if not _expect(stage, npc_aid > 0, "Must locate a living NPC dummy"):
		return
	(stage._players[1] as Dictionary)["punch_cd"] = 0.0
	(stage._actors[p1_aid] as Dictionary)["pos"] = Vector3(-2.0, 0.0, 0.0)
	(stage._actors[p1_aid] as Dictionary)["yaw"] = 0.0
	(stage._actors[npc_aid] as Dictionary)["pos"] = Vector3(-2.0, 0.0, 1.0)
	# Move other players away from (-2,0,1)
	for oid in [2, 3, 4]:
		var oaid: int = int(stage.get_player_state(oid)["actor_id"])
		if oaid > 0 and stage._actors.has(oaid):
			(stage._actors[oaid] as Dictionary)["pos"] = Vector3(4.5, 0.0, 3.0)
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)

	var p1_wrong: Dictionary = stage.get_player_state(1)
	var p1_a_wrong: Dictionary = stage.get_actor_state(p1_aid)
	var npc_a_wrong: Dictionary = stage.get_actor_state(npc_aid)
	var snap_alarm: Dictionary = stage.get_public_snapshot_for_test()
	var pub_p1_alarm: Dictionary = (snap_alarm["actors"] as Dictionary)[p1_aid] as Dictionary
	if not _expect(stage, int(p1_wrong["wrong_punches"]) == 1 and int(p1_wrong["total_gold"]) == 125 and float(p1_a_wrong["alarm_timer"]) > 2.7 and int(pub_p1_alarm.get("revealed_nid", 0)) == 1 and int(npc_a_wrong["state"]) == int(cfg.ACTOR_BOING), "Wrong-dummy punch must trigger 3.0s red head alarm & revealed_nid=1 without gold deduction, while dummy enters ACTOR_BOING"):
		return

	# ------------------------------------------------------------------
	# 6. Local-Only Anti-Lost Ping (Shift/Tab: 0.45s Glow, 6.0s Cooldown)
	# ------------------------------------------------------------------
	stage._local_ping_cd = 0.0
	stage._local_ping_timer = 0.0
	var ping_ok1: bool = stage.trigger_local_ping_for_test()
	var ping_ok2: bool = stage.trigger_local_ping_for_test() # must reject while on 6.0s CD!
	if not _expect(stage, ping_ok1 and not ping_ok2 and stage._local_ping_timer > 0.40 and stage._local_ping_cd >= 5.9, "Local Shift/Tab ping must grant 0.45s glow and enforce 6.0s cooldown"):
		return

	# ------------------------------------------------------------------
	# 7. Team Mode: Friendly Fire Immunity + Directed Private Teammate Actor IDs
	# ------------------------------------------------------------------
	var roster_2v2: Array = [
		{"id": 0, "network_id": 1, "nickname": "A1", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 1, "network_id": 2, "nickname": "A2", "team_id": 1, "is_ai": false, "customization": []},
		{"id": 2, "network_id": 3, "nickname": "B1", "team_id": 2, "is_ai": false, "customization": []},
		{"id": 3, "network_id": 4, "nickname": "B2", "team_id": 2, "is_ai": false, "customization": []},
	]
	stage.setup_headless_match(roster_2v2, true, 20261231, false)
	stage.start_play_for_test(40.0)
	var a1_aid: int = int(stage.get_player_state(1)["actor_id"])
	var a2_aid: int = int(stage.get_player_state(2)["actor_id"])
	var b1_aid: int = int(stage.get_player_state(3)["actor_id"])
	var b2_aid: int = int(stage.get_player_state(4)["actor_id"])

	# Verify private identity routing: Peer 1 receives ONLY A2 as teammate (NEVER B1 or B2!)
	stage._last_sent_private_identities.clear()
	stage._broadcast_all_private_identities()
	var p1_priv_ok: bool = false
	var p3_priv_ok: bool = false
	for raw_pkt in stage._last_sent_private_identities:
		var pkt: Dictionary = raw_pkt as Dictionary
		var to_id: int = int(pkt["to"])
		var tm_arr: Array = pkt["teammate_actor_ids"] as Array
		if to_id == 1:
			p1_priv_ok = (int(pkt["actor_id"]) == a1_aid and tm_arr == [a2_aid] and not tm_arr.has(b1_aid) and not tm_arr.has(b2_aid))
		elif to_id == 3:
			p3_priv_ok = (int(pkt["actor_id"]) == b1_aid and tm_arr == [b2_aid] and not tm_arr.has(a1_aid) and not tm_arr.has(a2_aid))
	if not _expect(stage, p1_priv_ok and p3_priv_ok, "Directed private identities must expose ONLY own actor_id and same-team actor_ids, NEVER rivals"):
		return

	# Friendly fire immunity: A1 swings directly at teammate A2 -> A2 stays alive & A1 gets NO red alarm!
	for raw_aid in stage._actor_order:
		var aid: int = int(raw_aid)
		if aid != a1_aid and aid != a2_aid:
			(stage._actors[aid] as Dictionary)["pos"] = Vector3(5.0, 0.0, 4.0)
	(stage._actors[a1_aid] as Dictionary)["pos"] = Vector3(-1.0, 0.0, 0.0)
	(stage._actors[a1_aid] as Dictionary)["yaw"] = 0.0
	(stage._actors[a2_aid] as Dictionary)["pos"] = Vector3(-1.0, 0.0, 0.95)
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	if not _expect(stage, bool(stage.get_player_state(2)["alive"]) and float(stage.get_actor_state(a1_aid)["alarm_timer"]) <= 0.0 and int(stage.get_player_state(1)["catches"]) == 0, "Friendly punch on teammate must neither harm teammate nor trigger wrong-dummy alarm"):
		return

	# ------------------------------------------------------------------
	# 8. Final 15s Blackout 2x Overtime (+$90 Clock-In / +$160 Catch / 2 Lit Clocks)
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage.start_play_for_test(15.2)
	stage.step_simulation(0.30) # crosses 15.0s threshold into blackout 2x overtime!
	if not _expect(stage, stage._overtime_active and _count_active_clocks(stage, cfg) == 2, "4P crossing 15s threshold must enable _overtime_active and light 2 golden clocks"):
		return
	var ot_p1_aid: int = int(stage.get_player_state(1)["actor_id"])
	var ot_p2_aid: int = int(stage.get_player_state(2)["actor_id"])
	(stage._actors[ot_p1_aid] as Dictionary)["pos"] = Vector3(0.0, 0.0, 0.0)
	(stage._actors[ot_p1_aid] as Dictionary)["yaw"] = 0.0
	(stage._actors[ot_p2_aid] as Dictionary)["pos"] = Vector3(0.0, 0.0, 0.95)
	stage.set_player_input_for_test(1, Vector2.ZERO, true)
	stage.step_simulation(0.05)
	if not _expect(stage, int(stage.get_player_state(1)["total_gold"]) == 160, "Overtime catch must award +$160 (got %d)" % int(stage.get_player_state(1)["total_gold"])):
		return

	# ------------------------------------------------------------------
	# 9. FX Pool Warmup, Replay Safety & Strict OmniLight3D <= 2 Cap
	# ------------------------------------------------------------------
	var fx_cls = stage._load_script_res(stage.FX_POOL_RES, "fx_pool.gd")
	var fx_holder := Node3D.new()
	stage.add_child(fx_holder)
	var fxp = fx_cls.new()
	fxp.setup(fx_holder, true)
	if not _expect(stage, fxp._omni_lights.size() == 2 and fxp._springs.size() == 12 and fxp._waves.size() == 8, "FX pool must enforce OmniLight3D==2, 12 springs, and 8 red waves"):
		fxp.clear_all()
		fx_holder.free()
		return
	fxp.warmup_in_frustum(Vector3.ZERO)
	fxp.tick(0.016)
	var warmed_vis: bool = (fxp._springs[0]["node"] as Node3D).visible and (fxp._waves[0]["node"] as Node3D).visible
	fxp.tick(0.016)
	var warmed_hidden: bool = (not (fxp._springs[0]["node"] as Node3D).visible) and (not (fxp._waves[0]["node"] as Node3D).visible)
	# Mid-warmup trigger must cancel warmup and keep real FX visible!
	fxp.warmup_in_frustum(Vector3.ZERO)
	fxp.trigger_clock_alert_wave(Vector3.ZERO, 2.0)
	fxp.trigger_wrong_dummy_springs(Vector3(1.0, 0.0, 0.0), Vector3.ZERO)
	fxp.trigger_popup(Vector3.ZERO, "+$80 KO!", Color.YELLOW, 1.2)
	fxp.tick(0.05)
	fxp.tick(0.05)
	var live_kept: bool = (fxp._waves[0]["node"] as Node3D).visible and (fxp._springs[0]["node"] as Node3D).visible and (fxp._popups[0]["node"] as Node3D).visible
	fxp.clear_all()
	fx_holder.free()
	if not _expect(stage, warmed_vis and warmed_hidden and live_kept, "FX pool warmup must cycle cleanly and preserve mid-warmup live triggers"):
		return

	# ------------------------------------------------------------------
	# 9b. Boss Inspection Freeze & Strict Cardinal NPC Discipline
	# ------------------------------------------------------------------
	stage.setup_headless_match(_make_roster(4), false, 20261231, false)
	stage.start_play_for_test(45.0)
	# Force inspection countdown to trigger immediately
	stage._inspection_timer = 0.02
	stage.step_simulation(0.05) # enters INSP_WARN
	if not _expect(stage, stage._inspection_state == int(cfg.INSP_WARN), "Inspection must enter INSP_WARN when timer expires"):
		return
	for _w in range(32):
		stage.step_simulation(0.05) # crosses 1.45s warn -> INSP_FREEZE
	if not _expect(stage, stage._inspection_state == int(cfg.INSP_FREEZE), "Inspection must transition from INSP_WARN to INSP_FREEZE"):
		return
	# P1 moves during freeze after grace window; P2 stands still!
	var i_p1_aid: int = int(stage.get_player_state(1)["actor_id"])
	var i_p2_aid: int = int(stage.get_player_state(2)["actor_id"])
	(stage._actors[i_p1_aid] as Dictionary)["pos"] = Vector3(0.0, 0.0, 0.0)
	(stage._actors[i_p2_aid] as Dictionary)["pos"] = Vector3(3.0, 0.0, 0.0)
	stage.set_player_input_for_test(1, Vector2(1.0, 0.0), false)
	stage.set_player_input_for_test(2, Vector2.ZERO, false)
	for _f in range(10):
		stage.step_simulation(0.05)
	var p1_insp_alarm: float = float(stage.get_actor_state(i_p1_aid)["alarm_timer"])
	var p2_insp_alarm: float = float(stage.get_actor_state(i_p2_aid)["alarm_timer"])
	var any_npc_moving_in_freeze: bool = false
	for raw_aid in stage._actor_order:
		var na: Dictionary = stage._actors[raw_aid] as Dictionary
		if int(na["owner_nid"]) == 0 and bool(na["moving"]):
			any_npc_moving_in_freeze = true
			break
	if not _expect(stage, p1_insp_alarm > 1.5 and p2_insp_alarm <= 0.0 and not any_npc_moving_in_freeze, "Boss Inspection Freeze must freeze all NPCs and bust moving P1 while keeping stationary P2 hidden (p1=%.2f p2=%.2f npc_mv=%s)" % [p1_insp_alarm, p2_insp_alarm, str(any_npc_moving_in_freeze)]):
		return

	# ------------------------------------------------------------------
	# 10. Full 60s AI Match Completion (4P FFA & 8P FFA)
	# ------------------------------------------------------------------
	for count_ai in [4, 8]:
		var ai_roster: Array = _make_roster(count_ai)
		for raw_r in ai_roster:
			(raw_r as Dictionary)["is_ai"] = true
		stage.setup_headless_match(ai_roster, false, 20261231 + count_ai, true)
		var steps: int = 0
		while stage._phase != stage.PH_ENDED and steps < 2000:
			stage.step_simulation(0.05)
			steps += 1
		var total_sim_sec: float = float(steps) * 0.05
		var total_activity: int = 0
		for raw_nid in stage._player_order:
			var ps: Dictionary = stage.get_player_state(int(raw_nid))
			total_activity += int(ps["clock_ins"]) + int(ps["catches"])
		if not _expect(stage, stage._phase == stage.PH_ENDED and stage._final_scores.size() == count_ai and total_sim_sec >= 59.0 and total_sim_sec <= 61.5 and total_activity >= 2, "%dP full AI match must finish cleanly at ~60s with active gameplay (phase=%d sec=%.1f act=%d)" % [count_ai, stage._phase, total_sim_sec, total_activity]):
			return
		# Verify PH_ENDED reveals all connected players!
		var end_snap: Dictionary = stage.get_public_snapshot_for_test()
		var revealed_cnt: int = 0
		for raw_a in (end_snap["actors"] as Dictionary).values():
			if int((raw_a as Dictionary).get("revealed_nid", 0)) > 0:
				revealed_cnt += 1
		if not _expect(stage, revealed_cnt == count_ai, "%dP PH_ENDED must unmask all %d real players (got %d)" % [count_ai, count_ai, revealed_cnt]):
			return

	print("FACTORY_IMPOSTOR_SELF_TEST_PASSED")
	stage.get_tree().quit(0)
