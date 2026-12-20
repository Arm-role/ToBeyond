extends SceneTree
## Actual Domino scene + actual button signals + sim events.
## Deterministic QA fixture only: reorder existing deck cards (no free cards or
## altered rules), pin encounters for the short reward test.
const SHOP := preload("res://scripts/core/domino_shop.gd")
var game: Control
var failed := false

func _initialize() -> void:
	call_deferred("_verify")

func _need(ok: bool, what: String) -> bool:
	if not ok:
		printerr("TB_FULL_RUN_FAIL ", what)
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

func _deal_fixture(color: String, count: int) -> bool:
	# Return the already dealt hand; reorder the existing deck without changing counts.
	for c in game.hand:
		if c != "":
			game.sim.deck.append(c)
	game.hand.clear()
	for i in count:
		var index: int = game.sim.deck.find(color)
		if index < 0:
			return _need(false, "fixture card absent " + color)
		game.sim.deck.remove_at(index)
		game.sim.deck.append(color)
	game._new_turn()
	return _need(game.hand.size() == game.sim.hand_size and game.hand.all(func(c): return c == color), "fixture deal " + color)

func _walk() -> bool:
	for i in game.hand.size():
		if not _press(game.hand_btns[i], "hand %d" % i):
			return false
		if not _press(game.tile_btns[i], "tile %d" % i):
			return false
	if not _press(game.go_btn, "walk"):
		return false
	return await _wait_until(func(): return not game.busy or _modal("ไปร้านค้า") or game.over, "walk completion")

func _win_fight() -> bool:
	for i in 3:
		if not await _walk():
			return false
		if _modal("ไปร้านค้า"):
			return _need(game.sim.enemy_hp <= 0 and game.v_enemy_hp <= 0, "victory hp")
		if game.over:
			return _need(false, "unexpected loss")
	return _need(false, "fight not won in three walks")

