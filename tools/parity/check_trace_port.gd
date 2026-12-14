extends SceneTree
const Sim := preload("res://scripts/domino/domino_sim.gd")
const Chaos := preload("res://scripts/domino/domino_chaos.gd")
const Catalog := preload("res://scripts/domino/domino_catalog.gd")
var failures: Array[String] = []
func need(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
func _verify_gold() -> void:
	var golden := Catalog.get_def("golden_trace")
	need(golden != null, "gold artifact exists")
	if golden == null:
		return
	need(golden.rarity == "rare" and golden.price == 8 and golden.gold_trace_cap == 4, "gold artifact definition")
	for ids in [[], ["trace_stack"], ["golden_trace"], ["golden_trace", "trace_stack"]]:
		var s := Sim.new()
		s.start_fight(1)
		s.hp = 999.0
		s.enemy_hp = 999
		for id in ids:
			s.slots.append(Catalog.get_def(id))
		s.flags.assign([7])
		var enabled: bool = "golden_trace" in ids
		for i in 6:
			var before: int = s.gold
			need(s.place(0, "orange"), "gold placement")
			s.run_walk()
			var want_gain := 1 + mini(i, 4) if enabled else 1
			var want_trace := mini(i + 1, 4) if enabled else 0
			need(s.gold - before == want_gain, "gold payout %s turn %d" % [str(ids), i + 1])
			need(s.last_trace_power(0) == want_trace, "gold trace %s turn %d" % [str(ids), i + 1])
			print("TB_GOLD_TRACE ids=%s turn=%d gain=%d/%d trace=%d/%d" % [str(ids), i+1, s.gold-before, want_gain, s.last_trace_power(0), want_trace])
		s.place(0, "blue")
		s.run_walk()
		need(s.last_trace_power(0) == 1, "gold to blue reset")
		var before_gold: int = s.gold
		s.place(0, "orange_trace")
		s.run_walk()
		need(s.gold - before_gold == 1 and s.last_trace_power(0) == (2 if enabled else 0), "marked gold gated/reset")
		s.place(1, "blue")
		s.run_walk()
		need(s.last_trace_power(0) == 0, "gold empty tile reset")
		s.start_fight(2)
		need(s.last_trace_power(0) == 0 and s.last_trace_power(1) == 0, "gold fight reset")
	var m := Sim.new()
	m.start_fight(1)
	m.hp = 999.0
	m.enemy_hp = 999
	m.flags.assign([7])
	m.slots = [golden, Catalog.get_def("mirror")]
	m.place(0, "orange")
	m.run_walk()
	need(m.gold == 2 and m.last_trace_power(0) == 1, "mirror gold repop not stack")
	m.slots.clear()
	var before_sale: int = m.gold
	m.place(0, "orange")
	m.run_walk()
	need(m.gold - before_sale == 1 and m.last_trace_power(0) == 0, "gold artifact removed")
func _initialize() -> void:
	call_deferred("_verify")
func _verify() -> void:
	_verify_gold()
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
	game.sim.start_fight(1)
	game.sim.hp = 999.0
	game.sim.enemy_hp = 999
	game.sim.flags.assign([7])
	game.sim.place(0, "orange")
	game.sim.run_walk()
	game._sync()
	game._refresh()
	need(not game.tile_prev[0].visible and not game.tile_btns[0].get_meta("trace_label").visible and game.tile_btns[0].text == "", "gold default no trace UI")
	game.slot_arr[0] = Catalog.get_def("golden_trace")
	game._apply_slots()
	game.sim.place(0, "orange")
	game.sim.run_walk()
	game._sync()
	game._refresh()
	need(game.tile_prev[0].visible and game.tile_btns[0].get_meta("trace_label").text == "+1", "gold artifact trace UI")
	need(game._artifact_icon("golden_trace") != null and game.slot_cards[0].icon_pic.visible, "gold artifact SVG and slot")
	if failures.is_empty():
		print("TB_TRACE_PORT_OK cap/reset/colour/deck/mark/board/hand")
		quit(0)
	else:
		printerr("TB_TRACE_PORT_FAIL ",failures)
		quit(1)
