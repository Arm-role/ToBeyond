extends RefCounted
## Domino Run simulator (docs/domino/phase-3.md). Pure rules: no UI, no await.
## run_walk() returns the whole walk as a deterministic list of event
## Dictionaries; a view replays them. Artifacts are data (DominoArtifact with
## DominoRule entries) and react to events in slot order, depth-first.
## No class_name: const Sim = preload("res://scripts/core/domino_sim.gd").

const N := 8
const HAND_SIZE := 4
const MAX_HAND := 6
const RED_DMG := 4
const BLUE_BLOCK := 3
const COIN_GEM := 1          # orange Gem: no attack or shield, pays this many coins each time it pops
const CRIT_CHANCE := 1.0 / 3.0   # "redcrit": an attack Gem marked by a Chaos card, 1 in 3 to hit for CRIT_MULT
const CRIT_MULT := 2.0
const Chaos := preload("res://scripts/core/domino_chaos.gd")
const Martial := preload("res://scripts/core/domino_martial.gd")
const UPGRADED_TRACE_POWER := 2
const ATTACK := ["red", "redcrit", "redburn", "red2", "redcrit2", "redburn2"]   # "...2" = level 2 (Chaos upgrade)
const SHIELD := ["blue", "bluechain", "blue2", "bluechain2"]
const BURN_BASE := 2
const BURN_LV2 := 3
const DECK_COUNTS := {"red": 20, "orange": 10, "blue": 15}   # attack 20, coin 10, shield 15
const DISCARDS_PER_TURN := 3
const MAX_DISCARDS := 5   # shop upgrades raise the discards per turn up to this
const BASE_ENEMY_HP := 18
const BASE_STRIKE := 8.0
const WIN_HEAL := 0.40       # 40% max HP heal between stages within a region (HP attrition)
const REGION_HEAL := 1.0     # full heal when entering a new region after a boss

# Loop ceilings. The first one hit emits `capped` and stops that branch.
const MAX_TILE_POPS := 3      # pops per tile per walk
const MAX_POPS := 24          # pops per walk
const MAX_DEPTH := 3          # reaction depth
const MAX_ART_FIRES := 8      # runs of one artifact per walk
const MAX_BOUNCES := 2
const MAX_STEPS := 24         # 3 x 8 steps per walk
const MAX_EVENTS := 400       # hitting this ends the walk at once

## Triggers an artifact may use. `hit` and `shield` are not among them (no damage feeding damage).
## Verbs that change the event they react to; they run before its built-in effect (the other verbs run after it).
const MODIFIERS := ["convert", "boost"]
const REGION_SIZE := 5
const MAX_STAGE := REGION_SIZE * 3
const ELITE_STAGES := [4, 8, 12, 14]

static func encounter(s: int) -> String:
	if s % REGION_SIZE == 0:
		return "boss"
	return "elite" if s in ELITE_STAGES else "fight"

# Base values before modifiers. Normal encounters ease off after a boss or elite.
const STAGE_HP := [BASE_ENEMY_HP, 23, 28, 30, 36, 42, 48, 51, 59, 64, 70, 72, 83, 84, 96]
const STAGE_STRIKE := [BASE_STRIKE, 9, 10, 10, 11, 11, 12, 12, 13, 14, 14, 14, 15, 15, 17]
const ELITE_HP := 1.4        # elite fight: enemy HP and strike multipliers
const ELITE_DMG := 1.2
const Catalog := preload("res://scripts/core/domino_catalog.gd")
const TRIGGERS := ["ignite", "pass", "pop", "strike", "reach_end", "kill", "walk_end", "fight_start"]

var vouchers := preload("res://scripts/core/domino_voucher.gd").new()
var voucher_rng := RandomNumberGenerator.new()


func buy_voucher(id: String) -> bool:
	var result: Dictionary = vouchers.purchase(id, gold)
	if not result.ok:
		return false
	gold = result.gold
	hand_size = HAND_SIZE + vouchers.modifier("hand_size")
	discard_per_turn = DISCARDS_PER_TURN + vouchers.modifier("discards")
	return true

