extends Control
## V0-V1 lab; uses the very same beam script as combat.
const Beam := preload("res://scripts/vfx/laser_beam.gd")
var beam: Node2D
var legacy: Line2D
var timeline: HSlider
var clock_label: Label
var play_button: Button
var speed := 0.25
var time := 0.095
var playing := false
var cycle := 0.0
var layer_mask := Beam.ALL

func _label(value: String, pos: Vector2, dimensions: Vector2, font: int, tint: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = value
	l.position = pos
	l.size = dimensions
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", tint)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _button(value: String, pos: Vector2, dimensions: Vector2) -> Button:
	var b := Button.new()
	b.text = value
	b.position = pos
	b.size = dimensions
	b.add_theme_font_size_override("font_size", 28)
	add_child(b)
	return b

func _rect(pos: Vector2, dimensions: Vector2, color: Color) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = dimensions
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)

func _ready() -> void:
	_rect(Vector2.ZERO, Vector2(1920, 1080), Color("#171320"))
	_label("TOBEYOND / VFX LAB", Vector2(65, 35), Vector2(1300, 70), 48)
	_label("V0–V1   •   Player energy beam   •   Same 210 ms timing", Vector2(68, 108), Vector2(1750, 48), 26, Color("#b5a9cd"))
	_rect(Vector2(65, 180), Vector2(1790, 258), Color("#241d3a"))
	_rect(Vector2(65, 465), Vector2(1790, 258), Color("#241d3a"))
	_label("A / Original", Vector2(90, 192), Vector2(460, 44), 26, Color("#b5a9cd"))
	_label("B / Layered energy", Vector2(90, 477), Vector2(650, 44), 26, Color("#ffb17b"))
	for y in [266, 551]:
		_label("🧙", Vector2(233, y - 20), Vector2(200, 180), 138)
		_label("👹", Vector2(1530, y + 29), Vector2(200, 180), 138)
	legacy = Line2D.new()
	legacy.width = 12.0
	legacy.default_color = Color.WHITE
	legacy.z_index = 30
	legacy.add_point(Vector2(333, 330))
	legacy.add_point(Vector2(333, 330))
	add_child(legacy)
	beam = Beam.new()
	beam.configure(Vector2(333, 615), Vector2(1630, 664), false)
	add_child(beam)
	play_button = _button("Play / loop", Vector2(65, 760), Vector2(205, 72))
	play_button.pressed.connect(func():
		playing = not playing
		cycle = time if time < Beam.DURATION else 0.0
		play_button.text = "Pause" if playing else "Play / loop")
	var replay := _button("Replay", Vector2(286, 760), Vector2(155, 72))
	replay.pressed.connect(func():
		cycle = 0.0
		playing = true
		play_button.text = "Pause")
	timeline = HSlider.new()
	timeline.position = Vector2(480, 780)
	timeline.size = Vector2(1040, 40)
	timeline.min_value = 0.0
	timeline.max_value = Beam.DURATION
	timeline.step = 0.001
	add_child(timeline)
	timeline.value_changed.connect(func(v: float):
		playing = false
		play_button.text = "Play / loop"
		_set_frame(v))
	clock_label = _label("", Vector2(1550, 770), Vector2(300, 60), 30)
	var speed_options := OptionButton.new()
	speed_options.position = Vector2(65, 865)
	speed_options.size = Vector2(205, 65)
	speed_options.add_theme_font_size_override("font_size", 27)
	for value in ["0.1×", "0.25×", "0.5×", "1×", "3×"]:
		speed_options.add_item(value)
	speed_options.select(1)
	speed_options.item_selected.connect(func(i: int):
		speed = [0.1, 0.25, 0.5, 1.0, 3.0][i])
	add_child(speed_options)
	var labels := ["Glow", "Body", "Core", "Streaks"]
	for i in range(4):
		var c := CheckButton.new()
		c.text = labels[i]
		c.button_pressed = true
		c.position = Vector2(330 + 365 * i, 867)
		c.size = Vector2(300, 65)
		c.add_theme_font_size_override("font_size", 28)
		c.toggled.connect(func(on: bool):
			if on:
				layer_mask |= 1 << i
			else:
				layer_mask &= ~(1 << i)
			beam.set_layers(layer_mask))
		add_child(c)
	_label("Drag timeline to freeze a frame. Play compares both effects in sync.", Vector2(65, 980), Vector2(1740, 48), 25, Color("#b5a9cd"))
	_set_frame(time)

func _set_frame(v: float) -> void:
	time = v
	timeline.set_value_no_signal(v)
	clock_label.text = "%d / 210 ms" % roundi(v * 1000.0)
	var start := Vector2(333, 330)
	legacy.set_point_position(1, start.lerp(Vector2(1630, 379), clampf(v / Beam.RELEASE, 0.0, 1.0)))
	legacy.modulate.a = 1.0 - clampf((v - Beam.HOLD_END) / (Beam.DURATION - Beam.HOLD_END), 0.0, 1.0)
	legacy.visible = v > 0.0 and v < Beam.DURATION
	beam.seek(v)

func _process(delta: float) -> void:
	if playing:
		cycle += delta * speed
		if cycle > Beam.DURATION + 0.18:
			cycle = 0.0
		_set_frame(minf(cycle, Beam.DURATION))
