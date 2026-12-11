extends Node2D
## V10.5 combat effects: deterministic vector geometry, no gameplay or RNG.
## Crescent follows approved V8.1 attack.js: 220 ms travel, four layers.
const TRAVEL := 0.22
const IMPACT_TIME := 0.31
var kind: String
var start := Vector2.ZERO
var finish := Vector2.RIGHT
var tint := Color.WHITE
var elapsed := 0.0
var duration := TRAVEL
var autoplay := true
var actor: Control
var host: Control

func configure(mode: String, a: Vector2, b: Vector2, color: Color, play: bool = true) -> void:
	kind = mode
	start = a
	finish = b
	tint = color
	duration = TRAVEL if kind == "shockwave" else IMPACT_TIME
	autoplay = play
	z_index = 31

func follow_weapon(wielder: Control, parent_view: Control, seconds: float) -> void:
	actor = wielder
	host = parent_view
	duration = maxf(seconds, 0.01)
	z_index = 26

func _ready() -> void:
	set_process(autoplay)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
	else:
		queue_redraw()

func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, duration)
	queue_redraw()

func progress() -> float:
	return clampf(elapsed / maxf(duration, 0.001), 0.0, 1.0)

func position_at(seconds: float) -> Vector2:
	return start.lerp(finish, clampf(seconds / TRAVEL, 0.0, 1.0))

func _paint(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))

func _crescent(center: Vector2, angle: float, s: float, color: Color) -> void:
	# Sample the two quadratic curves in the approved crescent path.
	var top := Vector2(-s * 0.55, -s * 1.25)
	var bottom := Vector2(-s * 0.55, s * 1.25)
	var pts := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		var p := top.lerp(Vector2(s * 1.6, 0), t).lerp(Vector2(s * 1.6, 0).lerp(bottom, t), t)
		pts.append(center + p.rotated(angle))
	for i in range(1, 24):
		var t := float(i) / 24.0
		var p := bottom.lerp(Vector2(s * 0.55, 0), t).lerp(Vector2(s * 0.55, 0).lerp(top, t), t)
		pts.append(center + p.rotated(angle))
	draw_colored_polygon(pts, color)

func _draw() -> void:
	if elapsed <= 0.0 or elapsed >= duration:
		return
	var k := progress()
	var fade := 1.0 - k
	if kind == "shockwave":
		var p := position_at(elapsed)
		var direction := finish - start
		var angle := direction.angle()
		var s := (20.0 + 17.0 * k) * 1.15
		for i in range(1, 8):
			var j := maxf(0.0, k - i * 0.025)
			var tail := start.lerp(finish, j) + direction.normalized().orthogonal() * sin(i * 2.4) * 12.0
			draw_circle(tail, maxf(1.0, 5.0 - i * 0.5), _paint(Color("#c593fd"), 0.6 - i * 0.06), true, -1.0, true)
		_crescent(p, angle, s * 1.42, _paint(Color("#9d46ed"), 0.16))
		_crescent(p, angle, s * 1.12, _paint(Color("#ba59f4"), 0.40))
		_crescent(p, angle, s, Color("#d5a3ff"))
		_crescent(p, angle, s * 0.64, _paint(Color("#fff1ff"), 0.95))
	elif kind == "charge":
		if not is_instance_valid(actor) or not is_instance_valid(host):
			return
		var p: Vector2 = host.get_global_transform().affine_inverse() * actor.weapon_position()
		draw_circle(p, 17.0 + 18.0 * k, _paint(tint, 0.12 + 0.10 * k), true, -1.0, true)
		draw_arc(p, 10.0 + 6.0 * k, 0, TAU, 40, _paint(tint.lightened(0.5), 0.65 * k), 2.5, true)
		for i in range(6):
			var a := i * TAU / 6.0 + elapsed * 7.0
			draw_circle(p + Vector2.from_angle(a) * (31.0 - 12.0 * k), 2.0 + k * 2.0, _paint(tint.lightened(0.55), k), true, -1.0, true)
	else:
		var p := finish
		var radius := 16.0 + 36.0 * k
		if kind == "shield":
			# Shield surface and expanding hex ring, no extra damage event.
			var poly := PackedVector2Array()
			for i in range(6):
				poly.append(p + Vector2.from_angle(i * TAU / 6.0 + PI / 6.0) * (38.0 + 22.0 * k))
			draw_colored_polygon(poly, _paint(tint, 0.24 * fade))
			poly.append(poly[0])
			draw_polyline(poly, _paint(tint.lightened(0.55), fade), 4.0, true)
		else:
			draw_circle(p, 16.0 * fade, _paint(tint.lightened(0.75), fade), true, -1.0, true)
		draw_arc(p, radius, 0, TAU, 48, _paint(tint.lightened(0.3), fade), 3.0, true)
		for i in range(12):
			var a := i * 2.39996
			var direction := Vector2.from_angle(a)
			var r := 12.0 + k * (28.0 + (i % 4) * 10.0)
			draw_line(p + direction * r, p + direction * (r + 12.0 * fade), _paint(tint.lightened(0.55), fade), 2.5, true)