var hp: float = 30.0
var max_hp: float = 30.0
var hand_size: int = HAND_SIZE   # shop upgrades raise it (max MAX_HAND)
var hp_ups: int = 0
var _fire_order: int = 0   # nth artifact rule fired in this walk (the view shows it on the card)
var hand_ups: int = 0
var discard_per_turn: int = DISCARDS_PER_TURN
var discard_ups: int = 0
var stage: int = 1
var enemy_hp: int = 0
var enemy_burn: int = 0
var enemy_max: int = BASE_ENEMY_HP
var strike_dmg: float = BASE_STRIKE
var flags: Array[int] = [3]
## tile -> {color: String, life: int (walks to survive the next walk end), kept: bool, temp: bool}
var board: Dictionary = {}
var slots: Array = []            # owned DominoArtifact, left to right
var martial_slots: Array = [null, null, null]   # equipped Martial Arts: {id, level}
var _ma_history: Array[String] = []
var _ma_triggered: Dictionary = {}
var walk_no: int = 0
var run_walks: int = 0
var run_damage_dealt: int = 0
var run_max_walk_dmg: int = 0
var run_max_pops: int = 0
var run_gold_earned: int = 0
var run_stages_cleared: int = 0
var _walk_dmg: int = 0
var rng := RandomNumberGenerator.new()
var events: Array = []           # events of the last run_walk()
var fight_events: Array = []     # events of the last start_fight()
var gold: int = 0
var boss: Resource = null        # DominoBoss of the current fight, null on a normal fight
var _plan: Dictionary = {}       # stage -> {"kind", "boss"}: the enemy line-up, fixed once seen so it can be previewed
var kind: String = "fight"       # "fight" | "elite" | "boss": the current fight
var map_rng := RandomNumberGenerator.new()   # the stage plan only; never sim.rng, so fights and decks stay unchanged
var stats: Dictionary = {}       # add_stat values, one walk long
var run_deck: Dictionary = DECK_COUNTS.duplicate()   # Gems per colour in this run's deck; Chaos cards change it for good
var _prev_tiles: Dictionary = {}   # tile -> Gem colour held there in the previous walk (furnace)
var _next_prev: Dictionary = {}
var _prev_trace_power: Dictionary = {}
var _trace_power: Dictionary = {}
var deck: Array = []             # limited draw pile of Gem colours (run_deck per fight)
var discard_pile: Array = []     # reshuffled into the deck when it runs out
var discards_left: int = DISCARDS_PER_TURN   # reset to discard_per_turn each hand
var _deck_ready: bool = false

var _depth: int = 0
var _step: int = 0
var _tile: int = 0
var _dir: int = 1
var _lap: int = 0
var _block: int = 0
var _pops: int = 0
var _tile_pops: Dictionary = {}
var _fires: Dictionary = {}
var _once_walk: Dictionary = {}
var _once_fight: Dictionary = {}
var _stopped: bool = false
var _bounce_req: bool = false
var _bounces: int = 0
var _struck: int = 0
var _route: Array[int] = []      # tiles in walking order (set_route may rewrite it at ignite)
var _ridx: int = 0               # index of the fireball in _route
var _flag_moves: int = 0
var _red_pops: int = 0


# --- setup / hand --------------------------------------------------------------

## Combat consumes the same encounter as the map. Explicit test overrides remain supported.
func start_fight(s: int, forced_boss: Resource = null, fight_kind: String = "") -> void:
	stage = s
	var entry := plan(s) if forced_boss == null else {"kind":"boss", "boss":forced_boss}
	kind = entry.kind if fight_kind.is_empty() else fight_kind
	boss = entry.boss
	if boss != null:
		kind = "boss"
	var st := enemy_stats(s, kind, boss)
	enemy_max = st.hp
	strike_dmg = st.dmg
	enemy_hp = enemy_max
	enemy_burn = 0
	if s > 1:
		hp = minf(max_hp, hp + heal_amount_for_stage(s))
	board.clear()
	_prev_tiles = {}
	_next_prev = {}
	_prev_trace_power = {}
	_trace_power = {}
	build_deck()
	_once_fight.clear()
	_reset_walk()
	_block = 0   # shield does not carry into a new fight
	events = []
	_fire(_emit("fight_start", {"stage": s}))
	fight_events = events
	events = []


## Fresh limited deck for a fight: 20 attack, 10 coin (orange), 15 shield, shuffled.
func build_deck() -> void:
	deck.clear()
	discard_pile.clear()
	for c in run_deck:
		for i in int(run_deck[c]):
			deck.append(c)
	_shuffle(deck)
	_deck_ready = true


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Top card of the deck; when it is empty the discard pile is shuffled back in. "" when nothing is left.
func _draw() -> String:
	if deck.is_empty() and not discard_pile.is_empty():
		deck = discard_pile.duplicate()
		discard_pile.clear()
		_shuffle(deck)
	return deck.pop_back() if not deck.is_empty() else ""


## Discards one hand Gem (limited per turn) and draws a replacement; returns it ("" = nothing left to draw).
## Returns "-" (nothing happened) when no discard is left.
func discard_card(color: String) -> String:
	if discards_left <= 0:
		return "-"
	discards_left -= 1
	var n := _draw()   # draw first so the discarded Gem cannot come straight back
	discard_pile.append(color)
	return n


