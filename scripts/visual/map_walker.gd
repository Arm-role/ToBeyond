extends "res://scripts/visual/flat_character.gd"
## A local gait for the map only. Combat actors use their existing transforms.
var stride := 0.0
var step_weight := 0.0

func current_transform(id: String) -> Transform2D:
	if step_weight <= 0.0:
		return super.current_transform(id)
	var swing := sin(stride) * step_weight
	if id.ends_with("-leg"):
		var left := id == "left-leg"
		var sign_x := 1.0 if left else -1.0
		var lift := maxf(0.0, sign_x * cos(stride)) * step_weight
		var leg := _rot(sign_x * swing * 28.0, Vector2(565, 522))
		leg.origin.y -= lift * 37.0
		return leg
	return _hero_transform(id, [4.0*step_weight, -13.0*swing, 6.0*swing, -3.0*swing, -12.0*step_weight+5.0*swing, 8.0*swing])
