extends RefCounted
## Run-scoped voucher rules. No UI or simulator dependency.
const DEFINITIONS := [
	{"id":"artifact_1","name":"Artifact Belt","modifier":"artifact_slots","value":1,"cost":10,"requires":""},
	{"id":"artifact_2","name":"Artifact Vault","modifier":"artifact_slots","value":1,"cost":10,"requires":"artifact_1"},
	{"id":"hand_1","name":"Expanded Hand","modifier":"hand_size","value":1,"cost":10,"requires":""},
	{"id":"hand_2","name":"Grand Hand","modifier":"hand_size","value":1,"cost":10,"requires":"hand_1"},
	{"id":"discard_1","name":"Second Chance","modifier":"discards","value":1,"cost":10,"requires":""},
	{"id":"discard_2","name":"Third Chance","modifier":"discards","value":1,"cost":10,"requires":"discard_1"},
	{"id":"economy_1","name":"Merchant Pass","modifier":"discount_percent","value":15,"cost":10,"requires":""},
	{"id":"economy_2","name":"Guild Pass","modifier":"discount_percent","value":15,"cost":10,"requires":"economy_1"},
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
