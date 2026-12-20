extends RefCounted
## Run-scoped voucher rules. No UI or simulator dependency.
const DEFINITIONS := [
	{"id":"artifact_1","name":"เข็มขัด Artifact","modifier":"artifact_slots","value":1,"cost":10,"requires":""},
	{"id":"artifact_2","name":"คลัง Artifact","modifier":"artifact_slots","value":1,"cost":10,"requires":"artifact_1"},
	{"id":"hand_1","name":"ขยายมือ","modifier":"hand_size","value":1,"cost":10,"requires":""},
	{"id":"hand_2","name":"มือใหญ่","modifier":"hand_size","value":1,"cost":10,"requires":"hand_1"},
	{"id":"discard_1","name":"โอกาสที่สอง","modifier":"discards","value":1,"cost":10,"requires":""},
	{"id":"discard_2","name":"โอกาสที่สาม","modifier":"discards","value":1,"cost":10,"requires":"discard_1"},
	{"id":"economy_1","name":"บัตรพ่อค้า","modifier":"discount_percent","value":15,"cost":10,"requires":""},
	{"id":"economy_2","name":"บัตรกิลด์","modifier":"discount_percent","value":15,"cost":10,"requires":"economy_1"},
]
var owned: Array[String] = []
var offer_id: String = ""
var offer_region: int = -1

static func definition(id: String) -> Dictionary:
	for entry in DEFINITIONS:
		if entry.id == id:
			return entry.duplicate(true)
	return {}

func eligible(id: String) -> bool:
	var entry := definition(id)
	return not entry.is_empty() and not owned.has(id) and (entry.requires == "" or owned.has(entry.requires))

func offer(region: int, rng: RandomNumberGenerator) -> String:
	if region == offer_region:
		return offer_id
	offer_region = region
	var pool: Array[String] = []
	for entry in DEFINITIONS:
		if eligible(entry.id):
			pool.append(entry.id)
	offer_id = "" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]
	return offer_id

func purchase(id: String, gold: int) -> Dictionary:
	var entry := definition(id)
	if id != offer_id or not eligible(id) or gold < int(entry.get("cost", 0)):
		return {"ok":false,"gold":gold}
	owned.append(id)
	offer_id = ""
	return {"ok":true,"gold":gold-int(entry.cost)}

func modifier(key: String) -> int:
	var total := 0
	for id in owned:
		var entry := definition(id)
		if entry.get("modifier","") == key:
			total += int(entry.value)
	return total

func effective_price(base: int) -> int:
	return maxi(1, ceili(float(base) * (100 - modifier("discount_percent")) / 100.0))

func reset() -> void:
	owned.clear()
	offer_id = ""
	offer_region = -1


static func icon_path(id: String) -> String:
	return "res://assets/flat-vector-derived/vouchers/voucher-" + id + ".svg"


static func short_badge(id: String) -> String:
	var entry := definition(id)
	if entry.is_empty():
		return ""
	var mod := String(entry.get("modifier", ""))
	var val := int(entry.get("value", 0))
	match mod:
		"artifact_slots":
			return "+%d ช่อง" % val
		"hand_size":
			return "+%d มือ" % val
		"discards":
			return "+%d ทิ้ง" % val
		"discount_percent":
			return "-%d%% ราคา" % val
	return ""


static func effect_text(id: String, owned_ids: Array = []) -> String:
	var entry := definition(id)
	if entry.is_empty():
		return ""
	var mod := String(entry.get("modifier", ""))
	var val := int(entry.get("value", 0))
	var cur := 0
	for oid in owned_ids:
		var o := definition(String(oid))
		if String(o.get("modifier", "")) == mod:
			cur += int(o.get("value", 0))
	match mod:
		"artifact_slots":
			return "เพิ่มช่อง Artifact +%d ช่อง (รวม %d ช่อง)" % [val, 5 + cur + val]
		"hand_size":
			return "เพิ่ม Gem ในมือ +%d ใบ (รวม %d ใบ)" % [val, 4 + cur + val]
		"discards":
			return "เพิ่มจำนวนทิ้ง +%d ครั้ง (รวม %d ครั้ง)" % [val, 2 + cur + val]
		"discount_percent":
			return "ลดราคา Artifact และสุ่มใหม่ +%d%% (รวม %d%%)" % [val, cur + val]
	return ""


func empty_label() -> String:
	return "ครบทุกใบ" if owned.size() >= DEFINITIONS.size() else "ซื้อแล้ว"
