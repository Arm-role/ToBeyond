extends SceneTree
## Reproducible combat policy. No deck reordering, forced wins or free purchases.
const Sim = preload("res://scripts/domino/domino_sim.gd")
const Shop = preload("res://scripts/domino/domino_shop.gd")
const Reward = preload("res://scripts/domino/domino_reward.gd")
const Chaos = preload("res://scripts/domino/domino_chaos.gd")

func shop(sim, mode: String) -> void:
	if sim.kind == "elite":
		var offers := Reward.offer(sim)
		if mode == "build" and sim.slots.size() < 5 and not offers.is_empty():
			sim.slots.append(offers[0])
	var stock := Shop.stock(sim)
	var cards := Chaos.stock(sim)
	if mode == "base": return
	Shop.buy_hand(sim)
	if mode == "build" and sim.slots.size() < 4:
		for item in stock:
			if Shop.price(item) <= sim.gold:
				sim.gold -= Shop.price(item)
				sim.slots.append(item)
				break
	Shop.buy_hp(sim)
	if mode == "build":
		for card in cards:
			if card.id == "to_red":
				Chaos.buy(sim, card, ["orange","orange"])
			elif card.id in ["lv2","mark_crit"]:
				Chaos.buy(sim, card, ["red"])

func fight(sim) -> int:
	var hand := []
	for turn in range(1,101):
		hand = sim.deal_hand(hand)
		while sim.discards_left > 0:
			var i := hand.find("orange")
			if i < 0 and hand.count("blue") > 1: i = hand.find("blue")
			if i < 0: break
			hand[i] = sim.discard_card(hand[i])
		hand.sort()
		var t := 0
		for i in hand.size():
			while t < Sim.N and sim.board.has(t): t += 1
			if t < Sim.N and hand[i] != "" and sim.place(t, hand[i]):
				hand[i] = ""
		sim.run_walk()
		if sim.hp <= 0: return -turn
		if sim.enemy_hp <= 0: return turn
	return 0

func _initialize() -> void:
	var count := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 100
	var offset := int(OS.get_environment("OFFSET"))
	if count < 1 or Sim.STAGE_HP.size() != Sim.MAX_STAGE or Sim.STAGE_STRIKE.size() != Sim.MAX_STAGE:
		quit(1)
		return
	var failed := false
	for mode in ["base","upgrades","build"]:
		var wins := []
		var turns := []
		var bosses := {}
		wins.resize(15)
		wins.fill(0)
		turns.resize(15)
		turns.fill(0)
		for n in range(offset+1,offset+count+1):
			var sim := Sim.new()
			sim.rng.seed = n
			sim.map_rng.seed = n + 100000
			for s in range(1,16):
				for j in range(s,mini(s+3,ceili(s/5.0)*5+1)): sim.plan(j)
				sim.start_fight(s)
				var preview := sim.enemy_stats(s, sim.kind, sim.boss)
				if preview.hp != sim.enemy_max or not is_equal_approx(preview.dmg, sim.strike_dmg):
					printerr("Stats mismatch ",s)
					failed = true
				var result := fight(sim)
				if result == 0:
					printerr("STALL ",mode,n,s)
					failed = true
				if sim.boss != null:
					var key = str(s)+"-"+sim.boss.id
					if not bosses.has(key): bosses[key] = [0,0]
					bosses[key][1] += 1
					if result > 0: bosses[key][0] += 1
				if result <= 0: break
				wins[s-1] += 1
				turns[s-1] += result
				sim.claim_win()
				if s < 15: shop(sim,mode)
		print(mode," runs=",count," offset=",offset," cleared=",wins," winning_walks=",turns)
		print("boss wins/entries ",bosses)
		# Broad regression bands for this policy only, not player win-rate targets.
		if mode == "build" and count >= 100:
			if wins[4] < count * 0.70 or wins[9] < count * 0.45 or wins[14] < count * 0.20 or wins[14] > count * 0.70:
				printerr("Outside build calibration bands")
				failed = true
	print("TB_BALANCE_FAIL" if failed else "TB_BALANCE_OK")
	quit(1 if failed else 0)
