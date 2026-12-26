extends Control
## Main view and run coordinator for ToBeyond.
## Layout construction, Balatro artifact tray, combat walk playback, and reward/shop flows
## live in dedicated submodules under scripts/ui/.

const Sim := preload("res://scripts/core/domino_sim.gd")
const Catalog := preload("res://scripts/core/domino_catalog.gd")
const Reward := preload("res://scripts/core/domino_reward.gd")
const Chaos := preload("res://scripts/core/domino_chaos.gd")
const FlatHP := preload("res://scripts/ui/flat_hp_bar.gd")
const FlatCharacter := preload("res://scripts/ui/flat_character.gd")
const CombatEnemy := preload("res://scripts/enemy/combat_enemy.gd")
const ArenaLayout := preload("res://scripts/ui/arena_layout.gd")
const CombatFX := preload("res://scripts/vfx/combat_effect.gd")
const ArenaHUD := preload("res://scripts/ui/arena_hud.gd")
const ArtifactTray := preload("res://scripts/ui/artifact_tray.gd")
const CombatPlayback := preload("res://scripts/ui/combat_playback.gd")
const RewardFlow := preload("res://scripts/ui/reward_flow.gd")

const MAX_SLOTS := 7
var SLOTS: int:
	get:
		return 5 + sim.vouchers.modifier("artifact_slots")
const MAX_STAGE := Sim.MAX_STAGE
const ARCH_TH := {"route": "เส้นทาง", "guard": "ป้องกัน", "ember": "ถ่าน", "blaze": "เปลวไฟ", "econ": "การค้า", "trace": "ร่องรอย", "burst": "ระเบิดพลัง"}
const RARITY_TH := {"common": "สามัญ", "uncommon": "พบน้อย", "rare": "หายาก"}
const N := Sim.N
const MAX_HAND := Sim.MAX_HAND
const HAND_D := 162.0
const HAND_STEP := 182.0
const HAND_Y := 868.0
const DECK_Y := 932.0
const DISCARD_Y := 944.0
const GO_Y := 924.0
const SLIDE_HIDE_DY := 220.0
const TILE := 142.0
const GAP := 16.0
const TAB_W := 66.0
const TAB_H := 60.0
const TAB_DY := -56.0
const FLAG_W := 76.0
const FLAG_H := 82.0
const FLAG_DY := -76.0
const ROW_Y := 656.0
const COMBAT_ROW_Y := 874.0
const BOARD_FRAME_DY := -90.0
const PREVIEW_H := 500.0
const COL := {
	"red": Color("#e5484d"), "redcrit": Color("#ff6a3d"),
	"blue": Color("#2f7fd6"), "orange": Color("#f08a24"),
	"red2": Color("#e5484d"), "redcrit2": Color("#ff6a3d"), "redburn": Color("#f05a28"), "redburn2": Color("#f05a28"), "blue2": Color("#2f7fd6"), "bluechain": Color("#38a8e8"), "bluechain2": Color("#38a8e8"),
}
const MAX_WALK_TIME := 6.0
const CARD_W := 86.0
const CARD_H := 122.0
const CARD_GAP := 14.0
const CARD_Y := 408.0
const CARD_X0 := 717.0
const COMBAT_CARD_Y := 640.0
const TRAY_PAD_X := 14.0
const TRAY_PAD_TOP := 10.0
const TRAY_PAD_BOT := 12.0
const FIRE_HOLD := 0.35
const FIRE_HOLD_MAX := 6.0
const HERO_HOME := ArenaLayout.HERO_RECT.position
const ENEMY_HOME := ArenaLayout.ENEMY_RECT.position

var hud := ArenaHUD.new()
var tray := ArtifactTray.new()
var playback := CombatPlayback.new()
var flow := RewardFlow.new()

