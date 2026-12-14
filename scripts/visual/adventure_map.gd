extends Control
## M1-M2: world map presentation. Encounter selection does not mutate Sim.
## M3 will add alternate nodes; this version preserves the existing 10-stage plan.
signal confirmed

const GOLD := Color("#f2d293")
const INK := Color("#25243f")
const CREAM := Color("#f7e8c4")
const MUTED := Color("#b5c1c1")
const POS := [Vector2(150, 775), Vector2(310, 625), Vector2(470, 392), Vector2(610, 535), Vector2(735, 730), Vector2(880, 802), Vector2(995, 585), Vector2(1085, 330), Vector2(1240, 435), Vector2(1320, 710)]
const REGIONS := ["ป่าคริสตัล", "ซากวิหารเยือกแข็ง", "แดนเถ้าถ่าน", "ประตูเหนือขอบฟ้า"]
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
var hero_marker: TextureRect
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

func _region(s: int) -> String:
	return REGIONS[mini((s - 1) / 3, REGIONS.size() - 1)]

func configure(state: RefCounted, next_stage: int, max_stage: int) -> void:
	name = "AdventureMap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	sim = state
	first = next_stage
	selected = first
	limit = mini(max_stage, POS.size())
	background = load("res://assets/flat-vector-derived/maps/adventure-map.svg")
	# Maintain the old three-encounter lookahead, and its RNG consumption.
	for s in range(first, mini(first + 3, limit + 1)):
		entries[s] = sim.plan(s)
	for s in range(1, first):
		if sim._plan.has(s):
			entries[s] = sim._plan[s]
	_label("เส้นทางนักผจญภัย", Rect2(56, 21, 850, 77), 48)
	_label("TO BEYOND   /   JOURNEY", Rect2(59, 103, 850, 38), 23, GOLD)
	_panel(Rect2(1420, 145, 460, 885), INK, GOLD, 24)
	_panel(Rect2(1439, 24, 195, 91), Color("#34334b"), GOLD)
	_panel(Rect2(1652, 24, 228, 91), Color("#34334b"), GOLD)
	_label("เงิน  %d" % sim.gold, Rect2(1447, 30, 179, 78), 30, GOLD, true)
	_label("ผ่าน %d / %d" % [first - 1, limit], Rect2(1660, 30, 212, 78), 30, CREAM, true)
	_label("ป่าคริสตัล", Rect2(55, 158, 370, 58), 30, Color("#f6eed4"))
	_label("ซากวิหารเยือกแข็ง", Rect2(540, 158, 430, 58), 30, Color("#f6eed4"))
	_label("แดนเถ้าถ่าน", Rect2(1040, 158, 340, 58), 30, Color("#f6eed4"))
	_label("ผ่านแล้ว     /     ด่านถัดไป     /     เส้นทางข้างหน้า", Rect2(55, 1001, 1320, 48), 25, CREAM)
	for s in range(1, limit + 1):
		var center: Vector2 = POS[s - 1]
		var button := Button.new()
		button.name = "MapNode%d" % s
		button.position = center - Vector2(47, 47)
		button.size = Vector2(94, 94)
		button.text = "%d" % s
		button.add_theme_font_size_override("font_size", 35)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_select.bind(s))
		add_child(button)
		node_buttons.append(button)
		var caption := _label("", Rect2(center.x - 105, center.y + 49, 210, 45), 24, CREAM, true)
		caption.add_theme_color_override("font_outline_color", Color("#263042"))
		caption.add_theme_constant_override("outline_size", 6)
		node_labels.append(caption)
	hero_marker = TextureRect.new()
	hero_marker.name = "MapHero"
	hero_marker.texture = load("res://assets/flat-vector/hero.svg")
	hero_marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_marker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_marker.position = POS[maxi(first - 2, 0)] + Vector2(-55, -156)
	hero_marker.size = Vector2(110, 112)
	hero_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	go.position = Vector2(1460, 913)
	go.size = Vector2(380, 85)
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
	_select(first)

func _kind(s: int) -> String:
	if entries.has(s):
		return String(entries[s].kind)
	return "boss" if s % 3 == 0 else "unknown"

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
		button.text = "%d" % n
		button.add_theme_stylebox_override("normal", _style(base, rim, 47, 6 if n == selected else 3))
		button.add_theme_stylebox_override("hover", _style(base.lightened(0.16), GOLD, 47, 5))
		button.add_theme_stylebox_override("pressed", _style(base.darkened(0.12), GOLD, 47, 5))
		button.add_theme_color_override("font_color", CREAM)
		node_labels[i].text = "ผ่านแล้ว" if done else ("บอส" if kind == "boss" else ("Elite" if kind == "elite" else ("ด่านถัดไป" if active else "เส้นทาง")))
	detail_region.text = "%s  /  ด่าน %d" % [_region(s), s]
	detail_status.text = "พร้อมเดินทาง" if s == first else ("ผ่านแล้ว" if s < first else "ยังเข้าไม่ได้")
	detail_emblem.text = "?" if not entries.has(s) else ("♛" if _kind(s) == "boss" else ("◆" if _kind(s) == "elite" else "⚔"))
	if entries.has(s):
		var entry: Dictionary = entries[s]
		var boss: Resource = entry.boss
		var stats: Dictionary = sim.enemy_stats(s, entry.kind, boss)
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
	go.disabled = true
	confirmed.emit()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color("#20283e"))
	if background != null:
		draw_texture_rect(background, Rect2(0, 0, 1400, 1080), false)
	draw_rect(Rect2(0, 0, 1920, 145), Color("#25243f"))
	draw_rect(Rect2(0, 142, 1920, 3), GOLD)
	draw_rect(Rect2(0, 985, 1400, 95), Color("#25243f"))
	for i in range(0, limit - 1):
		var a: Vector2 = POS[i]
		var b: Vector2 = POS[i + 1]
		var curve := Curve2D.new()
		var bend := Vector2((b.x - a.x) * 0.60, 0)
		curve.add_point(a, Vector2.ZERO, bend)
		curve.add_point(b, -bend, Vector2.ZERO)
		var line := curve.get_baked_points()
		if line.size() < 2:
			continue
		draw_polyline(line, Color("#4b5557"), 28.0, true)
		draw_polyline(line, Color("#d4c3a1"), 20.0, true)
		if i + 2 <= first:
			draw_polyline(line, Color("#f6d378"), 8.0, true)
		else:
			for j in range(0, line.size() - 1, 3):
				draw_line(line[j], line[mini(j + 1, line.size() - 1)], Color("#756f78"), 5.0, true)
	if first >= 1 and first <= limit:
		draw_circle(POS[first - 1], 66, Color("#ffd78055"))
		draw_arc(POS[first - 1], 61, 0, TAU, 64, GOLD, 3.0, true)
