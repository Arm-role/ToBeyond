extends SceneTree
## Verify the layout and all preview states independently of the combat fixture.
const Map = preload("res://scripts/visual/adventure_map.gd")
const Sim = preload("res://scripts/domino/domino_sim.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var sim := Sim.new()
	sim.map_rng.seed = 1
	var times: Array[int] = []
	var previews := 0
	for stage in range(1, 16):
		var map := Map.new()
		root.add_child(map)
		var start := Time.get_ticks_usec()
		map.configure(sim, stage, Sim.MAX_STAGE)
		times.append(Time.get_ticks_usec() - start)
		if map.background == null or map.background.get_size() != Vector2(1619, 971):
			push_error("Incorrect map texture")
			quit(1)
			return
		var rng := sim.map_rng.state
		var rects: Array[Rect2] = []
		for b in map.node_buttons:
			var rect := b.get_rect()
			if not Map.MAP_RECT.encloses(rect) or rects.any(func(other): return rect.intersects(other)):
				push_error("Invalid hit area " + b.name)
				quit(1)
				return
			rects.append(rect)
			b.pressed.emit()
			if map.selected != rects.size() or map.go.disabled != (stage != map.stage_offset + rects.size()) or sim.map_rng.state != rng:
				push_error("Invalid preview " + b.name)
				quit(1)
				return
			previews += 1
		map.free()
	if previews != 75:
		quit(1)
		return
	var cold: int = times.pop_front()
	times.sort()
	print("TB_CRYSTAL_OK previews=", previews, " first_config_us=", cold, " warm_median_us=", times[4])
	quit(0)