var sim := Sim.new()
var sfx: Node
var stage: int = 1
var v_hp: float = 30.0
var v_max_hp: float = 30.0
var v_enemy_hp: int = 0
var v_enemy_max: int = 18
var v_strike: float = 8.0
var v_flag: int = 3
var v_flag2: int = -1
var v_gold: int = 0
var v_boss: Resource = null
var v_trace_power: Dictionary = {}
var trace_qa: String = ""
var flag_seen: bool = false
var v_board: Dictionary = {}
var hand: Array[String] = []
var selected: int = -1
var busy: bool = false
var over: bool = false

var slot_arr: Array = []
var slot_btns: Array[Button] = []
var slot_cards: Array = []
var martial_panels: Array[Panel] = []
var martial_triggered_ui: Dictionary = {}
var card_orders: Dictionary = {}
var fire_hold_used := 0.0
var tally: Dictionary = {}
var tally_lbl: Label
var speed_btn: Button
var last_cause := -1
var fired_arts: Dictionary = {}
var slot_sel: int = -1
var art_pop: Panel
var art_pop_l: Dictionary = {}
var joker_tray: Panel
var board_frame: TextureRect
var cards_lbl: Label
var _joker_time: float = 0.0
var reward_ui: Control

var hero: FlatCharacter
var enemy: FlatCharacter
var badge: Label
var _react_tw: Dictionary = {}

var tile_btns: Array[Button] = []
var tile_tabs: Array[Panel] = []
var tile_kept: Array[TextureRect] = []
var tile_prev: Array[Panel] = []
var tile_active_rings: Array[Panel] = []
var v_prev: Dictionary = {}
var _tex_cache: Dictionary = {}
var hand_btns: Array[Button] = []
var discard_btn: Button
var deck_btn: Button
var deck_ui: Control
var fire: Label
var flag: TextureRect
var flag2: TextureRect
var gold_lbl: Label
var boss_box: PanelContainer
var boss_icon_lbl: Label
var boss_name_lbl: Label
var boss_lbl: Label
var stage_lbl: Label
var enemy_lbl: Label
var enemy_bar: FlatHP
var intent_box: Panel
var intent_lbl: Label
var intent_slot_lbl: Label
var hp_lbl: Label
var hp_bar: FlatHP
var msg: Label
var go_btn: Button
var exec_badge: Label
var step_lbl: Label
var artifact_fx_lbl: Label
var combat_phase: bool = false
var active_tile: int = -1
var combat_step: int = 0
var combat_total_steps: int = 0
var _phase_tw: Tween
var _fx_callout_tw: Tween


func _ready() -> void:
	if _try_launch_lab():
		return
	sfx = preload("res://scripts/autoload/sfx_manager.gd").new()
	add_child(sfx)
	sim.rng.randomize()
	sim.map_rng.randomize()
	sim.voucher_rng.randomize()
	hud.build(self)
	hud.add_version_stamp(self)
	tray.start_arts(self)
	sim.start_fight(1)
	_setup_web_qa_fixtures()
	_sync()
	_new_turn()
	await _handle_web_debug_shop()
	if "--domino-smoke" in OS.get_cmdline_user_args():
		var t := Sim.new()
		t.start_fight(1)
		for d in Catalog.all():
			t.slots.append(d)
		t.place(0, "red")
		t.place(3, "blue")
		print("TB_DOMINO_OK artifacts=%d events=%d" % [Catalog.all().size(), t.run_walk().size()])
		get_tree().quit()


func _try_launch_lab() -> bool:
	var labs := [
		["--combat-fx-lab", "combatfx", "res://scripts/labs/combat_fx_lab.gd"],
		["--asset-lab", "assets", "res://scripts/labs/asset_lab.gd"],
		["--vfx-lab", "vfx", "res://scripts/labs/vfx_lab.gd"],
	]
	for entry in labs:
		var enabled: bool = entry[0] in OS.get_cmdline_user_args()
		if OS.has_feature("web"):
			enabled = enabled or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s') === '1'" % entry[1], true))
		if enabled:
			add_child(load(entry[2]).new())
			hud.add_version_stamp(self)
			return true
	return false


