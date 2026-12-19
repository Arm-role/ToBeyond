extends SceneTree
const Voucher = preload("res://scripts/domino/domino_voucher.gd")

func _initialize() -> void:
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
	if not v.eligible("artifact_2"):
		errors.append("artifact tier II not unlocked")
	v.offer_region = 1
	v.offer_id = "artifact_2"
	if not v.purchase("artifact_2", 20).ok or v.modifier("artifact_slots") != 2:
		errors.append("artifact capacity tier II failed")
	v.reset()
	if v.modifier("artifact_slots") != 0:
		errors.append("artifact capacity reset failed")
	if errors.is_empty():
		print("TB_VOUCHER_PASS")
	else:
		print("TB_VOUCHER_FAIL ", errors)
	quit(0 if errors.is_empty() else 1)
