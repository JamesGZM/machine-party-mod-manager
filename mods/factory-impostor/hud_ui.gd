extends RefCounted

## Minimalist Industrial Workshop HUD for Factory Impostor (冒牌工人):
## - Top-right kept 100% clear for team-party's HUD
## - Local-only Amber YOU corner bracket tracking local actor during PH_PREP (2.5s) & post-respawn (1.6s)
## - Bold outlined 3-2-1-GO! & final 5s blackout countdown
## - Top-left compact Timer / Overtime 2x / Cash badge
## - Dedicated upper-center event banner (zero overlap across EN/zh-CN/zh-TW at 1280x720)
## - Compact bottom action strip (WASD auto clock-in, SPACE punch cooldown, SHIFT/TAB local self-ping cooldown)
## - Standalone-only end-of-match summary panel with fun titles

class YouMarkerOverlay extends Control:
	var top_left: Vector2 = Vector2.ZERO
	var bound_size: Vector2 = Vector2.ZERO
	var marker_font: Font = null
	var marker_text: String = "YOU"
	var fade_alpha: float = 1.0
	var active: bool = false

	func _draw() -> void:
		if not active or fade_alpha <= 0.01 or bound_size.x <= 1.0 or bound_size.y <= 1.0:
			return
		var font_to_use: Font = marker_font if marker_font != null else ThemeDB.fallback_font
		var viewport_rect := get_viewport_rect()
		var bounds_center := top_left + bound_size * 0.5
		var viewport_center := viewport_rect.size * 0.5
		var dir := Vector2(1.0 if bounds_center.x < viewport_center.x else -1.0, 1.0 if bounds_center.y < viewport_center.y else -1.0)
		var start_point := Vector2(
			top_left.x + maxf(bound_size.x * dir.x, 0.0),
			top_left.y + maxf(bound_size.y * dir.y, 0.0)
		) - dir
		var text_size := font_to_use.get_string_size(marker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		var text_point := start_point + dir * 24.0 + Vector2(minf(dir.x, 0.0) * text_size.x, 0.0)
		var line_pts := PackedVector2Array([
			start_point,
			start_point + dir * 24.0,
			start_point + dir * 24.0 + Vector2(dir.x * text_size.x, 0.0),
		])
		var corner := 13.0
		var shadow := Vector2(2.0, 2.0)
		var amber := Color(1.0, 0.80, 0.20, fade_alpha)
		var black := Color(0.0, 0.0, 0.0, fade_alpha)
		for pass_idx in range(2):
			var off := shadow if pass_idx == 0 else Vector2.ZERO
			var col := black if pass_idx == 0 else amber
			var p0 := top_left + off
			var p1 := top_left + Vector2(bound_size.x, 0.0) + off
			var p2 := top_left + bound_size + off
			var p3 := top_left + Vector2(0.0, bound_size.y) + off
			draw_line(p0, p0 + Vector2.RIGHT * corner, col, 2.5)
			draw_line(p0, p0 + Vector2.DOWN * corner, col, 2.5)
			draw_line(p1, p1 + Vector2.LEFT * corner, col, 2.5)
			draw_line(p1, p1 + Vector2.DOWN * corner, col, 2.5)
			draw_line(p2, p2 + Vector2.UP * corner, col, 2.5)
			draw_line(p2, p2 + Vector2.LEFT * corner, col, 2.5)
			draw_line(p3, p3 + Vector2.UP * corner, col, 2.5)
			draw_line(p3, p3 + Vector2.RIGHT * corner, col, 2.5)
			var s_pts := PackedVector2Array([line_pts[0] + off, line_pts[1] + off, line_pts[2] + off])
			draw_polyline(s_pts, col, 2.5, false)
			draw_string(font_to_use, text_point + Vector2(0.0, -4.0) + off, marker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)


var _layer: CanvasLayer = null
var _ui_font: Font = null
var _num_font: Font = null

var _you_marker: YouMarkerOverlay = null
var _countdown_label: Label = null
var _header_label: Label = null
var _leader_label: Label = null
var _banner_label: Label = null
var _respawn_label: Label = null

var _strip_root: Control = null
var _move_chip: PanelContainer = null
var _move_label: Label = null
var _punch_chip: PanelContainer = null
var _punch_label: Label = null
var _ping_chip: PanelContainer = null
var _ping_label: Label = null

var _summary_panel: PanelContainer = null
var _summary_title: Label = null
var _summary_body: Label = null
var _summary_awards: Label = null

var _cached_header: String = ""
var _cached_leader: String = ""
var _cached_strip_key: String = ""
var _cached_countdown_fsize: int = -1
var _cached_countdown_col: Color = Color(-1.0, 0.0, 0.0, 0.0)


static func _loc(en: String, cn: String, tw: String) -> String:
	var low: String = TranslationServer.get_locale().to_lower()
	if low == "zht" or low.contains("tw") or low.contains("hk") or low.contains("hant") or low.contains("mo"):
		return tw
	if low.begins_with("zh") or low == "zhs":
		return cn
	return en


static func _make_cjk_font() -> Dictionary:
	var raw_font: Font = null
	if ResourceLoader.exists("res://fonts/Terminal F4.ttf"):
		raw_font = ResourceLoader.load("res://fonts/Terminal F4.ttf") as Font
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"PingFang TC", "PingFang SC", "Microsoft JhengHei", "Microsoft YaHei",
		"Noto Sans CJK TC", "Noto Sans CJK SC", "Heiti TC", "Helvetica Neue", "Arial",
	])
	var ui_font: Font = sys
	if raw_font != null:
		var fv := FontVariation.new()
		fv.base_font = raw_font
		fv.fallbacks = [sys]
		ui_font = fv
	return {
		"ui": ui_font,
		"num": raw_font if raw_font != null else ui_font,
	}