## Draws the next hand from the deck. `leftover` = Gems of the last hand that were never placed (they go to the discard pile).
## Also rolls this turn's flag tile.
func deal_hand(leftover: Array = []) -> Array[String]:
	if not _deck_ready:
		build_deck()
	for c in leftover:
		if c != "":
			discard_pile.append(c)
	discards_left = discard_per_turn
	var h: Array[String] = []
	for i in hand_size:
		var c := _draw()
		if c != "":
			h.append(c)
	flags = [rng.randi_range(1, N - 1)]
	if _boss_is("twin_flag"):
		var second := rng.randi_range(1, N - 2)
		flags.append(second if second < flags[0] else second + 1)   # a different tile
	return h


## Shield carried right now (a status that lasts across turns).
func block() -> int:
	return _block


func _boss_is(rule: String) -> bool:
	return boss != null and String(boss.rule) == rule


func _boss_arg(key: String, default):
	return boss.args.get(key, default) if boss != null else default


## What one flag hits for (a twin-flag boss splits the strike).
func strike_each() -> float:
	return strike_dmg * (float(_boss_arg("mult", 1.0)) if _boss_is("twin_flag") else 1.0)


const WIN_COINS := 4
const HP_BONUS_TIERS := 3   # remaining HP is counted in thirds of max HP


## Coins for the HP left: floor(hp / (max_hp / 3)), so 0..3 (full HP = 3, at least 2/3 = 2, at least 1/3 = 1).
func hp_bonus() -> int:
	return clampi(int(floorf(maxf(hp, 0.0) / (max_hp / HP_BONUS_TIERS) + 0.0001)), 0, HP_BONUS_TIERS)


## Enemy stats for stage `s`: {"hp", "dmg"} (stage scaling, then the boss or elite multipliers).
func enemy_stats(s: int, k: String, b: Resource) -> Dictionary:
	var i := clampi(s, 1, MAX_STAGE) - 1
	var hp_max := int(STAGE_HP[i])
	var dmg := float(STAGE_STRIKE[i])
	if b != null:
		hp_max = roundi(hp_max * b.hp_mult)
		dmg *= b.dmg_mult
	elif k == "elite":
		hp_max = roundi(hp_max * ELITE_HP)
		dmg *= ELITE_DMG
	return {"hp": hp_max, "dmg": dmg}


## The enemy of stage `s`: {"kind": "fight" | "elite" | "boss", "boss": Resource or null}. Boss every
## REGION_SIZE-th stage. Bosses are sampled without replacement and cached.
func plan(s: int) -> Dictionary:
	if not _plan.has(s):
		var k := encounter(s)
		var b: Resource = null
		if k == "boss":
			var taken: Array = []
			for p in _plan.values():
				if p.boss != null:
					taken.append(p.boss)
			var pool: Array = []
			for c in Catalog.bosses():
				if not taken.has(c):
					pool.append(c)
			if pool.is_empty():
				pool = Catalog.bosses().duplicate()
			if not pool.is_empty():
				b = pool[map_rng.randi_range(0, pool.size() - 1)]
		_plan[s] = {"kind": k, "boss": b}
	return _plan[s]


## Coins for winning the fight: 4 + the HP bonus. Returns the amount.
func claim_win() -> int:
	var c := WIN_COINS + hp_bonus()
	gold += c
	run_gold_earned += c
	run_stages_cleared += 1
	return c


## Heal ratio applied when entering stage `s`: full heal at the start of a new region, partial within a region.
static func heal_ratio_for_stage(s: int) -> float:
	if s <= 1:
		return 0.0
	return REGION_HEAL if ((s - 1) % REGION_SIZE == 0) else WIN_HEAL


func heal_amount_for_stage(s: int) -> float:
	return max_hp * heal_ratio_for_stage(s)


func run_summary() -> Dictionary:
	return {
		"stage": stage,
		"max_stage": MAX_STAGE,
		"stages_cleared": run_stages_cleared,
		"walks": run_walks,
		"damage_dealt": run_damage_dealt,
		"max_walk_dmg": run_max_walk_dmg,
		"max_pops": run_max_pops,
		"gold_earned": run_gold_earned,
		"gold": gold,
		"hp": hp,
		"max_hp": max_hp,
		"slots_count": slots.size(),
		"martial_slots": martial_slots.duplicate(true),
		"vouchers_count": vouchers.owned.size(),
		"deck_total": Chaos.deck_total(self),
		"run_deck": run_deck.duplicate(),
	}


func place(tile: int, color: String) -> bool:
	if board.has(tile) or tile < 0 or tile >= N:
		return false
	board[tile] = {"color": color, "life": 0, "kept": false, "temp": false}
	return true


## Takes a Gem back off the board; "" if the tile is empty or the Gem is kept.
func take(tile: int) -> String:
	if not board.has(tile) or board[tile].kept:
		return ""
	var c: String = board[tile].color
	board.erase(tile)
	return c


