extends SceneTree

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures: Array[String] = []
	for actor in [game.hero, game.enemy]:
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
	if failures.is_empty():
		print("TB_FLAT_CHARACTER_OK 21 parts; 82 sampled poses; grip/feet/reset/tween")
		quit(0)
	else:
		printerr("TB_FLAT_CHARACTER_FAIL ", failures)
		quit(1)