static func _make_chip_panel(bg: Color, border: Color, pad_h: float, pad_v: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _set_chip_style(panel: PanelContainer, bg: Color, border: Color) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var sb := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.bg_color = bg
		sb.border_color = border


func _apply_outlined(lbl: Label, size: int, col: Color, outline: int, use_num: bool = false) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", outline)
	var f: Font = _num_font if (use_num and _num_font != null) else _ui_font
	if f != null:
		lbl.add_theme_font_override("font", f)


func setup(parent: Node) -> void:
	if parent == null:
		return
	if _layer != null and is_instance_valid(_layer):
		return

	var fonts: Dictionary = _make_cjk_font()
	_ui_font = fonts["ui"] as Font
	_num_font = fonts["num"] as Font

	_layer = CanvasLayer.new()
	_layer.name = "FactoryImpostorHud"
	_layer.layer = 10
	parent.add_child(_layer)

	var root_ctrl := Control.new()
	root_ctrl.name = "HudRoot"
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root_ctrl)

	# 1. Local-only Amber YOU corner bracket
	_you_marker = YouMarkerOverlay.new()
	_you_marker.name = "YouMarkerOverlay"
	_you_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_you_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you_marker.marker_font = _ui_font
	_you_marker.marker_text = _loc("YOU", "你", "你")
	_you_marker.visible = false
	root_ctrl.add_child(_you_marker)

	# 2. Large centered 3-2-1-GO! / urgent countdown
	_countdown_label = Label.new()
	_countdown_label.name = "CountdownLabel"
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_countdown_label, 76, Color(1.0, 0.88, 0.42), 14, true)
	_countdown_label.visible = false
	root_ctrl.add_child(_countdown_label)

	# 3. Top-left compact Timer / Payout / Cash header (keeps top-right clear for team-party!)
	_header_label = Label.new()
	_header_label.name = "HeaderBadgeLabel"
	_header_label.anchor_left = 0.0
	_header_label.anchor_top = 0.0
	_header_label.offset_left = 18.0
	_header_label.offset_top = 12.0
	_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_header_label, 19, Color(1.0, 0.88, 0.44), 6)
	root_ctrl.add_child(_header_label)

	# 3b. Compact live cash leaderboard directly beneath top-left header (zero actor_id leak!)
	_leader_label = Label.new()
	_leader_label.name = "MiniLeaderboardLabel"
	_leader_label.anchor_left = 0.0
	_leader_label.anchor_top = 0.0
	_leader_label.offset_left = 18.0
	_leader_label.offset_top = 38.0
	_leader_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_leader_label, 14, Color(0.86, 0.90, 0.94), 5)
	_leader_label.text = ""
	root_ctrl.add_child(_leader_label)

	# 4. Upper-center dedicated event banner
	_banner_label = Label.new()
	_banner_label.name = "EventBannerLabel"
	_banner_label.anchor_left = 0.10
	_banner_label.anchor_right = 0.90
	_banner_label.anchor_top = 0.088
	_banner_label.anchor_bottom = 0.148
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_banner_label, 23, Color(1.0, 0.86, 0.30), 7)
	_banner_label.visible = false
	root_ctrl.add_child(_banner_label)

	# 5. Center-lower KO respawn notice ("HIJACKING NEW DUMMY IN 1.8s...")
	_respawn_label = Label.new()
	_respawn_label.name = "RespawnNoticeLabel"
	_respawn_label.anchor_left = 0.18
	_respawn_label.anchor_right = 0.82
	_respawn_label.anchor_top = 0.72
	_respawn_label.anchor_bottom = 0.79
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_respawn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_respawn_label, 22, Color(1.0, 0.74, 0.24), 7)
	_respawn_label.visible = false
	root_ctrl.add_child(_respawn_label)

	# 6. Bottom compact 3-chip action strip (WASD + SPACE + SHIFT/TAB)
	var strip_center := CenterContainer.new()
	strip_center.name = "BottomActionStrip"
	strip_center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip_center.offset_top = -54.0
	strip_center.offset_bottom = -12.0
	strip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(strip_center)
	_strip_root = strip_center

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_center.add_child(hbox)

	_move_chip = _make_chip_panel(Color(0.05, 0.06, 0.07, 0.88), Color(0.56, 0.62, 0.68, 0.88), 14.0, 6.0)
	_move_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_move_chip)
	_move_label = Label.new()
	_move_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_move_label, 15, Color(0.90, 0.92, 0.95), 4)
	_move_chip.add_child(_move_label)

	_punch_chip = _make_chip_panel(Color(0.06, 0.08, 0.06, 0.90), Color(0.32, 0.96, 0.50, 0.92), 14.0, 6.0)
	_punch_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_punch_chip)
	_punch_label = Label.new()
	_punch_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_punch_label, 15, Color(0.92, 1.0, 0.92), 4)
	_punch_chip.add_child(_punch_label)

	_ping_chip = _make_chip_panel(Color(0.05, 0.07, 0.09, 0.88), Color(0.34, 0.86, 1.0, 0.88), 14.0, 6.0)
	_ping_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_ping_chip)
	_ping_label = Label.new()
	_ping_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_ping_label, 15, Color(0.84, 0.96, 1.0), 4)
	_ping_chip.add_child(_ping_label)

	# 7. Standalone-only End-of-Match Summary Panel
	var sum_center := CenterContainer.new()
	sum_center.name = "SummaryCenter"
	sum_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sum_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(sum_center)

	_summary_panel = _make_chip_panel(Color(0.04, 0.045, 0.055, 0.94), Color(1.0, 0.82, 0.24, 0.95), 26.0, 20.0)
	_summary_panel.custom_minimum_size = Vector2(540.0, 0.0)
	_summary_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_panel.visible = false
	sum_center.add_child(_summary_panel)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 10)
	svbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_panel.add_child(svbox)

	_summary_title = Label.new()
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_outlined(_summary_title, 26, Color(1.0, 0.88, 0.34), 6)
	svbox.add_child(_summary_title)

	_summary_body = Label.new()
	_apply_outlined(_summary_body, 17, Color(0.92, 0.94, 0.96), 4)
	svbox.add_child(_summary_body)

	_summary_awards = Label.new()
	_summary_awards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_awards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_outlined(_summary_awards, 16, Color(1.0, 0.82, 0.36), 4)
	svbox.add_child(_summary_awards)


