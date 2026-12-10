extends Node2D
## Stylized player beam. Pure visual time, no sim/RNG dependencies.
## Coordinates are in the parent's 1920x1080 canvas. GL compatibility safe.
const DURATION := 0.21
const RELEASE := 0.08
const HOLD_END := 0.11
const GLOW := 1
const BODY := 2
const CORE := 4
const STREAKS := 8
const ALL := 15

var start := Vector2.ZERO
var finish := Vector2.RIGHT
var elapsed := 0.0
var autoplay := true
var layers := ALL

func configure(a: Vector2, b: Vector2, play: bool = true) -> void:
	start = a
	finish = b
	autoplay = play
	z_index = 30

func _ready() -> void:
	set_process(autoplay)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()

func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, DURATION)
	queue_redraw()

func set_layers(mask: int) -> void:
	layers = mask
	queue_redraw()

func _paint(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(alpha, 0.0, 1.0))

func _ribbon(a: Vector2, b: Vector2, normal: Vector2, half_width: float, color: Color, ragged: float) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in range(25):
		var u := float(i) / 24.0
		var envelope := 0.32 + 0.68 * sin(PI * u)
		var ripple := 1.0 + ragged * sin(u * 43.0 - elapsed * 125.0) * sin(PI * u)
		var w := half_width * envelope * ripple
		var center := a.lerp(b, u)
		top.append(center + normal * w)
		bottom.append(center - normal * w)
	for i in range(bottom.size() - 1, -1, -1):
		top.append(bottom[i])
	draw_colored_polygon(top, color)

func _draw() -> void:
	if elapsed <= 0.0 or elapsed >= DURATION:
		return
	var axis := finish - start
	if axis.length_squared() < 1.0:
		return
	var dir := axis.normalized()
	var normal := dir.orthogonal()
	var reach := clampf(elapsed / RELEASE, 0.0, 1.0)
	var fade := 1.0 - clampf((elapsed - HOLD_END) / (DURATION - HOLD_END), 0.0, 1.0)
	var shrink := 0.25 + 0.75 * sqrt(fade)
	var tip := start.lerp(finish, reach)
	var warm := Color("#ff5135")
	var amber := Color("#ffb17b")
	var white := Color("#fff5d9")
	if layers & GLOW:
		# Three soft geometric falloffs rather than HDR bloom.
		_ribbon(start, tip, normal, 49.0 * shrink, _paint(warm, 0.055 * fade), 0.08)
		_ribbon(start, tip, normal, 34.0 * shrink, _paint(warm, 0.10 * fade), 0.12)
		_ribbon(start, tip, normal, 23.0 * shrink, _paint(warm, 0.20 * fade), 0.18)
	if layers & BODY:
		_ribbon(start, tip, normal, 17.0 * shrink, _paint(warm, 0.95 * fade), 0.24)
		_ribbon(start, tip, normal, 10.0 * shrink, _paint(amber, 0.95 * fade), 0.12)
	if layers & CORE:
		_ribbon(start, tip, normal, 4.6 * shrink, _paint(white, fade), 0.03)
		draw_circle(start, 9.0 * shrink, _paint(amber, 0.85 * fade), true, -1.0, true)
		draw_circle(tip, 6.0 * shrink, _paint(white, fade), true, -1.0, true)
	if layers & STREAKS:
		for i in range(15):
			var u := fposmod(float(i) * 0.173 + elapsed * 11.0, 1.0)
			if u > reach or u < 0.03:
				continue
			var side := -1.0 if i % 2 == 0 else 1.0
			var offset := side * (12.0 + float(i % 4) * 5.0) * shrink
			var pos := start.lerp(finish, u) + normal * offset
			var length := minf(15.0 + float(i % 5) * 8.0, axis.length() * u)
			draw_line(pos - dir * length, pos, _paint(amber, fade * 0.65), 1.6 * shrink, true)
