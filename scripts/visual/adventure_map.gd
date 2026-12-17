extends Control
## M1-M2: world map presentation. Encounter selection does not mutate Sim.
## Local indices drive layout. Global stage numbers drive the simulation and labels.
const Sim = preload("res://scripts/domino/domino_sim.gd")
const STOPS := [[0,2,4,6,9], [0,3,5,7,9], [0,2,5,7,9]]
var stage_offset := 0
var route: Array
var stops: Array
signal confirmed

const GOLD := Color("#f2d293")
const INK := Color("#25243f")
const CREAM := Color("#f7e8c4")
const MUTED := Color("#b5c1c1")
# The artwork is fitted into the 1400 x 840 map pane. Keep positions
# in the same 1920 x 1080 logical space as Godot's canvas_items input.
const MAP_RECT := Rect2(0, 145, 1400, 840)
const POS := [
	Vector2(117, 834), Vector2(288, 723), Vector2(454, 655),
	Vector2(594, 650), Vector2(734, 594), Vector2(868, 615),
	Vector2(985, 593), Vector2(1093, 499), Vector2(1217, 497), Vector2(1331, 482)
]
const ICE_POINTS := [Vector2(90, 778), Vector2(211, 655), Vector2(325, 560), Vector2(448, 538), Vector2(570, 633), Vector2(496, 764), Vector2(687, 859), Vector2(902, 828), Vector2(1067, 682), Vector2(1125, 504)]
const ICE := "res://assets/flat-vector-derived/maps/frozen/"
const ASH_POINTS := [
	Vector2(104, 893), Vector2(253, 844), Vector2(406, 831), Vector2(549, 797),
	Vector2(669, 757), Vector2(791, 748), Vector2(947, 739), Vector2(1093, 652),
	Vector2(1227, 572), Vector2(1104, 454)
]
enum Region { FOREST, ICEFIELD, ASHLAND }
# Follow the lower approach across the arena. The ruined bridge ends on the cliff.
const ASH_BENDS := [
	[Vector2(151,858),Vector2(195,848)], [Vector2(306,834),Vector2(361,835)],
	[Vector2(469,829),Vector2(516,818)], [Vector2(582,774),Vector2(627,763)],
	[Vector2(710,751),Vector2(744,748)], [Vector2(848,748),Vector2(906,744)],
	[Vector2(1014,730),Vector2(1019,675)], [Vector2(1165,628),Vector2(1227,619)],
	[Vector2(1227,522),Vector2(1104,511)]
]
const ASH_DIR := "res://assets/flat-vector-derived/maps/"
var region := Region.FOREST
var frozen: bool:
	get: return region == Region.ICEFIELD
var ash_button := Button.new()
var points: Array = []
var animated := false
var art: TextureRect
var title_label: Label
var subtitle: Label
var switcher := Button.new()
var sim: RefCounted
var first: int = 1
var limit: int = 10
var selected: int = 1
var entries: Dictionary = {}
var node_buttons: Array[Button] = []
var node_labels: Array[Label] = []
var go: Button
var detail_title: Label
var detail_region: Label
var detail_status: Label
var detail_stats: Label
var detail_body: Label
var detail_reward: Label
var detail_emblem: Label
var background: Texture2D
const Walker = preload("res://scripts/visual/map_walker.gd")
const FOOT_OFFSET := Vector2(-85, -134)
const WALK_SECONDS := 1.35
var hero_marker: Walker
var forest: ShaderMaterial
var lights: Control
var elapsed := 0.0
var travel := 0.0
var moving := false
var foot := Vector2.ZERO
var committed := false