# --- walk ----------------------------------------------------------------------

## tile -> Gem colour for the tiles that held a Gem in the last walk (what furnace calls "the previous round"); the view marks them.
func last_tiles() -> Dictionary:
	return _next_prev


func gold_trace_cap() -> int:
	var cap := 0
	for artifact in slots:
		cap = maxi(cap, artifact.gold_trace_cap)
	return cap


func trace_enabled(color: String) -> bool:
	return gem_color(color) != "orange" or color.ends_with(Chaos.TRACE_SUFFIX) or gold_trace_cap() > 0


func last_trace_power(tile: int) -> int:
	return int(_trace_power.get(tile, 0)) if trace_enabled(_next_prev.get(tile, "")) else 0


static func gem_color(c: String) -> String:
	return Chaos.base_color(c)


func _reset_walk() -> void:
	_depth = 0
	_step = 0
	_tile = 0
	_dir = 1
	_lap = 0
	_pops = 0
	_tile_pops = {}
	_fires = {}
	_fire_order = 0
	_once_walk = {}
	_stopped = false
	_bounce_req = false
	_bounces = 0
	_struck = 0
	stats = {}
	_route = default_route()
	_ridx = 0
	_flag_moves = 0
	_red_pops = 0
	_ma_history.clear()
	_ma_triggered.clear()


static func default_route() -> Array[int]:
	var r: Array[int] = []
	for t in N:
		r.append(t)
	return r


## Tile after `tile` walking in `dir` along the current route, or -1 past its end.
func _route_next(tile: int, dir: int) -> int:
	var i := _route.find(tile) + dir
	return _route[i] if i >= 0 and i < _route.size() else -1


func run_walk() -> Array:
	_reset_walk()
	_prev_tiles = _next_prev
	_next_prev = {}
	_prev_trace_power = _trace_power
	_trace_power = {}
	var attack_trace_bonus := 0
	var stack_cap := 0
	for artifact in slots:
		attack_trace_bonus += artifact.attack_trace_bonus
		stack_cap = maxi(stack_cap, artifact.trace_cap)
	var gold_cap := gold_trace_cap()
	for t in board:
		var color: String = board[t].color
		_next_prev[t] = color # placement history remains available to Furnace
		var kind_now := gem_color(color)
		if kind_now == "orange" and not color.ends_with(Chaos.TRACE_SUFFIX) and gold_cap <= 0:
			continue # default Gold Gems leave no trace unless Chaos-marked or Golden Trace owned
		var power := UPGRADED_TRACE_POWER if color.ends_with(Chaos.TRACE_SUFFIX) else 1
		if kind_now == "red":
			power += attack_trace_bonus
		var cap := gold_cap if kind_now == "orange" else stack_cap
		if cap > 0 and gem_color(_prev_tiles.get(t, "")) == kind_now:
			power = mini(cap, power + int(_prev_trace_power.get(t, 0)))
		_trace_power[t] = power
	events = []
	walk_no += 1
	run_walks += 1
	_walk_dmg = 0
	if _boss_is("reverse"):
		_route.reverse()
	_fire(_emit("ignite", {"walk": walk_no, "block": _block}))
	var idx := 0
	var dir := 1
	while not _stopped:
		if _step >= MAX_STEPS:
			_cap("steps")
			break
		_step += 1
		var tile: int = _route[idx]
		_tile = tile
		_dir = dir
		_ridx = idx
		_fire(_emit("pass", {"tile": tile}))
		if _stopped:
			break
		if board.has(tile):
			_do_pop(tile, "pass")
		if not _stopped and flags.has(tile):
			_do_strike(tile)
		if _stopped:
			break
		var at_end: bool = (dir == 1 and idx == _route.size() - 1) or (dir == -1 and idx == 0)
		if not at_end:
			idx += dir
			continue
		_bounce_req = false
		_fire(_emit("reach_end"))
		if _stopped:
			break
		if _bounce_req:
			if _bounces >= MAX_BOUNCES:
				_cap("steps")
				break
			_bounces += 1
			_lap = _bounces
			dir = -dir
			_dir = dir
			_emit("bounce")
			continue   # enter the same tile again, going the other way
		break
	if not _stopped and enemy_burn > 0:
		_tick_burn("burn")
	var wend := _emit("walk_end", {"kept_tiles": []})
	_fire(wend)
	wend["kept_tiles"] = _finalize()
	run_max_walk_dmg = maxi(run_max_walk_dmg, _walk_dmg)
	run_max_pops = maxi(run_max_pops, _pops)
	return events


