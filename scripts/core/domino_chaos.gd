extends RefCounted
## Chaos cards: tarot-like consumables sold in the shop and used at once on the run deck
## (sim.run_deck, Gem counts per colour). No class_name:
## const Chaos = preload("res://scripts/core/domino_chaos.gd").

const MIN_DECK := 15   # destroying cannot leave fewer Gems than this
const STOCK := 3
const TRACE_SUFFIX := "_trace"
const COLORS := ["red", "red2", "redcrit", "redcrit2", "redburn", "redburn2", "orange", "blue", "blue2", "bluechain", "bluechain2",
	"red_trace", "red2_trace", "redcrit_trace", "redcrit2_trace", "redburn_trace", "redburn2_trace", "orange_trace", "blue_trace", "blue2_trace", "bluechain_trace", "bluechain2_trace"]
const UP := {"red": "red2", "redcrit": "redcrit2", "redburn": "redburn2", "blue": "blue2", "bluechain": "bluechain2"}   # Lv2 upgrade: Gem kind -> its Lv2 kind (status like crit/burn/chain comes along)
const CARDS := [
	{"id": "to_red", "kind": "convert", "to": "red", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นแดง",
		"text": "เลือก Gem ในสำรับ 2 ใบ เปลี่ยนเป็น ⚔ แดง"},
	{"id": "to_blue", "kind": "convert", "to": "blue", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นน้ำเงิน",
		"text": "เลือก Gem ในสำรับ 2 ใบ เปลี่ยนเป็น 🛡 น้ำเงิน"},
	{"id": "to_orange", "kind": "convert", "to": "orange", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นส้ม",
		"text": "เลือก Gem ในสำรับ 2 ใบ เปลี่ยนเป็น 🪙 ส้ม"},
	{"id": "mark_crit", "kind": "convert", "to": "redcrit", "only": "red", "picks": 1, "price": 4, "icon": "⚡", "name": "Chaos ลับคม",
		"text": "เลือก Gem แดง 1 ใบในสำรับ ให้มีโอกาสคริ 1 ใน 3 (ดาเมจ ×2) ถาวร"},
	{"id": "mark_burn", "kind": "convert", "to": "redburn", "only": "red", "picks": 1, "price": 4, "icon": "🔥", "name": "Chaos เผาไหม้",
		"text": "เลือก Gem แดง 1 ใบในสำรับ ให้ติดไฟเผาศัตรู (+2 เผาไหม้, Lv2 +3) ดาเมจทำงานตอนจบการเดิน"},
	{"id": "mark_chain", "kind": "convert", "to": "bluechain", "only": "blue", "picks": 1, "price": 4, "icon": "⛓", "name": "Chaos โซ่สะท้อน",
		"text": "เลือก Gem น้ำเงิน 1 ใบในสำรับ เมื่อป๊อปจากการเดินผ่านจะกระตุ้นช่องถัดไปให้ป๊อปซ้ำ"},
	{"id": "lv2", "kind": "upgrade", "picks": 1, "price": 5, "icon": "⬆️", "name": "Chaos อัปเกรด Lv2",
		"text": "เลือก Gem โจมตีหรือโล่ 1 ใบในสำรับ อัปเกรดเป็น Lv2 (⚔ 4→8 · 🛡 3→6) สถานะจาก Chaos อื่น เช่น คริ ติดไปด้วย"},
	{"id": "ashes", "kind": "trace", "picks": 1, "price": 5, "icon": "🌫", "name": "Chaos ขี้เถ้า",
		"text": "เลือก Gem ในสำรับ 1 ใบ\nGem ใบนั้นทิ้งรอย +2 ทุกครั้งที่วาง"},
	{"id": "destroy", "kind": "destroy", "picks": 2, "price": 3, "icon": "💥", "name": "Chaos ทำลาย Gem",
		"text": "เลือก Gem ในสำรับ 2 ใบ ทิ้งออกจากสำรับถาวร (เหลือขั้นต่ำ %d ใบ)" % MIN_DECK},
	{"id": "clone", "kind": "clone", "picks": 1, "price": 4, "icon": "🧬", "name": "Chaos ทำสำเนา Gem",
		"text": "เลือก Gem ในสำรับ 1 ใบ เพิ่มสำเนาอีก 1 ใบ"},
]


## Up to `count` different Chaos cards for one shop visit (uses map_rng, never the fight rng).
static func stock(sim, count: int = STOCK) -> Array:
	var pool: Array = CARDS.duplicate()
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		out.append(pool.pop_at(sim.map_rng.randi_range(0, pool.size() - 1)))
	return out


static func deck_total(sim) -> int:
	var n := 0
	for c in sim.run_deck:
		n += int(sim.run_deck[c])
	return n


## Colour a convert card makes of Gem `c`: the level stays (red2 -> blue2), a coin Gem has no level, crit is lost with the red kind.
static func convert_dest(card: Dictionary, c: String) -> String:
	var base := c.trim_suffix(TRACE_SUFFIX)
	var level := "2" if base.ends_with("2") and card.to != "orange" else ""
	var trace := TRACE_SUFFIX if c != base else ""
	return String(card.to) + level + trace


## Per-Gem rule of a card (the shop picker greys buttons with it, valid() checks it): a pick that changes nothing is refused.
static func can_pick(card: Dictionary, c: String) -> bool:
	if not (c in COLORS):
		return false
	if card.kind == "convert":
		if card.has("only") and c.trim_suffix(TRACE_SUFFIX).trim_suffix("2") != card.only:
			return false
		return convert_dest(card, c) != c
	if card.kind == "upgrade":
		return UP.has(c.trim_suffix(TRACE_SUFFIX))
	if card.kind == "trace":
		return not c.ends_with(TRACE_SUFFIX)
	return true


## `picks` = Gem colours chosen from the deck (one entry per Gem). True when the card can be used with them.
static func valid(sim, card: Dictionary, picks: Array) -> bool:
	if picks.is_empty() or picks.size() > int(card.picks):
		return false
	var used := {}
	for c in picks:
		if not (c in COLORS):
			return false
		used[c] = int(used.get(c, 0)) + 1
		if used[c] > int(sim.run_deck.get(c, 0)):
			return false
		if not can_pick(card, c):
			return false
	if card.kind == "destroy" and deck_total(sim) - picks.size() < MIN_DECK:
		return false
	return true


## Pays and applies the card. False (nothing changes) when it is not affordable or the picks are not valid.
static func buy(sim, card: Dictionary, picks: Array) -> bool:
	if sim.gold < int(card.price) or not valid(sim, card, picks):
		return false
	sim.gold -= int(card.price)
	for c in picks:
		match String(card.kind):
			"convert":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
				var dest := convert_dest(card, c)
				sim.run_deck[dest] = int(sim.run_deck.get(dest, 0)) + 1
			"upgrade":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
				var base: String = c.trim_suffix(TRACE_SUFFIX)
				var dest: String = UP[base] + (TRACE_SUFFIX if c != base else "")
				sim.run_deck[dest] = int(sim.run_deck.get(dest, 0)) + 1
			"trace":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
				var dest: String = c + TRACE_SUFFIX
				sim.run_deck[dest] = int(sim.run_deck.get(dest, 0)) + 1
			"destroy":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
			"clone":
				sim.run_deck[c] = int(sim.run_deck[c]) + 1
	return true
