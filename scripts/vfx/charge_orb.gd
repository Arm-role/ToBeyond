extends Control
## Flat concentric energy orb. Tweened by the existing volley scheduler.
var fill := Color.WHITE
var rim := Color.WHITE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, 16.0, Color(fill.r, fill.g, fill.b, 0.16), true, -1.0, true)
	draw_circle(c, 13.0, rim, true, -1.0, true)
	draw_circle(c, 10.0, fill, true, -1.0, true)
	draw_circle(c + Vector2(-3, -3), 4.0, rim.lightened(0.6), true, -1.0, true)
