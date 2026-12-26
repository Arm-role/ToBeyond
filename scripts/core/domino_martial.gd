extends RefCounted
## Martial Arts system: Gem Pattern Detection + Fighting Style Vertical Progression.
## Pattern detection is strictly separated from combat effect execution.
## No class_name: const Martial = preload("res://scripts/core/domino_martial.gd").

const MAX_SLOTS := 3
const MAX_LEVEL := 5
const STOCK := 2

const PATTERN_ICON := {
	"red": "🔴",
	"blue": "🔵",
	"orange": "🟠",
}

const CARDS := [
	{
		"id": "twin_fang",
		"name": "เขี้ยวคู่",
		"name_en": "Twin Fang",
		"category": "โจมตี",
		"icon": "⚔️",
		"pattern": ["red", "red"],
		"effect": "damage",
		"levels": [4, 7, 10, 14, 18],
		"price": 4,
	},
	{
		"id": "iron_wall",
		"name": "กำแพงเหล็ก",
		"name_en": "Iron Wall",
		"category": "ป้องกัน",
		"icon": "🛡️",
		"pattern": ["blue", "blue"],
		"effect": "shield",
		"levels": [4, 7, 10, 14, 18],
		"price": 4,
	},
	{
		"id": "counter_strike",
		"name": "สวนกลับ",
		"name_en": "Counter Strike",
		"category": "สวนกลับ",
		"icon": "⚡",
		"pattern": ["blue", "red"],
		"effect": "counter",
		"levels": [3, 5, 7, 10, 13],
		"price": 5,
	},
]


static func by_id(id: String) -> Dictionary:
	for c in CARDS:
		if String(c.id) == id:
			return c
	return {}


static func level_value(card: Dictionary, level: int) -> int:
	var lvls: Array = card.get("levels", [0])
	if lvls.is_empty():
		return 0
	var idx := clampi(level - 1, 0, lvls.size() - 1)
	return int(lvls[idx])


static func pattern_icons(pattern: Array) -> String:
	var parts: Array[String] = []
	for p in pattern:
		parts.append(String(PATTERN_ICON.get(String(p), "?")))
	return "→".join(parts)


static func effect_text(card: Dictionary, level: int) -> String:
	var val := level_value(card, level)
	match String(card.get("effect", "")):
		"damage":
			return "สร้างดาเมจ +%d" % val
		"shield":
			return "เพิ่มโล่ +%d" % val
		"counter":
			return "เพิ่มโล่ +%d และตีสวน +%d ดาเมจ" % [val, val]
		"multi_hit":
			var hits := int(card.get("hits", 3))
			return "โจมตี %d ครั้ง ครั้งละ %d ดาเมจ" % [hits, val]
	return ""


static func card_description(card: Dictionary, level: int) -> String:
	return "ลำดับ: %s\nผลลัพธ์ (Lv.%d): %s\nทำงานทันทีเมื่อเดินผ่านครบลำดับ (1 ครั้ง/รอบ)" % [
		pattern_icons(card.get("pattern", [])),
		clampi(level, 1, MAX_LEVEL),
		effect_text(card, level),
	]


## Pure Pattern Detection: records `base_color` into `history` and returns every equipped
## Martial Art (in slot order 0..MAX_SLOTS-1) whose consecutive pattern matches the tail of
## `history` and has not yet triggered in this walk. Supports Gem Sharing & Multi-Trigger.
static func match_step(history: Array[String], triggered: Dictionary, equipped: Array, base_color: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if base_color.is_empty():
		return out
	history.append(base_color)
	var hlen := history.size()
	for slot_idx in equipped.size():
		if triggered.has(slot_idx):
			continue
		var entry = equipped[slot_idx]
		if entry == null or not (entry is Dictionary):
			continue
		var card: Dictionary = entry.get("custom_card", by_id(String(entry.get("id", ""))))
		if card.is_empty():
			continue
		var pat: Array = card.get("pattern", [])
		var plen := pat.size()
		if plen == 0 or hlen < plen:
			continue
		var matched := true
		for i in plen:
			if history[hlen - plen + i] != String(pat[i]):
				matched = false
				break
		if matched:
			triggered[slot_idx] = true
			var lv := clampi(int(entry.get("level", 1)), 1, MAX_LEVEL)
			out.append({
				"slot": slot_idx,
				"id": String(card.get("id", "")),
				"card": card,
				"level": lv,
				"amount": level_value(card, lv),
			})
	return out


static func find_equipped(sim, card_id: String) -> int:
	for i in sim.martial_slots.size():
		var e = sim.martial_slots[i]
		if e != null and String(e.get("id", "")) == card_id:
			return i
	return -1


static func free_slot(sim) -> int:
	for i in sim.martial_slots.size():
		if sim.martial_slots[i] == null:
			return i
	return -1


static func equipped_count(sim) -> int:
	var n := 0
	for e in sim.martial_slots:
		if e != null:
			n += 1
	return n


static func can_buy(sim, card_id: String) -> Dictionary:
	var card := by_id(card_id)
	if card.is_empty():
		return {"ok": false, "mode": "invalid", "slot": -1, "next_level": 1, "cost": 0}
	var cost := int(card.price)
	var existing := find_equipped(sim, card_id)
	if existing >= 0:
		var cur_lv := int(sim.martial_slots[existing].level)
		if cur_lv >= MAX_LEVEL:
			return {"ok": false, "mode": "max_level", "slot": existing, "next_level": cur_lv, "cost": cost}
		var ok: bool = sim.gold >= cost
		return {"ok": ok, "mode": "upgrade" if ok else "no_gold", "slot": existing, "next_level": cur_lv + 1, "cost": cost}
	var free := free_slot(sim)
	if free < 0:
		return {"ok": false, "mode": "full", "slot": -1, "next_level": 1, "cost": cost}
	var ok_new: bool = sim.gold >= cost
	return {"ok": ok_new, "mode": "new" if ok_new else "no_gold", "slot": free, "next_level": 1, "cost": cost}


static func buy(sim, card_id: String) -> bool:
	var check := can_buy(sim, card_id)
	if not check.ok:
		return false
	sim.gold -= int(check.cost)
	var idx := int(check.slot)
	if check.mode == "upgrade":
		sim.martial_slots[idx]["level"] = mini(MAX_LEVEL, int(sim.martial_slots[idx]["level"]) + 1)
	else:
		sim.martial_slots[idx] = {"id": card_id, "level": 1}
	return true


static func sell_value(entry: Dictionary) -> int:
	var card := by_id(String(entry.get("id", "")))
	if card.is_empty():
		return 1
	var lv := maxi(1, int(entry.get("level", 1)))
	return maxi(1, floori(float(int(card.price) * lv) * 0.5))


static func sell(sim, slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= sim.martial_slots.size():
		return 0
	var entry = sim.martial_slots[slot_idx]
	if entry == null:
		return 0
	var gain := sell_value(entry)
	sim.gold += gain
	sim.martial_slots[slot_idx] = null
	return gain


static func stock(sim, count: int = STOCK) -> Array:
	var pool: Array = CARDS.duplicate()
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		out.append(pool.pop_at(sim.map_rng.randi_range(0, pool.size() - 1)))
	return out
