extends RefCounted

## Minimalist Industrial Foundry HUD for Catwalk Shove (脆皮钢桥):
## - Top-right kept 100% clear for team-party's HUD
## - Opening YOU corner bracket tracking local player on the Start Deck
## - Bold outlined 3-2-1-GO! countdown
## - Top-left compact Row / Score / Collapse-Timer status badge
## - Top-center mini bridge progress bar + dedicated 8.0s Final Sprint alert pill
## - Dedicated comedy broadcast banner (zero overlap/clipping in EN / CN / TW at 1280x720)
## - Bottom-center minimalist pure-keyboard control strip: [WASD] 过桥 · [空格] 强力推搡
## - End-of-match summary overlay with comedy award titles (黑心推神 / 首席肉垫 / 天选开路王)


class YouMarkerOverlay extends Control:
	var top_left: Vector2 = Vector2.ZERO
	var bound_size: Vector2 = Vector2.ZERO
	var marker_font: Font = null
	var marker_text: String = "YOU"
	var shake_offset: Vector2 = Vector2.ZERO
	var active: bool = false

	func _draw() -> void:
		if not active or bound_size.x <= 1.0 or bound_size.y <= 1.0:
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
		var text_point := start_point + dir * 28.0 + Vector2(minf(dir.x, 0.0) * text_size.x, 0.0)
		var line_pts := PackedVector2Array([
			start_point,
			start_point + dir * 28.0,
			start_point + dir * 28.0 + Vector2(dir.x * text_size.x, 0.0),
		])
		var corner := 16.0
		var shadow := Vector2(2.0, 2.0)
		for pass_idx in range(2):
			var off := (shadow if pass_idx == 0 else Vector2.ZERO) + shake_offset
			var col := Color.BLACK if pass_idx == 0 else Color.WHITE
			var p0 := top_left + off
			var p1 := top_left + Vector2(bound_size.x, 0.0) + off
			var p2 := top_left + bound_size + off
			var p3 := top_left + Vector2(0.0, bound_size.y) + off
			draw_line(p0, p0 + Vector2.RIGHT * corner, col, 2.0)
			draw_line(p0, p0 + Vector2.DOWN * corner, col, 2.0)
			draw_line(p1, p1 + Vector2.LEFT * corner, col, 2.0)
			draw_line(p1, p1 + Vector2.DOWN * corner, col, 2.0)
			draw_line(p2, p2 + Vector2.UP * corner, col, 2.0)
			draw_line(p2, p2 + Vector2.LEFT * corner, col, 2.0)
			draw_line(p3, p3 + Vector2.UP * corner, col, 2.0)
			draw_line(p3, p3 + Vector2.RIGHT * corner, col, 2.0)
			var s_pts := PackedVector2Array([line_pts[0] + off, line_pts[1] + off, line_pts[2] + off])
			draw_polyline(s_pts, col, 2.0, false)
			draw_string(font_to_use, text_point + Vector2(0.0, -4.0) + off, marker_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)


var _layer: CanvasLayer = null
var _ui_font: Font = null
var _num_font: Font = null

var _you_marker: YouMarkerOverlay = null
var _countdown_label: Label = null
var _header_label: Label = null
var _sprint_panel: PanelContainer = null
var _sprint_label: Label = null
var _banner_label: Label = null

var _progress_panel: PanelContainer = null
var _progress_cells: Array = []

var _strip_container: Control = null
var _move_chip: PanelContainer = null
var _move_label: Label = null
var _shove_chip: PanelContainer = null
var _shove_label: Label = null

var _summary_panel: PanelContainer = null
var _summary_title: Label = null
var _summary_body: Label = null
var _summary_awards: Label = null

var _cached_header_txt: String = ""
var _cached_countdown_fsize: int = -1
var _cached_countdown_col: Color = Color(-1.0, 0.0, 0.0, 0.0)
var _cached_shove_txt: String = ""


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
		"PingFang SC", "PingFang TC", "Microsoft YaHei", "Microsoft JhengHei",
		"Noto Sans CJK SC", "Noto Sans CJK TC", "Heiti SC", "Helvetica Neue", "Arial",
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