func set_you_marker(cam: Camera3D, world_pos: Vector3, active: bool, alpha: float = 1.0) -> void:
	if _you_marker == null or not is_instance_valid(_you_marker):
		return
	if not active or cam == null or not is_instance_valid(cam) or cam.is_position_behind(world_pos + Vector3(0.0, 0.8, 0.0)):
		_you_marker.active = false
		_you_marker.visible = false
		return
	var head_2d: Vector2 = cam.unproject_position(world_pos + Vector3(0.0, 1.55, 0.0))
	var foot_2d: Vector2 = cam.unproject_position(world_pos + Vector3(0.0, -0.05, 0.0))
	var h: float = clampf(absf(foot_2d.y - head_2d.y) + 14.0, 44.0, 118.0)
	var w: float = h * 0.68
	var cx: float = (head_2d.x + foot_2d.x) * 0.5
	var cy: float = (head_2d.y + foot_2d.y) * 0.5
	_you_marker.top_left = Vector2(cx - w * 0.5, cy - h * 0.5)
	_you_marker.bound_size = Vector2(w, h)
	_you_marker.fade_alpha = clampf(alpha, 0.0, 1.0)
	_you_marker.active = true
	_you_marker.visible = true
	_you_marker.queue_redraw()


func set_countdown(txt: String, show: bool, urgent: bool = false) -> void:
	if _countdown_label == null or not is_instance_valid(_countdown_label):
		return
	_countdown_label.visible = show
	if not show:
		return
	_countdown_label.text = txt
	var fsize: int = 86 if urgent else 74
	var col: Color = Color(1.0, 0.34, 0.24) if urgent else Color(1.0, 0.88, 0.42)
	if fsize != _cached_countdown_fsize:
		_cached_countdown_fsize = fsize
		_countdown_label.add_theme_font_size_override("font_size", fsize)
	if col != _cached_countdown_col:
		_cached_countdown_col = col
		_countdown_label.add_theme_color_override("font_color", col)