func _verify() -> void:
	Engine.time_scale = 3.0
	await _fresh()
	game.sim.rng.seed = 77321
	game.sim.start_fight(1)
	game.hand.clear()
	# Short combat fixture only. The 15-stage test covers the unmodified schedule.
	game.sim.map_rng.seed = 1
	game.sim._plan[2] = {"kind":"elite","boss":null}
	game.sim._plan[3] = {"kind":"boss","boss":game.sim.plan(5).boss}
	if not _deal_fixture("red", 8):
		return
	if not await _win_fight():
		return
	print("TB_FULL_RUN_STAGE1_WIN hp=", game.sim.hp, " gold=", game.sim.gold)
	if not _press(_button("ไปร้านค้า", game.reward_ui), "summary continue"):
		return
	if not await _wait_until(func(): return _modal("ไปต่อ"), "shop"):
		return
	if not _need(_button("Test", game.reward_ui) == null, "test tab exposed"):
		return
	var gold: int = game.sim.gold
	var max_hp: float = game.sim.max_hp
	if not _press(game.reward_ui.get_node_or_null("Voucher"), "Voucher card"):
		return
	await process_frame
	var reroll_cost: int = game.sim.vouchers.effective_price(SHOP.reroll_cost(0))
	if not _press(game.reward_ui.get_node_or_null("Reroll"), "shop reroll"):
		return
	await process_frame
	if not _need(game.sim.gold == gold - reroll_cost and game.v_gold == game.sim.gold and game.gold_lbl.text == str(game.sim.gold), "shop reroll + HUD"):
		return
	print("TB_FULL_RUN_SHOP_OK hp=", game.sim.max_hp, " gold=", game.sim.gold)
	if not _press(_button("ไปต่อ", game.reward_ui), "shop continue"):
		return
	if not await _wait_until(func(): return _modal("สู้"), "stage 2 map"):
		return
	# All five nodes exist, but inspecting a future node cannot advance progression.
	var map = game.reward_ui
	if not _need(map.name == "AdventureMap" and map.node_buttons.size() == 5 and map.first == 2, "map structure"):
		return
	var plan_count: int = game.sim._plan.size()
	var rng_state: int = game.sim.rng.state
	var map_rng_state: int = game.sim.map_rng.state
	if not _press(map.get_node_or_null("MapNode3"), "preview future boss"):
		return
	if not _need(map.selected == 3 and map.go.disabled and game.sim.stage == 1, "future preview locked"):
		return
	if not _press(map.get_node_or_null("MapNode1"), "preview completed node"):
		return
	if not _need(map.go.disabled and map.selected == 1, "completed node locked"):
		return
	if not _press(map.get_node_or_null("MapNode5"), "preview fogged future node"):
		return
	if not _need(map.go.disabled and game.sim._plan.size() == plan_count and game.sim.rng.state == rng_state and game.sim.map_rng.state == map_rng_state, "preview never rolls RNG"):
		return
	if not _press(map.get_node_or_null("MapNode2"), "select available node"):
		return
	if not _need(not map.go.disabled and map.selected == 2, "next node available"):
		return
	print("TB_MAP_FLOW_OK nodes=5 locked=completed/future preview=stable")
	if not _press(_button("สู้", game.reward_ui), "stage 2 fight"):
		return
	if not await _wait_until(func(): return not game.busy and game.stage == 2, "stage 2 new turn"):
		return
	print("TB_FULL_RUN_ELITE_ENTRY stage=", game.stage, " sim_stage=", game.sim.stage, " kind=", game.sim.kind, " hp=", game.sim.hp, "/", game.sim.max_hp, " shown_gold=", game.v_gold, " gold=", game.sim.gold)
	if not _need(game.sim.kind == "elite" and game.sim.hp == game.sim.max_hp and game.v_gold == game.sim.gold, "elite start, full heal and gold sync"):
		return
	if not _deal_fixture("red", 12):
		return
	if not await _win_fight():
		return
	print("TB_FULL_RUN_ELITE_WIN hp=", game.sim.hp, " gold=", game.sim.gold)
	if not _press(_button("ไปร้านค้า", game.reward_ui), "elite summary"):
		return
	if not await _wait_until(func(): return _modal("ข้าม"), "elite reward"):
		return
	var first: Button = _at(Vector2(720, 200), game.reward_ui)
	if not _press(first, "first reward card"):
		return
	await process_frame
	if not _press(_button("เลือก", game.reward_ui), "reward choose"):
		return
	if not await _wait_until(func(): return _modal("ไปต่อ"), "post reward shop"):
		return
	if not _need(game.sim.slots.size() == 1 and game.slot_arr[0] != null, "reward transferred to slots"):
		return
	print("TB_FULL_RUN_REWARD_OK artifact=", game.slot_arr[0].id)
	if not _press(_button("ไปต่อ", game.reward_ui), "second shop continue"):
		return
	if not await _wait_until(func(): return _modal("สู้"), "boss map"):
		return
	if not _press(_button("สู้", game.reward_ui), "boss fight"):
		return
	if not await _wait_until(func(): return not game.busy and game.stage == 3, "boss new turn"):
		return
	if not _need(game.sim.boss != null and game.sim.kind == "boss" and game.v_boss == game.sim.boss and game.sim.slots.size() == 1 and game.sim.max_hp == max_hp, "boss progression"):
		return
	print("TB_FULL_RUN_BOSS_ENTRY_OK boss=", game.sim.boss.id)
	# Separate low-HP loss fixture: real strike events, actual restart button.
	await _fresh()
	game.sim.hp = 1.0
	if not _deal_fixture("orange", 4):
		return
	game.sim.flags.assign([1])
	game._sync()
	game._refresh()
	if not await _walk():
		return
	if not _need(game.over and game.sim.hp <= 0.0 and game.v_hp <= 0.0, "loss branch"):
		return
	var old_id := game.get_instance_id()
	if not _press(_button("เริ่มใหม่", game), "restart"):
		return
	if not await _wait_until(func(): return is_instance_valid(current_scene) and current_scene.get_instance_id() != old_id, "restart scene"):
		return
	game = current_scene
	if not _need(game.stage == 1 and not game.over and game.sim.hp == game.sim.max_hp and game.sim.gold == 0, "restart resets run"):
		return
	print("TB_FULL_RUN_LOSS_RESTART_OK")
	# Terminal victory fixture: enter final stage and set remaining enemy HP
	# to one normal Gem hit. Tests end-of-run UI, not a complete 15-stage run.
	game.stage = game.MAX_STAGE
	game.sim.start_fight(game.stage, game.sim.Catalog.get_boss("obsidian"))
	game.hand.clear()
	game.sim.enemy_hp = 4
	if not _deal_fixture("red", 4):
		return
	if not await _walk():
		return
	if not _need(game.over and game.sim.enemy_hp <= 0 and game.msg.text.begins_with("ผ่านครบ") and _button("เริ่มใหม่", game) != null, "terminal victory"):
		return
	print("TB_FULL_RUN_FINAL_VICTORY_FIXTURE_OK")
	# Let the audio mixer release the final win cue before shutting down.
	game.queue_free()
	await process_frame
	await create_timer(0.25, true, false, true).timeout
	Engine.time_scale = 1.0
	print("TB_FULL_RUN_OK stage1 / shop / elite reward / boss entry / loss / restart / terminal fixture")
	quit(0)
