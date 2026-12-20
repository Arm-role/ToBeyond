extends RefCounted
## Shared 2D transform math helpers for enemy idle and attack animation rigs.


static func move(x: float, y: float) -> Transform2D:
	return Transform2D(0, Vector2(x, y))


static func joint(p: Vector2, angle: float, sx: float = 1.0, sy: float = 1.0) -> Transform2D:
	return Transform2D(deg_to_rad(angle), Vector2(sx, sy), 0, p) * move(-p.x, -p.y)


static func bell(a: float, peak: float, b: float, t: float) -> float:
	if t <= a or t >= b:
		return 0.0
	if t <= peak:
		return smoothstep(a, peak, t)
	return 1.0 - smoothstep(peak, b, t)


static func span_arm(sh_rest: Vector2, hand_rest: Vector2, sh_target: Vector2, hand_target: Vector2) -> Transform2D:
	var v0 := hand_rest - sh_rest
	var v1 := hand_target - sh_target
	var l0 := maxf(v0.length(), 1.0)
	var l1 := v1.length()
	var scale_len := clampf(l1 / l0, 0.80, 1.24)
	var thick := clampf(1.0 / sqrt(scale_len), 0.90, 1.12)
	var a0 := v0.angle()
	var a1 := v1.angle()
	return move(sh_target.x, sh_target.y) * Transform2D(a1, Vector2.ZERO) * Transform2D(0.0, Vector2(scale_len, thick), 0.0, Vector2.ZERO) * Transform2D(-a0, Vector2.ZERO) * move(-sh_rest.x, -sh_rest.y)