func set_header(time_left: float, overtime: bool, my_gold: int, my_catches: int, my_clocks: int, team_mode: bool) -> void:
	if _header_label == null or not is_instance_valid(_header_label):
		return
	var secs: int = maxi(0, int(ceil(time_left)))
	var mm: int = secs / 60
	var ss: int = secs % 60
	var t_str: String = "%02d:%02d" % [mm, ss]
	var txt: String = ""
	if overtime:
		txt = _loc(
			"%s  ·  2× OVERTIME!  ·  $%d  (KO %d · CLK %d)" % [t_str, my_gold, my_catches, my_clocks],
			"%s  ·  停电 2× 加班!  ·  $%d  (揪人 %d · 打卡 %d)" % [t_str, my_gold, my_catches, my_clocks],
			"%s  ·  停電 2× 加班!  ·  $%d  (揪人 %d · 打卡 %d)" % [t_str, my_gold, my_catches, my_clocks]
		)
	else:
		var mode_tag: String = _loc("TEAM", "组队", "組隊") if team_mode else _loc("FFA", "混战", "混戰")
		txt = _loc(
			"%s  ·  %s  ·  $%d  (KO %d · CLK %d)" % [t_str, mode_tag, my_gold, my_catches, my_clocks],
			"%s  ·  %s  ·  $%d  (揪人 %d · 打卡 %d)" % [t_str, mode_tag, my_gold, my_catches, my_clocks],
			"%s  ·  %s  ·  $%d  (揪人 %d · 打卡 %d)" % [t_str, mode_tag, my_gold, my_catches, my_clocks]
		)
	if txt != _cached_header:
		_cached_header = txt
		_header_label.text = txt
		_header_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.24) if overtime else Color(1.0, 0.88, 0.44))


func set_leaderboard(entries: Array) -> void:
	if _leader_label == null or not is_instance_valid(_leader_label):
		return
	var parts: Array[String] = []
	var shown: int = mini(entries.size(), 4)
	for i in range(shown):
		var e: Dictionary = entries[i] as Dictionary
		var mark: String = "★" if bool(e.get("is_local", false)) else ""
		var nm: String = str(e.get("name", "P"))
		if nm.length() > 8:
			nm = nm.substr(0, 8)
		parts.append("#%d %s%s $%d" % [i + 1, mark, nm, int(e.get("gold", 0))])
	var txt: String = "  ·  ".join(parts)
	if txt != _cached_leader:
		_cached_leader = txt
		_leader_label.text = txt


func set_banner(txt: String, col: Color, show: bool) -> void:
	if _banner_label == null or not is_instance_valid(_banner_label):
		return
	_banner_label.visible = show and not txt.is_empty()
	if _banner_label.visible:
		_banner_label.text = txt
		_banner_label.add_theme_color_override("font_color", col)


func set_respawn_notice(respawn_rem: float, show: bool) -> void:
	if _respawn_label == null or not is_instance_valid(_respawn_label):
		return
	_respawn_label.visible = show and respawn_rem > 0.0
	if _respawn_label.visible:
		_respawn_label.text = _loc(
			"KNOCKED OUT! HIJACKING NEW DUMMY IN %.1fs..." % respawn_rem,
			"被揪出飞走了！%.1f 秒后秘密附身新假人..." % respawn_rem,
			"被揪出飛走了！%.1f 秒後秘密附身新假人..." % respawn_rem
		)


