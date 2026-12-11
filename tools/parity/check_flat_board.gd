extends SceneTree

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures: Array[String] = []
	if game.get_node_or_null("FlatArena") == null or game.get_node_or_null("FlatBoardFrame") == null:
		failures.append("missing environment or frame")
	if game.tile_btns.size() != 8 or game.hand.size() != 4:
		failures.append("initial slots")
	if not game.go_btn.disabled:
		failures.append("walk enabled on empty board")
	var start: String = game.hand[0]
	game._on_hand(0)
	if game.selected != 0 or game.discard_btn.disabled:
		failures.append("select/discard")
	game._on_tile(0)
	if game.hand[0] != "" or not game.sim.board.has(0) or game.go_btn.disabled:
		failures.append("place")
	if game.tile_btns[0].get_meta("gem").texture == null:
		failures.append("placed gem texture")
	game._on_tile(0)
	if game.sim.board.has(0) or game.hand[0] != start or not game.go_btn.disabled:
		failures.append("take back")
	var left: int = game.sim.discards_left
	game._on_hand(0)
	game._on_discard()
	if game.sim.discards_left != left - 1 or game.selected != -1:
		failures.append("discard")
	if game._gem_tex("red").resource_path != "res://assets/flat-vector/gem-red.svg":
		failures.append("red texture")
	if game._gem_tex("blue").resource_path != "res://assets/flat-vector/gem-blue.svg":
		failures.append("blue texture")
	for c in ["orange", "redcrit", "red2", "redcrit2", "blue2"]:
		var texture: Texture2D = game._gem_tex(c)
		if texture == null or texture.resource_path != "res://assets/flat-vector-derived/gems/gem-" + c + ".svg":
			failures.append("missing variant " + c)
		else:
			var dims := Vector2i(texture.get_width(), texture.get_height())
			if dims != (Vector2i(180, 178) if c == "blue2" else Vector2i(176, 178)):
				failures.append("variant size " + c)
			game.hand[0] = c
			game._refresh()
			if game.hand_btns[0].get_meta("spr").texture != texture:
				failures.append("hand variant " + c)
			game._on_hand(0)
			game._on_tile(0)
			if game.tile_btns[0].get_meta("gem").texture != texture:
				failures.append("board variant " + c)
			game._on_tile(0)
	var previous: int = game.v_flag
	game.v_flag = (previous + 1) % 8
	game.v_flag2 = (previous + 2) % 8
	game._refresh()
	if not game.flag2.visible or game.tile_tabs[game.v_flag].visible or game.tile_tabs[game.v_flag2].visible:
		failures.append("flag update/twin")
	for btn in [game.go_btn, game.deck_btn, game.discard_btn]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			if not btn.get_theme_stylebox(state) is StyleBoxTexture:
				failures.append("button state " + state)
	if failures.is_empty():
		print("TB_FLAT_BOARD_OK select/place/take/discard/flags/textures/states")
		quit(0)
	else:
		printerr("TB_FLAT_BOARD_FAIL ", failures)
		quit(1)
