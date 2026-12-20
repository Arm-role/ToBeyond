extends Control
## Draw only the approved HP fill region. Both derived textures preserve the
## source canvas and path geometry; at full HP they reproduce the master.
var max_value: float = 1.0:
	set(v):
		max_value = maxf(v, 0.0)
		queue_redraw()
var value: float = 0.0:
	set(v):
		value = v
		queue_redraw()
var track: Texture2D
var fill: Texture2D

func configure(side: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	track = load("res://assets/flat-vector-derived/" + side + "-hp-track.svg") as Texture2D
	fill = load("res://assets/flat-vector-derived/" + side + "-hp-fill.svg") as Texture2D
	queue_redraw()

func ratio() -> float:
	return clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0

func fill_end() -> float:
	if fill == null or ratio() <= 0.0:
		return 0.0
	return 12.0 + (float(fill.get_width()) - 24.0) * ratio()

func _draw() -> void:
	if track == null or fill == null:
		return
	draw_texture_rect(track, Rect2(Vector2.ZERO, size), false)
	var end := fill_end()
	if end > 0.0:
		var fraction := end / float(fill.get_width())
		draw_texture_rect_region(fill, Rect2(Vector2.ZERO, Vector2(size.x * fraction, size.y)), Rect2(Vector2.ZERO, Vector2(end, fill.get_height())))