func _label(value: String, r: Rect2, fs: int, tint: Color = CREAM, centered: bool = false, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.position = r.position
	l.size = r.size
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", tint)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.clip_text = not wrap
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _style(fill: Color, rim: Color, radius: int = 18, border: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = rim
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	return s

func _panel(r: Rect2, fill: Color, rim: Color, radius: int = 18) -> Panel:
	var panel := Panel.new()
	panel.position = r.position
	panel.size = r.size
	panel.add_theme_stylebox_override("panel", _style(fill, rim, radius))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	return panel

func configure(state: RefCounted, next_stage: int, max_stage: int) -> void:
	name = "AdventureMap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	sim = state
	region = floori(float(next_stage - 1) / Sim.REGION_SIZE)
	stage_offset = region * Sim.REGION_SIZE
	first = next_stage - stage_offset
	selected = first
	limit = mini(max_stage - stage_offset, Sim.REGION_SIZE)
	points.resize(limit)
	points.fill(Vector2.ZERO)
	background = load("res://assets/flat-vector-derived/maps/adventure-map.svg")
	art = TextureRect.new()
	art.position = MAP_RECT.position
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = MAP_RECT.size
	art.texture = background
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	lights = Control.new()
	lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lights.draw.connect(_draw_lights)
	add_child(lights)
	animated = Walker.live_idle_allowed()
	if animated:
		forest = ShaderMaterial.new()
		forest.shader = preload("res://scripts/visual/forest.gdshader")
		forest.set_shader_parameter("layers", preload("res://assets/flat-vector-derived/maps/forest-mask.png"))
		art.material = forest
	# Maintain the old three-encounter lookahead, and its RNG consumption.
	for s in range(first, mini(first + 3, limit + 1)):
		entries[s] = sim.plan(stage_offset + s)
	for s in range(1, first):
		if sim._plan.has(stage_offset + s):
			entries[s] = sim._plan[stage_offset + s]
	title_label = _label("ป่าคริสตัลแห่งสายธารนิรันดร์", Rect2(56, 21, 850, 77), 48)
	subtitle = _label("TO BEYOND     /     MAP 01     •     CRYSTAL FOREST", Rect2(59, 103, 850, 38), 23, GOLD)
	_panel(Rect2(1420, 145, 460, 885), INK, GOLD, 24)
	_panel(Rect2(1439, 24, 195, 91), Color("#34334b"), GOLD)
	_panel(Rect2(1652, 24, 228, 91), Color("#34334b"), GOLD)
	_label("เงิน  %d" % sim.gold, Rect2(1447, 30, 179, 78), 30, GOLD, true)
	_label("ผ่าน %d / %d" % [next_stage - 1, max_stage], Rect2(1660, 30, 212, 78), 30, CREAM, true)
	_label("เลือกด่านเพื่อดูรายละเอียด     •     เริ่มต่อสู้ได้เฉพาะด่านถัดไป", Rect2(55, 994, 1320, 58), 30, CREAM)
	for s in range(1, limit + 1):
		var center: Vector2 = points[s - 1]
		var button := Button.new()
		button.name = "MapNode%d" % (stage_offset + s)
		button.position = center - Vector2(53, 53)
		button.size = Vector2(106, 106)
		button.text = "%d" % s
		button.add_theme_font_size_override("font_size", 35)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_select.bind(s))
		if s > first:
			button.draw.connect(_draw_lock.bind(button))
		add_child(button)
		node_buttons.append(button)
		var caption := _label("", Rect2(center.x - 105, center.y + 55, 210, 45), 24, CREAM, true)
		caption.add_theme_color_override("font_outline_color", Color("#263042"))
		caption.add_theme_constant_override("outline_size", 6)
		node_labels.append(caption)
	hero_marker = Walker.new()
	hero_marker.name = "MapHero"
	hero_marker.configure("hero")
	hero_marker.enable_idle(animated)
	hero_marker.size = Vector2(170, 150)
	add_child(hero_marker)
	detail_region = _label("", Rect2(1450, 170, 400, 58), 27, GOLD, true)
	detail_emblem = _label("", Rect2(1450, 235, 400, 120), 72, GOLD, true)
	detail_title = _label("", Rect2(1450, 358, 400, 94), 38, CREAM, true, true)
	detail_status = _label("", Rect2(1450, 460, 400, 58), 28, GOLD, true)
	detail_stats = _label("", Rect2(1450, 536, 400, 64), 34, CREAM, true)
	detail_body = _label("", Rect2(1450, 614, 400, 170), 28, CREAM, true, true)
	detail_reward = _label("", Rect2(1450, 792, 400, 104), 26, GOLD, true, true)
	go = Button.new()
	go.name = "MapConfirm"
	go.position = Vector2(1460, 900)
	go.size = Vector2(380, 108)
	go.add_theme_font_size_override("font_size", 38)
	go.add_theme_color_override("font_color", Color("#30243b"))
	go.add_theme_color_override("font_hover_color", Color("#30243b"))
	go.add_theme_color_override("font_pressed_color", Color("#30243b"))
	go.add_theme_stylebox_override("normal", _style(Color("#e4af55"), GOLD, 16))
	go.add_theme_stylebox_override("hover", _style(Color("#f7cd78"), CREAM, 16))
	go.add_theme_stylebox_override("pressed", _style(Color("#c99643"), GOLD, 16))
	go.add_theme_stylebox_override("disabled", _style(Color("#4a475a"), Color("#777386"), 16))
	go.pressed.connect(_confirm)
	add_child(go)
	switcher.name = "SwitchMap"
	switcher.position = Vector2(921, 29)
	switcher.size = Vector2(222, 82)
	switcher.add_theme_font_size_override("font_size", 30)
	switcher.add_theme_stylebox_override("normal", _style(Color("#34334b"), GOLD))
	switcher.pressed.connect(_switch_map)
	add_child(switcher)
	ash_button.name = "SwitchAshland"
	ash_button.position = Vector2(1160, 29)
	ash_button.size = switcher.size
	ash_button.add_theme_font_size_override("font_size", 30)
	ash_button.add_theme_stylebox_override("normal", _style(Color("#513040"), GOLD))
	ash_button.pressed.connect(_switch_ash)
	add_child(ash_button)
	var debug_maps := "--debug-maps" in OS.get_cmdline_user_args()
	switcher.visible = debug_maps
	ash_button.visible = debug_maps
	if not debug_maps:
		_label("ภูมิภาค %d / 3    •    ด่าน %d–%d" % [region+1,stage_offset+1,stage_offset+limit], Rect2(897,32,490,76), 31, GOLD, true)
	_apply_map()

func _switch_map() -> void:
	if committed:
		return
	region = Region.FOREST if frozen else Region.ICEFIELD
	_apply_map()

func _switch_ash() -> void:
	if committed:
		return
	region = Region.FOREST if region == Region.ASHLAND else Region.ASHLAND
	_apply_map()

func _apply_map() -> void:
	route = ICE_POINTS if frozen else POS
	art.material = null if frozen else forest
	art.texture = preload(ICE + "background.svg") if frozen else background
	title_label.text = "ซากวิหารเยือกแข็ง" if frozen else "ป่าคริสตัลแห่งสายธารนิรันดร์"
	subtitle.text = "TO BEYOND     /     MAP 02     •     FROZEN RUINS" if frozen else "TO BEYOND     /     MAP 01     •     CRYSTAL FOREST"
	switcher.text = "ไป MAP 01" if frozen else "ไป MAP 02"
	ash_button.text = "ไป MAP 03"
	if region == Region.ASHLAND:
		art.material = null
		art.texture = preload("res://assets/flat-vector-derived/maps/ashland.svg")
		route = ASH_POINTS
		title_label.text = "ผาเถ้าถ่านและประตูทอง"
		subtitle.text = "TO BEYOND     /     MAP 03     •     ASHLAND"
		ash_button.text = "ไป MAP 01"
	stops = STOPS[region]
	for i in limit:
		points[i] = route[stops[i]]
		node_buttons[i].position = points[i] - Vector2(53, 53)
		node_labels[i].position = points[i] + Vector2(-105, 55)
		if region == Region.ASHLAND and i == 0:
			node_labels[i].position = points[i] + Vector2(-105, 49)
	# Use the same ground contact for idle, map switches and the first stride.
	var occupied := maxi(first - 2, 0)
	foot = points[occupied]
	hero_marker.position = foot + FOOT_OFFSET
	# Keep the hit target but let the hero stand in place of the large disc.
	node_buttons[occupied].modulate.a = 0.0
	node_labels[occupied].position = foot + Vector2(-105, 13)
	lights.queue_redraw()
	_select(selected)

func _draw_ice() -> void:
	var scale_xy := MAP_RECT.size / Vector2(1619, 971)
	var pivot := Vector2(906, 546) * scale_xy
	lights.draw_set_transform(MAP_RECT.position + pivot, deg_to_rad(10.0) * sin(elapsed * TAU / 6.0))
	lights.draw_texture_rect(preload(ICE + "armillary-ring.svg"), Rect2(-pivot, MAP_RECT.size), false)
	lights.draw_set_transform(Vector2.ZERO)
	lights.draw_texture_rect(preload(ICE + "foreground.svg"), MAP_RECT, false)
	if not animated:
		return
	for crystal in [Vector2(328, 680), Vector2(732, 594), Vector2(1104, 115), Vector2(1177, 842), Vector2(1568, 177), Vector2(335, 274)]:
		var center: Vector2 = MAP_RECT.position + crystal * scale_xy
		var pulse := pow(maxf(0.0, sin(elapsed * 2.3 + crystal.x * 0.021)), 4.0)
		for j in 6:
			lights.draw_circle(center, (6-j) * (5.0 + pulse*3.0), Color(0.43, 1, 1, 0.027 + pulse*0.055))
		for axis in [Vector2.UP, Vector2.RIGHT * 0.65]:
			lights.draw_line(center - axis * pulse * 18, center + axis * pulse * 18, Color(1,1,1,pulse), 2.4, true)
	for i in 114:
		var depth := float(i % 5) / 4.0
		var phase := fposmod(i * 0.618034 + elapsed * (0.043 + depth * 0.062), 1.0)
		var x := fposmod(i * 379.0 + elapsed * 12 + sin(elapsed * 1.4 + i) * 14, 1392.0)
		var pos := MAP_RECT.position + Vector2(4+x, 4+832*phase)
		lights.draw_circle(pos, 1.15 + 1.65 * depth, Color(0.91,0.97,1.0, (0.36+depth*0.5)*minf(1.0, sin(phase*PI)*5.0)), true, -1, true)

func _kind(s: int) -> String:
	if entries.has(s):
		return String(entries[s].kind)
	return Sim.encounter(stage_offset + s)

func _select(s: int) -> void:
	if committed or s < 1 or s > limit:
		return
	selected = s
	for i in node_buttons.size():
		var n := i + 1
		var kind := _kind(n)
		var active := n == first
		var done := n < first
		var base := Color("#526d73")
		if kind == "elite":
			base = Color("#b06b42")
		elif kind == "boss":
			base = Color("#944a59")
		elif kind == "unknown":
			base = Color("#54616a")
		if done:
			base = Color("#397962")
		var rim := GOLD if active or n == selected else Color("#c4c8b0")
		if n > first + 2:
			base = base.darkened(0.20)
		var button: Button = node_buttons[i]
		button.text = "%d" % (stage_offset + n)
		button.add_theme_stylebox_override("normal", _style(base, rim, 53, 6 if n == selected else 3))
		button.add_theme_stylebox_override("hover", _style(base.lightened(0.16), GOLD, 53, 5))
		button.add_theme_stylebox_override("pressed", _style(base.darkened(0.12), GOLD, 53, 5))
		button.add_theme_color_override("font_color", CREAM)
		node_labels[i].text = "ผ่านแล้ว" if done else ("ถัดไป" if active else ("บอส" if kind == "boss" else ""))
		node_labels[i].add_theme_font_size_override("font_size", 29)
	var occupied := maxi(first - 2, 0)
	node_labels[occupied].text = "ด่าน %d" % (stage_offset + occupied + 1)
	node_labels[occupied].add_theme_color_override("font_color", GOLD if s == occupied + 1 else CREAM)
	detail_region.text = ("ผาเถ้าถ่าน  /  ด่าน %d" if region == Region.ASHLAND else "วิหารน้ำแข็ง  /  ด่าน %d" if frozen else "ป่าคริสตัล  /  ด่าน %d") % (stage_offset + s)
	detail_status.text = "พร้อมเดินทาง" if s == first else ("ผ่านแล้ว" if s < first else "ยังเข้าไม่ได้")
	detail_emblem.text = "?" if not entries.has(s) else ("♛" if _kind(s) == "boss" else ("◆" if _kind(s) == "elite" else "⚔"))
	if entries.has(s):
		var entry: Dictionary = entries[s]
		var boss: Resource = entry.boss
		var stats: Dictionary = sim.enemy_stats(stage_offset + s, entry.kind, boss)
		detail_title.text = boss.name_th if boss != null else ("ศัตรูแกร่ง" if entry.kind == "elite" else "ศัตรูปกติ")
		detail_stats.text = "HP %d   /   ATK %.1f" % [stats.hp, stats.dmg]
		detail_body.text = boss.text_th if boss != null else ("ศัตรูมีพลังชีวิตและการโจมตีสูงขึ้น" if entry.kind == "elite" else "เตรียม Gem และ Artifact ก่อนออกเดินทาง")
		detail_reward.text = "รางวัล: เงิน + เลือก Artifact 1 ใน 3" if entry.kind == "elite" else "รางวัล: เงินตาม HP ที่เหลือ"
	else:
		detail_title.text = "จุดหมายข้างหน้า"
		detail_stats.text = "HP —    /    ATK —"
		detail_body.text = "ข้อมูลศัตรูจะเปิดเผยเมื่อเดินทางเข้าใกล้" if s > first else "คุณเดินทางผ่านจุดนี้แล้ว"
		detail_reward.text = "บอสประจำพื้นที่" if _kind(s) == "boss" else ""
	go.disabled = s != first
	go.text = "สู้  ▶" if s == first else ("ผ่านแล้ว" if s < first else "ยังเข้าไม่ได้")
	queue_redraw()

func _confirm() -> void:
	if committed or selected != first:
		return
	committed = true
	switcher.disabled = true
	ash_button.disabled = true
	go.disabled = true
	if not animated or first == 1:
		confirmed.emit()
		return
	go.text = "กำลังเดินทาง"
	moving = true

func _process(delta: float) -> void:
	if not animated:
		return
	elapsed += delta / maxf(Engine.time_scale, 0.001)
	if region == Region.FOREST:
		forest.set_shader_parameter("clock", elapsed)
	lights.queue_redraw()
	if not moving:
		return
	travel = minf(1.0, travel + delta / WALK_SECONDS)
	var land := smoothstep(0.0, 0.19, travel)
	var u := smoothstep(0.11, 0.94, travel)
	for i in [first - 2, first - 1]:
		if i == first - 1:
			node_buttons[i].modulate.a = 1.0 - land
		node_labels[i].modulate.a = 1.0 - land
	# Follow the original road through intermediate guide points.
	var left: int = stops[first-2]
	var right: int = stops[first-1]
	var progress := u * (right-left)
	var k := mini(right-1, left+floori(progress))
	var t := progress - (k-left)
	var start: Vector2 = route[k]
	var target: Vector2 = route[k+1]
	var end: Vector2 = points[first - 1]
	hero_marker.stride = u * TAU * float(right-left)
	hero_marker.step_weight = smoothstep(0.0, 0.12, minf(travel, 1.0-travel))
	var bob := absf(sin(hero_marker.stride)) * 8.0
	var bridge := 21.0 * sin(PI*t) if k in [1,2] else 0.0
	if region == Region.ASHLAND:
		var bend: Array = ASH_BENDS[k]
		foot = start.bezier_interpolate(bend[0], bend[1], target, t)
	else:
		foot = start.lerp(target, t) - Vector2(0, bridge)
	hero_marker.position = foot + FOOT_OFFSET - Vector2(0, bob)
	hero_marker.queue_redraw()
	if travel >= 1.0:
		moving = false
		hero_marker.position = end + FOOT_OFFSET
		confirmed.emit()

func _draw_lock(button: Button) -> void:
	var point := Vector2(92, 14)
	button.draw_circle(point, 19, INK, true, -1, true)
	button.draw_arc(point + Vector2(0, -3), 6, PI, TAU, 12, GOLD, 4, true)
	button.draw_rect(Rect2(point + Vector2(-9, -3), Vector2(18, 13)), GOLD)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color("#20283e"))
	draw_rect(Rect2(0, 0, 1920, 145), Color("#25243f"))
	draw_rect(Rect2(0, 142, 1920, 3), GOLD)
	draw_rect(Rect2(0, 985, 1400, 95), Color("#25243f"))

