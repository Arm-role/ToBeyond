extends SceneTree
## Step the real map at 60 Hz without waiting on the display server.
const Map = preload("res://scripts/visual/adventure_map.gd")
const Sim = preload("res://scripts/domino/domino_sim.gd")
var arrivals := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var sim := Sim.new()
	sim.map_rng.seed = 1
	for stage in range(2,6):
		var map := Map.new()
		root.add_child(map)
		map.configure(sim, stage + 10, Sim.MAX_STAGE)
		var rng := sim.map_rng.state
		if map.region != 2:
			_fail(stage)
			return
		arrivals = 0
		map.confirmed.connect(func(): arrivals += 1)
		map._select(stage - 1)
		map._confirm()
		if map.committed or arrivals != 0:
			_fail(stage)
			return
		map._select(stage)
		map.go.pressed.emit()
		map._confirm()
		map._select(stage - 1)
		var previous: Vector2 = map.foot
		for frame in 100:
			map._process(1.0/60.0)
			if map.foot.distance_to(previous) > 24 or map.selected != stage or (arrivals > 0 and map.travel < 1.0):
				_fail(stage)
				return
			previous = map.foot
		if arrivals != 1 or map.hero_marker.position != map.points[stage-1]+Map.FOOT_OFFSET or sim.map_rng.state != rng:
			_fail(stage)
			return
		map.free()
	print("TB_ASHLAND_MOTION_OK legs=4 single_confirm=true rng_unchanged=true")
	quit()

func _fail(stage: int) -> void:
	push_error("Map travel failed at stage %s" % stage)
	quit(1)