## After the walk: Gems are cleared, except kept ones (life > 0) which stay for one more walk.
func _finalize() -> Array:
	if enemy_hp <= 0 or hp <= 0.0:
		board.clear()
		return []
	var keep: Dictionary = {}
	for t in board:
		var g: Dictionary = board[t]
		if g.life > 0 and not g.temp:
			g.kept = true
			g.life = 0
			keep[t] = g
		elif not g.temp:
			discard_pile.append(g.color)   # played Gem goes to the discard pile (spawned temp Gems are not deck cards)
	board = keep
	var tiles: Array = keep.keys()
	tiles.sort()
	return tiles


# --- events --------------------------------------------------------------------

func _push(ev: Dictionary) -> void:
	ev["i"] = events.size()
	events.append(ev)


## Appends an event (walker state fills step/tile/dir/lap/depth unless given).
## Returns {} when the walk is stopped or the event ceiling is reached.
func _emit(k: String, payload: Dictionary = {}, src: String = "base") -> Dictionary:
	if _stopped and k != "kill" and k != "capped" and k != "walk_end" and k != "gold":
		return {}
	if events.size() >= MAX_EVENTS and k != "capped" and k != "walk_end" and k != "kill" and k != "gold":
		if not _stopped:
			_stopped = true
			var c := {"k": "capped", "what": "events", "step": _step, "tile": _tile, "dir": _dir, "lap": _lap, "depth": _depth, "src": src}
			_push(c)
		return {}
	var ev: Dictionary = payload.duplicate()
	ev["k"] = k
	ev["src"] = src
	ev["step"] = _step
	ev["dir"] = _dir
	ev["lap"] = _lap
	ev["depth"] = _depth
	if not ev.has("tile"):
		ev["tile"] = _tile
	_push(ev)
	return ev


func _tick_burn(src: String = "burn") -> void:
	if _stopped or enemy_burn <= 0:
		return
	var dmg := enemy_burn
	enemy_burn = maxi(0, enemy_burn - 1)
	_hit("enemy", float(dmg), src, "burn")


func _crit_chance() -> float:
	var bonus := 0.0
	for a in slots:
		bonus += float(a.crit_bonus)
	return clampf(CRIT_CHANCE + bonus, 0.0, 0.95)


func _base_crit_chance() -> float:
	var bonus := 0.0
	for a in slots:
		bonus += float(a.base_crit_bonus)
	return clampf(bonus, 0.0, 0.95)


func _cap(what: String) -> void:
	_emit("capped", {"what": what})


func _hit(target: String, amount: float, src: String, via: String) -> void:
	if _stopped:
		return
	var amt: float
	var after: float
	if target == "enemy":
		var a := roundi(amount)
		enemy_hp -= a
		_walk_dmg += a
		run_damage_dealt += a
		amt = float(a)
		after = float(enemy_hp)
	else:
		hp -= amount
		amt = amount
		after = hp
	_emit("hit", {"target": target, "amount": amt, "hp_after": after, "via": via}, src)
	if after <= 0.0:
		_stopped = true
		_fire(_emit("kill", {"target": target}, src))


func _shield(amount: int, src: String) -> void:
	_block += amount
	_emit("shield", {"amount": amount, "total": _block}, src)