func _draw_lights() -> void:
	if region == Region.ASHLAND:
		_draw_ash()
	elif frozen:
		_draw_ice()
	elif forest != null:
		for i in 26:
			var phase := fposmod(elapsed * 0.24 + i * 0.618, 1.0)
			var point := Vector2(38 + (i*347)%1310 + sin(elapsed+i)*14, 320 + (i*211)%642 - phase*129)
			var alpha := sin(phase * PI)
			lights.draw_circle(point, 7, Color(0.7,1,1,0.18*alpha))
			lights.draw_circle(point, 2.6, Color(1,1,0.76,alpha))
		for point in [Vector2(738,796), Vector2(701,757), Vector2(1110,200), Vector2(1225,733), Vector2(185,546), Vector2(957,196)]:
			var radius := 17.0 * pow(maxf(0.0,sin(elapsed*2.4+point.x*.017)),6.0)
			if radius > 1.0:
				lights.draw_circle(point, radius*1.6, Color(0.55,1,1,0.17))
				lights.draw_line(point-Vector2.UP*radius, point+Vector2.UP*radius, Color.WHITE, 3, true)
				lights.draw_line(point-Vector2.RIGHT*radius*.7, point+Vector2.RIGHT*radius*.7, Color.WHITE, 3, true)
	lights.draw_set_transform(foot, 0.0, Vector2(1, 0.26))
	lights.draw_circle(Vector2.ZERO, 45, Color(0.11,0.09,0.28,0.36))
	lights.draw_set_transform(Vector2.ZERO)
	if travel == 0.0 and first == 1:
		lights.draw_set_transform(foot, 0.0, Vector2(1, 0.28))
		lights.draw_arc(Vector2.ZERO, 49, 0, TAU, 64, GOLD, 4.0, true)
		lights.draw_set_transform(Vector2.ZERO)
	elif travel == 0.0 and first >= 2 and first <= limit:
		lights.draw_circle(points[first - 1], 66, Color("#ffd78055"))
		lights.draw_arc(points[first - 1], 61, 0, TAU, 64, GOLD, 3.0, true)

