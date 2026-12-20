extends SceneTree
var game: Control
var failed := false

func _initialize() -> void:
	call_deferred("_verify")

func _need(ok: bool, what: String) -> bool:
	if not ok:
		printerr("TB_PROGRESSION_FAIL ", what)
		failed = true
		quit(1)
	return ok

func _wait_until(pred: Callable, what: String, limit_ms: int = 25000) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while Time.get_ticks_msec() < deadline:
		if pred.call():
			return true
		await process_frame
	return _need(false, "timeout: " + what)

func _button(prefix: String, parent: Node) -> Button:
	if not is_instance_valid(parent) or parent.is_queued_for_deletion():
		return null
	for node in parent.find_children("*", "Button", true, false):
		var b := node as Button
		var txt: String = b.text if b.text != "" else (String(b.get_meta("flat_label").text) if b.has_meta("flat_label") else "")
		if not b.is_queued_for_deletion() and b.is_visible_in_tree() and txt.begins_with(prefix):
			return b
	return null

func _at(pos: Vector2, parent: Node) -> Button:
	if not is_instance_valid(parent):
		return null
	for node in parent.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.position.is_equal_approx(pos):
			return node
	return null

func _press(b: Button, what: String) -> bool:
	if not _need(is_instance_valid(b) and not b.disabled, "enabled button: " + what):
		return false
	b.pressed.emit()
	return true

func _modal(prefix: String) -> bool:
	return is_instance_valid(game.reward_ui) and _button(prefix, game.reward_ui) != null

func _fresh() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame

func _capture(label: String) -> void:
	if OS.get_environment("OUT") != "":
		await process_frame
		await RenderingServer.frame_post_draw
		_need(root.get_texture().get_image().save_png(OS.get_environment("OUT")+label+".png") == OK, label)

func _verify() -> void:
	Engine.time_scale = 8.0
	await _fresh()
	var sim = game.sim
	sim.map_rng.seed = 11
	var bosses := []
	for s in range(1, 16):
		var expected := "boss" if s in [5,10,15] else ("elite" if s in [4,8,12,14] else "fight")
		if not _need(game.stage == s and game.sim == sim and sim.stage == s and sim.kind == expected and sim.boss == sim.plan(s).boss, "encounter %d" % s): return
		if sim.boss != null:
			if not _need(sim.boss.id not in bosses, "unique boss"): return
			bosses.append(sim.boss.id)
		print("STAGE ", s, " ", expected, " gold=",sim.gold)
		if not _need(game.enemy.stage_id == s and game.enemy.pieces.size() > 0, "enemy rig"): return
		await _capture("battle-%02d" % s)
		game.enemy.prepare(0.2)
		await game.enemy.pose_tween.finished
		if not _need(game.enemy.weapon_position().distance_to(game.enemy.weapon_position_at(game.enemy.release_time())) < 0.01, "release anchor"): return
		game.enemy.release(0.2)
		await game.enemy.pose_tween.finished
		if not _need(not game.enemy.attack_active, "idle resume"): return
		# Skip combat only. Exercise the real win handler and modal signals.
		sim.enemy_hp = 0
		game.v_enemy_hp = 0
		game.busy = true
		game._win()
		if s == 15: break
		if not await _wait_until(func(): return _modal("ไปร้านค้า"), "summary"): return
		if not _press(_button("ไปร้านค้า",game.reward_ui),"summary"): return
		if expected == "elite":
			if not await _wait_until(func(): return _modal("ข้าม"), "elite"): return
			if not _press(_button("ข้าม",game.reward_ui),"skip"): return
		if not await _wait_until(func(): return _modal("ไปต่อ"), "shop"): return
		var gold = sim.gold
		if not _press(_button("ไปต่อ",game.reward_ui),"shop"): return
		if not await _wait_until(func(): return _modal("สู้"), "map"): return
		var m = game.reward_ui
		if not _need(m.region == floori(s / 5.0) and m.stage_offset + m.first == s+1 and m.node_buttons.size() == 5, "region"): return
		if s+1 in [2,5,6,10,11,15]:
			await _capture("stage-%02d" % (s+1))
		if not _press(_button("สู้",m),"fight"): return
		if not await _wait_until(func(): return not game.busy and sim.stage == s+1, "start fight"): return
		if not _need(sim.gold == gold, "gold carry"): return
	if not await _wait_until(func(): return game.over, "victory"): return
	if not _need(game.msg.text.begins_with("ผ่านครบ 15") and bosses.size() == 3, "terminal"): return
	await _capture("victory")
	var old_id := game.get_instance_id()
	if not _press(_button("เริ่มใหม่", game), "restart"):
		return
	if not await _wait_until(func(): return is_instance_valid(current_scene) and current_scene.get_instance_id() != old_id, "restart scene"):
		return
	game = current_scene
	if not _need(game.stage == 1 and not game.over and game.sim.hp == game.sim.max_hp and game.sim.gold == 0, "restart resets run"):
		return
	print("TB_PROGRESSION_OK stages=15 shops=14 elites=4 bosses=",bosses," restart=1")
	quit()
