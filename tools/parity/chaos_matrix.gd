extends SceneTree
## Pass/fail matrix: every Chaos card x every possible multi-trait Gem (10 x 96 = 960).
## Invariants: each card changes only what it names (convert keeps lv/traits/trace, trait stacks cleanly,
## upgrade works on red/blue/orange, trace works on all colors), and _is_color reads every Gem as its base color.
const Sim := preload("res://scripts/core/domino_sim.gd")
const Chaos := preload("res://scripts/core/domino_chaos.gd")

var fails := 0


func _fail(msg: String) -> void:
	fails += 1
	print("FAIL ", msg)


func _initialize() -> void:
	var all := Chaos.all_colors()
	for card in Chaos.CARDS:
		for c in all:
			var sim = Sim.new()
			sim.run_deck = {"red": 20, "blue": 15, "orange": 10}
			sim.run_deck[c] = int(sim.run_deck.get(c, 0)) + 5
			var before_total := Chaos.deck_total(sim)
			sim.gold = 99
			var tag := "%s on %s" % [card.id, c]
			var ok: bool = Chaos.valid(sim, card, [c])
			if ok != Chaos.can_pick(card, c) and not (not ok and card.kind == "destroy"):
				_fail("%s: valid() %s but can_pick() %s" % [tag, ok, Chaos.can_pick(card, c)])
			var before: Dictionary = sim.run_deck.duplicate()
			var bought: bool = Chaos.buy(sim, card, [c])
			if bought != ok:
				_fail("%s: buy() %s but valid() %s" % [tag, bought, ok])
			if not bought:
				if sim.run_deck != before or sim.gold != 99:
					_fail("%s: refused but state changed" % tag)
				continue
			var d := {}
			for k in sim.run_deck:
				if int(sim.run_deck[k]) < 0:
					_fail("%s: negative count %s" % [tag, k])
				if not Chaos.is_valid_gem(String(k)):
					_fail("%s: unknown colour %s" % [tag, k])
				var dv := int(sim.run_deck[k]) - int(before.get(k, 0))
				if dv != 0:
					d[k] = dv
			var total := Chaos.deck_total(sim) - before_total
			var want_total: int = {"convert": 0, "trait": 0, "upgrade": 0, "trace": 0, "destroy": -1, "clone": 1}[card.kind]
			if total != want_total:
				_fail("%s: deck size %+d, want %+d" % [tag, total, want_total])
			if sim.gold != 99 - int(card.price):
				_fail("%s: price not paid" % tag)
			if card.kind in ["convert", "trait", "upgrade", "trace"]:
				var dest := ""
				for k in d:
					if d[k] > 0:
						dest = k
				if dest == "" or dest == c:
					_fail("%s: changed nothing (%s)" % [tag, str(d)])
				var pa := Chaos.parse_gem(c)
				var pb := Chaos.parse_gem(dest)
				if card.kind == "convert":
					if pb.base != card.to or pb.lv != pa.lv or pb.crit != pa.crit or pb.burn != pa.burn or pb.chain != pa.chain or pb.trace != pa.trace:
						_fail("%s: convert lost traits %s -> %s" % [tag, c, dest])
				elif card.kind == "trait":
					if pb.base != pa.base or pb.lv != pa.lv or pb.trace != pa.trace or not bool(pb[card.trait]):
						_fail("%s: trait failed %s -> %s" % [tag, c, dest])
				elif card.kind == "upgrade":
					if pb.lv != 2 or pb.base != pa.base or pb.crit != pa.crit or pb.burn != pa.burn or pb.chain != pa.chain or pb.trace != pa.trace:
						_fail("%s: upgrade failed %s -> %s" % [tag, c, dest])
				elif card.kind == "trace":
					if pa.trace or not pb.trace or pb.base != pa.base or pb.lv != pa.lv:
						_fail("%s: trace failed %s -> %s" % [tag, c, dest])
	var sim2 = Sim.new()
	for c in all:
		var b := Chaos.base_color(c)
		for want in Chaos.BASE_COLORS:
			if sim2._is_color(c, want) != (b == want):
				_fail("_is_color(%s, %s) wrong" % [c, want])
	print("CHAOS_MATRIX_OK combos=%d" % (Chaos.CARDS.size() * all.size()) if fails == 0 else "CHAOS_MATRIX_FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