func set_action_strip(visible_strip: bool, punch_cd: float, ping_cd: float, alarm_rem: float, overtime: bool) -> void:
	if _strip_root == null or not is_instance_valid(_strip_root):
		return
	_strip_root.visible = visible_strip
	if not visible_strip:
		return
	var p_key: int = int(ceil(punch_cd * 10.0))
	var g_key: int = int(ceil(ping_cd * 10.0))
	var a_key: int = int(ceil(alarm_rem * 10.0))
	var key: String = "%d|%d|%d|%s" % [p_key, g_key, a_key, str(overtime)]
	if key == _cached_strip_key:
		return
	_cached_strip_key = key

	var clk_pay: int = 90 if overtime else 45
	var catch_pay: int = 160 if overtime else 80
	_move_label.text = _loc(
		"[WASD] STAND 1.2s AT LIT CLOCK (+$%d)" % clk_pay,
		"[WASD] 靠亮灯打卡机站 1.2s (+$%d)" % clk_pay,
		"[WASD] 靠亮燈打卡機站 1.2s (+$%d)" % clk_pay
	)

	if alarm_rem > 0.05:
		_punch_label.text = _loc(
			"[SPACE] ALARM EXPOSED! %.1fs" % alarm_rem,
			"[空格] 假人警报暴露中! %.1fs" % alarm_rem,
			"[空白鍵] 假人警報暴露中! %.1fs" % alarm_rem
		)
		_set_chip_style(_punch_chip, Color(0.24, 0.04, 0.04, 0.94), Color(1.0, 0.22, 0.18, 0.98))
		_punch_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.68))
	elif punch_cd > 0.05:
		_punch_label.text = _loc(
			"[SPACE] PUNCH %.1fs" % punch_cd,
			"[空格] 挥拳冷却 %.1fs" % punch_cd,
			"[空白鍵] 揮拳冷卻 %.1fs" % punch_cd
		)
		_set_chip_style(_punch_chip, Color(0.08, 0.08, 0.09, 0.88), Color(0.45, 0.48, 0.52, 0.80))
		_punch_label.add_theme_color_override("font_color", Color(0.70, 0.74, 0.78))
	else:
		_punch_label.text = _loc(
			"[SPACE] PUNCH (+$%d)" % catch_pay,
			"[空格] 一拳揪真人 (+$%d)" % catch_pay,
			"[空白鍵] 一拳揪真人 (+$%d)" % catch_pay
		)
		_set_chip_style(_punch_chip, Color(0.05, 0.12, 0.07, 0.92), Color(0.30, 0.96, 0.48, 0.94))
		_punch_label.add_theme_color_override("font_color", Color(0.86, 1.0, 0.88))

	if ping_cd > 0.05:
		_ping_label.text = _loc(
			"[SHIFT/TAB] PING %.1fs" % ping_cd,
			"[SHIFT/TAB] 定位微光 %.1fs" % ping_cd,
			"[SHIFT/TAB] 定位微光 %.1fs" % ping_cd
		)
		_set_chip_style(_ping_chip, Color(0.07, 0.08, 0.09, 0.85), Color(0.40, 0.45, 0.50, 0.72))
		_ping_label.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76))
	else:
		_ping_label.text = _loc(
			"[SHIFT/TAB] SELF-PING",
			"[SHIFT/TAB] 本机防迷路",
			"[SHIFT/TAB] 本機防迷路"
		)
		_set_chip_style(_ping_chip, Color(0.04, 0.09, 0.13, 0.90), Color(0.34, 0.86, 1.0, 0.92))
		_ping_label.add_theme_color_override("font_color", Color(0.82, 0.96, 1.0))


func show_summary(title: String, rows: Array, awards_text: String, show: bool) -> void:
	if _summary_panel == null or not is_instance_valid(_summary_panel):
		return
	_summary_panel.visible = show
	if not show:
		return
	_summary_title.text = title
	var lines: Array[String] = []
	for raw_r in rows:
		var r: Dictionary = raw_r as Dictionary
		var ttag: String = str(r.get("team_tag", ""))
		var prefix: String = "" if ttag.is_empty() else (ttag + " ")
		var mark: String = "  ◀" if bool(r.get("is_local", false)) else ""
		lines.append("#%d  %s%s  —  $%d  (%s %d · %s %d · %s %d)%s" % [
			int(r.get("rank", 1)),
			prefix,
			str(r.get("nickname", "P")),
			int(r.get("gold", 0)),
			_loc("KO", "揪人", "揪人"),
			int(r.get("catches", 0)),
			_loc("CLK", "打卡", "打卡"),
			int(r.get("clock_ins", 0)),
			_loc("MISS", "错假", "錯假"),
			int(r.get("wrong_punches", 0)),
			mark,
		])
	_summary_body.text = "\n".join(lines)
	_summary_awards.text = awards_text
	_summary_awards.visible = not awards_text.is_empty()
