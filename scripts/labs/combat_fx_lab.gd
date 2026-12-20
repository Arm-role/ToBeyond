extends Control
## Seekable release/impact comparison using the actual runtime FX classes.
const FX := preload("res://scripts/vfx/combat_effect.gd")
const Beam := preload("res://scripts/vfx/laser_beam.gd")
const Actor := preload("res://scripts/ui/flat_character.gd")
const EnemyActor := preload("res://scripts/enemy/combat_enemy.gd")
var hero: Control
var enemy: Control
var beam: Node2D
var wave: Node2D
var red_hit: Node2D
var violet_hit: Node2D
var shield: Node2D
var slider: HSlider
var status: Label
var playing := false
var clock := 0.11

func _label(value: String, pos: Vector2, dimensions: Vector2, fs: int) -> Label:
	var l := Label.new()
	l.text = value
	l.position = pos
	l.size = dimensions
	l.add_theme_font_size_override("font_size", fs)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _button(value: String, pos: Vector2, cb: Callable) -> void:
	var b := Button.new()
	b.text = value
	b.position = pos
	b.size = Vector2(230, 65)
	b.add_theme_font_size_override("font_size", 27)
	b.pressed.connect(cb)
	add_child(b)

func _actor(side: String, pos: Vector2) -> Control:
	if side == "enemy":
		var e := EnemyActor.new()
		e.position = pos
		e.size = Vector2(430, 303)
		e.configure("enemy")
		add_child(e)
		e.select_stage(1)
		e.seek(e.release_time())
		return e
	var a := Actor.new()
	a.position = pos
	a.size = Vector2(430, 303)
	a.configure(side)
	add_child(a)
	a.seek(a.release_time())
	return a

func _effect(kind: String, a: Vector2, b: Vector2, tint: Color) -> Node2D:
	var fx := FX.new()
	fx.configure(kind, a, b, tint, false)
	add_child(fx)
	return fx

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#17172f")
	bg.size = Vector2(1920, 1080)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_label("V10.5  /  COMBAT FX LAB", Vector2(65, 24), Vector2(1600, 65), 44)
	_label("Hero laser 210 ms  •  Enemy crescent 220 ms travel  •  Impact 310 ms", Vector2(65, 94), Vector2(1780, 45), 25)
	hero = _actor("hero", Vector2(140, 145))
	enemy = _actor("enemy", Vector2(1350, 145))
	beam = Beam.new()
	beam.configure(hero.weapon_position(), enemy.body_position(), false)
	add_child(beam)
	red_hit = _effect("impact", enemy.body_position(), enemy.body_position(), Color("#ff9360"))
	var lower_hero := _actor("hero", Vector2(140, 465))
	var lower_enemy := _actor("enemy", Vector2(1350, 465))
	wave = _effect("shockwave", lower_enemy.weapon_position(), lower_hero.body_position(), Color("#c697ff"))
	violet_hit = _effect("impact", lower_hero.body_position(), lower_hero.body_position(), Color("#c697ff"))
	shield = _effect("shield", Vector2(970, 680), Vector2(970, 680), Color("#7fb8ff"))
	_label("Shield impact sample", Vector2(840, 760), Vector2(360, 42), 23)
	_button("Play / pause", Vector2(65, 840), func(): playing = not playing)
	_button("Release", Vector2(320, 840), func(): playing = false; _seek(0.0))
	_button("Travel 110 ms", Vector2(575, 840), func(): playing = false; _seek(0.11))
	_button("Impact 270 ms", Vector2(830, 840), func(): playing = false; _seek(0.27))
	slider = HSlider.new()
	slider.position = Vector2(65, 945)
	slider.size = Vector2(1450, 48)
	slider.max_value = 0.53
	slider.step = 0.001
	add_child(slider)
	slider.value_changed.connect(func(t: float): playing = false; _seek(t))
	status = _label("", Vector2(1550, 935), Vector2(340, 65), 30)
	_seek(clock)

func _seek(t: float) -> void:
	clock = clampf(t, 0.0, 0.53)
	slider.set_value_no_signal(clock)
	status.text = "%d / 530 ms" % roundi(clock * 1000)
	beam.seek(clock)
	wave.seek(clock)
	red_hit.seek(maxf(0, clock - Beam.RELEASE))
	violet_hit.seek(maxf(0, clock - FX.TRAVEL))
	shield.seek(maxf(0, clock - FX.TRAVEL))

func _process(delta: float) -> void:
	if playing:
		_seek(fposmod(clock + delta * 0.5, 0.53))