func _do_pop(tile: int, cause: String) -> void:
	var tp: int = _tile_pops.get(tile, 0)
	if tp >= MAX_TILE_POPS or _pops >= MAX_POPS:
		_cap("pop")
		return
	_tile_pops[tile] = tp + 1
	_pops += 1
	var g: Dictionary = board[tile]
	var gp := Chaos.parse_gem(g.color)
	var kind_now: String = String(gp.get("base", ""))
	var red := kind_now == "red"
	var coin := kind_now == "orange"   # coin Gem: pays coins, no attack or shield
	var lv: int = int(gp.get("lv", 1))
	var has_crit := bool(gp.get("crit", false))
	var has_burn := bool(gp.get("burn", false))
	var has_chain := bool(gp.get("chain", false))
	var base: int = (COIN_GEM * lv) if coin else ((RED_DMG * lv + roundi(stats.get("red_bonus", 0.0))) if red else BLUE_BLOCK * lv)
	var frozen_tile := _boss_is("frostbite") and tile == int(_boss_arg("tile", 0))
	if red:
		_red_pops += 1
		if _boss_is("bulwark") and _red_pops <= int(_boss_arg("pops", 2)):
			base = 0   # the boss's armour eats the first red pops of the walk
	if frozen_tile:
		base = 0
	var src := "base" if cause == "pass" else cause
	var ev := _emit("pop", {"tile": tile, "color": g.color, "nth": _pops, "tile_pops": tp + 1,
		"cause": cause, "kept": g.kept, "temp": g.temp, "base": base}, src)
	if ev.is_empty():
		return
	_fire(ev, true)   # modifiers (convert) first, then the Gem's own effect, then the reactions
	var boost := roundi(float(ev.get("boost", 0.0)))   # "boost" rules add to this Gem's power, whatever its colour
	var trace_bonus := int(_prev_trace_power.get(tile, 0)) if trace_enabled(g.color) and gem_color(_prev_tiles.get(tile, "")) == kind_now else 0
	if not (base == 0 and red):
		boost += trace_bonus
	var c_chance := _crit_chance() if has_crit else (_base_crit_chance() if red else 0.0)
	if frozen_tile:
		ev["nullified"] = true
	elif coin and ev.get("convert", "") != "damage":
		var g_amt := base + boost
		if c_chance > 0.0 and rng.randf() < c_chance:
			g_amt *= roundi(CRIT_MULT)
			ev["crit"] = true
		gold += g_amt
		run_gold_earned += g_amt
		_emit("gold", {"amount": g_amt, "total": gold}, "base")
		base = 0
	elif base == 0 and red:
		ev["nullified"] = true
	elif red or ev.get("convert", "") == "damage":
		base += boost
		var dmg := float(base)
		if c_chance > 0.0 and rng.randf() < c_chance:
			dmg *= CRIT_MULT
			ev["crit"] = true
		ev["damage"] = dmg
		_hit("enemy", dmg, "base", "pop")
	else:
		var blk := base + boost
		if c_chance > 0.0 and rng.randf() < c_chance:
			blk *= roundi(CRIT_MULT)
			ev["crit"] = true
		_shield(blk, "base")
	if not _stopped and not frozen_tile and not ev.get("nullified", false) and has_burn:
		enemy_burn += BURN_LV2 if lv == 2 else BURN_BASE
		ev["burn"] = enemy_burn
	_fire(ev)
	if not _stopped and not frozen_tile and cause == "pass" and not kind_now.is_empty():
		_check_martial_arts(tile, kind_now)
	if not _stopped and not frozen_tile and cause == "pass" and has_chain:
		var nt: int = _route_next(tile, _dir)
		if nt >= 0 and nt < N and board.has(nt):
			_do_pop(nt, "chain")


func _check_martial_arts(tile: int, base_col: String) -> void:
	var triggers := Martial.match_step(_ma_history, _ma_triggered, martial_slots, base_col)
	for trig in triggers:
		if _stopped:
			return
		var card: Dictionary = trig.card
		var lv: int = int(trig.level)
		var amt: int = int(trig.amount)
		var eff: String = String(card.get("effect", ""))
		_emit("martial_trigger", {
			"slot": int(trig.slot),
			"id": String(trig.id),
			"name": String(card.get("name", trig.id)),
			"icon": String(card.get("icon", "🥋")),
			"pattern": Martial.pattern_icons(card.get("pattern", [])),
			"level": lv,
			"effect": eff,
			"amount": amt,
			"tile": tile,
		}, "martial:" + String(trig.id))
		_apply_martial_effect(card, amt, "martial:" + String(trig.id))


func _apply_martial_effect(card: Dictionary, amt: int, src: String) -> void:
	match String(card.get("effect", "")):
		"damage":
			if amt > 0:
				_hit("enemy", float(amt), src, "martial")
		"shield":
			if amt > 0:
				_shield(amt, src)
		"counter":
			if amt > 0:
				_shield(amt, src)
				if not _stopped:
					_hit("enemy", float(amt), src, "martial")
		"multi_hit":
			var hits := maxi(1, int(card.get("hits", 3)))
			for _h in hits:
				if _stopped:
					break
				_hit("enemy", float(amt), src, "martial")


func _do_strike(tile: int) -> void:
	var color: String = board[tile].color if board.has(tile) else ""
	var sd := maxf(0.0, strike_each() - float(stats.get("strike_reduce", 0.0)))
	var ev := _emit("strike", {"tile": tile, "dmg": sd, "block": _block, "redirect": "",
		"tile_color": color, "excess": maxf(0.0, _block - sd), "dealt": 0.0})
	if ev.is_empty():
		return
	_fire(ev)   # modifying reactions (reflect, ...) run before the strike resolves
	if _stopped:
		return
	ev["block"] = _block
	ev["excess"] = maxf(0.0, _block - float(ev.dmg))
	if ev.redirect == "enemy":
		ev["dealt"] = float(ev.dmg) * float(ev.get("mult", 1.0)) * (float(_boss_arg("mult", 0.5)) if _boss_is("obsidian") else 1.0)
		_hit("enemy", ev.dealt, "base", "reflect")
	else:
		var d: float = maxf(0.0, float(ev.dmg) - _block)
		if d > 0.0 and _boss_is("taxman"):
			var tax := int(_boss_arg("tax", 2))
			if gold >= tax:
				gold -= tax
				_emit("gold", {"amount": -tax, "total": gold}, "enemy")
			else:
				d += float(_boss_arg("penalty", 3))
		ev["dealt"] = d
		if d > 0.0:
			_hit("hero", d, "base", "strike")
			if not _stopped and _boss_is("vampire"):
				var vamp := roundi(d * float(_boss_arg("mult", 1.0)))
				enemy_hp = mini(enemy_max, enemy_hp + vamp)
				_emit("enemy_heal", {"amount": vamp, "hp_after": enemy_hp}, "enemy")
	if _stopped:
		return
	# Shield is a status: what the strike did not absorb carries over (also into the next turn).
	_block = maxi(0, _block - ceili(float(ev.dmg)))
	_emit("shield_break", {"left": _block})
	_struck += 1


