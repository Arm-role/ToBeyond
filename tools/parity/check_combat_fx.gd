extends SceneTree
const FX := preload("res://scripts/vfx/combat_effect.gd")
const Beam := preload("res://scripts/vfx/laser_beam.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var fail: Array[String] = []
	var initial_hp: float = game.sim.hp
	game.enemy.seek(game.enemy.release_time())
	var a: Vector2 = game._fx_local(game.enemy.weapon_position())
	var target: Vector2 = game._strike_fx(0, "hit")
	var wave: Node = game.get_child(game.get_child_count() - 1)
	if wave.kind != "shockwave" or wave.start.distance_to(a) > 0.001 or wave.finish.distance_to(target) > 0.001:
		fail.append("weapon binding")
	if wave.position_at(0.0).distance_to(a) > 0.001 or wave.position_at(FX.TRAVEL).distance_to(target) > 0.001 or wave.position_at(FX.TRAVEL * 0.5).distance_to(a.lerp(target, 0.5)) > 0.001:
		fail.append("travel")
	if not is_equal_approx(FX.TRAVEL, 0.22) or not is_equal_approx(Beam.DURATION, 0.21):
		fail.append("approved durations")
	game._impact(target, Color("#7fb8ff"), true)
	var shield: Node = game.get_child(game.get_child_count() - 1)
	if shield.kind != "shield" or not is_equal_approx(shield.duration, 0.31):
		fail.append("shield")
	if game.sim.hp != initial_hp:
		fail.append("FX changed simulation")
	await create_timer(0.45).timeout
	if is_instance_valid(wave) or is_instance_valid(shield):
		fail.append("lifetime")
	if fail.is_empty():
		print("TB_COMBAT_FX_OK weapon binding / travel / duration / shield / cleanup / no sim writes")
		quit(0)
	else:
		printerr("TB_COMBAT_FX_FAIL ", fail)
		quit(1)
