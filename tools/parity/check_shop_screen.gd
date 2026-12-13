extends SceneTree
const Shop := preload("res://scripts/domino/domino_shop.gd")
const Arena := preload("res://scripts/visual/arena_layout.gd")
const FlatCharacter := preload("res://scripts/visual/flat_character.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sim.gold=30
	game.sim.hp=game.sim.max_hp*0.5
	game._shop()
	await process_frame
	var screen = game.reward_ui
	var merchant = screen.merchant
	var hero: FlatCharacter = screen.get_node("ShopHero")
	var hp = screen.get_node("ShopHeroHP")
	# Compare cyclic time, including when one clock crosses the loop seam.
	var phase_error: float = absf(wrapf(hero.idle_time-float(game.hero.idle_time),-FlatCharacter.IDLE_PERIOD*0.5,FlatCharacter.IDLE_PERIOD*0.5))
	if not hero.idle_enabled or phase_error>0.15:
		printerr("shop hero idle not synced")
		quit(1)
		return
	if hero.get_rect()!=game.hero.get_rect() or hero.get_rect()!=Rect2(195,244,437,302) or game.enemy.get_rect()!=Rect2(1275,240,454,307):
		printerr("arena hero/combat rect mismatch")
		quit(1)
		return
	if hp.get_rect()!=game.hp_bar.get_rect() or not is_equal_approx(hp.ratio(),0.5):
		printerr("shop HP alignment/ratio")
		quit(1)
		return
	var opponent := Arena.project(game.enemy.get_rect(),Arena.ENEMY_NATIVE,Arena.ENEMY_FOOT)
	var foot := Arena.project(merchant.get_rect(),Arena.MERCHANT_NATIVE,Arena.MERCHANT_FOOT)
	var error := opponent.distance_to(foot)
	var shelf_y: float = screen.get_node("ShopShelf").position.y
	print("TB_ARENA_RUNTIME opponent=",opponent," merchant=",foot," error=",error," merchant_rect=",merchant.get_rect()," shelf_y=",shelf_y)
	# User-approved gate is <= 1 canvas pixel, including Godot's Control pixel snapping.
	if error>1.0:
		printerr("merchant foot anchor exceeds 1px: ",error)
		quit(1)
		return
	# Control geometry is floating point. Check each component against the
	# shared size rather than requiring bitwise Vector2 equality.
	var actual_size: Vector2 = merchant.size
	var size_error: Vector2 = (actual_size-Arena.MERCHANT_SIZE).abs()
	print("TB_ARENA_SIZE actual=(%.9f, %.9f) error=(%.9f, %.9f)" % [actual_size.x, actual_size.y, size_error.x, size_error.y])
	if not actual_size.is_finite() or size_error.x>0.001 or size_error.y>0.001:
		printerr("merchant size mismatch: ",actual_size," delta=",size_error)
		quit(1)
		return
	if shelf_y<foot.y+10.0:
		printerr("shelf clearance: ",shelf_y-foot.y)
		quit(1)
		return
	for i in range(49):
		for j in [0.0,0.525,1.05]:
			for id in ["right-leg","left-leg"]:
				if merchant.pose(id,i*0.1,j)!=Transform2D.IDENTITY:
					printerr("foot drift")
					quit(1)
					return
	print("TB_ARENA_ALIGNMENT_OK hero=",Arena.hero_anchor()," opponent=",opponent," merchant=",foot)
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
	if not screen.tokens.any(func(t): return t.get("follow_b",false)):
		printerr("trade anchor not bound")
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
