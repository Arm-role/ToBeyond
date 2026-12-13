extends SceneTree
const Shop := preload("res://scripts/domino/domino_shop.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sim.gold=30
	game._shop()
	await process_frame
	var screen = game.reward_ui
	var merchant = screen.merchant
	if merchant.textures.size()!=19 or merchant.textures.values().has(null):
		printerr("merchant textures")
		quit(1)
		return
	if merchant.pose("right-leg",2.03,0.5)!=Transform2D.IDENTITY or merchant.pose("right-arm",2.03).is_equal_approx(Transform2D.IDENTITY):
		printerr("merchant animation")
		quit(1)
		return
	var artifact: Button = screen.get_node("Artifact0")
	artifact.pressed.emit()
	var before: int = game.sim.gold
	var confirm: Button = screen.tip.get_node("ShopConfirm")
	confirm.pressed.emit()
	await process_frame
	var owned = game.slot_arr[0]
	if owned==null or game.sim.gold!=before-Shop.price(owned) or not is_instance_valid(screen.fx):
		printerr("purchase")
		quit(1)
		return
	var owned_button: Button = screen.get_node("Owned0")
	owned_button.pressed.emit()
	screen.tip.get_node("ShopConfirm").pressed.emit()
	await process_frame
	if game.slot_arr[0]!=null or game.sim.gold!=before-Shop.price(owned)+Shop.sell_value(owned):
		printerr("sell")
		quit(1)
		return
	var g: int = game.sim.gold
	screen.get_node("Reroll").pressed.emit()
	await process_frame
	if game.sim.gold!=g-Shop.reroll_cost(0):
		printerr("reroll")
		quit(1)
		return
	screen.get_node("ShopDeck").pressed.emit()
	if not is_instance_valid(screen.tip):
		printerr("deck")
		quit(1)
		return
	screen._dismiss()
	screen.get_node("ShopNext").pressed.emit()
	await process_frame
	print("TB_SHOP_SCREEN_OK buy/sell/reroll/deck/next/merchant")
	quit(0)