# --- rule engine ---------------------------------------------------------------

## Runs every matching artifact rule for `ev`: slots left to right, rules in written order.
func _fire(ev: Dictionary, modifiers: bool = false) -> void:
	if ev.is_empty() or not (ev.k in TRIGGERS):
		return
	var owners: Array = []
	if boss != null and not boss.rules.is_empty():
		owners.append(boss)   # enemy rules run before the player's artifacts
	owners.append_array(slots)
	for def in owners:
		for ri in def.rules.size():
			if _stopped and ev.k != "kill":
				return
			var r: Resource = def.rules[ri]
			if String(r.trigger) != ev.k or (String(r.effect) in MODIFIERS) != modifiers or not _match(r, ev):
				continue
			var okey := "%s:%d" % [def.id, ri]
			var osrc: String = "enemy" if def == boss else def.id
			var once := String(r.once)
			if once == "walk" and _once_walk.has(okey):
				continue
			if once == "fight" and _once_fight.has(okey):
				continue
			if _depth >= MAX_DEPTH:
				_cap("depth")
				return
			var n: int = _fires.get(osrc, 0)
			if n >= MAX_ART_FIRES:
				_cap("artifact")
				continue
			_fires[osrc] = n + 1
			if once == "walk":
				_once_walk[okey] = true
			elif once == "fight":
				_once_fight[okey] = true
			_fire_order += 1
			_emit("fire", {"art": osrc, "order": _fire_order, "cause_i": ev.get("i", -1), "trigger": String(ev.k), "tile": ev.get("tile", -1)}, osrc)
			_depth += 1
			_apply(r, ev, osrc)
			_depth -= 1


func _match(r: Resource, ev: Dictionary) -> bool:
	var c: Dictionary = r.cond
	if String(r.effect) == "repop" and not c.has("cause"):
		if ev.get("cause", "") != "pass":
			return false
	for key in c:
		if not _check(String(key), c[key], ev):
			return false
	return true


func _color_at(tile: int) -> String:
	return board[tile].color if board.has(tile) else ""


## Artifact conditions on "red" match attack Gems only.
func _is_color(c: String, want) -> bool:
	return gem_color(c) == String(want)


func _check(key: String, want, ev: Dictionary) -> bool:
	var tile: int = ev.tile
	match key:
		"color":
			return _is_color(ev.get("color", _color_at(tile)), want)
		"tile":
			if want is String:
				match want:
					"flag": return flags.has(tile)
					"first": return tile == _route[0]
					"last": return tile == _route[_route.size() - 1]
				return false
			return tile == int(want)
		"dir":
			return ev.dir == (1 if want == "fwd" else -1)
		"nth":
			return ev.get("nth", -1) == int(want)
		"prev_tile":
			return _prev_tiles.has(tile) == want   # the tile held a Gem in the previous walk
		"every":
			return int(want) > 0 and ev.get("nth", 0) % int(want) == 0
		"cause":
			return ev.get("cause", "") == want
		"target":
			return ev.get("target", "") == want
		"kept", "temp":
			return ev.k == "walk_end" or ev.get(key, false) == want   # walk_end: per-Gem filter in keep_gems
		"neighbor":
			return _is_color(_color_at(tile - 1), want) or _is_color(_color_at(tile + 1), want)
		"before_flag":
			var ahead := false
			var ci := _route.find(tile)
			for f in flags:
				var fi := _route.find(f)
				if (fi > ci) if ev.dir == 1 else (fi >= 0 and fi < ci):
					ahead = true
			return ahead == want
		"flag_struck":
			return (_struck > 0) == want
		"tile_color":
			return _is_color(ev.get("tile_color", ""), want)
		"blocked_full":
			return (float(ev.get("block", 0)) >= float(ev.get("dmg", 0)) and ev.get("redirect", "") == "") == want
		"enemy_below_half":
			return (enemy_hp * 2 <= enemy_max) == want
		"repop_cause":
			return (ev.get("cause", "pass") != "pass") == want
		"has_neighbor":
			return (board.has(tile - 1) or board.has(tile + 1)) == want
		"tile_gte":
			return tile >= int(want)
		"nth_gte":
			return ev.get("nth", 0) >= int(want)
	return false


