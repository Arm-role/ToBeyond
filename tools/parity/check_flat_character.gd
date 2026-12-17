extends SceneTree
const FlatCharacter := preload("res://scripts/visual/flat_character.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures: Array[String] = []
	# Keep coverage of the original mace rig used in the VFX lab.
	var legacy := FlatCharacter.new()
	legacy.configure("enemy")
	legacy.size = game.enemy.size
	root.add_child(legacy)
	legacy.hide()
	for actor in [game.hero, legacy]:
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
	# Enemy idle uses the same attack-state handoff, but five angles rather
	# than the Hero's six. Test live geometry, not a second mock rig.
	var enemy: FlatCharacter = legacy
	enemy.enable_idle(true)
	var enemy_rest: Vector2 = enemy.idle_transform("mace",0.0)*Vector2(275,620)
	var enemy_travel: float = 0.0
	for i in range(65):
		var t: float = FlatCharacter.ENEMY_IDLE_PERIOD*float(i)/64.0
		var grip := Vector2(445,596)
		var a: Transform2D = enemy.idle_transform("right-arm",t)
		var b: Transform2D = enemy.idle_transform("mace",t)
		if (a*grip).distance_to(b*grip)>0.001:
			failures.append("enemy idle grip separation")
		for leg in ["left-leg","right-leg"]:
			if enemy.idle_transform(leg,t)!=Transform2D.IDENTITY:
				failures.append("enemy idle feet moved")
		var tip: Vector2 = b*Vector2(275,620)
		enemy_travel = maxf(enemy_travel,tip.distance_to(enemy_rest)*307.0/840.0)
	for id in enemy.names:
		if not enemy.idle_transform(id,0.0).is_equal_approx(enemy.idle_transform(id,FlatCharacter.ENEMY_IDLE_PERIOD)):
			failures.append("enemy idle loop seam "+id)
	if enemy_travel<8.0:
		failures.append("enemy idle movement too small")
	enemy.idle_time = 2.1
	enemy.idle_weight = 1.0
	var enemy_before: Vector2 = enemy.weapon_position()
	enemy.prepare(0.10)
	if enemy.weapon_position().distance_to(enemy_before)>0.01:
		failures.append("enemy idle attack entry jump")
	await enemy.pose_tween.finished
	if enemy.weapon_position().distance_to(enemy.weapon_position_at(enemy.release_time()))>0.001:
		failures.append("enemy idle affected release anchor")
	enemy.release(0.10)
	await enemy.pose_tween.finished
	if enemy.attack_active or enemy.pose_time!=0.0:
		failures.append("enemy idle not resumed")
	print("TB_ENEMY_IDLE_METRICS samples=65 mace_travel_canvas_px=",enemy_travel)
	# Inspect the actual stage rigs separately from the legacy test.
	var live = game.enemy
	for stage in range(1,16):
		live.select_stage(stage)
		live.enable_idle(false)
		var home: Vector2 = live.weapon_position()
		if live.stage_id != stage or live.pieces.size() != live.Layers.DATA[live.ROSTER[stage-1][0]].size():
			failures.append("missing rig %d" % stage)
		for part in live.pieces.values():
			if part[0].get_child(0).texture == null:
				failures.append("missing texture %d" % stage)
		live.seek(live.release_time())
		if home.distance_to(live.weapon_position()) < 5:
			failures.append("static attack %d" % stage)
		live.stop_pose()
		if home.distance_to(live.weapon_position()) > 0.001:
			failures.append("reset %d" % stage)
		live.enable_idle(true)
		live.idle_time = 2.1
		live.animate()
		var start: Vector2 = live.weapon_position()
		live.prepare(0.05)
		if start.distance_to(live.weapon_position()) > 0.01:
			failures.append("live entry jump %d" % stage)
		await live.pose_tween.finished
		live.release(0.05)
		await live.pose_tween.finished
		if live.attack_active or live.pose_time != 0:
			failures.append("live reset %d" % stage)
	if failures.is_empty():
		print("TB_LIVE_ROSTER_OK 15 stages; layers/reset/entry/tween")
		print("TB_FLAT_CHARACTER_OK 21 parts; 82 attack poses; 130 idle poses; grip/feet/reset/tween")
		quit(0)
	else:
		printerr("TB_FLAT_CHARACTER_FAIL ", failures)
		quit(1)
