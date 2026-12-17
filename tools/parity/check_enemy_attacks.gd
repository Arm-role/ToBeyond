extends SceneTree
# Run with a display at --resolution 1280x720 --fixed-fps 24. OUT optionally saves PNGs.
var game: Control

func _initialize() -> void:
	call_deferred("_verify")

func _need(ok: bool, what: String) -> bool:
	if not ok:
		printerr("TB_ATTACK_FAIL ", what)
		quit(1)
	return ok

func _fresh() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame

func _verify():
	for s in range(1,16):
		await _fresh()
		game.stage=s
		game.sim.start_fight(s)
		game._new_turn()
		game.busy=true
		var hp=game.v_hp
		var actor=game.enemy
		var hit=-1
		var release=-1
		var emitter = actor.EMITTERS[s-1]
		var key = emitter[0]
		var tip = Vector2(emitter[1],emitter[2])
		var predicted = actor.weapon_position_at(actor.release_time())
		var wind_up = Transform2D.IDENTITY
		for i in 60:
			if i==6:
				game._play_walk([{"k":"hit","target":"hero","amount":5,"hp_after":hp-5,"tile":2}])
			await RenderingServer.frame_post_draw
			if i == 21: wind_up = actor.pieces[key][0].transform
			if i == 28:
				var contact = actor.pieces[key][0].transform
				var actual = actor.rig.global_transform * (contact * tip)
				print("stage ",s," FX error px ", predicted.distance_to(actual))
				if not _need(predicted.distance_to(actual) < 0.1,"FX release point"): return
				var distance = (wind_up * tip).distance_to(contact * tip)
				print("pose travel in artwork px ",distance)
				if not _need(distance > 60.0,"attack motion"): return
			if actor.pose_time>=actor.release_time() and release<0: release=i
			if game.v_hp==hp-5 and hit<0: hit=i
			if OS.get_environment("OUT") != "":
				var img=root.get_texture().get_image().get_region(Rect2i(100,104,1080,290))
				img.save_png(OS.get_environment("OUT").path_join("%02d-%03d.png"%[s,i]))
		print("ATTACK ",s," release=",release," hp_frame=",hit," resumed=",not actor.attack_active)
		if not _need(release==28 and hit==35 and not actor.attack_active,"playback"): return
	quit()
