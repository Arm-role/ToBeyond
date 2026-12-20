extends SceneTree
const Voucher = preload("res://scripts/core/domino_voucher.gd")
const Catalog = preload("res://scripts/core/domino_catalog.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var v = Voucher.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var errors: Array[String] = []
	if v.eligible("hand_2"):
		errors.append("tier II available before tier I")
	var first: String = v.offer(0, rng)
	if first == "" or v.offer(0, rng) != first:
		errors.append("offer not stable")
	if v.purchase(first, 9).ok:
		errors.append("insufficient gold accepted")
	var result: Dictionary = v.purchase(first, 10)
	if not result.ok or result.gold != 0:
		errors.append("purchase failed")
	if v.purchase(first, 100).ok or v.offer(0, rng) != "":
		errors.append("duplicate purchase or offer refill")
	v.owned.assign(["hand_1", "hand_2", "economy_1", "economy_2"])
	if v.modifier("hand_size") != 2 or v.effective_price(10) != 7:
		errors.append("modifier calculation")
	v.reset()
	if not v.owned.is_empty() or v.modifier("hand_size") != 0 or v.offer_region != -1:
		errors.append("reset failed")
	if v.eligible("artifact_2"):
		errors.append("artifact tier II unlocked early")
	v.offer_region = 0
	v.offer_id = "artifact_1"
	if not v.purchase("artifact_1", 30).ok or v.modifier("artifact_slots") != 1:
		errors.append("artifact capacity tier I failed")
	if v.empty_label() != "ซื้อแล้ว":
		errors.append("empty_label after purchase != ซื้อแล้ว")
	if not v.eligible("artifact_2"):
		errors.append("artifact tier II not unlocked")
	v.offer_region = 1
	v.offer_id = "artifact_2"
	if not v.purchase("artifact_2", 20).ok or v.modifier("artifact_slots") != 2:
		errors.append("artifact capacity tier II failed")
	if not Voucher.effect_text("economy_2", ["economy_1"]).contains("30%"):
		errors.append("tier II discount description missing total 30%")
	for entry in Voucher.DEFINITIONS:
		var path: String = Voucher.icon_path(String(entry.id))
		if load(path) == null:
			errors.append("missing voucher icon: " + path)
	v.reset()
	if v.modifier("artifact_slots") != 0:
		errors.append("artifact capacity reset failed")
	# Verify live 7-slot shop rendering & tray capacity in Domino scene.
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sim.gold = 30
	game.sim.vouchers.offer_region = 0
	game.sim.vouchers.offer_id = "artifact_1"
	if not game.sim.buy_voucher("artifact_1"):
		errors.append("live voucher buy artifact_1")
	game.sim.vouchers.offer_id = "artifact_2"
	if not game.sim.buy_voucher("artifact_2") or game.SLOTS != 7:
		errors.append("live SLOTS != 7")
	game.slot_arr[5] = Catalog.get_def("echo")
	game.slot_arr[6] = Catalog.get_def("mirror")
	game._apply_slots()
	game._refresh_slots()
	if not game.slot_btns[6].visible:
		errors.append("7th tray slot not visible")
	game._shop()
	await process_frame
	if game.reward_ui.get_node_or_null("Owned5") == null or game.reward_ui.get_node_or_null("Owned6") == null:
		errors.append("shop 6th/7th owned slot missing")
	var v_btn = game.reward_ui.get_node_or_null("ShopVouchers")
	if v_btn == null:
		errors.append("ShopVouchers button missing")
	else:
		v_btn.pressed.emit()
		await process_frame
		if game.reward_ui.get_node_or_null("ShopVoucherList") == null:
			errors.append("ShopVoucherList modal did not open")
	game.reward_ui.get_node("ShopNext").pressed.emit()
	await process_frame
	if errors.is_empty():
		print("TB_VOUCHER_PASS")
	else:
		print("TB_VOUCHER_FAIL ", errors)
	quit(0 if errors.is_empty() else 1)