func _setup_web_qa_fixtures() -> void:
	if not OS.has_feature("web"):
		return
	trace_qa = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('traceqa') || ''", true))
	if trace_qa == "gold":
		slot_arr[0] = Catalog.get_def("golden_trace")
		_apply_slots()
		sim.deck = ["blue", "blue", "blue", "blue"]
		for i in 20:
			sim.deck.append("orange")
		sim.max_hp = 100.0
		sim.hp = 100.0
		Engine.time_scale = 3.0
		_speed_label()
	if trace_qa in ["gold", "shop"]:
		var qa_label := _card_label(self, 22, Vector2(20, 90), Vector2(320, 38), HORIZONTAL_ALIGNMENT_LEFT)
		qa_label.text = "QA FIXTURE: " + trace_qa.to_upper()


func _handle_web_debug_shop() -> void:
	if not (OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shop') === '1'", true))):
		return
	sim.gold = 30
	v_gold = 30
	_refresh()
	await _shop()
	if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('mapqa') === '1'", true)):
		stage = 2
		var next_plan := sim.plan(stage)
		await _blinds(stage)
		hand = []
		sim.start_fight(stage, next_plan.boss, next_plan.kind)
		_new_turn()
	else:
		_refresh()


func _process(delta: float) -> void:
	tray.process_hover(self, delta)


func _sync() -> void:
	v_hp = sim.hp
	v_max_hp = sim.max_hp
	v_enemy_hp = sim.enemy_hp
	v_enemy_max = sim.enemy_max
	v_strike = sim.strike_dmg
	v_flag = sim.flags[0]
	v_flag2 = sim.flags[1] if sim.flags.size() > 1 else -1
	v_gold = sim.gold
	v_boss = sim.boss
	flag_seen = false
	v_board = sim.board.duplicate(true)
	v_prev = sim.last_tiles().duplicate()
	v_trace_power.clear()
	for tile in v_prev:
		var power: int = sim.last_trace_power(tile)
		if power > 0:
			v_trace_power[tile] = power


func _new_turn() -> void:
	hero.stop_pose()
	enemy.stop_pose()
	(enemy as CombatEnemy).select_stage(stage)
	playback.badge_show(self, sim.block())
	hand = sim.deal_hand(hand)
	selected = -1
	busy = false
	martial_triggered_ui.clear()
	msg.text = ""
	_sync()
	hud.set_combat_phase(self, false)
	_refresh()
	if trace_qa == "gold" and OS.has_feature("web"):
		var state := {"walk": sim.walk_no, "gold": v_gold, "trace": int(v_trace_power.get(0, 0)), "label": tile_btns[0].text, "frame": tile_prev[0].visible, "hand": hand, "owned": sim.gold_trace_cap() > 0}
		JavaScriptBridge.eval("document.documentElement.dataset.tbTrace = " + JSON.stringify(JSON.stringify(state)), true)


func _smoke() -> bool:
	return v_boss != null and v_boss.rule == &"smoke"


func _refresh() -> void:
	stage_lbl.text = "ด่าน %d" % stage
	gold_lbl.text = str(v_gold)
	enemy_lbl.text = "HP %d / %d" % [maxi(v_enemy_hp, 0), v_enemy_max]
	enemy_bar.max_value = v_enemy_max
	enemy_bar.value = maxi(v_enemy_hp, 0)
	var hidden := _smoke() and not flag_seen
	var where := "?" if hidden else ("%d, %d" % [v_flag + 1, v_flag2 + 1] if v_flag2 >= 0 else "%d" % (v_flag + 1))
	intent_lbl.text = "⚔ %d" % roundi(v_strike)
	intent_slot_lbl.text = "ช่อง %s" % where
	intent_box.tooltip_text = "ตีแรง %d ที่ช่อง %s" % [roundi(v_strike), where]
	var vr := (enemy as CombatEnemy).visual_rect() if enemy is CombatEnemy else Rect2(ENEMY_HOME, ArenaLayout.ENEMY_RECT.size)
	var bar_x := clampf(vr.get_center().x - enemy_bar.size.x * 0.5, 1320.0, 1650.0)
	var bar_y := clampf(vr.position.y - 48.0, 64.0, 368.0)
	enemy_bar.position = Vector2(bar_x, bar_y)
	enemy_lbl.position = enemy_bar.position
	var has_boss := v_boss != null
	var right_w := 194.0 if has_boss else intent_box.size.x
	var stack_x := clampf(vr.end.x + 12.0, 1674.0, 1908.0 - right_w)
	var stack_y := clampf(vr.position.y + (8.0 if has_boss else -6.0), 106.0, 320.0 if has_boss else 412.0)
	intent_box.position = Vector2(stack_x, stack_y)
	boss_box.visible = has_boss
	if has_boss:
		boss_icon_lbl.text = v_boss.icon
		boss_name_lbl.text = v_boss.name_th
		boss_lbl.text = v_boss.text_th
		boss_box.tooltip_text = "%s %s\n%s" % [v_boss.icon, v_boss.name_th, v_boss.text_th]
		boss_box.size = Vector2(194, 0)
		boss_box.reset_size()
		boss_box.position = Vector2(stack_x, intent_box.position.y + intent_box.size.y + 10.0)
	else:
		boss_lbl.text = ""
	hp_lbl.text = "HP %d / %d" % [roundi(maxf(v_hp, 0.0)), roundi(v_max_hp)]
	hp_bar.max_value = v_max_hp
	hp_bar.value = maxf(v_hp, 0.0)
	for i in N:
		var g: Dictionary = v_board.get(i, {})
		var c: String = g.get("color", "")
		tile_btns[i].text = _gem_text(c).replace("\n", " ") if c != "" else ""
		var mark_color: String = v_prev.get(i, "")
		var power: int = v_trace_power.get(i, 0)
		if power > 0 and c != "" and Sim.gem_color(mark_color) == Sim.gem_color(c):
			tile_btns[i].text += " · +%d" % power
		if c == "" and power > 0:
			tile_btns[i].text = "✦ +%d" % power
			tile_btns[i].add_theme_color_override("font_color", _gem_col(mark_color).lightened(0.35))
		else:
			tile_btns[i].remove_theme_color_override("font_color")
		tile_btns[i].tooltip_text = ("รอยเดิม %s +%d · ใช้ Gem ชนิดเดิมเพื่อรับโบนัส" % [Sim.gem_color(mark_color), power]) if power > 0 else ""
		_style_tile(i, c, c != "" and g.get("kept", false))
	var hx := 960.0 - (hand.size() * HAND_STEP - (HAND_STEP - HAND_D)) * 0.5
	for i in hand_btns.size():
		hand_btns[i].visible = (not combat_phase) and i < hand.size()
		if i >= hand.size():
			continue
		hand_btns[i].position.x = hx + i * HAND_STEP
		var c: String = hand[i]
		hand_btns[i].text = ""
		hand_btns[i].tooltip_text = _hand_text(c) if c != "" else ""
		hand_btns[i].disabled = c == "" or busy
		_style_diamond(hand_btns[i], c, i == selected)
	for i in tile_tabs.size():
		var lit := not hidden and (i == v_flag or i == v_flag2)
		tile_tabs[i].visible = (not lit) and not combat_phase
	if _phase_tw == null or not _phase_tw.is_valid() or not _phase_tw.is_running():
		flag.position = hud.flag_target_pos(self, v_flag)
		flag.scale = hud.flag_target_scale()
		if v_flag2 >= 0:
			flag2.position = hud.flag_target_pos(self, v_flag2)
			flag2.scale = hud.flag_target_scale()
	flag.visible = not hidden
	flag2.visible = v_flag2 >= 0 and not hidden
	go_btn.disabled = busy or over or sim.board.is_empty()
	hud.flat_text(discard_btn, "ทิ้ง (%d)" % sim.discards_left)
	discard_btn.disabled = busy or over or selected < 0 or sim.discards_left <= 0
	hud.flat_text(deck_btn, "สำรับ\n%d / %d" % [sim.deck.size(), _deck_total()])
	deck_btn.disabled = busy or over
	_refresh_slots()
	hud.refresh_martial_slots(self)


func _gem_col(c: String) -> Color:
	var p := Chaos.parse_gem(c)
	var base: String = String(p.get("base", ""))
	if base == "red" and (bool(p.get("crit", false)) or bool(p.get("burn", false))):
		return Color("#ff6a3d")
	if base == "blue" and bool(p.get("chain", false)):
		return Color("#38a8e8")
	return COL.get(base, Color("#2a2438"))


func _gem_text(c: String) -> String:
	var p := Chaos.parse_gem(c)
	if p.is_empty():
		return ""
	var lv: int = int(p.lv)
	var star := " ⭐" if lv >= 2 else ""
	var head := ("🪙 +%d%s" % [Sim.COIN_GEM * lv, star]) if p.base == "orange" else (("⚔ %d%s" % [Sim.RED_DMG * lv, star]) if p.base == "red" else ("🛡 %d%s" % [Sim.BLUE_BLOCK * lv, star]))
	var tags: Array[String] = []
	if p.crit:
		tags.append("⚡")
	if p.burn:
		tags.append("🔥")
	if p.chain:
		tags.append("⛓")
	return head if tags.is_empty() else ("%s\n%s" % [head, " ".join(tags)])


func _gem_tex(c: String) -> Texture2D:
	var p := Chaos.parse_gem(c)
	if p.is_empty():
		return null
	var lv2 := int(p.lv) >= 2
	if p.base == "orange":
		return _tex("res://assets/flat-vector-derived/gems/gem-orange.svg")
	if p.base == "red":
		if p.crit or p.burn:
			return _tex("res://assets/flat-vector-derived/gems/gem-redcrit2.svg" if lv2 else "res://assets/flat-vector-derived/gems/gem-redcrit.svg")
		return _tex("res://assets/flat-vector-derived/gems/gem-red2.svg" if lv2 else "res://assets/flat-vector/gem-red.svg")
	if p.base == "blue":
		return _tex("res://assets/flat-vector-derived/gems/gem-blue2.svg" if lv2 else "res://assets/flat-vector/gem-blue.svg")
	return null


func _is_lv2(c: String) -> bool:
	return int(Chaos.parse_gem(c).get("lv", 1)) >= 2


func _style_tile(i: int, c: String, kept: bool) -> void:
	tile_btns[i].size = Vector2(TILE, TILE)
	var hidden := _smoke() and not flag_seen
	var threatened := not hidden and (i == v_flag or i == v_flag2)
	var sb := hud.flat_style(self, "slot-threat.svg" if threatened else "slot-normal.svg")
	for state in ["normal", "hover", "pressed", "disabled"]:
		tile_btns[i].add_theme_stylebox_override(state, sb)
	var gtex := _gem_tex(c)
	var gs: TextureRect = tile_btns[i].get_meta("gem")
	gs.texture = gtex
	gs.visible = gtex != null
	var tile_lv2: Label = tile_btns[i].get_meta("lv2_mark")
	tile_lv2.visible = gtex != null and _is_lv2(c)
	var gl: Label = tile_btns[i].get_meta("gem_lbl")
	gl.text = tile_btns[i].text.replace(" คริ 1/3", "")
	gl.visible = gtex != null
	if gtex != null:
		tile_btns[i].add_theme_color_override("font_color", Color(0, 0, 0, 0))
		tile_btns[i].add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	else:
		tile_btns[i].add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tile_kept[i].visible = kept
	var trace_label: Label = tile_btns[i].get_meta("trace_label")
	var power: int = v_trace_power.get(i, 0)
	trace_label.visible = c == "" and power > 0
	if trace_label.visible:
		trace_label.text = "+%d" % power
		trace_label.add_theme_color_override("font_color", _gem_col(String(v_prev[i])).lightened(0.35))
		tile_btns[i].add_theme_color_override("font_color", Color.TRANSPARENT)
		tile_btns[i].add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	tile_prev[i].visible = power > 0
	if power > 0:
		var psb := StyleBoxFlat.new()
		var pc: Color = _gem_col(String(v_prev[i]))
		psb.bg_color = Color(pc.r, pc.g, pc.b, 0.14)
		psb.set_border_width_all(6)
		psb.border_color = pc.lightened(0.15)
		psb.set_corner_radius_all(14)
		tile_prev[i].add_theme_stylebox_override("panel", psb)


func _hand_text(c: String) -> String:
	var p := Chaos.parse_gem(c)
	if p.is_empty():
		return ""
	var lv: int = int(p.lv)
	var star := "⭐" if lv >= 2 else ""
	var txt := ("🪙 +%d%s" % [Sim.COIN_GEM * lv, star]) if p.base == "orange" else (("⚔ %d%s" % [Sim.RED_DMG * lv, star]) if p.base == "red" else ("🛡 %d%s" % [Sim.BLUE_BLOCK * lv, star]))
	var tags := ""
	if p.crit:
		tags += " ⚡"
	if p.burn:
		tags += " 🔥"
	if p.chain:
		tags += " ⛓"
	txt += tags
	if p.trace:
		txt += " · รอย +2"
	return txt


func _style_diamond(b: Button, c: String, picked: bool) -> void:
	var e := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, e)
	var dia: Polygon2D = b.get_meta("dia")
	var rim: Line2D = b.get_meta("rim")
	dia.color = _gem_col(c) if c != "" else Color("#2a2438")
	var spr: TextureRect = b.get_meta("spr")
	var tex := _gem_tex(c)
	spr.texture = tex
	spr.visible = tex != null
	var mark: Label = b.get_meta("trace_mark")
	mark.text = "รอย +2" if sim.trace_enabled(c) else "รอยล็อก"
	mark.visible = c.ends_with(Chaos.TRACE_SUFFIX)
	var lv2 := _is_lv2(c) and tex != null
	b.get_meta("lv2_mark").visible = lv2
	b.get_meta("rim_lv2").visible = lv2 and not picked
	dia.visible = false
	rim.visible = picked and tex != null
	rim.show_behind_parent = false
	rim.default_color = Color("#ffd966") if picked else Color(1, 1, 1, 0.3)
	rim.width = 8.0 if picked else 3.0
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))


