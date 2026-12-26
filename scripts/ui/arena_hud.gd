extends RefCounted
## Constructs the Flat Vector combat arena HUD, board, hand controls, Joker tray shell,
## and handles Planning <-> Combat phase layout transitions.

const FlatHP := preload("res://scripts/ui/flat_hp_bar.gd")
const FlatCharacter := preload("res://scripts/ui/flat_character.gd")
const CombatEnemy := preload("res://scripts/enemy/combat_enemy.gd")
const ArenaLayout := preload("res://scripts/ui/arena_layout.gd")
const Martial := preload("res://scripts/core/domino_martial.gd")


func tex(v: Control, path: String) -> Texture2D:
	if not v._tex_cache.has(path):
		v._tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return v._tex_cache[path]


func tab_style(v: Control, _lit: bool) -> StyleBoxTexture:
	return flat_style(v, "flag-normal.svg")


func flat_style(v: Control, file: String) -> StyleBoxTexture:
	var key := "flat_style_" + file
	if not v._tex_cache.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = tex(v, "res://assets/flat-vector/" + file)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			sb.set_content_margin(side, 0.0)
		v._tex_cache[key] = sb
	return v._tex_cache[key] as StyleBoxTexture


func flat_picture(v: Control, file: String, box: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = tex(v, "res://assets/flat-vector/" + file)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = box.position
	pic.size = box.size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func flat_control(v: Control, b: Button, prefix: String, area: Rect2, fs: int, tint: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, flat_style(v, prefix + "-" + state + ".svg"))
	var label := Label.new()
	label.position = area.position
	label.size = area.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(label)
	b.set_meta("flat_label", label)
	b.text = ""


func flat_text(b: Button, value: String) -> void:
	var label: Label = b.get_meta("flat_label")
	label.text = value
	b.tooltip_text = value


func speed_label(v: Control) -> void:
	flat_text(v.speed_btn, "×%d" % roundi(Engine.time_scale))


func card_label(parent: Control, size_px: int, pos: Vector2, sz: Vector2, align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func add_label(v: Control, text: String, size: int, pos: Vector2, w: float = 600.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.position = pos
	l.size = Vector2(w, size * 1.6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	return l


func add_version_stamp(v: Control) -> void:
	var text: String = "v%s" % ProjectSettings.get_setting("application/config/version", "0.0.0")
	if FileAccess.file_exists("res://build_info.txt"):
		var info := FileAccess.get_file_as_string("res://build_info.txt").strip_edges()
		if info != "":
			text += " · " + info
	var lbl := Label.new()
	lbl.name = "VersionStamp"
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 4000
	lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_child(lbl)


func make_char(v: Control, kind: String, home: Vector2) -> FlatCharacter:
	var actor: FlatCharacter = CombatEnemy.new() if kind == "enemy" else FlatCharacter.new()
	actor.name = "FlatHero" if kind == "hero" else "FlatEnemy"
	actor.position = home
	actor.size = ArenaLayout.HERO_RECT.size if kind == "hero" else ArenaLayout.ENEMY_RECT.size
	actor.pivot_offset = actor.size * Vector2(0.5, 1.0)
	actor.configure(kind)
	actor.enable_idle(FlatCharacter.live_idle_allowed())
	v.add_child(actor)
	return actor


func make_bar(v: Control, pos: Vector2, side: String, w: float) -> FlatHP:
	var bar := FlatHP.new()
	bar.position = pos
	bar.size = Vector2(w, 54)
	bar.configure(side)
	v.add_child(bar)
	return bar


func build(v: Control) -> void:
	_build_backdrop(v)
	_build_top_hud(v)
	_build_board_row(v)
	_build_actors(v)
	_build_boss_ui(v)
	_build_hand_and_actions(v)
	_build_joker_tray(v)
	_build_martial_bar(v)
	v.msg = add_label(v, "", 40, Vector2(505, 300), 930.0)


func _build_backdrop(v: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color("#171320")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bg)
	var pv := Panel.new()
	pv.position = Vector2.ZERO
	pv.size = Vector2(1920, v.PREVIEW_H)
	var pvs := StyleBoxFlat.new()
	pvs.bg_color = Color("#241d3a")
	pvs.border_color = Color("#c9a24b")
	pvs.border_width_bottom = 5
	pv.add_theme_stylebox_override("panel", pvs)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pv)
	pv.hide()
	var arena := flat_picture(v, "environment.svg", Rect2(0, 0, 1920, 1080))
	arena.name = "FlatArena"
	v.add_child(arena)


func _build_top_hud(v: Control) -> void:
	v.add_child(flat_picture(v, "stage.svg", ArenaLayout.STAGE_RECT))
	v.stage_lbl = card_label(v, 24, ArenaLayout.STAGE_LBL_RECT.position, ArenaLayout.STAGE_LBL_RECT.size, HORIZONTAL_ALIGNMENT_CENTER)
	v.intent_box = Panel.new()
	v.intent_box.position = Vector2(1680, 320)
	v.intent_box.size = Vector2(98, 74)
	v.intent_box.z_index = 6
	v.intent_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var ib_sb := StyleBoxFlat.new()
	ib_sb.bg_color = Color(0.11, 0.08, 0.17, 0.92)
	ib_sb.set_corner_radius_all(12)
	ib_sb.set_border_width_all(2)
	ib_sb.border_color = Color("#e34b5c")
	ib_sb.shadow_color = Color(0, 0, 0, 0.48)
	ib_sb.shadow_size = 6
	ib_sb.shadow_offset = Vector2(0, 3)
	v.intent_box.add_theme_stylebox_override("panel", ib_sb)
	v.add_child(v.intent_box)
	v.intent_lbl = card_label(v.intent_box, 23, Vector2(2, 4), Vector2(94, 36), HORIZONTAL_ALIGNMENT_CENTER)
	v.intent_lbl.add_theme_color_override("font_color", Color("#ffecee"))
	v.intent_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	v.intent_lbl.add_theme_constant_override("outline_size", 5)
	v.intent_slot_lbl = card_label(v.intent_box, 13, Vector2(7, 44), Vector2(84, 22), HORIZONTAL_ALIGNMENT_CENTER)
	var is_sb := StyleBoxFlat.new()
	is_sb.bg_color = Color("#a82438")
	is_sb.set_corner_radius_all(6)
	v.intent_slot_lbl.add_theme_stylebox_override("normal", is_sb)
	v.intent_slot_lbl.add_theme_color_override("font_color", Color("#fff2f3"))
	v.enemy_bar = make_bar(v, Vector2(1441, 198), "enemy", 246.0)
	v.enemy_bar.size = Vector2(246.0, 36.0)
	v.enemy_lbl = card_label(v, 20, Vector2(1441, 198), Vector2(246, 36), HORIZONTAL_ALIGNMENT_CENTER)
	v.hp_bar = make_bar(v, ArenaLayout.HERO_HP_RECT.position, "hero", ArenaLayout.HERO_HP_RECT.size.x)
	v.hp_bar.size = ArenaLayout.HERO_HP_RECT.size
	v.hp_lbl = card_label(v, 20, ArenaLayout.HERO_HP_RECT.position, ArenaLayout.HERO_HP_RECT.size, HORIZONTAL_ALIGNMENT_CENTER)
	for l in [v.enemy_lbl, v.hp_lbl]:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
	v.add_child(flat_picture(v, "gold.svg", ArenaLayout.GOLD_RECT))
	v.gold_lbl = card_label(v, 26, ArenaLayout.GOLD_LBL_RECT.position, ArenaLayout.GOLD_LBL_RECT.size, HORIZONTAL_ALIGNMENT_CENTER)
	v.speed_btn = Button.new()
	v.speed_btn.position = Vector2(32, 21)
	v.speed_btn.size = Vector2(138, 54)
	v.speed_btn.add_theme_font_size_override("font_size", 26)
	v.speed_btn.z_index = 5
	v.speed_btn.pressed.connect(func():
		Engine.time_scale = {1.0: 2.0, 2.0: 3.0}.get(Engine.time_scale, 1.0)
		speed_label(v))
	v.add_child(v.speed_btn)
	for state in ["normal", "hover", "pressed", "disabled"]:
		v.speed_btn.add_theme_stylebox_override(state, flat_style(v, "speed.svg"))
	var speed_value := card_label(v.speed_btn, 24, Vector2(68, 0), Vector2(56, 54), HORIZONTAL_ALIGNMENT_CENTER)
	v.speed_btn.set_meta("flat_label", speed_value)
	speed_label(v)


func _build_board_row(v: Control) -> void:
	var frame_w := 1410.0
	var frame_x := 960.0 - 691.0 * (frame_w / 1390.0)
	v.board_frame = flat_picture(v, "board-frame.svg", Rect2(frame_x, v.ROW_Y + v.BOARD_FRAME_DY, frame_w, 294.0))
	v.board_frame.name = "FlatBoardFrame"
	v.board_frame.stretch_mode = TextureRect.STRETCH_SCALE
	v.add_child(v.board_frame)
	for i in v.N:
		var b := Button.new()
		b.position = tile_plan_pos(v, i)
		b.custom_minimum_size = Vector2(v.TILE, v.TILE)
		b.size = Vector2(v.TILE, v.TILE)
		b.clip_text = true
		b.pivot_offset = b.size * 0.5
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.pressed.connect(v._on_tile.bind(i))
		v.add_child(b)
		v.tile_btns.append(b)
		var gs := TextureRect.new()
		gs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gs.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gs.size = Vector2(v.TILE - 28.0, v.TILE - 22.0)
		gs.position = Vector2(14, 13)
		b.add_child(gs)
		b.set_meta("gem", gs)
		var tile_lv2 := card_label(b, 12, Vector2(v.TILE - 44.0, v.TILE - 25.0), Vector2(38, 20), HORIZONTAL_ALIGNMENT_CENTER)
		tile_lv2.text = "Lv2"
		var lv2_sb := StyleBoxFlat.new()
		lv2_sb.bg_color = Color("#1a1428")
		lv2_sb.set_border_width_all(2)
		lv2_sb.border_color = Color("#ffd94a")
		lv2_sb.set_corner_radius_all(6)
		tile_lv2.add_theme_stylebox_override("normal", lv2_sb)
		tile_lv2.add_theme_color_override("font_color", Color("#ffe373"))
		tile_lv2.visible = false
		b.set_meta("lv2_mark", tile_lv2)
		var gl := Label.new()
		gl.size = Vector2(v.TILE - 24.0, 28.0)
		gl.position = Vector2(12, v.TILE + 4.0)
		gl.clip_text = true
		var gbg := StyleBoxFlat.new()
		gbg.bg_color = Color(0.06, 0.05, 0.10, 0.88)
		gbg.set_corner_radius_all(8)
		gl.add_theme_stylebox_override("normal", gbg)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.add_theme_font_size_override("font_size", 20)
		gl.add_theme_constant_override("outline_size", 6)
		gl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_child(gl)
		b.set_meta("gem_lbl", gl)
		var active_ring := Panel.new()
		active_ring.position = Vector2(-4, -4)
		active_ring.size = Vector2(v.TILE + 8.0, v.TILE + 8.0)
		active_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ar_sb := StyleBoxFlat.new()
		ar_sb.bg_color = Color(1.0, 0.86, 0.35, 0.18)
		ar_sb.set_border_width_all(6)
		ar_sb.border_color = Color("#ffd966")
		ar_sb.set_corner_radius_all(18)
		active_ring.add_theme_stylebox_override("panel", ar_sb)
		active_ring.visible = false
		b.add_child(active_ring)
		v.tile_active_rings.append(active_ring)
		var tab := Panel.new()
		tab.position = Vector2(b.position.x + (v.TILE - v.TAB_W) * 0.5, v.ROW_Y + v.TAB_DY)
		tab.size = Vector2(v.TAB_W, v.TAB_H)
		tab.z_index = 2
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_theme_stylebox_override("panel", tab_style(v, false))
		v.add_child(tab)
		v.tile_tabs.append(tab)
		var n := Label.new()
		n.text = str(i + 1)
		n.add_theme_font_size_override("font_size", 20)
		n.add_theme_color_override("font_color", Color("#F0CF86"))
		n.position = Vector2(13.0, 11.0)
		n.size = Vector2(28, 32)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		var k := TextureRect.new()
		k.texture = tex(v, "res://assets/emblems/emblem_n_gold.svg")
		k.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		k.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		k.position = Vector2(v.TILE - 52.0, 6)
		k.size = Vector2(46, 46)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.visible = false
		b.add_child(k)
		v.tile_kept.append(k)
		var prev_frm := Panel.new()
		prev_frm.position = Vector2(5, 5)
		prev_frm.size = Vector2(v.TILE - 10.0, v.TILE - 10.0)
		prev_frm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prev_frm.visible = false
		b.add_child(prev_frm)
		v.tile_prev.append(prev_frm)
		var trace_label := Label.new()
		trace_label.position = Vector2(0, v.TILE - 51.0)
		trace_label.size = Vector2(v.TILE, 44)
		trace_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trace_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		trace_label.add_theme_font_size_override("font_size", 36)
		trace_label.add_theme_color_override("font_outline_color", Color("#171222"))
		trace_label.add_theme_constant_override("outline_size", 7)
		trace_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trace_label.hide()
		b.add_child(trace_label)
		b.set_meta("trace_label", trace_label)


func _build_actors(v: Control) -> void:
	v.hero = make_char(v, "hero", v.HERO_HOME)
	v.enemy = make_char(v, "enemy", v.ENEMY_HOME)
	v.badge = add_label(v, "", 42, v.HERO_HOME + Vector2(70, 8), 200.0)
	v.badge.z_index = 8
	v.badge.visible = false
	v.badge.pivot_offset = Vector2(100, 40)
	v.flag = flat_picture(v, "flag-threat.svg", Rect2(0, 0, v.FLAG_W, v.FLAG_H))
	v.flag.pivot_offset = v.flag.size * 0.5
	v.flag.z_index = 3
	v.add_child(v.flag)
	v.flag2 = v.flag.duplicate() as TextureRect
	v.flag2.visible = false
	v.add_child(v.flag2)
	v.fire = Label.new()
	v.fire.text = "🔥"
	v.fire.add_theme_font_size_override("font_size", 80)
	v.fire.size = Vector2(v.TILE, 100)
	v.fire.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.fire.visible = false
	v.fire.z_index = 10
	v.add_child(v.fire)


func _build_boss_ui(v: Control) -> void:
	v.boss_box = PanelContainer.new()
	v.boss_box.position = Vector2(1680, 404)
	v.boss_box.custom_minimum_size = Vector2(194, 0)
	v.boss_box.size = Vector2(194, 0)
	v.boss_box.z_index = 6
	v.boss_box.visible = false
	v.boss_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var bb_sb := StyleBoxFlat.new()
	bb_sb.bg_color = Color(0.09, 0.07, 0.15, 0.94)
	bb_sb.set_corner_radius_all(12)
	bb_sb.set_border_width_all(2)
	bb_sb.border_width_top = 3
	bb_sb.border_color = Color("#e8b84b")
	bb_sb.shadow_color = Color(0, 0, 0, 0.55)
	bb_sb.shadow_size = 7
	bb_sb.shadow_offset = Vector2(0, 4)
	bb_sb.content_margin_left = 11
	bb_sb.content_margin_right = 11
	bb_sb.content_margin_top = 9
	bb_sb.content_margin_bottom = 10
	v.boss_box.add_theme_stylebox_override("panel", bb_sb)
	v.add_child(v.boss_box)
	var boss_vbox := VBoxContainer.new()
	boss_vbox.add_theme_constant_override("separation", 6)
	boss_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.boss_box.add_child(boss_vbox)
	var boss_hdr := HBoxContainer.new()
	boss_hdr.add_theme_constant_override("separation", 8)
	boss_hdr.alignment = BoxContainer.ALIGNMENT_BEGIN
	boss_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(boss_hdr)
	var boss_ico_wrap := PanelContainer.new()
	boss_ico_wrap.custom_minimum_size = Vector2(32, 32)
	boss_ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bi_sb := StyleBoxFlat.new()
	bi_sb.bg_color = Color("#2e1830")
	bi_sb.set_corner_radius_all(8)
	bi_sb.set_border_width_all(1)
	bi_sb.border_color = Color("#e8b84b")
	boss_ico_wrap.add_theme_stylebox_override("panel", bi_sb)
	boss_hdr.add_child(boss_ico_wrap)
	v.boss_icon_lbl = Label.new()
	v.boss_icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.boss_icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.boss_icon_lbl.add_theme_font_size_override("font_size", 18)
	v.boss_icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_ico_wrap.add_child(v.boss_icon_lbl)
	var boss_titles := VBoxContainer.new()
	boss_titles.add_theme_constant_override("separation", -2)
	boss_titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hdr.add_child(boss_titles)
	var boss_tag := Label.new()
	boss_tag.text = "สกิลบอส"
	boss_tag.add_theme_font_size_override("font_size", 11)
	boss_tag.add_theme_color_override("font_color", Color("#f4c95d"))
	boss_tag.add_theme_color_override("font_outline_color", Color.BLACK)
	boss_tag.add_theme_constant_override("outline_size", 3)
	boss_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_titles.add_child(boss_tag)
	v.boss_name_lbl = Label.new()
	v.boss_name_lbl.add_theme_font_size_override("font_size", 16)
	v.boss_name_lbl.add_theme_color_override("font_color", Color("#fff6e0"))
	v.boss_name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	v.boss_name_lbl.add_theme_constant_override("outline_size", 4)
	v.boss_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_titles.add_child(v.boss_name_lbl)
	var boss_div := ColorRect.new()
	boss_div.custom_minimum_size = Vector2(0, 1)
	boss_div.color = Color(0.91, 0.72, 0.29, 0.36)
	boss_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(boss_div)
	v.boss_lbl = Label.new()
	v.boss_lbl.custom_minimum_size = Vector2(170, 0)
	v.boss_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.boss_lbl.add_theme_font_size_override("font_size", 14)
	v.boss_lbl.add_theme_color_override("font_color", Color("#ebe6f5"))
	v.boss_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	v.boss_lbl.add_theme_constant_override("outline_size", 3)
	v.boss_lbl.add_theme_constant_override("line_spacing", 2)
	v.boss_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vbox.add_child(v.boss_lbl)


func _build_hand_and_actions(v: Control) -> void:
	for i in v.MAX_HAND:
		var h := Button.new()
		h.position = Vector2(300 + i * v.HAND_STEP, v.HAND_Y)
		h.size = Vector2(v.HAND_D, v.HAND_D)
		h.pivot_offset = Vector2(v.HAND_D * 0.5, v.HAND_D * 0.5)
		h.add_theme_font_size_override("font_size", 40)
		var dia := Polygon2D.new()
		dia.polygon = PackedVector2Array([Vector2(v.HAND_D * 0.5, 0), Vector2(v.HAND_D, v.HAND_D * 0.5), Vector2(v.HAND_D * 0.5, v.HAND_D), Vector2(0, v.HAND_D * 0.5)])
		dia.show_behind_parent = true
		h.add_child(dia)
		var rim := Line2D.new()
		rim.points = dia.polygon
		rim.closed = true
		rim.show_behind_parent = true
		rim.width = 4.0
		h.add_child(rim)
		h.set_meta("dia", dia)
		var hs := TextureRect.new()
		hs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hs.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hs.size = Vector2(v.HAND_D, v.HAND_D)
		hs.show_behind_parent = true
		h.add_child(hs)
		h.set_meta("spr", hs)
		var rim_lv2 := Line2D.new()
		rim_lv2.points = dia.polygon
		rim_lv2.closed = true
		rim_lv2.default_color = Color("#ffe066")
		rim_lv2.width = 4.5
		rim_lv2.z_index = 2
		rim_lv2.visible = false
		h.add_child(rim_lv2)
		h.set_meta("rim_lv2", rim_lv2)
		var lv2_mark := card_label(h, 13, Vector2(v.HAND_D - 54.0, 8.0), Vector2(50, 22), HORIZONTAL_ALIGNMENT_CENTER)
		lv2_mark.text = "★ Lv2"
		var h_lv2_sb := StyleBoxFlat.new()
		h_lv2_sb.bg_color = Color("#1a1428")
		h_lv2_sb.set_border_width_all(2)
		h_lv2_sb.border_color = Color("#ffd94a")
		h_lv2_sb.set_corner_radius_all(7)
		lv2_mark.add_theme_stylebox_override("normal", h_lv2_sb)
		lv2_mark.add_theme_color_override("font_color", Color("#ffe373"))
		lv2_mark.z_index = 4
		lv2_mark.visible = false
		h.set_meta("lv2_mark", lv2_mark)
		var mark := card_label(h, 22, Vector2(0, v.HAND_D - 35), Vector2(v.HAND_D, 34), HORIZONTAL_ALIGNMENT_CENTER)
		mark.name = "TraceGemMark"
		mark.add_theme_color_override("font_color", Color("#ffdb88"))
		mark.add_theme_color_override("font_outline_color", Color.BLACK)
		mark.add_theme_constant_override("outline_size", 8)
		mark.visible = false
		h.set_meta("trace_mark", mark)
		rim.z_index = 3
		h.set_meta("rim", rim)
		h.pressed.connect(v._on_hand.bind(i))
		v.add_child(h)
		v.hand_btns.append(h)
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color("#2e9e5b")
	gsb.set_corner_radius_all(20)
	var gsd := gsb.duplicate()
	gsd.bg_color = Color("#2a3a30")
	v.go_btn = Button.new()
	v.go_btn.text = "เดิน ▶"
	v.go_btn.position = ArenaLayout.GO_RECT.position
	v.go_btn.size = ArenaLayout.GO_RECT.size
	v.go_btn.pivot_offset = ArenaLayout.GO_RECT.size * 0.5
	v.go_btn.add_theme_font_size_override("font_size", 40)
	v.go_btn.add_theme_stylebox_override("normal", gsb)
	v.go_btn.add_theme_stylebox_override("hover", gsb)
	v.go_btn.add_theme_stylebox_override("pressed", gsb)
	v.go_btn.add_theme_stylebox_override("disabled", gsd)
	v.go_btn.pressed.connect(v._on_go)
	v.add_child(v.go_btn)
	flat_control(v, v.go_btn, "walk", Rect2(38, 0, 134, 116), 38, Color("#462508"))
	flat_text(v.go_btn, "เดิน")
	v.deck_btn = Button.new()
	v.deck_btn.position = ArenaLayout.DECK_RECT.position
	v.deck_btn.size = ArenaLayout.DECK_RECT.size
	v.deck_btn.pivot_offset = ArenaLayout.DECK_RECT.size * 0.5
	v.deck_btn.add_theme_font_size_override("font_size", 26)
	v.deck_btn.pressed.connect(v._open_deck)
	v.add_child(v.deck_btn)
	flat_control(v, v.deck_btn, "deck", Rect2(120, 8, 132, 94), 24, Color("#fff1d9"))
	var dsb := gsb.duplicate()
	dsb.bg_color = Color("#c9822b")
	var dsd := gsb.duplicate()
	dsd.bg_color = Color("#3a3226")
	v.discard_btn = Button.new()
	v.discard_btn.position = Vector2(1386, 944)
	v.discard_btn.size = Vector2(210, 92)
	v.discard_btn.pivot_offset = Vector2(105, 46)
	v.discard_btn.add_theme_font_size_override("font_size", 30)
	v.discard_btn.add_theme_stylebox_override("normal", dsb)
	v.discard_btn.add_theme_stylebox_override("hover", dsb)
	v.discard_btn.add_theme_stylebox_override("pressed", dsb)
	v.discard_btn.add_theme_stylebox_override("disabled", dsd)
	v.discard_btn.pressed.connect(v._on_discard)
	v.add_child(v.discard_btn)
	flat_control(v, v.discard_btn, "discard", Rect2(80, 0, 112, 92), 25, Color("#fff1d9"))
	v.exec_badge = card_label(v, 22, Vector2(28, v.COMBAT_ROW_Y + 46.0), Vector2(198, 48), HORIZONTAL_ALIGNMENT_CENTER)
	v.exec_badge.text = "กำลังเดิน"
	var exec_sb := StyleBoxFlat.new()
	exec_sb.bg_color = Color(0.10, 0.08, 0.16, 0.85)
	exec_sb.set_border_width_all(2)
	exec_sb.border_color = Color("#c9a24b")
	exec_sb.set_corner_radius_all(12)
	v.exec_badge.add_theme_stylebox_override("normal", exec_sb)
	v.exec_badge.add_theme_color_override("font_color", Color("#f6dca0"))
	v.exec_badge.visible = false
	v.exec_badge.modulate.a = 0.0
	v.step_lbl = card_label(v, 24, Vector2(1692, v.COMBAT_ROW_Y + 46.0), Vector2(148, 48), HORIZONTAL_ALIGNMENT_CENTER)
	v.step_lbl.add_theme_stylebox_override("normal", exec_sb)
	v.step_lbl.add_theme_color_override("font_color", Color.WHITE)
	v.step_lbl.visible = false
	v.step_lbl.modulate.a = 0.0
	v.artifact_fx_lbl = card_label(v, 28, Vector2(650, 412), Vector2(620, 46), HORIZONTAL_ALIGNMENT_CENTER)
	v.artifact_fx_lbl.add_theme_color_override("font_color", Color("#ffe08a"))
	v.artifact_fx_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	v.artifact_fx_lbl.add_theme_constant_override("outline_size", 7)
	v.artifact_fx_lbl.z_index = 25
	v.artifact_fx_lbl.visible = false
	v.deck_ui = Control.new()
	v.deck_ui.visible = false
	v.deck_ui.z_index = 3000
	v.deck_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_child(v.deck_ui)


func _build_joker_tray(v: Control) -> void:
	v.joker_tray = Panel.new()
	v.joker_tray.position = Vector2(v.CARD_X0 - v.TRAY_PAD_X, v.CARD_Y - v.TRAY_PAD_TOP)
	v.joker_tray.size = Vector2(v.SLOTS * v.CARD_W + (v.SLOTS - 1) * v.CARD_GAP + v.TRAY_PAD_X * 2.0, v.CARD_H + v.TRAY_PAD_TOP + v.TRAY_PAD_BOT)
	v.joker_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_sb := StyleBoxFlat.new()
	tray_sb.bg_color = Color(0.06, 0.08, 0.13, 0.76)
	tray_sb.set_corner_radius_all(16)
	tray_sb.set_border_width_all(2)
	tray_sb.border_color = Color(0.46, 0.56, 0.78, 0.42)
	tray_sb.shadow_color = Color(0, 0, 0, 0.45)
	tray_sb.shadow_size = 8
	tray_sb.shadow_offset = Vector2(0, 5)
	v.joker_tray.add_theme_stylebox_override("panel", tray_sb)
	v.add_child(v.joker_tray)
	v.cards_lbl = card_label(v, 16, Vector2(v.CARD_X0 - v.TRAY_PAD_X, v.CARD_Y - v.TRAY_PAD_TOP - 28.0), Vector2(96, 24), HORIZONTAL_ALIGNMENT_CENTER)
	var cnt_sb := StyleBoxFlat.new()
	cnt_sb.bg_color = Color(0.07, 0.09, 0.15, 0.88)
	cnt_sb.set_corner_radius_all(8)
	cnt_sb.set_border_width_all(1)
	cnt_sb.border_color = Color(0.55, 0.65, 0.85, 0.45)
	v.cards_lbl.add_theme_stylebox_override("normal", cnt_sb)
	v.cards_lbl.add_theme_color_override("font_color", Color("#f4efe2"))
	for i in v.MAX_SLOTS:
		v.slot_arr.append(null)
		var ab := Button.new()
		ab.position = Vector2(v.CARD_X0 + i * (v.CARD_W + v.CARD_GAP), v.CARD_Y)
		ab.size = Vector2(v.CARD_W, v.CARD_H)
		ab.pivot_offset = ab.size * 0.5
		ab.pressed.connect(v._on_slot.bind(i))
		v.add_child(ab)
		v.slot_btns.append(ab)
		var card := {}
		var art_win := Panel.new()
		art_win.position = Vector2(9, 9)
		art_win.size = Vector2(v.CARD_W - 18.0, 48.0)
		art_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var win_sb := StyleBoxFlat.new()
		win_sb.bg_color = Color(0, 0, 0, 0.25)
		win_sb.set_corner_radius_all(7)
		win_sb.set_border_width_all(1)
		win_sb.border_color = Color(1, 1, 1, 0.16)
		art_win.add_theme_stylebox_override("panel", win_sb)
		ab.add_child(art_win)
		card["art_win"] = art_win
		var empty_mark := card_label(ab, 26, Vector2(0, 0), Vector2(v.CARD_W, v.CARD_H), HORIZONTAL_ALIGNMENT_CENTER)
		empty_mark.text = "+"
		empty_mark.add_theme_color_override("font_color", Color(0.62, 0.72, 0.92, 0.26))
		card["empty_mark"] = empty_mark
		card["icon"] = card_label(ab, 32, Vector2(9, 10), Vector2(v.CARD_W - 18.0, 46.0), HORIZONTAL_ALIGNMENT_CENTER)
		var icon_pic := flat_picture(v, "icon-echo.svg", Rect2(14, 12, v.CARD_W - 28.0, 42.0))
		icon_pic.hide()
		ab.add_child(icon_pic)
		card["icon_pic"] = icon_pic
		for state in ["selected", "triggered"]:
			var overlay := Panel.new()
			overlay.position = Vector2.ZERO
			overlay.size = ab.size
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ov_sb := StyleBoxFlat.new()
			ov_sb.bg_color = Color(1.0, 0.85, 0.25, 0.10 if state == "selected" else 0.18)
			ov_sb.set_corner_radius_all(11)
			ov_sb.set_border_width_all(4)
			ov_sb.border_color = Color("#ffd94a") if state == "selected" else Color("#ffae33")
			overlay.add_theme_stylebox_override("panel", ov_sb)
			overlay.hide()
			overlay.z_index = 2 if state == "triggered" else 1
			ab.add_child(overlay)
			card[state] = overlay
		card["name"] = card_label(ab, 12, Vector2(6, 59), Vector2(v.CARD_W - 12, 36), HORIZONTAL_ALIGNMENT_CENTER)
		card["name"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card["name"].clip_text = false
		card["name"].add_theme_color_override("font_color", Color("#f8f4ec"))
		var chip := card_label(ab, 10, Vector2(8, v.CARD_H - 24), Vector2(v.CARD_W - 16, 16), HORIZONTAL_ALIGNMENT_CENTER)
		chip.add_theme_color_override("font_color", Color.WHITE)
		card["sub"] = chip
		var badge := card_label(ab, 14, Vector2(v.CARD_W - 42, -10), Vector2(48, 22), HORIZONTAL_ALIGNMENT_CENTER)
		badge.z_index = 5
		badge.visible = false
		card["badge"] = badge
		v.slot_cards.append(card)
	v.art_pop = Panel.new()
	v.art_pop.position = Vector2(651, 104)
	v.art_pop.size = Vector2(619, 250)
	v.art_pop.z_index = 60
	v.art_pop.visible = false
	v.art_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var aps := StyleBoxFlat.new()
	aps.bg_color = Color("#2a2340")
	aps.set_corner_radius_all(18)
	aps.set_border_width_all(3)
	aps.border_color = Color("#8a7fb0")
	v.art_pop.add_theme_stylebox_override("panel", aps)
	v.add_child(v.art_pop)
	v.art_pop_l["icon"] = v.flow.panel_label(v.art_pop, "", 72, Vector2(20, 15), Vector2(100, 100), HORIZONTAL_ALIGNMENT_CENTER)
	var detail_icon := flat_picture(v, "icon-echo.svg", Rect2(20, 15, 100, 100))
	detail_icon.hide()
	v.art_pop.add_child(detail_icon)
	v.art_pop_l["icon_pic"] = detail_icon
	v.art_pop_l["title"] = v.flow.panel_label(v.art_pop, "", 36, Vector2(130, 15), Vector2(470, 60), HORIZONTAL_ALIGNMENT_LEFT)
	v.art_pop_l["sub"] = v.flow.panel_label(v.art_pop, "", 24, Vector2(130, 75), Vector2(470, 40), HORIZONTAL_ALIGNMENT_LEFT)
	v.art_pop_l["body"] = v.flow.panel_label(v.art_pop, "", 28, Vector2(24, 125), Vector2(571, 115), HORIZONTAL_ALIGNMENT_LEFT)
	v.art_pop_l["body"].vertical_alignment = VERTICAL_ALIGNMENT_TOP


func tile_plan_x0(v: Control) -> float:
	return (1920.0 - (v.N * v.TILE + (v.N - 1) * v.GAP)) * 0.5


func tile_plan_pos(v: Control, i: int) -> Vector2:
	return Vector2(tile_plan_x0(v) + i * (v.TILE + v.GAP), v.ROW_Y)


func tile_combat_pos(v: Control, i: int) -> Vector2:
	return Vector2(tile_plan_x0(v) + i * (v.TILE + v.GAP), v.COMBAT_ROW_Y)


func tile_target_pos(v: Control, i: int) -> Vector2:
	return tile_combat_pos(v, i) if v.combat_phase else tile_plan_pos(v, i)


func tile_target_scale() -> Vector2:
	return Vector2.ONE


func flag_target_pos(v: Control, slot_idx: int) -> Vector2:
	var tpos := tile_target_pos(v, slot_idx)
	var cx: float = tpos.x + float(v.TILE) * 0.5
	var base_y: float = v.COMBAT_ROW_Y if v.combat_phase else v.ROW_Y
	return Vector2(cx - v.FLAG_W * 0.5, base_y + v.FLAG_DY)


func flag_target_scale() -> Vector2:
	return Vector2.ONE


func set_active_tile(v: Control, t: int) -> void:
	v.active_tile = t
	for i in v.tile_active_rings.size():
		v.tile_active_rings[i].visible = v.combat_phase and i == v.active_tile


func set_combat_phase(v: Control, active: bool, immediate: bool = false) -> void:
	if v.combat_phase == active and not immediate:
		return
	v.combat_phase = active
	if active:
		v.slot_sel = -1
		if v.art_pop != null:
			v.art_pop.visible = false
	if not active:
		set_active_tile(v, -1)
		if v.artifact_fx_lbl != null:
			v.artifact_fx_lbl.visible = false
	if v._phase_tw != null and v._phase_tw.is_valid():
		v._phase_tw.kill()
	var t_tile_scale := tile_target_scale()
	var t_card_scale: Vector2 = v.tray.card_target_scale()
	var t_flag_scale := flag_target_scale()
	var hide_nodes: Array[Control] = [v.deck_btn, v.discard_btn, v.go_btn]
	for h in v.hand_btns:
		hide_nodes.append(h)
	var row_top: float = v.COMBAT_ROW_Y if active else v.ROW_Y
	if immediate:
		_apply_phase_immediate(v, active, row_top, t_tile_scale, t_card_scale, t_flag_scale)
		return
	_animate_phase(v, active, row_top, hide_nodes)


func _apply_phase_immediate(v: Control, active: bool, row_top: float, t_tile_scale: Vector2, t_card_scale: Vector2, t_flag_scale: Vector2) -> void:
	v.board_frame.position.y = row_top + v.BOARD_FRAME_DY
	for i in v.N:
		v.tile_btns[i].position = tile_target_pos(v, i)
		v.tile_btns[i].scale = t_tile_scale
		v.tile_tabs[i].position = Vector2(tile_target_pos(v, i).x + (v.TILE - v.TAB_W) * 0.5, row_top + v.TAB_DY)
	for i in v.slot_btns.size():
		v.slot_btns[i].position.y = v.tray.card_target_y(v, i)
		v.slot_btns[i].scale = t_card_scale
	var tray_y: float = (v.COMBAT_CARD_Y if active else v.CARD_Y) - v.TRAY_PAD_TOP
	v.joker_tray.position.y = tray_y
	v.cards_lbl.position.y = tray_y - 28.0
	v.cards_lbl.modulate.a = 0.90 if active else 0.96
	v.flag.position = flag_target_pos(v, v.v_flag)
	v.flag.scale = t_flag_scale
	if v.v_flag2 >= 0:
		v.flag2.position = flag_target_pos(v, v.v_flag2)
		v.flag2.scale = t_flag_scale
	for idx in v.hand_btns.size():
		v.hand_btns[idx].visible = (not active) and idx < v.hand.size()
		v.hand_btns[idx].modulate.a = 0.0 if active else 1.0
		v.hand_btns[idx].position.y = v.HAND_Y + (v.SLIDE_HIDE_DY if active else 0.0)
	v.deck_btn.position.y = v.DECK_Y + (v.SLIDE_HIDE_DY if active else 0.0)
	v.discard_btn.position.y = v.DISCARD_Y + (v.SLIDE_HIDE_DY if active else 0.0)
	v.go_btn.position.y = v.GO_Y + (v.SLIDE_HIDE_DY if active else 0.0)
	for n in [v.deck_btn, v.discard_btn, v.go_btn]:
		n.visible = not active
		n.modulate.a = 0.0 if active else 1.0
	v.exec_badge.visible = active
	v.exec_badge.modulate.a = 1.0 if active else 0.0
	v.step_lbl.visible = active
	v.step_lbl.modulate.a = 1.0 if active else 0.0


func _animate_phase(v: Control, active: bool, row_top: float, hide_nodes: Array[Control]) -> void:
	v._phase_tw = v.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	v._phase_tw.tween_property(v.board_frame, "position:y", row_top + v.BOARD_FRAME_DY, 0.28)
	for i in v.N:
		var tpos := tile_target_pos(v, i)
		v._phase_tw.tween_property(v.tile_btns[i], "position", tpos, 0.28)
		v._phase_tw.tween_property(v.tile_tabs[i], "position", Vector2(tpos.x + (v.TILE - v.TAB_W) * 0.5, row_top + v.TAB_DY), 0.28)
	for i in v.slot_btns.size():
		v._phase_tw.tween_property(v.slot_btns[i], "position:y", v.tray.card_target_y(v, i), 0.28)
	var tray_y: float = (v.COMBAT_CARD_Y if active else v.CARD_Y) - v.TRAY_PAD_TOP
	v._phase_tw.tween_property(v.joker_tray, "position:y", tray_y, 0.28)
	v._phase_tw.tween_property(v.cards_lbl, "position:y", tray_y - 28.0, 0.28)
	v._phase_tw.tween_property(v.cards_lbl, "modulate:a", 0.90 if active else 0.96, 0.28)
	v._phase_tw.tween_property(v.flag, "position", flag_target_pos(v, v.v_flag), 0.28)
	if v.v_flag2 >= 0:
		v._phase_tw.tween_property(v.flag2, "position", flag_target_pos(v, v.v_flag2), 0.28)
	if active:
		v.exec_badge.visible = true
		v.step_lbl.visible = true
		v._phase_tw.tween_property(v.exec_badge, "modulate:a", 1.0, 0.22)
		v._phase_tw.tween_property(v.step_lbl, "modulate:a", 1.0, 0.22)
		var base_y_map := {v.deck_btn: v.DECK_Y, v.discard_btn: v.DISCARD_Y, v.go_btn: v.GO_Y}
		for n in [v.deck_btn, v.discard_btn, v.go_btn]:
			v._phase_tw.tween_property(n, "position:y", float(base_y_map[n]) + v.SLIDE_HIDE_DY, 0.24)
			v._phase_tw.tween_property(n, "modulate:a", 0.0, 0.20)
		for h in v.hand_btns:
			v._phase_tw.tween_property(h, "position:y", v.HAND_Y + v.SLIDE_HIDE_DY, 0.24)
			v._phase_tw.tween_property(h, "modulate:a", 0.0, 0.20)
		v._phase_tw.chain().tween_callback(func():
			if v.combat_phase:
				for n in hide_nodes:
					n.visible = false)
	else:
		for idx in v.hand_btns.size():
			v.hand_btns[idx].visible = idx < v.hand.size()
			v.hand_btns[idx].position.y = v.HAND_Y + v.SLIDE_HIDE_DY
			v._phase_tw.tween_property(v.hand_btns[idx], "position:y", v.HAND_Y, 0.26)
			v._phase_tw.tween_property(v.hand_btns[idx], "modulate:a", 1.0, 0.22)
		var restore_y := {v.deck_btn: v.DECK_Y, v.discard_btn: v.DISCARD_Y, v.go_btn: v.GO_Y}
		for n in [v.deck_btn, v.discard_btn, v.go_btn]:
			n.visible = true
			n.position.y = float(restore_y[n]) + v.SLIDE_HIDE_DY
			v._phase_tw.tween_property(n, "position:y", float(restore_y[n]), 0.26)
			v._phase_tw.tween_property(n, "modulate:a", 1.0, 0.22)
		v._phase_tw.tween_property(v.exec_badge, "modulate:a", 0.0, 0.16)
		v._phase_tw.tween_property(v.step_lbl, "modulate:a", 0.0, 0.16)
		v._phase_tw.chain().tween_callback(func():
			if not v.combat_phase:
				v.exec_badge.visible = false
				v.step_lbl.visible = false)


func _build_martial_bar(v: Control) -> void:
	v.martial_panels.clear()
	var x0 := 32.0
	var y0 := 92.0
	var w := 156.0
	var h := 78.0
	var gap := 8.0
	for i in Martial.MAX_SLOTS:
		var p := Panel.new()
		p.name = "MartialSlot%d" % i
		p.position = Vector2(x0 + float(i) * (w + gap), y0)
		p.size = Vector2(w, h)
		p.pivot_offset = Vector2(w * 0.5, h * 0.5)
		p.z_index = 12
		v.add_child(p)
		var title := card_label(p, 15, Vector2(8, 5), Vector2(w - 52, 24), HORIZONTAL_ALIGNMENT_LEFT)
		title.name = "Title"
		var lv_lbl := card_label(p, 13, Vector2(w - 46, 5), Vector2(38, 22), HORIZONTAL_ALIGNMENT_RIGHT)
		lv_lbl.name = "Lv"
		var pat_lbl := card_label(p, 17, Vector2(8, 30), Vector2(w - 16, 24), HORIZONTAL_ALIGNMENT_CENTER)
		pat_lbl.name = "Pattern"
		var st_lbl := card_label(p, 12, Vector2(8, 54), Vector2(w - 16, 18), HORIZONTAL_ALIGNMENT_CENTER)
		st_lbl.name = "Status"
		v.martial_panels.append(p)
	refresh_martial_slots(v)


func refresh_martial_slots(v: Control) -> void:
	if v.martial_panels.is_empty():
		return
	for i in mini(v.martial_panels.size(), v.sim.martial_slots.size()):
		var p: Panel = v.martial_panels[i]
		var entry = v.sim.martial_slots[i]
		var title: Label = p.get_node("Title")
		var lv_lbl: Label = p.get_node("Lv")
		var pat_lbl: Label = p.get_node("Pattern")
		var st_lbl: Label = p.get_node("Status")
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(10)
		if entry == null:
			sb.bg_color = Color(0.08, 0.10, 0.17, 0.58)
			sb.border_color = Color(0.55, 0.62, 0.78, 0.28)
			sb.set_border_width_all(2)
			title.text = "🥋 วิทยายุทธ์"
			title.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
			lv_lbl.text = ""
			pat_lbl.text = "—"
			pat_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.25))
			st_lbl.text = "ช่องว่าง %d" % (i + 1)
			st_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.28))
			p.tooltip_text = "ช่องวิทยายุทธ์ว่าง (ซื้อได้ที่ร้านค้า)"
			p.modulate = Color.WHITE
		else:
			var card := Martial.by_id(String(entry.get("id", "")))
			var lv := int(entry.get("level", 1))
			var used: bool = v.martial_triggered_ui.has(i)
			sb.bg_color = Color("#1e1b30") if used else Color("#281f45")
			sb.border_color = Color("#6e738c") if used else Color("#f0c659")
			sb.set_border_width_all(2 if used else 3)
			title.text = "%s %s" % [String(card.get("icon", "🥋")), String(card.get("name", ""))]
			title.add_theme_color_override("font_color", Color("#b8bcc8") if used else Color("#fff4db"))
			lv_lbl.text = "Lv.%d" % lv
			lv_lbl.add_theme_color_override("font_color", Color("#9ca4b8") if used else Color("#ffd966"))
			pat_lbl.text = Martial.pattern_icons(card.get("pattern", []))
			pat_lbl.add_theme_color_override("font_color", Color.WHITE)
			st_lbl.text = "✓ ใช้แล้วรอบนี้" if used else "พร้อมทำงาน"
			st_lbl.add_theme_color_override("font_color", Color("#8ad49c") if used else Color("#f2d293"))
			p.tooltip_text = "%s %s (Lv.%d)
%s" % [String(card.get("icon", "")), String(card.get("name", "")), lv, Martial.card_description(card, lv)]
			p.modulate = Color(0.75, 0.78, 0.85, 0.82) if used else Color.WHITE
		p.add_theme_stylebox_override("panel", sb)


func reset_martial_slots(v: Control) -> void:
	v.martial_triggered_ui.clear()
	refresh_martial_slots(v)


func mark_martial_triggered(v: Control, slot_idx: int) -> void:
	v.martial_triggered_ui[slot_idx] = true
	refresh_martial_slots(v)
	if slot_idx >= 0 and slot_idx < v.martial_panels.size():
		var p: Panel = v.martial_panels[slot_idx]
		var tw := v.create_tween()
		tw.tween_property(p, "scale", Vector2(1.16, 1.16), 0.08)
		tw.tween_property(p, "scale", Vector2.ONE, 0.14)