func _amt(v, ev: Dictionary) -> float:
	if v is String:
		return float(ev.get(v, 0))
	return float(v)


func _apply(r: Resource, ev: Dictionary, src: String) -> void:
	var a: Dictionary = r.args
	match String(r.effect):
		"damage":
			_hit("enemy", _amt(a.get("amount", 0), ev), src, src)
		"shield":
			_shield(roundi(_amt(a.get("amount", 0), ev)), src)
		"heal":
			hp = minf(max_hp, hp + _amt(a.get("amount", 0), ev))
			_emit("heal", {"amount": _amt(a.get("amount", 0), ev), "hp_after": hp}, src)
		"repop":
			var t: int = ev.tile if a.get("where", "same") == "same" else _route_next(ev.tile, ev.dir)
			if t >= 0 and t < N and board.has(t):
				_do_pop(t, src)
		"bounce":
			_bounce_req = true
		"reflect_strike":
			ev["redirect"] = "enemy"
			ev["mult"] = float(a.get("mult", 1.0))
		"keep_gems":
			var keep_t := -1   # "leftmost": only the Gem on the lowest tile stays
			for t in board:
				var g: Dictionary = board[t]
				if r.cond.has("kept") and g.kept != r.cond.kept:
					continue
				if r.cond.has("temp") and g.temp != r.cond.temp:
					continue
				if a.get("leftmost", false):
					if keep_t < 0 or t < keep_t:
						keep_t = t
					continue
				if a.get("rightmost", false):
					if keep_t < 0 or t > keep_t:
						keep_t = t
					continue
				g.life = int(a.get("walks", 1))
			if keep_t >= 0:
				board[keep_t].life = int(a.get("walks", 1))
		"spawn_gem":
			for t in N:
				if not board.has(t):
					board[t] = {"color": a.get("color", "red"), "life": 0, "kept": false, "temp": bool(a.get("temp", true))}
					_emit("spawn", {"tile": t, "color": a.get("color", "red")}, src)
					break
		"move_flag":
			# delta counts along the walking direction; the flag stays on the route, never past its end
			var fi := _route.find(flags[0])
			if src != "enemy" and _boss_is("drifter"):
				fi = -1   # this boss's flag cannot be pushed
			if fi >= 0 and (src == "enemy" or _flag_moves < int(a.get("max", 999))):
				var ni := clampi(fi + int(a.get("delta", 0)) * ev.dir, 0, _route.size() - 1)
				if ni != fi:
					if src != "enemy":
						_flag_moves += 1
					var from: int = flags[0]
					flags[0] = _route[ni]
					_emit("flag_move", {"from": from, "to": flags[0]}, src)
		"set_route":
			var mode := String(a.get("start", ""))
			if mode == "after_flag":
				var f: int = flags[0]
				var route: Array[int] = []
				for t in range(f + 1, N):
					route.append(t)
				for t in range(0, f + 1):
					route.append(t)
				_route = route
			elif mode == "reverse":
				var route: Array[int] = []
				for t in range(N - 1, -1, -1):
					route.append(t)
				_route = route
			elif mode == "odd_even":
				var route: Array[int] = []
				for t in range(0, N, 2):
					route.append(t)
				for t in range(1, N, 2):
					route.append(t)
				_route = route
		"gold":
			var amt := roundi(_amt(a.get("amount", 1), ev))
			if a.has("per"):
				amt = mini(int(a.get("max", 999)), gold / maxi(int(a.get("per", 1)), 1)) * amt
			if amt > 0:
				gold += amt
				run_gold_earned += amt
				_emit("gold", {"amount": amt, "total": gold}, src)
		"convert":
			ev["convert"] = String(a.get("to", "damage"))
		"boost":
			var b_amt := _amt(a.get("amount", 0), ev)
			if a.has("gold_per"):
				b_amt = float(mini(int(a.get("max", 999)), gold / maxi(1, int(a.get("gold_per", 5))))) * maxf(1.0, b_amt)
			ev["boost"] = float(ev.get("boost", 0.0)) + b_amt
		"burn":
			var b_add := roundi(_amt(a.get("amount", 1), ev))
			if b_add > 0:
				enemy_burn += b_add
				_emit("burn", {"amount": b_add, "total": enemy_burn}, src)
		"trigger_burn":
			if enemy_burn > 0:
				_tick_burn(src)
		"shield_burst":
			if _block > 0:
				_hit("enemy", float(_block) * float(a.get("mult", 1.0)), src, src)
		"add_stat":
			var s: String = a.get("stat", "")
			stats[s] = minf(float(a.get("max", 999999)), float(stats.get(s, 0.0)) + float(a.get("amount", 0)))
		_:
			pass   # set_route, convert, gold: phases 4-5
