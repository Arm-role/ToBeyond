extends RefCounted
## Chaos cards: tarot-like consumables sold in the shop and used at once on the run deck
## (sim.run_deck, Gem counts per colour). Supports universal multi-trait stacking on any Gem
## (<base>[crit][burn][chain][2][_trace]). No class_name:
## const Chaos = preload("res://scripts/core/domino_chaos.gd").

const MIN_DECK := 15   # destroying cannot leave fewer Gems than this
const STOCK := 3
const TRACE_SUFFIX := "_trace"
const BASE_COLORS := ["red", "blue", "orange"]
const COLORS := ["red", "red2", "redcrit", "redcrit2", "redburn", "redburn2", "orange", "orange2", "blue", "blue2", "bluechain", "bluechain2",
	"red_trace", "red2_trace", "redcrit_trace", "redcrit2_trace", "redburn_trace", "redburn2_trace", "orange_trace", "orange2_trace", "blue_trace", "blue2_trace", "bluechain_trace", "bluechain2_trace"]
const CARDS := [
	{"id": "to_red", "kind": "convert", "to": "red", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นแดง",
		"text": "เลือก Gem ใดก็ได้ 2 ใบในสำรับ เปลี่ยนเป็น ⚔ แดง (คง Lv2 และสถานะทั้งหมด)"},
	{"id": "to_blue", "kind": "convert", "to": "blue", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นน้ำเงิน",
		"text": "เลือก Gem ใดก็ได้ 2 ใบในสำรับ เปลี่ยนเป็น 🛡 น้ำเงิน (คง Lv2 และสถานะทั้งหมด)"},
	{"id": "to_orange", "kind": "convert", "to": "orange", "picks": 2, "price": 3, "icon": "🌀", "name": "Chaos เปลี่ยนเป็นส้ม",
		"text": "เลือก Gem ใดก็ได้ 2 ใบในสำรับ เปลี่ยนเป็น 🪙 ส้ม (คง Lv2 และสถานะทั้งหมด)"},
	{"id": "mark_crit", "kind": "trait", "trait": "crit", "picks": 1, "price": 4, "icon": "⚡", "name": "Chaos ลับคม",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ ให้มีโอกาสคริ 1 ใน 3 (ดาเมจ/โล่/เหรียญ ×2) ถาวร"},
	{"id": "mark_burn", "kind": "trait", "trait": "burn", "picks": 1, "price": 4, "icon": "🔥", "name": "Chaos เผาไหม้",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ เมื่อป๊อปจะสะสมไฟเผาไหม้บนศัตรู (+2, Lv2 +3) ถาวร"},
	{"id": "mark_chain", "kind": "trait", "trait": "chain", "picks": 1, "price": 4, "icon": "⛓", "name": "Chaos โซ่สะท้อน",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ เมื่อป๊อปจากการเดินผ่านจะกระตุ้นช่องถัดไปให้ป๊อปซ้ำ"},
	{"id": "lv2", "kind": "upgrade", "picks": 1, "price": 5, "icon": "⬆️", "name": "Chaos อัปเกรด Lv2",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ อัปเกรดเป็น Lv2 (⚔ 4→8 · 🛡 3→6 · 🪙 1→2) คงสถานะเดิมทั้งหมด"},
	{"id": "ashes", "kind": "trace", "picks": 1, "price": 5, "icon": "🌫", "name": "Chaos ขี้เถ้า",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ\nGem ใบนั้นทิ้งรอย +2 ทุกครั้งที่วาง (ใช้ได้ทุกสี)"},
	{"id": "destroy", "kind": "destroy", "picks": 2, "price": 3, "icon": "💥", "name": "Chaos ทำลาย Gem",
		"text": "เลือก Gem ใดก็ได้ 2 ใบในสำรับ ทิ้งออกจากสำรับถาวร (เหลือขั้นต่ำ %d ใบ)" % MIN_DECK},
	{"id": "clone", "kind": "clone", "picks": 1, "price": 4, "icon": "🧬", "name": "Chaos ทำสำเนา Gem",
		"text": "เลือก Gem ใดก็ได้ 1 ใบในสำรับ เพิ่มสำเนาอีก 1 ใบ"},
]


static func parse_gem(c: String) -> Dictionary:
	if c.is_empty():
		return {}
	var s := c
	var trace := s.ends_with(TRACE_SUFFIX)
	if trace:
		s = s.trim_suffix(TRACE_SUFFIX)
	var lv := 2 if s.ends_with("2") else 1
	if lv == 2:
		s = s.trim_suffix("2")
	var base := ""
	for b in BASE_COLORS:
		if s.begins_with(b):
			base = b
			s = s.substr(b.length())
			break
	if base.is_empty():
		return {}
	var crit := false
	var burn := false
	var chain := false
	if s.begins_with("crit"):
		crit = true
		s = s.substr(4)
	if s.begins_with("burn"):
		burn = true
		s = s.substr(4)
	if s.begins_with("chain"):
		chain = true
		s = s.substr(5)
	if not s.is_empty():
		return {}
	return {"base": base, "crit": crit, "burn": burn, "chain": chain, "lv": lv, "trace": trace}


static func build_gem(p: Dictionary) -> String:
	var out := String(p.get("base", ""))
	if out.is_empty():
		return ""
	if bool(p.get("crit", false)):
		out += "crit"
	if bool(p.get("burn", false)):
		out += "burn"
	if bool(p.get("chain", false)):
		out += "chain"
	if int(p.get("lv", 1)) >= 2:
		out += "2"
	if bool(p.get("trace", false)):
		out += TRACE_SUFFIX
	return out


static func is_valid_gem(c: String) -> bool:
	return not parse_gem(c).is_empty()


static func base_color(c: String) -> String:
	var p := parse_gem(c)
	return String(p.get("base", ""))


static func all_colors() -> Array[String]:
	var out: Array[String] = []
	for b in BASE_COLORS:
		for crit in [false, true]:
			for burn in [false, true]:
				for chain in [false, true]:
					for lv in [1, 2]:
						for trace in [false, true]:
							out.append(build_gem({"base": b, "crit": crit, "burn": burn, "chain": chain, "lv": lv, "trace": trace}))
	return out


static func deck_kinds(sim, include_base: bool = false) -> Array[String]:
	var seen := {}
	if include_base:
		for b in ["red", "orange", "blue"]:
			seen[b] = true
	for k in sim.run_deck:
		if int(sim.run_deck[k]) > 0 and is_valid_gem(String(k)):
			seen[String(k)] = true
	var arr: Array[String] = []
	for k in seen:
		arr.append(String(k))
	var order := {"red": 0, "orange": 1, "blue": 2}
	arr.sort_custom(func(a: String, b: String) -> bool:
		var pa := parse_gem(a)
		var pb := parse_gem(b)
		var oa: int = order.get(pa.base, 9)
		var ob: int = order.get(pb.base, 9)
		if oa != ob:
			return oa < ob
		if int(pa.lv) != int(pb.lv):
			return int(pa.lv) < int(pb.lv)
		var ta := (1 if pa.crit else 0) + (2 if pa.burn else 0) + (4 if pa.chain else 0) + (8 if pa.trace else 0)
		var tb := (1 if pb.crit else 0) + (2 if pb.burn else 0) + (4 if pb.chain else 0) + (8 if pb.trace else 0)
		return ta < tb
	)
	return arr


static func trait_badges(c: String) -> String:
	var p := parse_gem(c)
	if p.is_empty():
		return ""
	var tags := ""
	if p.lv >= 2:
		tags += "⭐"
	if p.crit:
		tags += "⚡"
	if p.burn:
		tags += "🔥"
	if p.chain:
		tags += "⛓"
	return (tags + " ") if not tags.is_empty() else ""


static func display_name(c: String, long_name: bool = false) -> String:
	var p := parse_gem(c)
	if p.is_empty():
		return c
	var base_map := {"red": "⚔ โจมตี", "blue": "🛡 โล่", "orange": "🪙 เหรียญ"} if long_name else {"red": "⚔ แดง", "blue": "🛡 น้ำเงิน", "orange": "🪙 ส้ม"}
	var label := String(base_map.get(p.base, p.base))
	var tags: Array[String] = []
	if p.crit:
		tags.append("⚡คริ" if long_name else "⚡")
	if p.burn:
		tags.append("🔥เผา" if long_name else "🔥")
	if p.chain:
		tags.append("⛓โซ่" if long_name else "⛓")
	if not tags.is_empty():
		label += " " + "".join(tags)
	if p.lv >= 2:
		label += " Lv2 ⭐" if long_name else " ⭐"
	if p.trace:
		label += " · รอย +2"
	return label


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


## Resulting Gem kind after applying a convert / trait / upgrade / trace card to Gem `c`.
static func apply_to_gem(card: Dictionary, c: String) -> String:
	var p := parse_gem(c)
	if p.is_empty():
		return c
	match String(card.kind):
		"convert":
			p["base"] = String(card.to)
			return build_gem(p)
		"trait":
			p[String(card.trait)] = true
			return build_gem(p)
		"upgrade":
			p["lv"] = 2
			return build_gem(p)
		"trace":
			p["trace"] = true
			return build_gem(p)
	return c


static func convert_dest(card: Dictionary, c: String) -> String:
	return apply_to_gem(card, c)


## Per-Gem rule of a card (the shop picker greys buttons with it, valid() checks it): a pick that changes nothing is refused.
static func can_pick(card: Dictionary, c: String) -> bool:
	if not is_valid_gem(c):
		return false
	if card.kind in ["convert", "trait", "upgrade", "trace"]:
		return apply_to_gem(card, c) != c
	return true


## `picks` = Gem colours chosen from the deck (one entry per Gem). True when the card can be used with them.
static func valid(sim, card: Dictionary, picks: Array) -> bool:
	if picks.is_empty() or picks.size() > int(card.picks):
		return false
	var used := {}
	for c in picks:
		if not is_valid_gem(String(c)):
			return false
		used[c] = int(used.get(c, 0)) + 1
		if used[c] > int(sim.run_deck.get(c, 0)):
			return false
		if not can_pick(card, String(c)):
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
			"convert", "trait", "upgrade", "trace":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
				var dest := apply_to_gem(card, String(c))
				sim.run_deck[dest] = int(sim.run_deck.get(dest, 0)) + 1
			"destroy":
				sim.run_deck[c] = int(sim.run_deck[c]) - 1
			"clone":
				sim.run_deck[c] = int(sim.run_deck[c]) + 1
	return true
