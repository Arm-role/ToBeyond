extends SceneTree

const Map = preload("res://scripts/visual/adventure_map.gd")
const Sim = preload("res://scripts/domino/domino_sim.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var sim := Sim.new()
	sim.map_rng.seed = 1
	for stage in range(1, 16):
		var map := Map.new()
		root.add_child(map)
		map.configure(sim, stage, Sim.MAX_STAGE)
		var idx := maxi(map.first - 2, 0)
		var origin: Vector2 = map.points[idx]
		if map.foot != origin or map.hero_marker.position != origin + Map.FOOT_OFFSET or map.node_buttons[idx].modulate.a > 0 or map.switcher.visible or map.ash_button.visible:
			push_error("Idle mismatch stage %d" % stage)
			quit(1)
			return
		if map.first > 1:
			map._confirm()
			for i in 7:
				map._process(1.0 / 60.0)
				if not map.moving or map.hero_marker.position != origin + Map.FOOT_OFFSET or map.node_buttons[idx].modulate.a > 0:
					push_error("Launch mismatch stage %d" % stage)
					quit(1)
					return
		map.free()
	print("TB_MAP_STANCE_OK idle=15 legs=12 pre_stride_frames=84")
	quit()