func setup(parent: Node, bridge_rows: int = 7) -> void:
	if parent == null:
		return
	if _layer != null and is_instance_valid(_layer):
		_rebuild_progress_cells(bridge_rows)
		return

	var fonts: Dictionary = _make_cjk_font()
	_ui_font = fonts["ui"] as Font
	_num_font = fonts["num"] as Font

	_layer = CanvasLayer.new()
	_layer.name = "CatwalkShoveHud"
	_layer.layer = 10
	parent.add_child(_layer)

	var root_ctrl := Control.new()
	root_ctrl.name = "HudRoot"
	root_ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root_ctrl)

	# 1. Opening YOU corner bracket
	_you_marker = YouMarkerOverlay.new()
	_you_marker.name = "YouMarkerOverlay"
	_you_marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_you_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you_marker.marker_font = _ui_font
	_you_marker.marker_text = _loc("YOU", "你", "你")
	_you_marker.visible = false
	root_ctrl.add_child(_you_marker)

	# 2. Large centered 3-2-1-GO! countdown
	_countdown_label = Label.new()
	_countdown_label.name = "CountdownLabel"
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_countdown_label, 78, Color(1.0, 0.90, 0.52), 14, true)
	_countdown_label.visible = false
	root_ctrl.add_child(_countdown_label)

	# 3. Top-left compact Row / Cash / Collapse badge (top-right 100% clear for team-party HUD)
	_header_label = Label.new()
	_header_label.name = "HeaderBadgeLabel"
	_header_label.anchor_left = 0.0
	_header_label.anchor_top = 0.0
	_header_label.offset_left = 18.0
	_header_label.offset_top = 12.0
	_header_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_header_label, 19, Color(1.0, 0.88, 0.42), 6)
	root_ctrl.add_child(_header_label)

	# 4. Top-center compact Bridge Progress Strip
	var prog_center := CenterContainer.new()
	prog_center.name = "ProgressBarCenter"
	prog_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	prog_center.offset_top = 42.0
	prog_center.offset_bottom = 74.0
	prog_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(prog_center)

	_progress_panel = _make_chip_panel(Color(0.06, 0.062, 0.068, 0.86), Color(0.46, 0.42, 0.34, 0.88), 8.0, 4.0)
	_progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_center.add_child(_progress_panel)
	_rebuild_progress_cells(bridge_rows)

	# 5. Urgent 8.0s Final Sprint Pill
	var sprint_center := CenterContainer.new()
	sprint_center.name = "SprintPillCenter"
	sprint_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sprint_center.offset_top = 80.0
	sprint_center.offset_bottom = 114.0
	sprint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(sprint_center)

	_sprint_panel = _make_chip_panel(Color(0.28, 0.05, 0.04, 0.94), Color(1.0, 0.34, 0.20, 1.0), 14.0, 4.0)
	_sprint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprint_panel.visible = false
	sprint_center.add_child(_sprint_panel)

	_sprint_label = Label.new()
	_sprint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sprint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_sprint_label, 19, Color(1.0, 0.90, 0.46), 5)
	_sprint_panel.add_child(_sprint_label)

	# 6. Dedicated Comedy Broadcast Banner
	_banner_label = Label.new()
	_banner_label.name = "ComedyBannerLabel"
	_banner_label.anchor_left = 0.08
	_banner_label.anchor_right = 0.92
	_banner_label.anchor_top = 0.165
	_banner_label.anchor_bottom = 0.235
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_banner_label, 24, Color(1.0, 0.86, 0.30), 7)
	_banner_label.visible = false
	root_ctrl.add_child(_banner_label)

	# 7. Bottom-center Minimalist Pure-Keyboard Strip: [WASD] 过桥 · [空格] 强力推搡
	var bottom_center := CenterContainer.new()
	bottom_center.name = "BottomActionStrip"
	bottom_center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_center.offset_top = -58.0
	bottom_center.offset_bottom = -12.0
	bottom_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(bottom_center)
	_strip_container = bottom_center

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_center.add_child(hbox)

	_move_chip = _make_chip_panel(Color(0.07, 0.075, 0.078, 0.90), Color(0.56, 0.62, 0.66, 0.88), 16.0, 6.0)
	_move_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_move_chip)
	_move_label = Label.new()
	_move_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_move_label, 17, Color(0.88, 0.92, 0.94), 4)
	_move_label.text = _loc("[WASD] MOVE", "[WASD] 过桥", "[WASD] 過橋")
	_move_chip.add_child(_move_label)

	_shove_chip = _make_chip_panel(Color(0.11, 0.06, 0.05, 0.92), Color(0.90, 0.44, 0.22, 0.94), 16.0, 6.0)
	_shove_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_shove_chip)
	_shove_label = Label.new()
	_shove_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_outlined(_shove_label, 17, Color(1.0, 0.76, 0.36), 4)
	_shove_chip.add_child(_shove_label)

	# 8. Standalone End-of-Match Summary Panel with Comedy Awards
	_summary_panel = _make_chip_panel(Color(0.045, 0.042, 0.048, 0.96), Color(0.95, 0.62, 0.20, 0.96), 24.0, 16.0)
	_summary_panel.name = "StandaloneSummaryPanel"
	_summary_panel.anchor_left = 0.5
	_summary_panel.anchor_right = 0.5
	_summary_panel.anchor_top = 0.5
	_summary_panel.anchor_bottom = 0.5
	_summary_panel.offset_left = -310.0
	_summary_panel.offset_right = 310.0
	_summary_panel.offset_top = -195.0
	_summary_panel.offset_bottom = 195.0
	_summary_panel.visible = false
	root_ctrl.add_child(_summary_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_summary_panel.add_child(vbox)

	_summary_title = Label.new()
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_outlined(_summary_title, 26, Color(1.0, 0.84, 0.28), 5)
	vbox.add_child(_summary_title)

	_summary_body = Label.new()
	_summary_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_outlined(_summary_body, 18, Color(0.90, 0.93, 0.96), 4)
	vbox.add_child(_summary_body)

	_summary_awards = Label.new()
	_summary_awards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_outlined(_summary_awards, 16, Color(1.0, 0.76, 0.36), 4)
	vbox.add_child(_summary_awards)


func _rebuild_progress_cells(bridge_rows: int) -> void:
	if _progress_panel == null or not is_instance_valid(_progress_panel):
		return
	for ch in _progress_panel.get_children():
		ch.queue_free()
	_progress_cells.clear()

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_panel.add_child(hb)

	var total_cells: int = bridge_rows + 2
	for r in range(total_cells):
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(40.0 if (r == 0 or r == total_cells - 1) else 28.0, 20.0)
		cell.color = Color(0.24, 0.28, 0.34, 0.95)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(cell)

		var lbl := Label.new()
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_outlined(lbl, 12, Color.WHITE, 3, false)
		if r == 0:
			lbl.text = _loc("ST", "起", "起")
		elif r == total_cells - 1:
			lbl.text = _loc("FIN", "终", "終")
		else:
			lbl.text = str(r)
		cell.add_child(lbl)
		_progress_cells.append({"rect": cell, "lbl": lbl})


func update_progress_bar(rows_state: Array, local_row: int, leader_row: int, bridge_rows: int) -> void:
	if _progress_cells.size() != bridge_rows + 2:
		_rebuild_progress_cells(bridge_rows)
	var finish_row: int = bridge_rows + 1
	for r in range(_progress_cells.size()):
		var entry: Dictionary = _progress_cells[r] as Dictionary
		var rect := entry["rect"] as ColorRect
		var lbl := entry["lbl"] as Label
		if rect == null or not is_instance_valid(rect):
			continue
		var col := Color(0.24, 0.27, 0.32, 0.92)
		if r == finish_row:
			col = Color(0.80, 0.62, 0.18, 0.96)
		elif r < rows_state.size():
			var ri: Dictionary = rows_state[r] as Dictionary
			var ws: int = int(ri.get("warn_state", 0))
			var rev: int = int(ri.get("revealed_safe", -1))
			if ws == 2:
				col = Color(0.14, 0.05, 0.05, 0.72)
			elif ws == 1:
				col = Color(0.90, 0.20, 0.14, 0.98)
			elif rev >= 0:
				col = Color(0.18, 0.66, 0.34, 0.95)
			elif r == 0:
				col = Color(0.32, 0.36, 0.42, 0.95)
		if r == local_row:
			col = Color(1.0, 0.80, 0.18, 1.0)
		elif r == leader_row and r > 0 and r < finish_row:
			col = col.lightened(0.22)
		rect.color = col
		if lbl != null and is_instance_valid(lbl):
			if r == local_row:
				lbl.text = "●"
			elif r == 0:
				lbl.text = "×" if (r < rows_state.size() and int((rows_state[r] as Dictionary).get("warn_state", 0)) == 2) else _loc("ST", "起", "起")
			elif r == finish_row:
				lbl.text = _loc("FIN", "终", "終")
			else:
				lbl.text = "×" if (r < rows_state.size() and int((rows_state[r] as Dictionary).get("warn_state", 0)) == 2) else str(r)


func set_header(local_row: int, bridge_rows: int, local_score: int, next_collapse_sec: float, team_boost: bool) -> void:
	if _header_label == null or not is_instance_valid(_header_label):
		return
	var row_disp: int = clampi(local_row, 0, bridge_rows + 1)
	var col_str: String = _loc("COLLAPSE %.1fs", "后排塌陷 %.1fs", "後排塌陷 %.1fs") % maxf(0.0, next_collapse_sec)
	var boost_str: String = _loc("  ·  ⚡+15% SPD", "  ·  ⚡队友+15%移速", "  ·  ⚡隊友+15%移速") if team_boost else ""
	var row_str: String = _loc("ROW %d/%d", "第 %d/%d 排", "第 %d/%d 排") % [mini(row_disp, bridge_rows), bridge_rows]
	if row_disp > bridge_rows:
		row_str = _loc("FINISHED!", "已冲线!", "已衝線!")
	var full: String = "%s  ·  $%d  ·  %s%s" % [row_str, local_score, col_str, boost_str]
	if _cached_header_txt != full:
		_cached_header_txt = full
		_header_label.text = full


func set_sprint_countdown(active: bool, time_left: float) -> void:
	if _sprint_panel == null or not is_instance_valid(_sprint_panel):
		return
	if _sprint_panel.visible != active:
		_sprint_panel.visible = active
	if not active:
		return
	if _sprint_label != null and is_instance_valid(_sprint_label):
		_sprint_label.text = _loc(
			"FINAL SPRINT! FINISH CLOSES IN %.1fs",
			"终局冲刺! %.1fs 后关闭终点闸门!",
			"終局衝刺! %.1fs 後關閉終點閘門!"
		) % maxf(0.0, time_left)


func set_you_marker(camera: Camera3D, world_pos: Vector3, visible: bool) -> void:
	if _you_marker == null or not is_instance_valid(_you_marker):
		return
	if not visible or camera == null or not is_instance_valid(camera):
		if _you_marker.active or _you_marker.visible:
			_you_marker.active = false
			_you_marker.visible = false
		return

	var center := world_pos + Vector3(0.0, 0.85, 0.0)
	var half := Vector3(0.38, 0.68, 0.38)
	var min_pt := Vector2(INF, INF)
	var max_pt := Vector2(-INF, -INF)
	var vp_h: float = _you_marker.get_viewport_rect().size.y
	if vp_h <= 10.0:
		vp_h = 720.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var wp := center + Vector3(sx * half.x, sy * half.y, sz * half.z)
				if camera.is_position_behind(wp):
					_you_marker.active = false
					_you_marker.visible = false
					return
				var sp := camera.unproject_position(wp)
				min_pt.x = minf(min_pt.x, sp.x)
				min_pt.y = minf(min_pt.y, sp.y)
				max_pt.x = maxf(max_pt.x, sp.x)
				max_pt.y = maxf(max_pt.y, sp.y)
	max_pt.y = minf(max_pt.y, vp_h - 80.0)

	_you_marker.top_left = min_pt
	_you_marker.bound_size = max_pt - min_pt
	var tick_idx: int = int(Time.get_ticks_msec() / 66) % 4
	var jitters: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, -0.5)]
	_you_marker.shake_offset = jitters[tick_idx]
	_you_marker.active = true
	_you_marker.visible = true
	_you_marker.queue_redraw()