func _on_hand(i: int) -> void:
	if busy or hand[i] == "":
		return
	selected = -1 if selected == i else i
	sfx.play("place", 1.2, -8.0)
	_refresh()


func _deck_total() -> int:
	return Chaos.deck_total(sim)


func _on_discard() -> void:
	if busy or over or selected < 0 or hand[selected] == "":
		return
	var n := sim.discard_card(hand[selected])
	if n == "-":
		return
	hand[selected] = n
	selected = -1
	sfx.play("place", 0.8, -8.0)
	_refresh()


func _on_tile(t: int) -> void:
	if busy or over:
		return
	if sim.board.has(t):
		var c := sim.take(t)
		if c != "":
			for i in hand.size():
				if hand[i] == "":
					hand[i] = c
					break
	elif selected >= 0:
		sim.place(t, hand[selected])
		hand[selected] = ""
		selected = -1
		sfx.play("place")
		v_board = sim.board.duplicate(true)
		playback.pop(self, tile_btns[t], 1.15)
	v_board = sim.board.duplicate(true)
	_refresh()


func _on_go() -> void:
	if busy or over or sim.board.is_empty():
		return
	busy = true
	selected = -1
	v_board = sim.board.duplicate(true)
	_refresh()
	await _play_walk(sim.run_walk())


