extends SceneTree
const Catalog := preload("res://scripts/domino/domino_catalog.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var fail: Array[String] = []
	game.v_max_hp = 30.0
	game.v_enemy_max = 18
	for fraction in [0.0, 0.5, 1.0]:
		game.v_hp = 30.0 * fraction
		game.v_enemy_hp = roundi(18.0 * fraction)
		game._refresh()
		if not is_equal_approx(game.hp_bar.ratio(), fraction) or not is_equal_approx(game.enemy_bar.ratio(), fraction):
			fail.append("HP ratio")
		if fraction == 0.0 and (game.hp_bar.fill_end() != 0.0 or game.enemy_bar.fill_end() != 0.0):
			fail.append("zero HP fill")
		if fraction == 1.0 and (game.hp_bar.fill_end() != 243.0 or game.enemy_bar.fill_end() != 258.0):
			fail.append("full HP fill")
	game.stage = 10
	game.v_gold = 999
	game._refresh()
	if game.gold_lbl.text != "999" or game.stage_lbl.text != "ด่าน 10":
		fail.append("stage/gold")
	for speed in [1.0, 2.0, 3.0]:
		Engine.time_scale = speed
		game._speed_label()
		if game.speed_btn.get_meta("flat_label").text != "×%d" % roundi(speed):
			fail.append("speed")
	Engine.time_scale = 1.0
	game.slot_arr[0] = Catalog.get_def("echo")
	game.slot_arr[1] = Catalog.get_def("mirror")
	game.slot_arr[2] = Catalog.get_def("piggy")
	game._apply_slots()
	game._refresh_slots()
	if not game.slot_cards[0].icon_pic.visible or game.slot_cards[2].icon_pic.visible or not game.slot_cards[2].icon.visible:
		fail.append("icon/fallback")
	game._on_slot(0)
	if not game.slot_cards[0].selected.visible or not game.art_pop.visible or not game.art_pop_l.icon_pic.visible:
		fail.append("selected/detail")
	game._on_slot(1)
	if game.sim.slots[0].id != "mirror" or game.sim.slots[1].id != "echo":
		fail.append("swap")
	game._card_fire("echo", 1)
	game._card_fire("echo", 2)
	game._refresh_slots()
	if not game.slot_cards[1].triggered.visible or game.slot_cards[1].badge.text != "1›2":
		fail.append("trigger history")
	game._cards_reset()
	if game.slot_cards[1].triggered.visible or game.slot_cards[1].badge.visible:
		fail.append("reset")
	var info: Dictionary = game._art_info(Catalog.get_def("echo"), "4", "ซื้อ", true, func(): pass)
	var card: Dictionary = game._make_card(game, Vector2.ZERO, Vector2(150, 215), info)
	if card.icon.visible or not card.btn.get_theme_stylebox("normal") is StyleBoxTexture:
		fail.append("shop art")
	if fail.is_empty():
		print("TB_FLAT_HUD_OK hp/gold/stage/speed/artifacts/selection/swap/trigger/reset/shop")
		quit(0)
	else:
		printerr("TB_FLAT_HUD_FAIL ", fail)
		quit(1)