func set_countdown(text: String, visible: bool, urgent: bool = false) -> void:
	if _countdown_label == null or not is_instance_valid(_countdown_label):
		return
	if not visible or text.is_empty():
		if _countdown_label.visible:
			_countdown_label.visible = false
		return
	if _countdown_label.text != text:
		_countdown_label.text = text
	var fsize: int = 78 if text.length() <= 3 else 52
	if _cached_countdown_fsize != fsize:
		_cached_countdown_fsize = fsize
		_countdown_label.add_theme_font_size_override("font_size", fsize)
	var is_go: bool = text.to_upper().contains("GO") or text.contains("开跑") or text.contains("開跑")
	var col: Color = Color(1.0, 0.30, 0.22) if urgent else (Color(1.0, 0.80, 0.24) if is_go else Color(1.0, 0.94, 0.72))
	if not _cached_countdown_col.is_equal_approx(col):
		_cached_countdown_col = col
		_countdown_label.add_theme_color_override("font_color", col)
	if not _countdown_label.visible:
		_countdown_label.visible = true


func set_banner(text: String, color: Color, visible: bool) -> void:
	if _banner_label == null or not is_instance_valid(_banner_label):
		return
	if not visible or text.is_empty():
		_banner_label.visible = false
		return
	if _banner_label.text != text:
		_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", color)
	_banner_label.visible = true