func _win() -> void:
	sfx.play("win")
	var bonus := sim.hp_bonus()
	var hp_left := sim.hp
	var gold_before := sim.gold
	var coins := sim.claim_win()
	v_gold = sim.gold
	msg.text = "ชนะด่าน %d! +%d 🪙 (เลือดเหลือ +%d)" % [stage, coins, bonus]
	_refresh()
	await get_tree().create_timer(1.1).timeout
	if stage >= MAX_STAGE:
		over = true
		msg.text = "ผ่านครบ %d ด่าน! 🎉" % MAX_STAGE
		_refresh()
		flow.run_end(self, true)
		return
	msg.text = ""
	await _summary(hp_left, bonus, coins, gold_before)
	if sim.kind == "elite":
		await _reward(Reward.offer(sim))
	await _shop()
	stage += 1
	var next_plan := sim.plan(stage)
	await _blinds(stage)
	hand = []
	sim.start_fight(stage, next_plan.boss, next_plan.kind)
	_new_turn()


func _lose() -> void:
	over = true
	sfx.play("lose")
	msg.text = "แพ้ที่ด่าน %d · แตะเพื่อเริ่มใหม่" % stage
	flow.run_end(self, false)


func _restart_button() -> void:
	var b := Button.new()
	b.text = "เริ่มใหม่"
	b.position = Vector2(810, 700)
	b.size = Vector2(300, 100)
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(func(): get_tree().reload_current_scene())
	add_child(b)