func _draw_ash() -> void:
	var factor := MAP_RECT.size / Vector2(1619,971)
	var pulse := sin(elapsed * 2.1)
	var gate := Color(1, 0.93 + 0.07 * pulse, 0.82 + 0.18 * pulse) if animated else Color.WHITE
	var ring := Color(1, 0.87 - 0.13 * pulse, 0.72 - 0.28 * pulse) if animated else Color.WHITE
	var shimmer := Color(1, 1, 1, 0.55 + 0.45 * sin(elapsed * 4.5)) if animated else Color.WHITE
	lights.draw_texture_rect(preload(ASH_DIR + "ash-portal-core.svg"), Rect2(MAP_RECT.position + Vector2(1240,80)*factor, Vector2(112,204)*factor), false, gate)
	lights.draw_texture_rect(preload(ASH_DIR + "ash-arena-inlay.svg"), Rect2(MAP_RECT.position + Vector2(716,624)*factor, Vector2(392,146)*factor), false, ring)
	lights.draw_texture_rect(preload(ASH_DIR + "ash-magma-ripples.svg"), Rect2(MAP_RECT.position + Vector2(340,660)*factor, Vector2(118,92)*factor), false, shimmer)
	if not animated:
		return
	for source in [Vector2(257,110), Vector2(1296,202), Vector2(850,310), Vector2(421,677)]:
		var glow := 0.5 + 0.5 * sin(elapsed * 2.6 + source.x)
		var center: Vector2 = MAP_RECT.position + factor * source
		for j in 9:
			lights.draw_circle(center, (9-j)*(5.5+glow*3.5), Color(1,0.68,0.16,0.015+0.032*glow))
	for i in 65:
		var t := fposmod(i*0.618 + elapsed*(0.18+0.035*(i%4)),1.0)
		var origin := Vector2(230+(i*13)%60,110) if i < 22 else Vector2(361+(i*47)%114,652+(i*71)%91)
		var rise := 105.0 if i < 22 else 165.0
		var pos: Vector2 = MAP_RECT.position + factor*(origin+Vector2(t*44+sin(i+elapsed*2)*13, -t*rise))
		var alpha := sin(t*PI)
		lights.draw_circle(pos, 4, Color(1,0.36,0.1,alpha*0.27))
		lights.draw_line(pos, pos+Vector2(1,-4), Color(1,0.87,0.43,alpha), 2, true)