func set_action_strip(visible_flag: bool, shove_cd: float, enemy_in_range: bool) -> void:
	if _strip_container == null or not is_instance_valid(_strip_container):
		return
	_strip_container.visible = visible_flag
	if not visible_flag:
		return

	var stxt: String = ""
	if shove_cd > 0.05:
		stxt = _loc("[SPACE] SHOVE %.1fs", "[空格] 推搡冷却 %.1fs", "[空白鍵] 推搡冷卻 %.1fs") % shove_cd
	elif enemy_in_range:
		stxt = _loc("[SPACE] POWER SHOVE!", "[空格] 强力推搡!", "[空白鍵] 強力推搡!")
	else:
		stxt = _loc("[SPACE] POWER SHOVE", "[空格] 强力推搡", "[空白鍵] 強力推搡")

	if _shove_label != null and _cached_shove_txt != stxt:
		_cached_shove_txt = stxt
		_shove_label.text = stxt

	var on_cd: bool = shove_cd > 0.05
	_set_chip_style(
		_shove_chip,
		Color(0.08, 0.07, 0.065, 0.86) if on_cd else (Color(0.32, 0.12, 0.06, 0.96) if enemy_in_range else Color(0.11, 0.07, 0.055, 0.90)),
		Color(0.42, 0.34, 0.28, 0.78) if on_cd else (Color(0.98, 0.48, 0.20, 1.0) if enemy_in_range else Color(0.84, 0.44, 0.22, 0.90))
	)