# Thin delegates preserving the view contract for tests and sibling UI modules.
func _tex(path: String) -> Texture2D: return hud.tex(self, path)
func _card_label(parent: Control, size_px: int, pos: Vector2, sz: Vector2, align: int) -> Label: return hud.card_label(parent, size_px, pos, sz, align)
func _speed_label() -> void: hud.speed_label(self)
func _artifact_icon(id: String) -> Texture2D: return tray.artifact_icon(self, id)
func _artifact_style(rarity: String) -> StyleBoxTexture: return tray.artifact_style(self, rarity)
func _on_slot(i: int) -> void: tray.on_slot(self, i)
func _apply_slots() -> void: tray.apply_slots(self)
func _refresh_slots() -> void: tray.refresh_slots(self)
func _card_fire(art: String, order: int) -> void: tray.card_fire(self, art, order)
func _cards_reset() -> void: tray.cards_reset(self)
func _fx_local(point: Vector2) -> Vector2: return playback.fx_local(self, point)
func _strike_fx(_t: int, kind: String) -> Vector2: return playback.strike_fx(self, _t, kind)
func _impact(at: Vector2, tint: Color, shield: bool = false) -> void: playback.impact(self, at, tint, shield)
func _play_walk(evs: Array) -> void: await playback.play_walk(self, evs)
func _make_card(parent: Control, pos: Vector2, sz: Vector2, data: Dictionary) -> Dictionary: return flow.make_card(self, parent, pos, sz, data)
func _art_info(d: Resource, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary: return flow.art_info(self, d, foot, act, ok, cb)
func _chaos_info(cc: Dictionary, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary: return flow.chaos_info(cc, foot, act, ok, cb)
func _blind_text(s: int) -> String: return flow.blind_text(self, s)
func _blinds(first: int) -> void: await flow.blinds(self, first)
func _summary(hp_left: float, bonus: int, coins: int, gold_before: int) -> void: await flow.summary(self, hp_left, bonus, coins, gold_before)
func _reward(offers: Array) -> void: await flow.reward(self, offers)
func _shop() -> void: await flow.shop(self)
func _open_deck() -> void: flow.open_deck(self)
