extends SceneTree
const Sim := preload("res://scripts/domino/domino_sim.gd")
const Chaos := preload("res://scripts/domino/domino_chaos.gd")
const Catalog := preload("res://scripts/domino/domino_catalog.gd")
var failures: Array[String] = []
func need(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	var sim := Sim.new()
	sim.start_fight(1)
	sim.enemy_hp = 999
	sim.hp = 999.0
	sim.slots = [Catalog.get_def("trace_stack")]
	sim.flags = [7]
	for i in range(5):
		var before: int = sim.enemy_hp
		need(sim.place(0,"red"),"place red")
		sim.run_walk()
		need(before-sim.enemy_hp==4+mini(i,4),"red damage turn %d"%i)
		need(sim.last_trace_power(0)==mini(i+1,4),"trace cap turn %d"%i)
		print("TB_TRACE_TURN turn=%d expected_damage=%d actual_damage=%d expected_trace=%d actual_trace=%d"%[i+1,4+mini(i,4),before-sim.enemy_hp,mini(i+1,4),sim.last_trace_power(0)])
	sim.place(0,"blue")
	sim.run_walk()
	need(sim.last_trace_power(0)==1,"colour reset")
	sim.place(1,"red")
	sim.run_walk()
	need(sim.last_trace_power(0)==0,"empty tile reset")
	sim.start_fight(2)
	need(sim.last_trace_power(1)==0,"fight reset")
	sim.gold=20
	var card: Dictionary = Chaos.CARDS.filter(func(c): return c.id=="ashes")[0]
	var total: int = Chaos.deck_total(sim)
	need(Chaos.buy(sim,card,["red"]),"mark one gem")
	need(Chaos.deck_total(sim)==total and sim.run_deck.get("red_trace",0)==1 and sim.gold==15,"mark conservation")
	need(not Chaos.buy(sim,card,["red_trace"]),"reject already marked")
	sim.enemy_hp=999
	sim.hp=999.0
	sim.slots=[Catalog.get_def("trace_power")]
	sim.flags=[7]
	sim.place(0,"red_trace")
	sim.run_walk()
	need(sim.last_trace_power(0)==3,"marked + deep trace")
	var game = load("res://scenes/domino.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sim.enemy_hp=999
	game.sim.hp=999.0
	game.sim.flags.assign([7])
	game.sim.place(0,"red_trace")
	game.sim.run_walk()
	game._sync()
	game.hand[0]="red_trace"
	game._refresh()
	need(game.tile_btns[0].text.contains("+2"),"trace number on empty tile")
	need(game.hand_btns[0].get_meta("trace_mark").visible,"marked hand label")
	game._on_hand(0)
	game._on_tile(0)
	need(game.tile_btns[0].get_meta("gem").texture!=null and game.tile_btns[0].text.contains("+2"),"matching trace display")
	game._on_tile(0)
	need(game.hand.has("red_trace"),"marked gem preserved on take")
	if failures.is_empty():
		print("TB_TRACE_PORT_OK cap/reset/colour/deck/mark/board/hand")
		quit(0)
	else:
		printerr("TB_TRACE_PORT_FAIL ",failures)
		quit(1)