func show_summary(title: String, rows: Array, awards_line: String, visible_flag: bool) -> void:
	if _summary_panel == null or not is_instance_valid(_summary_panel):
		return
	if not visible_flag:
		_summary_panel.visible = false
		return
	if _summary_title != null and is_instance_valid(_summary_title):
		_summary_title.text = title
	if _summary_body != null and is_instance_valid(_summary_body):
		var lines: Array[String] = []
		for idx in range(rows.size()):
			var item = rows[idx]
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var rnk: int = int(d.get("rank", idx + 1))
				var nick: String = str(d.get("nickname", "P%d" % rnk))
				var ttag: String = str(d.get("team_tag", ""))
				var sc: int = int(d.get("score", 0))
				var fin_str: String = _loc("FIN", "冲线", "衝線") if bool(d.get("finished", false)) else _loc("R%d" % int(d.get("row", 0)), "第%d排" % int(d.get("row", 0)), "第%d排" % int(d.get("row", 0)))
				var you_tag: String = _loc(" (YOU)", " (你)", " (你)") if bool(d.get("is_local", false)) else ""
				var prefix: String = ("%s " % ttag) if not ttag.is_empty() else ""
				lines.append("#%d  %s%s%s  —  $%d  [%s]" % [rnk, prefix, nick, you_tag, sc, fin_str])
		_summary_body.text = "\n".join(lines)
	if _summary_awards != null and is_instance_valid(_summary_awards):
		_summary_awards.text = awards_line
	_summary_panel.visible = true
