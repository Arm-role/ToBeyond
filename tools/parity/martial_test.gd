extends SceneTree
## Automated tests for Martial Arts System (Phase 1–3):
## Consecutive Pattern, Empty-Tile Skip, Gem Sharing, 1x/Walk Limit, Walk Reset,
## Multiple Simultaneous Triggers, Counter & Multi-hit Effects, Super Gem Base Color,
## Duplicate Upgrade, Level Cap, Full-Slot & Sell, and Pass-Only History.
const Sim := preload("res://scripts/core/domino_sim.gd")
const Martial := preload("res://scripts/core/domino_martial.gd")
const Catalog := preload("res://scripts/core/domino_catalog.gd")


func _martial_events(evs: Array) -> Array:
	var out: Array = []
	for ev in evs:
		if ev.get("k") == "martial_trigger":
			out.append(ev)
	return out


func _init() -> void:
	# 1. Red -> Red triggers Twin Fang (Lv.1 = +4 DMG on top of 4+4 = 12 total)
	var s1 := Sim.new()
	s1.start_fight(3)
	s1.flags = []
	s1.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s1.place(0, "red")
	s1.place(1, "red")
	var hp1 := s1.enemy_hp
	var evs1 := s1.run_walk()
	var m1 := _martial_events(evs1)
	assert(m1.size() == 1 and m1[0].id == "twin_fang" and m1[0].tile == 1, "TC1: twin_fang should trigger at tile 1")
	assert(hp1 - s1.enemy_hp == 12, "TC1: expected 12 dmg (4+4+4), got %d" % (hp1 - s1.enemy_hp))

	# 2. Empty tile between Red and Red is skipped (still consecutive popped gems)
	var s2 := Sim.new()
	s2.start_fight(3)
	s2.flags = []
	s2.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s2.place(0, "red")
	s2.place(3, "red")
	var m2 := _martial_events(s2.run_walk())
	assert(m2.size() == 1 and m2[0].tile == 3, "TC2: empty tiles should not break pattern")

	# 3. Red -> Orange -> Red does NOT trigger Twin Fang
	var s3 := Sim.new()
	s3.start_fight(3)
	s3.flags = []
	s3.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s3.place(0, "red")
	s3.place(1, "orange")
	s3.place(2, "red")
	var m3 := _martial_events(s3.run_walk())
	assert(m3.is_empty(), "TC3: intervening orange gem must break Red->Red pattern")

	# 4. Gem Sharing + Multi-hit: Red -> Red -> Red triggers Twin Fang at tile 1 AND Triple Slash at tile 2
	var s4 := Sim.new()
	s4.start_fight(9)
	s4.flags = []
	var triple_card := {
		"id": "triple_slash", "name": "ฟันสามทบ", "icon": "🗡️",
		"pattern": ["red", "red", "red"], "effect": "multi_hit", "hits": 3, "levels": [2, 4, 6, 8, 10], "price": 5,
	}
	s4.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s4.martial_slots[1] = {"id": "triple_slash", "level": 1, "custom_card": triple_card}
	s4.place(0, "red")
	s4.place(1, "red")
	s4.place(2, "red")
	var hp4 := s4.enemy_hp
	var evs4 := s4.run_walk()
	var m4 := _martial_events(evs4)
	assert(m4.size() == 2, "TC4: expected 2 martial triggers, got %d" % m4.size())
	assert(m4[0].id == "twin_fang" and m4[0].tile == 1, "TC4: twin_fang should trigger at tile 1")
	assert(m4[1].id == "triple_slash" and m4[1].tile == 2, "TC4: triple_slash should trigger at tile 2")
	# 3 red pops (12) + twin_fang (4) + triple_slash (3x2 = 6) = 22 dmg
	assert(hp4 - s4.enemy_hp == 22, "TC4: expected 22 dmg, got %d" % (hp4 - s4.enemy_hp))

	# 5. Trigger limit 1x/card/walk + Walk Reset on next walk
	var s5 := Sim.new()
	s5.start_fight(9)
	s5.flags = []
	s5.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s5.place(0, "red")
	s5.place(1, "red")
	s5.place(2, "red")
	s5.place(3, "red")
	var m5a := _martial_events(s5.run_walk())
	assert(m5a.size() == 1, "TC5: twin_fang must trigger at most once per walk, got %d" % m5a.size())
	s5.place(0, "red")
	s5.place(1, "red")
	var m5b := _martial_events(s5.run_walk())
	assert(m5b.size() == 1, "TC6: twin_fang must reset and trigger again on new walk")

	# 6. Multiple Pattern Trigger on the SAME final Gem (slot order 0 -> 1)
	var s6 := Sim.new()
	s6.start_fight(9)
	s6.flags = []
	var card_a := {"id": "ma_a", "name": "A", "icon": "A", "pattern": ["red", "blue", "blue"], "effect": "damage", "levels": [5], "price": 4}
	s6.martial_slots[0] = {"id": "ma_a", "level": 1, "custom_card": card_a}
	s6.martial_slots[1] = {"id": "iron_wall", "level": 1}   # ["blue", "blue"]
	s6.place(0, "red")
	s6.place(1, "blue")
	s6.place(2, "blue")
	var hp6 := s6.enemy_hp
	var m6 := _martial_events(s6.run_walk())
	assert(m6.size() == 2 and m6[0].id == "ma_a" and m6[1].id == "iron_wall", "TC7: both patterns ending at tile 2 must trigger in slot order")
	assert(m6[0].tile == 2 and m6[1].tile == 2, "TC7: both must trigger on tile 2")
	assert(hp6 - s6.enemy_hp == 9 and s6.block() == 10, "TC7: expected 5 dmg and 10 block (3+3+4), got dmg=%d block=%d" % [hp6 - s6.enemy_hp, s6.block()])

	# 7. Counter Strike (Blue -> Red): +3 block AND +3 dmg at Lv.1
	var s7 := Sim.new()
	s7.start_fight(3)
	s7.flags = []
	s7.martial_slots[0] = {"id": "counter_strike", "level": 1}
	s7.place(0, "blue")
	s7.place(1, "red")
	var hp7 := s7.enemy_hp
	var m7 := _martial_events(s7.run_walk())
	assert(m7.size() == 1 and m7[0].id == "counter_strike", "TC8: counter_strike should trigger on Blue->Red")
	assert(s7.block() == 6 and hp7 - s7.enemy_hp == 7, "TC8: expected 6 block (3+3) and 7 dmg (4+3), got block=%d dmg=%d" % [s7.block(), hp7 - s7.enemy_hp])

	# 8. Super Gem (Chaos multi-trait) matches by base color
	var s8 := Sim.new()
	s8.start_fight(3)
	s8.flags = []
	s8.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s8.place(0, "redburn2_trace")
	s8.place(1, "redchain2")
	var m8 := _martial_events(s8.run_walk())
	assert(m8.size() == 1 and m8[0].id == "twin_fang", "TC9: stacked Chaos gems must match by base color")

	# 9. Duplicate Upgrade, Power Scaling, Level Cap, Full Slots & Sell
	var s9 := Sim.new()
	s9.gold = 100
	assert(Martial.buy(s9, "twin_fang"), "TC10: buy twin_fang Lv.1")
	assert(s9.martial_slots[0].id == "twin_fang" and s9.martial_slots[0].level == 1)
	assert(Martial.buy(s9, "twin_fang"), "TC10: duplicate buy -> Lv.2")
	assert(s9.martial_slots[0].level == 2 and s9.martial_slots[1] == null, "TC10: duplicate must upgrade existing slot, not take new slot")
	for _i in 3:
		assert(Martial.buy(s9, "twin_fang"), "TC10: upgrade to Lv.5")
	assert(s9.martial_slots[0].level == Martial.MAX_LEVEL)
	var g_cap := s9.gold
	assert(not Martial.buy(s9, "twin_fang"), "TC10: cannot upgrade past MAX_LEVEL")
	assert(s9.gold == g_cap, "TC10: gold unchanged when refused at MAX_LEVEL")
	# Verify Lv.5 scaling (+18 DMG) with same pattern (Red -> Red)
	s9.start_fight(9)
	s9.flags = []
	s9.place(0, "red")
	s9.place(1, "red")
	var hp9 := s9.enemy_hp
	s9.run_walk()
	assert(hp9 - s9.enemy_hp == 26, "TC10: Lv.5 twin_fang expected 26 dmg (4+4+18), got %d" % (hp9 - s9.enemy_hp))
	# Fill remaining 2 slots and test sell
	assert(Martial.buy(s9, "iron_wall") and Martial.buy(s9, "counter_strike"))
	assert(Martial.equipped_count(s9) == 3)
	var gained := Martial.sell(s9, 1)
	assert(gained > 0 and s9.martial_slots[1] == null and Martial.equipped_count(s9) == 2, "TC11: sell frees slot and pays gold")

	# 10. Echo/repop on single red tile does NOT falsely trigger Red -> Red
	var s10 := Sim.new()
	s10.start_fight(3)
	s10.flags = []
	s10.slots = [Catalog.get_def("echo")]
	s10.martial_slots[0] = {"id": "twin_fang", "level": 1}
	s10.place(0, "red")
	var m10 := _martial_events(s10.run_walk())
	assert(m10.is_empty(), "TC12: echo repop on 1 red tile must not falsely trigger Red->Red")

	print("MARTIAL_ARTS_OK tests=12")
	quit(0)
