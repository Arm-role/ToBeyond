extends SceneTree
const FlatCharacter := preload("res://scripts/visual/flat_character.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures: Array[String] = []
	for actor in [game.hero, game.enemy]:
		actor.enable_idle(false) # exact authored attack keyframe checks
		var expected := 11 if actor.side == "hero" else 10
		if actor.master == null or actor.parts.size() != expected or actor.parts.values().has(null):
			failures.append("texture count " + actor.side)
		var arm: String = "left-arm" if actor.side == "hero" else "right-arm"
		var weapon: String = "staff" if actor.side == "hero" else "mace"
		var grip := Vector2(779, 437) if actor.side == "hero" else Vector2(445, 596)
		var home: Vector2 = actor.weapon_position()
		for i in range(41):
			var t: float = actor.duration() * float(i) / 40.0
			actor.seek(t)
			var a: Transform2D = actor.part_transform(arm, t)
			var b: Transform2D = actor.part_transform(weapon, t)
			if (a * grip).distance_to(b * grip) > 0.001:
				failures.append("grip separation")
			for leg in ["left-leg", "right-leg"]:
				if actor.part_transform(leg, t) != Transform2D.IDENTITY:
					failures.append("feet moved")
		actor.seek(actor.release_time())
		if actor.weapon_position().distance_to(home) < 5.0:
			failures.append("weapon did not move")
		actor.stop_pose()
		if actor.pose_time != 0.0 or actor.weapon_position().distance_to(home) > 0.001:
			failures.append("reset")
		actor.prepare(0.05)
		await actor.pose_tween.finished
		if absf(actor.pose_time - actor.release_time()) > 0.001:
			failures.append("prepare tween %s %.6f expected %.6f" % [actor.side, actor.pose_time, actor.release_time()])
		actor.release(0.05)
		await actor.pose_tween.finished
		if actor.pose_time != 0.0:
			failures.append("release reset")
	# Live idle on the real Hero: loop, grip, fixed soles, visible movement,
	# attack handoff and return. No sim state or animation timing edits.
	var hero: FlatCharacter = game.hero
	hero.enable_idle(true)
	var rest: Vector2 = hero.idle_transform("staff",0.0)*Vector2(961,201)
	var max_travel := 0.0
	for i in range(65):
		var t: float = FlatCharacter.IDLE_PERIOD * float(i) / 64.0
		var grip := Vector2(779,437)
		var a: Transform2D = hero.idle_transform("left-arm",t)
		var b: Transform2D = hero.idle_transform("staff",t)
		if (a*grip).distance_to(b*grip)>0.001:
			failures.append("idle grip separation")
		for leg in ["left-leg","right-leg"]:
			if hero.idle_transform(leg,t)!=Transform2D.IDENTITY:
				failures.append("idle feet moved")
		var tip: Vector2 = b*Vector2(961,201)
		max_travel = maxf(max_travel,tip.distance_to(rest)*302.0/825.0)
	for id in hero.names:
		if not hero.idle_transform(id,0.0).is_equal_approx(hero.idle_transform(id,FlatCharacter.IDLE_PERIOD)):
			failures.append("idle loop seam "+id)
	if max_travel<8.0:
		failures.append("idle movement too small")
	hero.idle_time = 1.6
	hero.idle_weight = 1.0
	var before: Vector2 = hero.weapon_position()
	hero.prepare(0.10)
	if hero.weapon_position().distance_to(before)>0.01:
		failures.append("idle attack entry jump")
	await hero.pose_tween.finished
	if hero.weapon_position().distance_to(hero.weapon_position_at(hero.release_time()))>0.001:
		failures.append("idle affected release anchor")
	hero.release(0.10)
	await hero.pose_tween.finished
	if hero.attack_active or hero.pose_time!=0.0:
		failures.append("idle not resumed")
	print("TB_HERO_IDLE_METRICS samples=65 staff_travel_canvas_px=",max_travel)
	if failures.is_empty():
		print("TB_FLAT_CHARACTER_OK 21 parts; 82 sampled poses; grip/feet/reset/tween")
		quit(0)
	else:
		printerr("TB_FLAT_CHARACTER_FAIL ", failures)
		quit(1)
