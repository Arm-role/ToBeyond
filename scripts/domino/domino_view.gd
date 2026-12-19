extends Control
## Domino Run view (docs/domino/phase-3.md). All rules live in DominoSim; this
## node only draws: a walk is replayed from the sim's event list (_play_walk).
## HP, shield and the Gems on the row come from event fields during playback
## (v_* values), never from the sim's live state.
## This is the main scene.

const Sim := preload("res://scripts/domino/domino_sim.gd")
const Catalog := preload("res://scripts/domino/domino_catalog.gd")
const Reward := preload("res://scripts/domino/domino_reward.gd")
const Shop := preload("res://scripts/domino/domino_shop.gd")
const Chaos := preload("res://scripts/domino/domino_chaos.gd")
const FlatHP := preload("res://scripts/visual/flat_hp_bar.gd")
const FlatCharacter := preload("res://scripts/visual/flat_character.gd")
const CombatEnemy := preload("res://scripts/visual/combat_enemy.gd")
const ArenaLayout := preload("res://scripts/visual/arena_layout.gd")
const CombatFX := preload("res://scripts/vfx/combat_effect.gd")
const ChargeOrb := preload("res://scripts/vfx/charge_orb.gd")
const BeamFX := preload("res://scripts/vfx/laser_beam.gd")
const MAX_SLOTS := 7
var SLOTS: int:
	get:
		return 5 + sim.vouchers.modifier("artifact_slots")
const MAX_STAGE := Sim.MAX_STAGE
const ARCH_TH := {"route": "เส้นทาง", "guard": "ป้องกัน", "ember": "ถ่าน", "blaze": "เปลวไฟ"}
const RARITY_TH := {"common": "สามัญ", "uncommon": "พบน้อย", "rare": "หายาก"}
const N := Sim.N
const MAX_HAND := Sim.MAX_HAND
const HAND_D := 162.0   # diamond hand card: side of the square it fits in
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
const ROW_Y := 656.0       # planning timeline Y
const COMBAT_ROW_Y := 874.0
const BOARD_FRAME_DY := -90.0
const PREVIEW_H := 500.0   # top half: the fight preview (same split as the main game)
const COL := {"red": Color("#e5484d"), "redcrit": Color("#ff6a3d"), "blue": Color("#2f7fd6"), "orange": Color("#f08a24"),
	"red2": Color("#b81d26"), "redcrit2": Color("#d9481a"), "blue2": Color("#1c55b3")}   # Lv2 Gems: deeper tone of the Lv1 colour
const MAX_WALK_TIME := 6.0   # fireball travel budget per walk (strike pauses do not count); slow on purpose, the eye follows step by step

var sim := Sim.new()
var sfx: Node
var stage: int = 1
# Shown values: synced from the sim between walks, set from event fields while a walk plays.
var v_hp: float = 30.0
var v_max_hp: float = 30.0
var v_enemy_hp: int = 0
var v_enemy_max: int = 18
var v_strike: float = 8.0
var v_flag: int = 3
var v_flag2: int = -1               # second flag (twin-flag boss), -1 = none
var v_gold: int = 0
var v_boss: Resource = null
var v_trace_power: Dictionary = {} # previous walk trace power
var trace_qa: String = "" # explicit web QA fixture only
var flag_seen: bool = false         # smoke boss: a flag is revealed once the fireball is within 2 tiles
var v_board: Dictionary = {}        # tile -> {color, kept, ...}
var hand: Array[String] = []        # "" = slot already placed
var selected: int = -1
var busy: bool = false
var over: bool = false

var slot_arr: Array = []            # SLOTS entries, null = empty; sim.slots = the non-null ones in order
var slot_btns: Array[Button] = []
var slot_cards: Array = []          # per slot: {icon, name, sub, badge} labels drawn on the card
var card_orders: Dictionary = {}    # artifact id -> fire orders seen in this walk
var fire_hold_used := 0.0
var tally: Dictionary = {}   # this walk's damage to the enemy per source ("base" or artifact id), in order of first hit
var tally_lbl: Label
var speed_btn: Button
var last_cause := -1   # `cause_i` of the previous fire: same value = the same pop
var fired_arts: Dictionary = {}   # artifacts that already fired in this walk
const RARITY_COL := {"common": "#8aa0b8", "uncommon": "#6fd08c", "rare": "#ffcf5a"}
const CARD_W := 86.0           # Balatro-style playing-card proportions (~5:7)
const CARD_H := 122.0
const CARD_GAP := 14.0
const CARD_Y := 408.0
const CARD_X0 := 717.0
const COMBAT_CARD_Y := 640.0
const TRAY_PAD_X := 14.0
const TRAY_PAD_TOP := 10.0
const TRAY_PAD_BOT := 12.0
const FIRE_HOLD := 0.35        # pause per artifact trigger so the order can be followed
const FIRE_HOLD_MAX := 6.0     # total pause per walk
var slot_sel: int = -1              # slot picked for a swap (tap two slots to swap them)
var art_pop: Panel
var art_pop_l: Dictionary = {}
var joker_tray: Panel
var board_frame: TextureRect
var cards_lbl: Label
var _joker_time: float = 0.0
var reward_ui: Control

# Characters: staged beside the row. Reactions always tween to/from these fixed
# home positions (never relative), so rapid pops cannot make them drift.
const HERO_HOME := ArenaLayout.HERO_RECT.position
const ENEMY_HOME := ArenaLayout.ENEMY_RECT.position
var hero: FlatCharacter
var enemy: FlatCharacter
var badge: Label
var _react_tw: Dictionary = {}

var tile_btns: Array[Button] = []
var tile_tabs: Array[Panel] = []   # frame above each tile: where the enemy's attack flag can stand
var tile_kept: Array[TextureRect] = []
var tile_prev: Array[Panel] = []      # trace of the previous round: a Gem was placed on this tile
var tile_active_rings: Array[Panel] = []
var v_prev: Dictionary = {}
var _tex_cache: Dictionary = {}   # path -> Texture2D / StyleBoxTexture (null = missing art)
var hand_btns: Array[Button] = []
var discard_btn: Button
var deck_btn: Button
var deck_ui: Control
var fire: Label
var flag: TextureRect
var flag2: TextureRect
var gold_lbl: Label
var boss_lbl: Label
var stage_lbl: Label
var enemy_lbl: Label
var enemy_bar: FlatHP
var intent_lbl: Label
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


## Tab frame over a tile. `lit` = the enemy's flag stands here.
func _tab_style(_lit: bool) -> StyleBoxTexture:
	return _flat_style("flag-normal.svg")


func _flat_style(file: String) -> StyleBoxTexture:
	var key := "flat_style_" + file
	if not _tex_cache.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = _tex("res://assets/flat-vector/" + file)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			sb.set_content_margin(side, 0.0)
		_tex_cache[key] = sb
	return _tex_cache[key] as StyleBoxTexture


func _flat_picture(file: String, box: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = _tex("res://assets/flat-vector/" + file)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = box.position
	pic.size = box.size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func _flat_control(b: Button, prefix: String, area: Rect2, fs: int, tint: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _flat_style(prefix + "-" + state + ".svg"))
	var label := Label.new()
	label.position = area.position
	label.size = area.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(label)
	b.set_meta("flat_label", label)
	b.text = ""


func _flat_text(b: Button, value: String) -> void:
	var label: Label = b.get_meta("flat_label")
	label.text = value
	b.tooltip_text = value


func _ready() -> void:
	var combat_fx_mode := "--combat-fx-lab" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		combat_fx_mode = combat_fx_mode or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('combatfx') === '1'", true))
	if combat_fx_mode:
		add_child(preload("res://scripts/vfx/combat_fx_lab.gd").new())
		_add_version_stamp()
		return
	var asset_mode := "--asset-lab" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		asset_mode = asset_mode or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('assets') === '1'", true))
	if asset_mode:
		add_child(preload("res://scripts/visual/asset_lab.gd").new())
		_add_version_stamp()
		return
	var lab_mode := "--vfx-lab" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		lab_mode = lab_mode or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('vfx') === '1'", true))
	if lab_mode:
		var lab := preload("res://scripts/vfx/vfx_lab.gd").new()
		add_child(lab)
		_add_version_stamp()
		return
	sfx = preload("res://scripts/sfx_manager.gd").new()
	add_child(sfx)
	sim.rng.randomize()
	sim.map_rng.randomize()
	_build()
	_add_version_stamp()
	_start_arts()
	sim.start_fight(1)
	if OS.has_feature("web"):
		trace_qa = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('traceqa') || ''", true))
		if trace_qa == "gold":
			# Test-only deck composition and HP; actual rules and inputs.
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
	_sync()
	_new_turn()
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("['1','legacy'].includes(new URLSearchParams(location.search).get('shop'))", true)):
		sim.gold = 30   # debug: ?shop=1 opens the shop at once with 30 coins
		v_gold = 30
		_refresh()
		await _shop()
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('mapqa') === '1'", true)):
			# Explicit QA entry: bypass stage 1 combat only; real shop, map and stage 2 entry.
			stage = 2
			var next_plan := sim.plan(stage)
			await _blinds(stage)
			hand = []
			sim.start_fight(stage, next_plan.boss, next_plan.kind)
			_new_turn()
		else:
			_refresh() # existing shop debug returns to the current fight
	if "--domino-smoke" in OS.get_cmdline_user_args():
		# Headless check (build.sh --check): catalog loads, a walk with every artifact runs.
		var t := Sim.new()
		t.start_fight(1)
		for d in Catalog.all():
			t.slots.append(d)
		t.place(0, "red")
		t.place(3, "blue")
		print("TB_DOMINO_OK artifacts=%d events=%d" % [Catalog.all().size(), t.run_walk().size()])
		get_tree().quit()


## Bottom-right version stamp (same as the main game): project version + build commit.
func _speed_label() -> void:
	_flat_text(speed_btn, "×%d" % roundi(Engine.time_scale))


func _add_version_stamp() -> void:
	var text: String = "v%s" % ProjectSettings.get_setting("application/config/version", "0.0.0")
	if FileAccess.file_exists("res://build_info.txt"):
		var info := FileAccess.get_file_as_string("res://build_info.txt").strip_edges()
		if info != "":
			text += " · " + info
	var lbl := Label.new()
	lbl.name = "VersionStamp"
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 4000
	lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(lbl)


func _label(text: String, size: int, pos: Vector2, w: float = 600.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.position = pos
	l.size = Vector2(w, size * 1.6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## Rounded outline frame (wireframe boxes); clicks pass through.
func _frame(r: Rect2, radius: int = 12, bw: int = 3, bg: Color = Color(0, 0, 0, 0.25), border: Color = Color("#8a7fb0")) -> Panel:
	var pn := Panel.new()
	pn.position = r.position
	pn.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	pn.add_theme_stylebox_override("panel", sb)
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pn)
	return pn


func _char(kind: String, home: Vector2) -> FlatCharacter:
	var actor: FlatCharacter = CombatEnemy.new() if kind == "enemy" else FlatCharacter.new()
	actor.name = "FlatHero" if kind == "hero" else "FlatEnemy"
	actor.position = home
	actor.size = ArenaLayout.HERO_RECT.size if kind == "hero" else ArenaLayout.ENEMY_RECT.size
	actor.pivot_offset = actor.size * Vector2(0.5, 1.0)
	actor.configure(kind)
	actor.enable_idle(FlatCharacter.live_idle_allowed())
	add_child(actor)
	return actor

func _bar(pos: Vector2, side: String, w: float) -> FlatHP:
	var bar := FlatHP.new()
	bar.position = pos
	bar.size = Vector2(w, 54)
	bar.configure(side)
	add_child(bar)
	return bar

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#171320")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Top half: fight preview. Bottom half: the game you play.
	var pv := Panel.new()
	pv.position = Vector2.ZERO
	pv.size = Vector2(1920, PREVIEW_H)
	var pvs := StyleBoxFlat.new()
	pvs.bg_color = Color("#241d3a")
	pvs.border_color = Color("#c9a24b")
	pvs.border_width_bottom = 5
	pv.add_theme_stylebox_override("panel", pvs)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pv)
	# Approved environment is a static underlay. HUD and character logic stay legacy.
	pv.hide()
	var arena := _flat_picture("environment.svg", Rect2(0, 0, 1920, 1080))
	arena.name = "FlatArena"
	add_child(arena)
	# Layout follows A3.3 Floating Artifact UX: top center remains open for combat VFX.
	add_child(_flat_picture("stage.svg", Rect2(180, 20, 214, 56)))
	stage_lbl = _card_label(self, 24, Vector2(254, 20), Vector2(118, 56), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_flat_picture("intent.svg", Rect2(1510, 86, 378, 52)))
	intent_lbl = _card_label(self, 21, Vector2(1588, 86), Vector2(276, 52), HORIZONTAL_ALIGNMENT_CENTER)
	enemy_bar = _bar(Vector2(1379, 198), "enemy", 246.0)
	enemy_bar.size = Vector2(246.0, 36.0)
	enemy_lbl = _card_label(self, 20, Vector2(1379, 198), Vector2(246, 36), HORIZONTAL_ALIGNMENT_CENTER)
	hp_bar = _bar(Vector2(290, 198), "hero", 246.0)
	hp_bar.size = Vector2(246.0, 36.0)
	hp_lbl = _card_label(self, 20, Vector2(290, 198), Vector2(246, 36), HORIZONTAL_ALIGNMENT_CENTER)
	for l in [enemy_lbl, hp_lbl]:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
	var frame_w := 1410.0
	var frame_x := 960.0 - 691.0 * (frame_w / 1390.0)
	# Board frame surrounds the 8-slot timeline and slides down with it in Combat Phase.
	board_frame = _flat_picture("board-frame.svg", Rect2(frame_x, ROW_Y + BOARD_FRAME_DY, frame_w, 294.0))
	board_frame.name = "FlatBoardFrame"
	board_frame.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(board_frame)
	for i in N:
		var b := Button.new()
		b.position = _tile_plan_pos(i)
		b.custom_minimum_size = Vector2(TILE, TILE)
		b.size = Vector2(TILE, TILE)
		b.clip_text = true
		b.pivot_offset = b.size * 0.5
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_constant_override("outline_size", 8)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.pressed.connect(_on_tile.bind(i))
		add_child(b)
		tile_btns.append(b)
		var gs := TextureRect.new()
		gs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gs.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gs.size = Vector2(TILE - 28.0, TILE - 22.0)
		gs.position = Vector2(14, 13)
		b.add_child(gs)
		b.set_meta("gem", gs)
		var tile_lv2 := _card_label(b, 12, Vector2(TILE - 44.0, TILE - 25.0), Vector2(38, 20), HORIZONTAL_ALIGNMENT_CENTER)
		tile_lv2.text = "Lv2"
		var lv2_sb := StyleBoxFlat.new()
		lv2_sb.bg_color = Color("#1a1428")
		lv2_sb.set_border_width_all(2)
		lv2_sb.border_color = Color("#ffd94a")
		lv2_sb.set_corner_radius_all(6)
		tile_lv2.add_theme_stylebox_override("normal", lv2_sb)
		tile_lv2.add_theme_color_override("font_color", Color("#ffe373"))
		tile_lv2.visible = false
		b.set_meta("lv2_mark", tile_lv2)
		var gl := Label.new()   # value text over the sprite (the button's own text would sit under it)
		gl.size = Vector2(TILE - 24.0, 28.0)   # score strip just below the tile (outside it), black background
		gl.position = Vector2(12, TILE + 4.0)
		gl.clip_text = true
		var gbg := StyleBoxFlat.new()
		gbg.bg_color = Color(0.06, 0.05, 0.10, 0.88)
		gbg.set_corner_radius_all(8)
		gl.add_theme_stylebox_override("normal", gbg)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gl.add_theme_font_size_override("font_size", 20)
		gl.add_theme_constant_override("outline_size", 6)
		gl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		b.add_child(gl)
		b.set_meta("gem_lbl", gl)
		var active_ring := Panel.new()
		active_ring.position = Vector2(-4, -4)
		active_ring.size = Vector2(TILE + 8.0, TILE + 8.0)
		active_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ar_sb := StyleBoxFlat.new()
		ar_sb.bg_color = Color(1.0, 0.86, 0.35, 0.18)
		ar_sb.set_border_width_all(6)
		ar_sb.border_color = Color("#ffd966")
		ar_sb.set_corner_radius_all(18)
		active_ring.add_theme_stylebox_override("panel", ar_sb)
		active_ring.visible = false
		b.add_child(active_ring)
		tile_active_rings.append(active_ring)
		var tab := Panel.new()
		tab.position = Vector2(b.position.x + (TILE - TAB_W) * 0.5, ROW_Y + TAB_DY)
		tab.size = Vector2(TAB_W, TAB_H)
		tab.z_index = 2
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tab.add_theme_stylebox_override("panel", _tab_style(false))
		add_child(tab)
		tile_tabs.append(tab)
		var n := Label.new()
		n.text = str(i + 1)
		n.add_theme_font_size_override("font_size", 20)   # sits in the art's top-left circle
		n.add_theme_color_override("font_color", Color("#F0CF86"))
		n.position = Vector2(13.0, 11.0)
		n.size = Vector2(28, 32)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		var k := TextureRect.new()   # kept marker (gold emblem)
		k.texture = _tex("res://assets/emblems/emblem_n_gold.svg")
		k.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		k.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		k.position = Vector2(TILE - 52.0, 6)
		k.size = Vector2(46, 46)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.visible = false
		b.add_child(k)
		tile_kept.append(k)
		var prev_frm := Panel.new()   # previous-round trace: an empty frame in the colour of the Gem that was placed
		prev_frm.position = Vector2(5, 5)
		prev_frm.size = Vector2(TILE - 10.0, TILE - 10.0)
		prev_frm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prev_frm.visible = false
		b.add_child(prev_frm)
		tile_prev.append(prev_frm)
		var trace_label := Label.new()
		trace_label.position = Vector2(0, TILE - 51.0)
		trace_label.size = Vector2(TILE, 44)
		trace_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		trace_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		trace_label.add_theme_font_size_override("font_size", 36)
		trace_label.add_theme_color_override("font_outline_color", Color("#171222"))
		trace_label.add_theme_constant_override("outline_size", 7)
		trace_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trace_label.hide()
		b.add_child(trace_label)
		b.set_meta("trace_label", trace_label)
	hero = _char("hero", HERO_HOME)
	enemy = _char("enemy", ENEMY_HOME)
	badge = _label("", 42, HERO_HOME + Vector2(70, 8), 200.0)
	badge.z_index = 8
	badge.visible = false
	badge.pivot_offset = Vector2(100, 40)
	flag = _flat_picture("flag-threat.svg", Rect2(0, 0, FLAG_W, FLAG_H))
	flag.pivot_offset = flag.size * 0.5
	flag.z_index = 3
	add_child(flag)
	flag2 = flag.duplicate() as TextureRect
	flag2.visible = false
	add_child(flag2)
	add_child(_flat_picture("gold.svg", Rect2(1734, 20, 152, 56)))
	gold_lbl = _card_label(self, 26, Vector2(1795, 20), Vector2(72, 56), HORIZONTAL_ALIGNMENT_CENTER)
	speed_btn = Button.new()   # walk speed: x1 -> x2 -> x3 (Engine.time_scale scales the timers and tweens of the replay)
	speed_btn.position = Vector2(32, 21)
	speed_btn.size = Vector2(138, 54)
	speed_btn.add_theme_font_size_override("font_size", 26)
	speed_btn.z_index = 5
	speed_btn.pressed.connect(func():
		Engine.time_scale = {1.0: 2.0, 2.0: 3.0}.get(Engine.time_scale, 1.0)
		_speed_label())
	add_child(speed_btn)
	for state in ["normal", "hover", "pressed", "disabled"]:
		speed_btn.add_theme_stylebox_override(state, _flat_style("speed.svg"))
	var speed_value := _card_label(speed_btn, 24, Vector2(68, 0), Vector2(56, 54), HORIZONTAL_ALIGNMENT_CENTER)
	speed_btn.set_meta("flat_label", speed_value)
	_speed_label()
	boss_lbl = _label("", 18, Vector2(1420, 142), 468.0)
	fire = Label.new()
	fire.text = "🔥"
	fire.add_theme_font_size_override("font_size", 80)
	fire.size = Vector2(TILE, 100)
	fire.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fire.visible = false
	fire.z_index = 10
	add_child(fire)
	for i in MAX_HAND:
		var h := Button.new()
		h.position = Vector2(300 + i * HAND_STEP, HAND_Y)
		h.size = Vector2(HAND_D, HAND_D)
		h.pivot_offset = Vector2(HAND_D * 0.5, HAND_D * 0.5)
		h.add_theme_font_size_override("font_size", 40)
		var dia := Polygon2D.new()   # the card is a diamond (a square turned 45°) drawn behind the button's text
		dia.polygon = PackedVector2Array([Vector2(HAND_D * 0.5, 0), Vector2(HAND_D, HAND_D * 0.5), Vector2(HAND_D * 0.5, HAND_D), Vector2(0, HAND_D * 0.5)])
		dia.show_behind_parent = true
		h.add_child(dia)
		var rim := Line2D.new()
		rim.points = dia.polygon
		rim.closed = true
		rim.show_behind_parent = true
		rim.width = 4.0
		h.add_child(rim)
		h.set_meta("dia", dia)
		var hs := TextureRect.new()
		hs.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hs.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hs.size = Vector2(HAND_D, HAND_D)
		hs.show_behind_parent = true
		h.add_child(hs)
		h.set_meta("spr", hs)
		var rim_lv2 := Line2D.new()
		rim_lv2.points = dia.polygon
		rim_lv2.closed = true
		rim_lv2.default_color = Color("#ffe066")
		rim_lv2.width = 4.5
		rim_lv2.z_index = 2
		rim_lv2.visible = false
		h.add_child(rim_lv2)
		h.set_meta("rim_lv2", rim_lv2)
		var lv2_mark := _card_label(h, 13, Vector2(HAND_D - 54.0, 8.0), Vector2(50, 22), HORIZONTAL_ALIGNMENT_CENTER)
		lv2_mark.text = "★ Lv2"
		var h_lv2_sb := StyleBoxFlat.new()
		h_lv2_sb.bg_color = Color("#1a1428")
		h_lv2_sb.set_border_width_all(2)
		h_lv2_sb.border_color = Color("#ffd94a")
		h_lv2_sb.set_corner_radius_all(7)
		lv2_mark.add_theme_stylebox_override("normal", h_lv2_sb)
		lv2_mark.add_theme_color_override("font_color", Color("#ffe373"))
		lv2_mark.z_index = 4
		lv2_mark.visible = false
		h.set_meta("lv2_mark", lv2_mark)
		var mark := _card_label(h,22,Vector2(0,HAND_D-35),Vector2(HAND_D,34),HORIZONTAL_ALIGNMENT_CENTER)
		mark.name = "TraceGemMark"
		mark.add_theme_color_override("font_color",Color("#ffdb88"))
		mark.add_theme_color_override("font_outline_color",Color.BLACK)
		mark.add_theme_constant_override("outline_size",8)
		mark.visible = false
		h.set_meta("trace_mark",mark)
		rim.z_index = 3
		h.set_meta("rim", rim)
		h.pressed.connect(_on_hand.bind(i))
		add_child(h)
		hand_btns.append(h)
	go_btn = Button.new()
	go_btn.text = "เดิน ▶"
	# Bottom row: deck bottom-left, hand centered, discard + prominent execute bottom-right.
	go_btn.position = Vector2(1614, 924)
	go_btn.size = Vector2(270, 116)
	go_btn.pivot_offset = Vector2(135, 58)
	go_btn.add_theme_font_size_override("font_size", 40)
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color("#2e9e5b")
	gsb.set_corner_radius_all(20)
	var gsd := gsb.duplicate()
	gsd.bg_color = Color("#2a3a30")
	go_btn.add_theme_stylebox_override("normal", gsb)
	go_btn.add_theme_stylebox_override("hover", gsb)
	go_btn.add_theme_stylebox_override("pressed", gsb)
	go_btn.add_theme_stylebox_override("disabled", gsd)
	go_btn.pressed.connect(_on_go)
	add_child(go_btn)
	_flat_control(go_btn, "walk", Rect2(38, 0, 134, 116), 38, Color("#462508"))
	_flat_text(go_btn, "เดิน")
	deck_btn = Button.new()
	deck_btn.position = Vector2(36, 932)
	deck_btn.size = Vector2(268, 110)
	deck_btn.pivot_offset = Vector2(134, 55)
	deck_btn.add_theme_font_size_override("font_size", 26)
	deck_btn.pressed.connect(_open_deck)
	add_child(deck_btn)
	_flat_control(deck_btn, "deck", Rect2(120, 8, 132, 94), 24, Color("#fff1d9"))
	discard_btn = Button.new()
	discard_btn.position = Vector2(1386, 944)
	discard_btn.size = Vector2(210, 92)
	discard_btn.pivot_offset = Vector2(105, 46)
	discard_btn.add_theme_font_size_override("font_size", 30)
	var dsb := gsb.duplicate()
	dsb.bg_color = Color("#c9822b")
	var dsd := gsb.duplicate()
	dsd.bg_color = Color("#3a3226")
	discard_btn.add_theme_stylebox_override("normal", dsb)
	discard_btn.add_theme_stylebox_override("hover", dsb)
	discard_btn.add_theme_stylebox_override("pressed", dsb)
	discard_btn.add_theme_stylebox_override("disabled", dsd)
	discard_btn.pressed.connect(_on_discard)
	add_child(discard_btn)
	_flat_control(discard_btn, "discard", Rect2(80, 0, 112, 92), 25, Color("#fff1d9"))
	exec_badge = _card_label(self, 22, Vector2(28, COMBAT_ROW_Y + 46.0), Vector2(198, 48), HORIZONTAL_ALIGNMENT_CENTER)
	exec_badge.text = "กำลังเดิน"
	var exec_sb := StyleBoxFlat.new()
	exec_sb.bg_color = Color(0.10, 0.08, 0.16, 0.85)
	exec_sb.set_border_width_all(2)
	exec_sb.border_color = Color("#c9a24b")
	exec_sb.set_corner_radius_all(12)
	exec_badge.add_theme_stylebox_override("normal", exec_sb)
	exec_badge.add_theme_color_override("font_color", Color("#f6dca0"))
	exec_badge.visible = false
	exec_badge.modulate.a = 0.0
	step_lbl = _card_label(self, 24, Vector2(1692, COMBAT_ROW_Y + 46.0), Vector2(148, 48), HORIZONTAL_ALIGNMENT_CENTER)
	step_lbl.add_theme_stylebox_override("normal", exec_sb)
	step_lbl.add_theme_color_override("font_color", Color.WHITE)
	step_lbl.visible = false
	step_lbl.modulate.a = 0.0
	artifact_fx_lbl = _card_label(self, 28, Vector2(650, 412), Vector2(620, 46), HORIZONTAL_ALIGNMENT_CENTER)
	artifact_fx_lbl.add_theme_color_override("font_color", Color("#ffe08a"))
	artifact_fx_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	artifact_fx_lbl.add_theme_constant_override("outline_size", 7)
	artifact_fx_lbl.z_index = 25
	artifact_fx_lbl.visible = false
	deck_ui = Control.new()
	deck_ui.visible = false
	deck_ui.z_index = 3000
	deck_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(deck_ui)
	joker_tray = Panel.new()
	joker_tray.position = Vector2(CARD_X0 - TRAY_PAD_X, CARD_Y - TRAY_PAD_TOP)
	joker_tray.size = Vector2(SLOTS * CARD_W + (SLOTS - 1) * CARD_GAP + TRAY_PAD_X * 2.0, CARD_H + TRAY_PAD_TOP + TRAY_PAD_BOT)
	joker_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tray_sb := StyleBoxFlat.new()
	tray_sb.bg_color = Color(0.06, 0.08, 0.13, 0.76)
	tray_sb.set_corner_radius_all(16)
	tray_sb.set_border_width_all(2)
	tray_sb.border_color = Color(0.46, 0.56, 0.78, 0.42)
	tray_sb.shadow_color = Color(0, 0, 0, 0.45)
	tray_sb.shadow_size = 8
	tray_sb.shadow_offset = Vector2(0, 5)
	joker_tray.add_theme_stylebox_override("panel", tray_sb)
	add_child(joker_tray)
	cards_lbl = _card_label(self, 16, Vector2(CARD_X0 - TRAY_PAD_X, CARD_Y - TRAY_PAD_TOP - 28.0), Vector2(96, 24), HORIZONTAL_ALIGNMENT_CENTER)
	var cnt_sb := StyleBoxFlat.new()
	cnt_sb.bg_color = Color(0.07, 0.09, 0.15, 0.88)
	cnt_sb.set_corner_radius_all(8)
	cnt_sb.set_border_width_all(1)
	cnt_sb.border_color = Color(0.55, 0.65, 0.85, 0.45)
	cards_lbl.add_theme_stylebox_override("normal", cnt_sb)
	cards_lbl.add_theme_color_override("font_color", Color("#f4efe2"))
	for i in MAX_SLOTS:
		slot_arr.append(null)
		var ab := Button.new()
		ab.position = Vector2(CARD_X0 + i * (CARD_W + CARD_GAP), CARD_Y)   # Balatro Joker card inside the tray
		ab.size = Vector2(CARD_W, CARD_H)
		ab.pivot_offset = ab.size * 0.5
		ab.pressed.connect(_on_slot.bind(i))
		add_child(ab)
		slot_btns.append(ab)
		var card := {}
		var art_win := Panel.new()
		art_win.position = Vector2(9, 9)
		art_win.size = Vector2(CARD_W - 18.0, 48.0)
		art_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var win_sb := StyleBoxFlat.new()
		win_sb.bg_color = Color(0, 0, 0, 0.25)
		win_sb.set_corner_radius_all(7)
		win_sb.set_border_width_all(1)
		win_sb.border_color = Color(1, 1, 1, 0.16)
		art_win.add_theme_stylebox_override("panel", win_sb)
		ab.add_child(art_win)
		card["art_win"] = art_win
		var empty_mark := _card_label(ab, 26, Vector2(0, 0), Vector2(CARD_W, CARD_H), HORIZONTAL_ALIGNMENT_CENTER)
		empty_mark.text = "+"
		empty_mark.add_theme_color_override("font_color", Color(0.62, 0.72, 0.92, 0.26))
		card["empty_mark"] = empty_mark
		card["icon"] = _card_label(ab, 32, Vector2(9, 10), Vector2(CARD_W - 18.0, 46.0), HORIZONTAL_ALIGNMENT_CENTER)
		var icon_pic := _flat_picture("icon-echo.svg", Rect2(14, 12, CARD_W - 28.0, 42.0))
		icon_pic.hide()
		ab.add_child(icon_pic)
		card["icon_pic"] = icon_pic
		for state in ["selected", "triggered"]:
			var overlay := Panel.new()
			overlay.position = Vector2.ZERO
			overlay.size = ab.size
			overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ov_sb := StyleBoxFlat.new()
			ov_sb.bg_color = Color(1.0, 0.85, 0.25, 0.10 if state == "selected" else 0.18)
			ov_sb.set_corner_radius_all(11)
			ov_sb.set_border_width_all(4)
			ov_sb.border_color = Color("#ffd94a") if state == "selected" else Color("#ffae33")
			overlay.add_theme_stylebox_override("panel", ov_sb)
			overlay.hide()
			overlay.z_index = 2 if state == "triggered" else 1
			ab.add_child(overlay)
			card[state] = overlay
		card["name"] = _card_label(ab, 12, Vector2(6, 59), Vector2(CARD_W - 12, 36), HORIZONTAL_ALIGNMENT_CENTER)
		card["name"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card["name"].clip_text = false
		card["name"].add_theme_color_override("font_color", Color("#f8f4ec"))
		var chip := _card_label(ab, 10, Vector2(8, CARD_H - 24), Vector2(CARD_W - 16, 16), HORIZONTAL_ALIGNMENT_CENTER)
		chip.add_theme_color_override("font_color", Color.WHITE)
		card["sub"] = chip
		var badge := _card_label(ab, 14, Vector2(CARD_W - 42, -10), Vector2(48, 22), HORIZONTAL_ALIGNMENT_CENTER)
		badge.z_index = 5
		badge.visible = false
		card["badge"] = badge
		slot_cards.append(card)
	art_pop = Panel.new()   # floating detail frame opens cleanly above the Joker tray
	art_pop.position = Vector2(651, 104)
	art_pop.size = Vector2(619, 250)
	art_pop.z_index = 60
	art_pop.visible = false
	art_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var aps := StyleBoxFlat.new()
	aps.bg_color = Color("#2a2340")
	aps.set_corner_radius_all(18)
	aps.set_border_width_all(3)
	aps.border_color = Color("#8a7fb0")
	art_pop.add_theme_stylebox_override("panel", aps)
	add_child(art_pop)
	art_pop_l["icon"] = _panel_label(art_pop, "", 72, Vector2(20, 15), Vector2(100, 100), HORIZONTAL_ALIGNMENT_CENTER)
	var detail_icon := _flat_picture("icon-echo.svg", Rect2(20, 15, 100, 100))
	detail_icon.hide()
	art_pop.add_child(detail_icon)
	art_pop_l["icon_pic"] = detail_icon
	art_pop_l["title"] = _panel_label(art_pop, "", 36, Vector2(130, 15), Vector2(470, 60), HORIZONTAL_ALIGNMENT_LEFT)
	art_pop_l["sub"] = _panel_label(art_pop, "", 24, Vector2(130, 75), Vector2(470, 40), HORIZONTAL_ALIGNMENT_LEFT)
	art_pop_l["body"] = _panel_label(art_pop, "", 28, Vector2(24, 125), Vector2(571, 115), HORIZONTAL_ALIGNMENT_LEFT)
	art_pop_l["body"].vertical_alignment = VERTICAL_ALIGNMENT_TOP
	msg = _label("", 40, Vector2(505, 300), 930.0)


## Card frame used by the shop, rewards and blinds: kind "art" (rarity border), "chaos" (indigo + gold), "enemy" (red), "util" (teal).
func _artifact_icon(id: String) -> Texture2D:
	if id == "golden_trace":
		return _tex("res://assets/flat-vector-derived/artifacts/icon-golden_trace.svg")
	if id in ["coal", "echo", "mirror", "ring", "riposte"]:
		return _tex("res://assets/flat-vector/icon-" + id + ".svg")
	return null


func _artifact_style(rarity: String) -> StyleBoxTexture:
	var key := rarity if rarity in ["common", "uncommon", "rare"] else "common"
	return _flat_style("card-" + key + ".svg")


func _card_style(kind: String, rarity: String, state: String, st: String) -> StyleBox:
	if kind == "art":
		return _flat_style("artifact-empty.svg") if state == "empty" else _artifact_style(rarity)
	var bg: String = {"art": "#3a2f55", "chaos": "#1d1630", "enemy": "#3a1f24", "util": "#1f3a40"}.get(kind, "#3a2f55")
	var border := Color("#c9a227") if kind == "chaos" else (Color("#d9534f") if kind == "enemy" else (Color("#5ac8c8") if kind == "util" else Color(RARITY_COL.get(rarity, "#8aa0b8"))))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(4)
	sb.border_color = border
	if state == "owned":
		sb.border_color = Color("#ffd966")
		sb.set_border_width_all(6)
	if state == "empty":
		sb.bg_color = Color("#221c30")
		sb.border_color = Color(1, 1, 1, 0.2)
	if st == "hover":
		sb.bg_color = sb.bg_color.lightened(0.12)
		sb.set_border_width_all(6)
	elif st == "pressed":
		sb.bg_color = sb.bg_color.lightened(0.22)
	return sb


## Card (same size as the game's artifact slots, CARD_SZ): Button root, icon + foot only. All text lives in the detail panel.
## data: icon, foot, kind, rarity, state ("", "disabled" = dimmed but tappable, "empty" = no card).
func _make_card(parent: Control, pos: Vector2, sz: Vector2, data: Dictionary) -> Dictionary:
	var b := Button.new()
	b.text = ""
	b.position = pos
	b.size = sz
	b.pivot_offset = sz * 0.5
	var state: String = data.get("state", "")
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, _card_style(data.get("kind", "art"), data.get("rarity", ""), state, st))
	b.disabled = state == "empty"
	if state == "disabled" or state == "empty":
		b.modulate.a = 0.55
	parent.add_child(b)
	var h := sz.y
	var w := sz.x
	var c := {"btn": b}
	c["icon"] = _card_label(b, roundi(h * 0.32), Vector2(0, h * 0.10), Vector2(w, h * 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	c["icon"].text = data.get("icon", "")
	var icon_texture := _artifact_icon(String(data.get("id", "")))
	if icon_texture != null:
		var icon_pic := _flat_picture("icon-" + String(data.id) + ".svg", Rect2(0, h * 0.10, w, h * 0.52))
		icon_pic.texture = icon_texture
		b.add_child(icon_pic)
		c["icon"].hide()
	var selected_overlay := _flat_picture("state-selected.svg", Rect2(Vector2.ZERO, sz))
	selected_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	selected_overlay.visible = state == "owned" and data.get("kind", "art") == "art"
	selected_overlay.z_index = 1
	b.add_child(selected_overlay)
	c["selected"] = selected_overlay
	var foot := _card_label(b, 24, Vector2(0, h * 0.74), Vector2(w, h * 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	foot.add_theme_color_override("font_color", Color("#ffd966"))
	foot.text = data.get("foot", "")
	c["foot"] = foot
	return c


const CARD_SZ := Vector2(150, 215)


## info = card data + title, sub, body (shown in the panel) + act (action button text, "" = none), ok, cb (Callable).
func _art_info(d: Resource, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary:
	return {"id": d.id, "icon": d.icon, "title": d.name_th, "sub": "%s · %s" % [ARCH_TH.get(d.archetype, ""), RARITY_TH.get(d.rarity, "")], "body": d.text_th,
		"foot": foot, "kind": "art", "rarity": d.rarity, "state": "" if ok else "disabled", "act": act, "ok": ok, "cb": cb}


func _chaos_info(cc: Dictionary, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary:
	return {"icon": cc.icon, "title": cc.name, "sub": "การ์ด Chaos", "body": cc.text, "foot": foot, "kind": "chaos",
		"state": "" if ok else "disabled", "act": act, "ok": ok, "cb": cb}


## Info panel at `rect`: tap a card to fill it.
func _detail_panel(rect: Rect2) -> Control:
	var pn := Panel.new()
	pn.position = rect.position
	pn.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#2a2340")
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color("#8a7fb0")
	pn.add_theme_stylebox_override("panel", sb)
	reward_ui.add_child(pn)
	_panel_label(pn, "แตะการ์ดเพื่อดูรายละเอียด", 30, Vector2(0, 0), rect.size, HORIZONTAL_ALIGNMENT_CENTER).modulate.a = 0.6
	return pn


func _panel_label(pn: Control, text: String, fs: int, pos: Vector2, sz: Vector2, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	pn.add_child(l)
	return l


## Add one tappable card to `cards`; tapping shows it in `panel`.
func _add_card(parent: Control, cards: Array, panel: Control, pos: Vector2, info: Dictionary) -> void:
	var c := _make_card(parent, pos, CARD_SZ, info)
	cards.append({"btn": c.btn, "info": info, "selected": c.selected})
	var idx := cards.size() - 1
	c.btn.pressed.connect(func(): _detail_show(panel, cards, idx))


func _detail_show(panel: Control, cards: Array, idx: int) -> void:
	for i in cards.size():
		var inf: Dictionary = cards[i].info
		var state := "owned" if i == idx else String(inf.get("state", ""))
		cards[i].selected.visible = state == "owned" and inf.get("kind", "") == "art"
		for st in ["normal", "hover", "pressed", "disabled"]:
			cards[i].btn.add_theme_stylebox_override(st, _card_style(inf.get("kind", "art"), inf.get("rarity", ""), state, st))
	for ch in panel.get_children():
		ch.queue_free()
	var info: Dictionary = cards[idx].info
	var w := panel.size.x
	var h := panel.size.y
	var icon_texture := _artifact_icon(String(info.get("id", "")))
	if icon_texture == null:
		_panel_label(panel, info.get("icon", ""), 90, Vector2(20, 20), Vector2(130, 130), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var pic := _flat_picture("icon-" + String(info.id) + ".svg", Rect2(20, 20, 130, 130))
		pic.texture = icon_texture
		panel.add_child(pic)
	_panel_label(panel, info.get("title", ""), 40, Vector2(170, 20), Vector2(w - 190, 70), HORIZONTAL_ALIGNMENT_LEFT)
	var sub := _panel_label(panel, info.get("sub", ""), 26, Vector2(170, 90), Vector2(w - 190, 50), HORIZONTAL_ALIGNMENT_LEFT)
	sub.modulate.a = 0.7
	var body := _panel_label(panel, info.get("body", ""), 30, Vector2(24, 160), Vector2(w - 48, h - 280), HORIZONTAL_ALIGNMENT_LEFT)
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if String(info.get("act", "")) != "":
		var ab := Button.new()
		ab.text = info.act
		ab.position = Vector2(24, h - 100)
		ab.size = Vector2(w - 48, 80)
		ab.add_theme_font_size_override("font_size", 34)
		ab.disabled = not bool(info.get("ok", true))
		ab.pressed.connect(func(): info.cb.call())
		panel.add_child(ab)




## A label drawn on a card button (clicks pass through to the button).
func _card_label(parent: Control, size_px: int, pos: Vector2, sz: Vector2, align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Slot order = reaction order. Tap a slot for its text, tap a second slot to swap them.
func _on_slot(i: int) -> void:
	if busy or over:
		return
	if slot_sel == -1:
		if slot_arr[i] != null:
			slot_sel = i
			_slot_tip(slot_arr[i])
	elif slot_sel == i:
		slot_sel = -1
	else:
		var t = slot_arr[slot_sel]
		slot_arr[slot_sel] = slot_arr[i]
		slot_arr[i] = t
		slot_sel = -1
		_apply_slots()
		sfx.play("place", 1.3, -8.0)
	_refresh_slots()


func _slot_tip(d: Resource) -> void:
	art_pop_l.icon.text = d.icon
	art_pop_l.icon_pic.texture = _artifact_icon(String(d.id))
	art_pop_l.icon_pic.visible = art_pop_l.icon_pic.texture != null
	art_pop_l.icon.visible = not art_pop_l.icon_pic.visible
	art_pop_l.title.text = d.name_th
	art_pop_l.sub.text = "%s · %s" % [ARCH_TH.get(d.archetype, ""), RARITY_TH.get(d.rarity, "")]
	art_pop_l.body.text = d.text_th


func _apply_slots() -> void:
	var owned: Array = []
	for d in slot_arr:
		if d != null:
			owned.append(d)
	sim.slots = owned


func _tile_plan_x0() -> float:
	return (1920.0 - (N * TILE + (N - 1) * GAP)) * 0.5


func _tile_plan_pos(i: int) -> Vector2:
	return Vector2(_tile_plan_x0() + i * (TILE + GAP), ROW_Y)


func _tile_combat_pos(i: int) -> Vector2:
	return Vector2(_tile_plan_x0() + i * (TILE + GAP), COMBAT_ROW_Y)


func _tile_target_pos(i: int) -> Vector2:
	return _tile_combat_pos(i) if combat_phase else _tile_plan_pos(i)


func _tile_target_scale() -> Vector2:
	return Vector2.ONE


func _card_target_y(i: int) -> float:
	if combat_phase:
		return COMBAT_CARD_Y
	var d = slot_arr[i]
	return CARD_Y - (12.0 if i == slot_sel and d != null else 0.0)


func _card_target_scale() -> Vector2:
	return Vector2.ONE


func _flag_target_pos(slot_idx: int) -> Vector2:
	var tpos := _tile_target_pos(slot_idx)
	var cx := tpos.x + TILE * 0.5
	var base_y := COMBAT_ROW_Y if combat_phase else ROW_Y
	return Vector2(cx - FLAG_W * 0.5, base_y + FLAG_DY)


func _flag_target_scale() -> Vector2:
	return Vector2.ONE


func _set_active_tile(t: int) -> void:
	active_tile = t
	for i in tile_active_rings.size():
		tile_active_rings[i].visible = combat_phase and i == active_tile


func _show_artifact_fx(art: String, bonus_text: String = "") -> void:
	if artifact_fx_lbl == null:
		return
	var title := ""
	if art == "enemy":
		title = v_boss.name_th if v_boss != null else "ศัตรู"
	else:
		for d in slot_arr:
			if d != null and d.id == art:
				title = d.name_th
				break
	if title == "":
		return
	artifact_fx_lbl.text = "✨ %s %s" % [title, bonus_text if bonus_text != "" else "ทำงาน"]
	artifact_fx_lbl.visible = true
	artifact_fx_lbl.modulate.a = 1.0
	if _fx_callout_tw != null and _fx_callout_tw.is_valid():
		_fx_callout_tw.kill()
	_fx_callout_tw = create_tween()
	_fx_callout_tw.tween_interval(0.55)
	_fx_callout_tw.tween_property(artifact_fx_lbl, "modulate:a", 0.0, 0.25)
	_fx_callout_tw.tween_callback(func(): if artifact_fx_lbl: artifact_fx_lbl.visible = false)


func _set_combat_phase(active: bool, immediate: bool = false) -> void:
	if combat_phase == active and not immediate:
		return
	combat_phase = active
	if active:
		slot_sel = -1
		if art_pop != null:
			art_pop.visible = false
	if not active:
		_set_active_tile(-1)
		if artifact_fx_lbl != null:
			artifact_fx_lbl.visible = false
	if _phase_tw != null and _phase_tw.is_valid():
		_phase_tw.kill()
	var t_tile_scale := _tile_target_scale()
	var t_card_scale := _card_target_scale()
	var t_flag_scale := _flag_target_scale()
	var hide_nodes: Array[Control] = [deck_btn, discard_btn, go_btn]
	for h in hand_btns:
		hide_nodes.append(h)
	var row_top := COMBAT_ROW_Y if active else ROW_Y
	if immediate:
		board_frame.position.y = row_top + BOARD_FRAME_DY
		for i in N:
			tile_btns[i].position = _tile_target_pos(i)
			tile_btns[i].scale = t_tile_scale
			tile_tabs[i].position = Vector2(_tile_target_pos(i).x + (TILE - TAB_W) * 0.5, row_top + TAB_DY)
		for i in SLOTS:
			slot_btns[i].position.y = _card_target_y(i)
			slot_btns[i].scale = t_card_scale
		var tray_y := (COMBAT_CARD_Y if active else CARD_Y) - TRAY_PAD_TOP
		joker_tray.position.y = tray_y
		cards_lbl.position.y = tray_y - 28.0
		cards_lbl.modulate.a = 0.90 if active else 0.96
		flag.position = _flag_target_pos(v_flag)
		flag.scale = t_flag_scale
		if v_flag2 >= 0:
			flag2.position = _flag_target_pos(v_flag2)
			flag2.scale = t_flag_scale
		for idx in hand_btns.size():
			hand_btns[idx].visible = (not active) and idx < hand.size()
			hand_btns[idx].modulate.a = 0.0 if active else 1.0
			hand_btns[idx].position.y = HAND_Y + (SLIDE_HIDE_DY if active else 0.0)
		deck_btn.position.y = DECK_Y + (SLIDE_HIDE_DY if active else 0.0)
		discard_btn.position.y = DISCARD_Y + (SLIDE_HIDE_DY if active else 0.0)
		go_btn.position.y = GO_Y + (SLIDE_HIDE_DY if active else 0.0)
		for n in [deck_btn, discard_btn, go_btn]:
			n.visible = not active
			n.modulate.a = 0.0 if active else 1.0
		exec_badge.visible = active
		exec_badge.modulate.a = 1.0 if active else 0.0
		step_lbl.visible = active
		step_lbl.modulate.a = 1.0 if active else 0.0
		return
	_phase_tw = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_phase_tw.tween_property(board_frame, "position:y", row_top + BOARD_FRAME_DY, 0.28)
	for i in N:
		var tpos := _tile_target_pos(i)
		_phase_tw.tween_property(tile_btns[i], "position", tpos, 0.28)
		_phase_tw.tween_property(tile_tabs[i], "position", Vector2(tpos.x + (TILE - TAB_W) * 0.5, row_top + TAB_DY), 0.28)
	for i in SLOTS:
		_phase_tw.tween_property(slot_btns[i], "position:y", _card_target_y(i), 0.28)
	var tray_y := (COMBAT_CARD_Y if active else CARD_Y) - TRAY_PAD_TOP
	_phase_tw.tween_property(joker_tray, "position:y", tray_y, 0.28)
	_phase_tw.tween_property(cards_lbl, "position:y", tray_y - 28.0, 0.28)
	_phase_tw.tween_property(cards_lbl, "modulate:a", 0.90 if active else 0.96, 0.28)
	_phase_tw.tween_property(flag, "position", _flag_target_pos(v_flag), 0.28)
	if v_flag2 >= 0:
		_phase_tw.tween_property(flag2, "position", _flag_target_pos(v_flag2), 0.28)
	if active:
		exec_badge.visible = true
		step_lbl.visible = true
		_phase_tw.tween_property(exec_badge, "modulate:a", 1.0, 0.22)
		_phase_tw.tween_property(step_lbl, "modulate:a", 1.0, 0.22)
		var base_y_map := {deck_btn: DECK_Y, discard_btn: DISCARD_Y, go_btn: GO_Y}
		for n in [deck_btn, discard_btn, go_btn]:
			_phase_tw.tween_property(n, "position:y", float(base_y_map[n]) + SLIDE_HIDE_DY, 0.24)
			_phase_tw.tween_property(n, "modulate:a", 0.0, 0.20)
		for h in hand_btns:
			_phase_tw.tween_property(h, "position:y", HAND_Y + SLIDE_HIDE_DY, 0.24)
			_phase_tw.tween_property(h, "modulate:a", 0.0, 0.20)
		_phase_tw.chain().tween_callback(func():
			if combat_phase:
				for n in hide_nodes:
					n.visible = false)
	else:
		for idx in hand_btns.size():
			hand_btns[idx].visible = idx < hand.size()
			hand_btns[idx].position.y = HAND_Y + SLIDE_HIDE_DY
			_phase_tw.tween_property(hand_btns[idx], "position:y", HAND_Y, 0.26)
			_phase_tw.tween_property(hand_btns[idx], "modulate:a", 1.0, 0.22)
		var restore_y := {deck_btn: DECK_Y, discard_btn: DISCARD_Y, go_btn: GO_Y}
		for n in [deck_btn, discard_btn, go_btn]:
			n.visible = true
			n.position.y = float(restore_y[n]) + SLIDE_HIDE_DY
			_phase_tw.tween_property(n, "position:y", float(restore_y[n]), 0.26)
			_phase_tw.tween_property(n, "modulate:a", 1.0, 0.22)
		_phase_tw.tween_property(exec_badge, "modulate:a", 0.0, 0.16)
		_phase_tw.tween_property(step_lbl, "modulate:a", 0.0, 0.16)
		_phase_tw.chain().tween_callback(func():
			if not combat_phase:
				exec_badge.visible = false
				step_lbl.visible = false)


func _joker_card_style(rarity: String, filled: bool, picked: bool, st: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if not filled:
		sb.bg_color = Color(0.03, 0.04, 0.08, 0.45)
		sb.set_corner_radius_all(10)
		sb.set_border_width_all(2)
		sb.border_color = Color(0.60, 0.70, 0.90, 0.20)
		return sb
	var interior: Color = {"common": Color("#26334d"), "uncommon": Color("#1c3f34"), "rare": Color("#402138")}.get(rarity, Color("#26334d"))
	var rim: Color = Color("#ffe388") if rarity == "rare" else Color("#f6f0e4")
	if picked:
		rim = Color("#ffd94a")
	if st == "hover":
		interior = interior.lightened(0.10)
	elif st == "pressed":
		interior = interior.lightened(0.18)
	sb.bg_color = interior
	sb.set_corner_radius_all(11)
	sb.set_border_width_all(4)
	sb.border_color = rim
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _process(delta: float) -> void:
	_joker_time += delta
	for i in slot_btns.size():
		var b := slot_btns[i]
		if slot_arr.size() <= i or slot_arr[i] == null:
			b.rotation = 0.0
			continue
		if _react_tw.has(b) and _react_tw[b].is_valid() and _react_tw[b].is_running():
			continue
		var sway := sin(_joker_time * 1.9 + float(i) * 1.25) * 0.022
		b.rotation = (-0.06 if i == slot_sel and not busy else 0.0) + sway


func _refresh_slots() -> void:
	var width: float = SLOTS * CARD_W + (SLOTS - 1) * CARD_GAP
	var x0: float = (1920.0 - width) * 0.5
	joker_tray.position.x = x0 - TRAY_PAD_X
	joker_tray.size.x = width + TRAY_PAD_X * 2.0
	cards_lbl.position.x = x0 - TRAY_PAD_X
	for i in MAX_SLOTS:
		slot_btns[i].visible = i < SLOTS
		slot_btns[i].position.x = x0 + i * (CARD_W + CARD_GAP)
	for i in SLOTS:
		var d = slot_arr[i]
		var b := slot_btns[i]
		var c: Dictionary = slot_cards[i]
		var filled := d != null
		b.text = ""
		b.tooltip_text = d.text_th if filled else ""
		b.disabled = busy
		if _phase_tw == null or not _phase_tw.is_valid() or not _phase_tw.is_running():
			b.position.y = _card_target_y(i)
		c.art_win.visible = filled
		c.empty_mark.visible = not filled
		c.icon.text = d.icon if filled else ""
		c.icon_pic.texture = _artifact_icon(String(d.id)) if filled else null
		c.icon_pic.visible = c.icon_pic.texture != null
		c.icon.visible = filled and not c.icon_pic.visible
		c.name.text = d.name_th if filled else ""
		c.name.modulate = Color.WHITE
		c.sub.visible = filled
		c.sub.text = ("%d · %s" % [i + 1, ARCH_TH.get(d.archetype, "")]) if filled else ""
		var rar := String(d.rarity) if filled else "common"
		if filled:
			var chip_sb := StyleBoxFlat.new()
			chip_sb.bg_color = {"common": Color("#367bd6"), "uncommon": Color("#28aa63"), "rare": Color("#d98622")}.get(rar, Color("#367bd6"))
			chip_sb.set_corner_radius_all(5)
			c.sub.add_theme_stylebox_override("normal", chip_sb)
		var picked := i == slot_sel and filled and not busy
		c.selected.visible = picked
		for st in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, _joker_card_style(rar, filled, picked, st))
		var orders: Array = card_orders.get(String(d.id), []) if filled else []
		_show_art_orders(c, orders)
	var owned := 0
	for o in slot_arr:
		if o != null:
			owned += 1
	cards_lbl.text = "%d / %d" % [owned, SLOTS]
	art_pop.visible = slot_sel >= 0 and slot_arr[slot_sel] != null and not busy


func _show_art_orders(c: Dictionary, orders: Array) -> void:
	var badge: Label = c.badge
	c.triggered.visible = not orders.is_empty()
	badge.visible = not orders.is_empty()
	if orders.is_empty():
		badge.text = ""
		return
	var shown: Array = orders.slice(maxi(orders.size() - 3, 0))
	badge.text = ("…" if orders.size() > 3 else "") + "›".join(shown.map(func(n): return str(n)))
	if orders.size() == 1:
		badge.add_theme_color_override("font_color", Color.WHITE)
		badge.add_theme_stylebox_override("normal", _flat_style("order-badge.svg"))
	else:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#ffd966")
		bs.set_corner_radius_all(15)
		badge.add_theme_color_override("font_color", Color("#1a1428"))
		badge.add_theme_stylebox_override("normal", bs)

func _cards_reset() -> void:
	card_orders.clear()
	fire_hold_used = 0.0
	fired_arts.clear()
	last_cause = -1
	tally.clear()
	if tally_lbl != null:
		tally_lbl.visible = false
	for c in slot_cards:
		_show_art_orders(c, [])


## An artifact rule fired: pulse its card and show the order it fired in (1, 2, 3 ...).
## Cause link: a thin gold beam from the tile that set the artifact off to its card.
func _fire_link(ev: Dictionary) -> void:
	var t: int = ev.get("tile", -1)
	if t < 0 or t >= N:
		return
	for i in SLOTS:
		var d = slot_arr[i]
		if d != null and d.id == ev.art:
			var from := tile_btns[t].get_global_rect().get_center()
			var to := slot_btns[i].get_global_rect().get_center()
			_laser(from, to, Color("#ffd966"), 6.0)
			return


func _card_fire(art: String, order: int) -> void:
	for i in SLOTS:
		var d = slot_arr[i]
		if d == null or d.id != art:
			continue
		var list: Array = card_orders.get(art, [])
		list.append(order)
		card_orders[art] = list
		_show_art_orders(slot_cards[i], list)
		var b := slot_btns[i]
		var base := _card_target_scale()
		if _react_tw.has(b) and _react_tw[b].is_valid():
			_react_tw[b].kill()
		b.scale = base
		b.modulate = Color(1.5, 1.4, 1.0)
		create_tween().tween_property(b, "modulate", Color.WHITE, 0.22)
		var tw := create_tween()
		tw.tween_property(b, "scale", base * 1.15, 0.08)
		tw.parallel().tween_property(b, "rotation", 0.14, 0.08)
		tw.tween_property(b, "scale", base, 0.11)
		tw.parallel().tween_property(b, "rotation", -0.07, 0.07)
		tw.tween_property(b, "rotation", 0.0, 0.08)
		_react_tw[b] = tw
		_show_artifact_fx(art)
		return


## Debug: ?arts=mirror,coal (web) or -- --arts=mirror,coal starts with those artifacts.
func _start_arts() -> void:
	var arg := ""
	if OS.has_feature("web"):
		var m := RegEx.create_from_string("[?&]arts=([A-Za-z0-9_,]+)").search(str(JavaScriptBridge.eval("location.search", true)))
		arg = m.get_string(1) if m != null else ""
	else:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--arts="):
				arg = a.substr(7)
	var i := 0
	for id in arg.split(",", false):
		var d := Catalog.get_def(id)
		if d != null and i < SLOTS:
			slot_arr[i] = d
			i += 1
	_apply_slots()


## Copies the sim's state to the shown values (between walks only).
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
	_badge(sim.block())
	hand = sim.deal_hand(hand)   # unplaced Gems of the last hand go to the discard pile
	selected = -1
	busy = false
	msg.text = ""
	_sync()
	_set_combat_phase(false)
	_refresh()
	if trace_qa == "gold" and OS.has_feature("web"):
		var state := {"walk": sim.walk_no, "gold": v_gold, "trace": int(v_trace_power.get(0, 0)), "label": tile_btns[0].text, "frame": tile_prev[0].visible, "hand": hand, "owned": sim.gold_trace_cap() > 0}
		JavaScriptBridge.eval("document.documentElement.dataset.tbTrace = " + JSON.stringify(JSON.stringify(state)), true)


func _gem_text(c: String) -> String:
	c = c.trim_suffix(Chaos.TRACE_SUFFIX)
	if c == "orange":
		return "🪙 +%d" % Sim.COIN_GEM
	var lv := 2 if c.ends_with("2") else 1
	var star := " ⭐" if lv == 2 else ""
	if c.begins_with("redcrit"):
		return "⚔ %d%s\n⚡ คริ 1/3" % [Sim.RED_DMG * lv, star]
	return ("⚔ %d%s" % [Sim.RED_DMG * lv, star]) if c.begins_with("red") else ("🛡 %d%s" % [Sim.BLUE_BLOCK * lv, star])


## Approved bases and V11.1 candidate variants.
func _gem_tex(c: String) -> Texture2D:
	c = c.trim_suffix(Chaos.TRACE_SUFFIX)
	if c == "red" or c == "blue":
		return _tex("res://assets/flat-vector/gem-" + c + ".svg")
	if c in ["orange", "redcrit", "red2", "redcrit2", "blue2"]:
		return _tex("res://assets/flat-vector-derived/gems/gem-" + c + ".svg")
	return null


func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


func _is_lv2(c: String) -> bool:
	return c.trim_suffix(Chaos.TRACE_SUFFIX).ends_with("2")


## Tile art from the old SVG set: empty slot art, or the placed-gem art of that slot.
func _style_tile(i: int, c: String, kept: bool) -> void:
	tile_btns[i].size = Vector2(TILE, TILE)
	var hidden := _smoke() and not flag_seen
	var threatened := not hidden and (i == v_flag or i == v_flag2)
	var sb := _flat_style("slot-threat.svg" if threatened else "slot-normal.svg")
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
	if gtex != null:   # the label above the sprite draws the value; the button's own text would be hidden under it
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
		trace_label.add_theme_color_override("font_color", COL[String(v_prev[i]).trim_suffix(Chaos.TRACE_SUFFIX)].lightened(0.35))
		tile_btns[i].add_theme_color_override("font_color", Color.TRANSPARENT)
		tile_btns[i].add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	tile_prev[i].visible = power > 0
	if power > 0:
		var psb := StyleBoxFlat.new()
		var pc: Color = COL[String(v_prev[i]).trim_suffix(Chaos.TRACE_SUFFIX)]
		psb.bg_color = Color(pc.r, pc.g, pc.b, 0.14)
		psb.set_border_width_all(6)
		psb.border_color = pc.lightened(0.15)
		psb.set_corner_radius_all(14)
		tile_prev[i].add_theme_stylebox_override("panel", psb)


func _hand_text(c: String) -> String:
	if c.ends_with(Chaos.TRACE_SUFFIX):
		return _hand_text(c.trim_suffix(Chaos.TRACE_SUFFIX)) + (" · รอย +2" if sim.trace_enabled(c) else " · รอยล็อก (ต้องมีตราแห่งความมั่งคั่ง)")
	if c == "orange":
		return "🪙 +%d" % Sim.COIN_GEM
	var lv := 2 if c.ends_with("2") else 1
	var star := "⭐" if lv == 2 else ""
	if c.begins_with("redcrit"):
		return "⚔ %d%s ⚡" % [Sim.RED_DMG * lv, star]
	if c.begins_with("red"):
		return "⚔ %d%s" % [Sim.RED_DMG * lv, star]
	return ("🛡 %d%s" % [Sim.BLUE_BLOCK * lv, star]) if c.begins_with("blue") else ""


## Hand card look: flat transparent button, the colour lives in the diamond polygon behind it.
func _style_diamond(b: Button, c: String, picked: bool) -> void:
	var e := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, e)
	var dia: Polygon2D = b.get_meta("dia")
	var rim: Line2D = b.get_meta("rim")
	dia.color = COL[c.trim_suffix(Chaos.TRACE_SUFFIX)] if c != "" else Color("#2a2438")
	var spr: TextureRect = b.get_meta("spr")
	var tex := _gem_tex(c)
	spr.texture = tex
	spr.visible = tex != null
	var mark: Label = b.get_meta("trace_mark")
	mark.text = "รอย +2" if sim.trace_enabled(c) else "รอยล็อก"
	mark.visible = c.ends_with(Chaos.TRACE_SUFFIX)
	var lv2 := _is_lv2(c) and tex != null
	var lv2_mark: Label = b.get_meta("lv2_mark")
	lv2_mark.visible = lv2
	var rim_lv2: Line2D = b.get_meta("rim_lv2")
	rim_lv2.visible = lv2 and not picked
	dia.visible = false   # no slot frame behind the hand card; only the picked outline shows
	rim.visible = picked and tex != null
	rim.show_behind_parent = false   # drawn over the sprite so the picked outline is visible
	rim.default_color = Color("#ffd966") if picked else Color(1, 1, 1, 0.3)
	rim.width = 8.0 if picked else 3.0
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.5))


func _style(b: Button, c: String, picked: bool = false) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL[c.trim_suffix(Chaos.TRACE_SUFFIX)] if c != "" else Color("#2a2438")
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(6 if picked else 2)
	sb.border_color = Color("#ffd966") if picked else Color(1, 1, 1, 0.25)
	for s in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)


func _smoke() -> bool:
	return v_boss != null and v_boss.rule == &"smoke"


func _refresh() -> void:
	stage_lbl.text = "ด่าน %d" % stage
	boss_lbl.text = ("%s %s\n%s" % [v_boss.icon, v_boss.name_th, v_boss.text_th]) if v_boss != null else ""
	gold_lbl.text = str(v_gold)
	enemy_lbl.text = "HP %d / %d" % [maxi(v_enemy_hp, 0), v_enemy_max]
	enemy_bar.max_value = v_enemy_max
	enemy_bar.value = maxi(v_enemy_hp, 0)
	var hidden := _smoke() and not flag_seen
	var where := "?" if hidden else ("%d, %d" % [v_flag + 1, v_flag2 + 1] if v_flag2 >= 0 else "%d" % (v_flag + 1))
	intent_lbl.text = "ตีแรง %d ที่ช่อง %s" % [roundi(v_strike), where]
	hp_lbl.text = "HP %d / %d" % [roundi(maxf(v_hp, 0.0)), roundi(v_max_hp)]
	hp_bar.max_value = v_max_hp
	hp_bar.value = maxf(v_hp, 0.0)
	for i in N:
		var g: Dictionary = v_board.get(i, {})
		var c: String = g.get("color", "")
		tile_btns[i].text = _gem_text(c).replace("\n", " ") if c != "" else ""
		var mark_color: String = v_prev.get(i,"")
		var power: int = v_trace_power.get(i,0)
		if power>0 and c!="" and Sim.gem_color(mark_color)==Sim.gem_color(c):
			tile_btns[i].text += " · +%d"%power
		if c=="" and power>0:
			tile_btns[i].text = "✦ +%d"%power
			tile_btns[i].add_theme_color_override("font_color",COL[mark_color.trim_suffix(Chaos.TRACE_SUFFIX)].lightened(0.35))
		else:
			tile_btns[i].remove_theme_color_override("font_color")
		tile_btns[i].tooltip_text = ("รอยเดิม %s +%d · ใช้ Gem ชนิดเดิมเพื่อรับโบนัส"%[Sim.gem_color(mark_color),power]) if power>0 else ""
		_style_tile(i, c, c != "" and g.get("kept", false))
	var hx := 960.0 - (hand.size() * HAND_STEP - (HAND_STEP - HAND_D)) * 0.5   # hand centred under the queue
	for i in hand_btns.size():
		hand_btns[i].visible = (not combat_phase) and i < hand.size()
		if i >= hand.size():
			continue
		hand_btns[i].position.x = hx + i * HAND_STEP
		var c: String = hand[i]
		# Critical and level markers are now part of the candidate SVG.
		hand_btns[i].text = ""
		hand_btns[i].tooltip_text = _hand_text(c) if c != "" else ""
		hand_btns[i].disabled = c == "" or busy
		_style_diamond(hand_btns[i], c, i == selected)
	for i in tile_tabs.size():
		var lit := not hidden and (i == v_flag or i == v_flag2)
		tile_tabs[i].visible = (not lit) and not combat_phase
	if _phase_tw == null or not _phase_tw.is_valid() or not _phase_tw.is_running():
		flag.position = _flag_target_pos(v_flag)
		flag.scale = _flag_target_scale()
		if v_flag2 >= 0:
			flag2.position = _flag_target_pos(v_flag2)
			flag2.scale = _flag_target_scale()
	flag.visible = not hidden
	flag2.visible = v_flag2 >= 0 and not hidden
	go_btn.disabled = busy or over or sim.board.is_empty()
	_flat_text(discard_btn, "ทิ้ง (%d)" % sim.discards_left)
	discard_btn.disabled = busy or over or selected < 0 or sim.discards_left <= 0
	_flat_text(deck_btn, "สำรับ\n%d / %d" % [sim.deck.size(), _deck_total()])
	deck_btn.disabled = busy or over
	_refresh_slots()


func _on_hand(i: int) -> void:
	if busy or hand[i] == "":
		return
	selected = -1 if selected == i else i
	sfx.play("place", 1.2, -8.0)
	_refresh()


func _deck_total() -> int:
	return Chaos.deck_total(sim)


## Deck viewer: every card of the fight's deck by type; cards still in the draw pile are bright, drawn ones faded.
func _open_deck() -> void:
	if busy or over:
		return
	for ch in deck_ui.get_children():
		ch.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: deck_ui.visible = false)
	deck_ui.add_child(dim)
	var title := Label.new()
	title.text = "สำรับ · เหลือ %d จาก %d ใบ" % [sim.deck.size(), _deck_total()]
	title.add_theme_font_size_override("font_size", 52)
	title.position = Vector2(0, 150)
	title.size = Vector2(1920, 80)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_ui.add_child(title)
	var left := {}
	for c in sim.deck:
		left[c] = int(left.get(c, 0)) + 1
	var names := {"red": "⚔ โจมตี", "red2": "⚔ โจมตี Lv2 ⭐", "redcrit": "⚔⚡ โจมตีคริ", "redcrit2": "⚔⚡ โจมตีคริ Lv2 ⭐", "orange": "🪙 เหรียญ", "blue": "🛡 โล่", "blue2": "🛡 โล่ Lv2 ⭐"}
	var y := 0.0
	var rows: Array = []
	for rc in Chaos.COLORS:
		if rc in ["red", "orange", "blue"] or int(sim.run_deck.get(rc, 0)) > 0:
			rows.append(rc)
	var row_step := 210.0 if rows.size() <= 3 else clampf(640.0 / rows.size(), 110.0, 170.0)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(200, 290)
	scroll.size = Vector2(1540, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_ui.add_child(scroll)
	var contents := Control.new()
	contents.custom_minimum_size = Vector2(1520, rows.size() * row_step)
	scroll.add_child(contents)
	for c in rows:
		var total := int(sim.run_deck.get(c, 0))
		var step := minf(76.0, 1500.0 / maxf(float(total), 1.0))
		var rem := int(left.get(c, 0))
		var lbl := Label.new()
		lbl.text = "%s   เหลือ %d / %d" % [_trace_gem_name(c, names), rem, total]
		lbl.add_theme_font_size_override("font_size", 34)
		lbl.position = Vector2(0, y)
		lbl.size = Vector2(1520, 50)
		contents.add_child(lbl)
		for i in total:
			var t := TextureRect.new()
			t.texture = _gem_tex(c)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.position = Vector2(i * step, y + 60)
			t.size = Vector2(step * 0.87, minf(90.0, row_step - 70.0))
			t.modulate.a = 1.0 if i < rem else 0.2
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			contents.add_child(t)
		y += row_step
	var hint := Label.new()
	hint.text = "สว่าง = ยังอยู่ในสำรับ   ·   จาง = จั่วไปแล้ว (อยู่ในมือ/บนกระดาน/กองทิ้ง)   ·   แตะที่ไหนก็ได้เพื่อปิด"
	hint.add_theme_font_size_override("font_size", 26)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	hint.position = Vector2(0, 940)
	hint.size = Vector2(1920, 40)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_ui.add_child(hint)
	deck_ui.visible = true


## Throws the selected hand Gem away and draws a replacement from the limited deck.
func _on_discard() -> void:
	if busy or over or selected < 0 or hand[selected] == "":
		return
	var n := sim.discard_card(hand[selected])
	if n == "-":
		return
	hand[selected] = n   # "" = deck and discard pile are both empty: the slot stays empty
	selected = -1
	sfx.play("place", 0.8, -8.0)
	_refresh()


func _on_tile(t: int) -> void:
	if busy or over:
		return
	if sim.board.has(t):
		# Take the Gem back to its hand slot (kept Gems stay).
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
		_pop(tile_btns[t], 1.15)
	v_board = sim.board.duplicate(true)
	_refresh()


## A character reacts: knocked sideways by `dx`, flashed `tint`, scaled `s`, then
## back to its fixed home. Kills the previous reaction on that node; never awaited.
func _react(node: Control, home: Vector2, dx: float, tint: Color, s: float = 1.0) -> void:
	if _react_tw.has(node) and _react_tw[node].is_valid():
		_react_tw[node].kill()
	node.position = home
	node.scale = Vector2.ONE
	node.rotation = 0.0
	node.modulate = tint
	var tw := create_tween()
	_react_tw[node] = tw
	tw.tween_property(node, "position:x", home.x + dx, 0.05)
	tw.parallel().tween_property(node, "scale", Vector2(s, s), 0.05)
	tw.parallel().tween_property(node, "modulate", Color.WHITE, 0.15)
	tw.tween_property(node, "position:x", home.x, 0.10)
	tw.parallel().tween_property(node, "scale", Vector2.ONE, 0.10)


## The enemy leans back while the fireball is on its way to the flag tile.
func _windup() -> void:
	# Repeated pass hints must not restart the actual rig's anticipation.
	if enemy.pose_time <= 0.0:
		enemy.prepare(0.46)
	var ft := create_tween()
	ft.tween_property(flag, "scale", Vector2(1.3, 1.3), 0.06)
	ft.tween_property(flag, "scale", Vector2.ONE, 0.10)
	if flag2.visible:
		var ft2 := create_tween()
		ft2.tween_property(flag2, "scale", Vector2(1.3, 1.3), 0.06)
		ft2.tween_property(flag2, "scale", Vector2.ONE, 0.10)


func _badge(block: int) -> void:
	if _react_tw.has(badge) and _react_tw[badge].is_valid():
		_react_tw[badge].kill()
	badge.modulate = Color.WHITE
	badge.scale = Vector2.ONE
	badge.visible = block > 0
	badge.text = "🛡%d" % block
	if block > 0:
		var tw := create_tween()
		_react_tw[badge] = tw
		tw.tween_property(badge, "scale", Vector2(1.3, 1.3), 0.05)
		tw.tween_property(badge, "scale", Vector2.ONE, 0.08)


func _badge_break() -> void:
	if not badge.visible:
		return
	if _react_tw.has(badge) and _react_tw[badge].is_valid():
		_react_tw[badge].kill()
	var tw := create_tween()
	_react_tw[badge] = tw
	tw.tween_property(badge, "scale", Vector2(1.5, 1.5), 0.12)
	tw.parallel().tween_property(badge, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func(): badge.visible = false)


func _hero_c() -> Vector2:
	return _fx_local(hero.body_position())

func _enemy_c() -> Vector2:
	return _fx_local(enemy.body_position())

func _fx_local(point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * point


func _effect(kind: String, a: Vector2, b: Vector2, tint: Color) -> CombatFX:
	var fx := CombatFX.new()
	fx.configure(kind, a, b, tint)
	add_child(fx)
	return fx


func _weapon_charge(actor: Control, seconds: float, tint: Color) -> void:
	var fx := CombatFX.new()
	fx.configure("charge", Vector2.ZERO, Vector2.ZERO, tint)
	fx.follow_weapon(actor, self, seconds)
	add_child(fx)


func _impact(at: Vector2, tint: Color, shield: bool = false) -> void:
	_effect("shield" if shield else "impact", at, at, tint)


func _player_beam(a: Vector2, b: Vector2) -> void:
	var fx := BeamFX.new()
	fx.configure(a, b)
	add_child(fx)


## Laser beam like the main game's: a line that grows from `a` to `b`, then fades.
func _laser(a: Vector2, b: Vector2, col: Color, w: float = 15.0) -> void:
	var l := Line2D.new()
	l.default_color = col
	l.width = w
	l.z_index = 30
	l.add_point(a)
	l.add_point(a)
	add_child(l)
	var tw := create_tween()
	tw.tween_method(func(p: Vector2): l.set_point_position(1, p), a, b, 0.08)
	tw.tween_interval(0.03)
	tw.tween_property(l, "modulate:a", 0.0, 0.10)
	tw.tween_callback(l.queue_free)


## Charge: `count` small fireballs (= attack power) appear one by one in a ring around the
## source, pulsing and gathering, hold a beat, then all fly at the target together.
func _volley_time(count: int) -> float:
	var n := clampi(count, 1, 12)
	var g0 := minf(0.12, 0.8 / n)
	var duration := 0.10 + 0.16 + 0.22 + minf(0.015, 0.08 / n) * (n - 1)
	for i in range(n - 1):
		duration += g0 * lerpf(1.0, 0.5, float(i) / maxf(1.0, n - 1.0))
	return duration


func _charge_volley(from: Vector2, to: Vector2, count: int, fill: Color, rim: Color) -> void:
	var n := clampi(count, 1, 12)
	var g0 := minf(0.12, 0.8 / n)   # first beat between balls; the gaps shrink to half, so the charge builds up
	var radius := 34.0 + 3.0 * n
	var balls: Array = []
	var pops: Array = []
	for i in n:
		var ball := ChargeOrb.new()
		ball.fill = fill
		ball.rim = rim
		ball.size = Vector2(26, 26)
		ball.pivot_offset = Vector2(13, 13)
		var ang := TAU * i / n - PI * 0.5
		ball.position = from + Vector2(cos(ang), sin(ang)) * radius - Vector2(13, 13)
		ball.scale = Vector2.ZERO
		ball.z_index = 25
		add_child(ball)
		balls.append(ball)
		var tw := create_tween()
		tw.tween_property(ball, "scale", Vector2(1.5, 1.5), 0.06)
		tw.tween_property(ball, "scale", Vector2.ONE, 0.06)
		pops.append(tw)
		if sfx != null:
			sfx.step(i)
		var gap := g0 * lerpf(1.0, 0.5, float(i) / maxf(1.0, n - 1.0))
		await get_tree().create_timer(gap if i < n - 1 else 0.10).timeout
	# hold: one pulse and the ring coils in, then release
	for i in n:
		pops[i].kill()
		var ball: Control = balls[i]
		var ang := TAU * i / n - PI * 0.5
		var pt := create_tween().set_parallel(true)
		pt.tween_property(ball, "scale", Vector2(1.3, 1.3), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pt.tween_property(ball, "position", from + Vector2(cos(ang), sin(ang)) * radius * 0.8 - Vector2(13, 13), 0.16)
		pt.chain().tween_property(ball, "scale", Vector2.ONE, 0.06)
	await get_tree().create_timer(0.16).timeout
	if sfx != null:
		sfx.play("whoosh", 1.0, -8.0)
	var last: Tween = null
	for i in n:
		var ball: Control = balls[i]
		var spread := Vector2(0, (i - (n - 1) * 0.5) * 5.0)
		var tw := create_tween()
		tw.tween_interval(minf(0.015, 0.08 / n) * i)
		tw.tween_property(ball, "position", to - Vector2(13, 13) + spread, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(ball.queue_free)
		last = tw
	await last.finished


## The strike lands: the enemy fires a laser at the hero (hit / blocked, the beam
## stops at the shield badge) or the hero returns it, gold, at the enemy (riposte).
func _strike_fx(_t: int, kind: String) -> Vector2:
	if kind == "riposte":
		var target := _enemy_c()
		_laser(_hero_c(), target, Color("#ffd966"), 22.0)
		return target
	var target := _hero_c()
	if kind == "blocked":
		target += Vector2(45, 0)
	_effect("shockwave", _fx_local(enemy.weapon_position()), target, Color("#c697ff"))
	return target


func _pop(b: Control, s: float) -> void:
	var base := _tile_target_scale() if b in tile_btns else Vector2.ONE
	var tw := create_tween()
	tw.tween_property(b, "scale", base * s, 0.07)
	tw.tween_property(b, "scale", base, 0.12)


var _recent_floats: Array = []   # [position, time ms] of floating texts still on screen


func _float_text(text: String, at: Vector2, col: Color) -> void:
	var now := Time.get_ticks_msec()
	_recent_floats = _recent_floats.filter(func(r): return now - r[1] < 700)
	var stacked := 0
	for r in _recent_floats:
		if absf(r[0].x - at.x) < 110.0 and absf(r[0].y - at.y) < 70.0 * (stacked + 1):
			stacked += 1
	_recent_floats.append([at, now])
	at.y -= 60.0 * stacked   # texts that land together stack upward instead of overlapping
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 64)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.position = at
	l.z_index = 20
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", at.y - 90.0, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _shake(amount: float) -> void:
	var tw := create_tween()
	for k in 5:
		tw.tween_property(self, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.04)
	tw.tween_property(self, "position", Vector2.ZERO, 0.05)


func _on_go() -> void:
	if busy or over or sim.board.is_empty():
		return
	busy = true
	selected = -1
	v_board = sim.board.duplicate(true)   # the row as it was before the walk
	_refresh()
	var evs: Array = sim.run_walk()
	await _play_walk(evs)


## Index of the next `pass` event after j, or -1.
func _next_pass(evs: Array, j: int) -> int:
	for q in range(j + 1, evs.size()):
		if evs[q].k == "pass":
			return q
	return -1


## True when pass event j lands on a tile where nothing happens (no pop, fire, strike...) and the
## walk keeps going the same way, so the fireball does not need to stop there.
func _pass_is_empty(evs: Array, j: int, prev_tile: int) -> bool:
	if prev_tile < 0 or j + 1 >= evs.size() or evs[j + 1].k != "pass":
		return false
	var t: int = evs[j].tile
	var n: int = evs[j + 1].tile
	return (prev_tile < t and t < n) or (prev_tile > t and t > n)


## True when the walk strikes right after entering the tile of pass event p.
func _strike_after(evs: Array, p: int) -> bool:
	for q in range(p + 1, evs.size()):
		if evs[q].k == "pass":
			return false
		if evs[q].k == "strike":
			return true
	return false


const HIT_HOLD := 0.4   # pause after each hit so the attack lands before the fireball moves on


func _play_walk(evs: Array) -> void:
	_set_combat_phase(true)
	var steps := 0
	for ev in evs:
		if ev.k == "pass":
			steps += 1
	combat_step = 0
	combat_total_steps = N
	if step_lbl != null:
		step_lbl.text = "0 / %d" % N
	var step_dur: float = minf(0.42, MAX_WALK_TIME / float(maxi(steps, 1)))
	var seen := 0
	var prev_tile := -1
	var result := ""
	var shield_hold_used := 0.0
	for j in evs.size():
		var ev: Dictionary = evs[j]
		match ev.k:
			"ignite":
				_cards_reset()
				fire.position = Vector2(HERO_HOME.x + 20.0, COMBAT_ROW_Y - 26.0)
				fire.visible = true
				_badge(0)
				_react(hero, HERO_HOME, 0.0, Color.WHITE, 1.15)
			"pass":
				seen += 1
				_set_active_tile(ev.tile)
				combat_step = ev.tile + 1
				if step_lbl != null:
					step_lbl.text = "%d / %d" % [combat_step, N]
				if _smoke() and (absi(ev.tile - v_flag) <= 2 or (v_flag2 >= 0 and absi(ev.tile - v_flag2) <= 2)):
					flag_seen = true
					_refresh()
				var np := _next_pass(evs, j)
				if np >= 0 and _strike_after(evs, np):
					_windup()
				var fire_target := Vector2(_tile_target_pos(ev.tile).x, COMBAT_ROW_Y - 26.0)
				if ev.tile == prev_tile:
					await get_tree().create_timer(0.08).timeout   # bounce: enter the same tile again
				elif _pass_is_empty(evs, j, prev_tile):
					pass   # nothing happens here: the fireball glides over it to the next tile that matters
				else:
					var dur: float = lerpf(step_dur, step_dur * 0.6, float(seen) / float(maxi(steps, 1)))
					var tw := create_tween()
					tw.tween_property(fire, "position", fire_target, dur)
					await tw.finished
				prev_tile = ev.tile
			"fire":
				_card_fire(ev.art, ev.order)
				_fire_link(ev)
				sfx.play("chime", 1.0 + 0.06 * mini(ev.order, 10), -10.0)   # the chain climbs in pitch
				var is_boss: bool = ev.art == "enemy"
				if is_boss:
					_react(enemy, ENEMY_HOME, 10.0, Color("#c9a0ff"), 1.08)
				var shown: bool = is_boss or slot_arr.any(func(d): return d != null and d.id == ev.art)
				var first: bool = shown and not fired_arts.has(ev.art)
				fired_arts[ev.art] = true
				var same_pop: bool = ev.get("cause_i", -1) == last_cause and last_cause >= 0
				last_cause = ev.get("cause_i", -1)
				if same_pop and shown:
					await get_tree().create_timer(FIRE_HOLD * 0.6).timeout   # fires of one pop go in quick succession, results land together
				elif first:
					await get_tree().create_timer(FIRE_HOLD * 1.8).timeout   # a new artifact in the chain always gets a clear beat
				elif shown and fire_hold_used < FIRE_HOLD_MAX:
					fire_hold_used += FIRE_HOLD
					await get_tree().create_timer(FIRE_HOLD).timeout
			"pop":
				sfx.step(ev.nth - 1)
				_pop(tile_btns[ev.tile], 1.3)
				if ev.get("crit", false):
					_float_text("คริ! ×2", ENEMY_HOME + Vector2(60, -50), Color("#ffb347"))
					_shake(8.0)
					await get_tree().create_timer(0.12).timeout   # hit-stop on a crit
				if ev.get("nullified", false):
					_float_text("0", ENEMY_HOME + Vector2(60, 0), Color("#9a9aa6"))
			"hit":
				var travel := BeamFX.RELEASE
				if ev.target == "enemy":
					if ev.via == "reflect":
						var target := _strike_fx(ev.tile, "riposte")
						await get_tree().create_timer(travel).timeout
						v_enemy_hp = roundi(ev.hp_after)
						_impact(target, Color("#ffd966"))
						sfx.play("hit")
						_shake(10.0)
						_react(enemy, ENEMY_HOME, 24.0, Color("#ffe08a"), 1.1)
						_float_text("↩ -%d" % roundi(ev.amount), ENEMY_HOME + Vector2(40, 0), Color("#ffd966"))
						_tally_add(ev.src, roundi(ev.amount))
					else:
						if ev.src == "base":
							var tb: Control = tile_btns[ev.tile]
							var charge_time := _volley_time(roundi(ev.amount))
							hero.prepare(charge_time)
							_weapon_charge(hero, charge_time, Color("#ff9d65"))
							await _charge_volley(_tile_target_pos(ev.tile) + tb.size * 0.5, _fx_local(hero.weapon_position_at(hero.release_time())), roundi(ev.amount), Color("#ff3b3b"), Color("#ffc2a8"))
						else:
							hero.prepare(0.16)
							_weapon_charge(hero, 0.16, Color("#ff9d65"))
							await get_tree().create_timer(0.16).timeout
						hero.release(HIT_HOLD)
						var target := _enemy_c()
						_player_beam(_fx_local(hero.weapon_position()), target)
						await get_tree().create_timer(travel).timeout
						v_enemy_hp = roundi(ev.hp_after)
						_impact(target, Color("#ff9360"))
						sfx.play("hit")
						_shake(6.0)
						_react(enemy, ENEMY_HOME, 14.0, Color("#ff9a9a"))
						_float_text("-%d" % roundi(ev.amount), ENEMY_HOME + Vector2(60, 0), COL["red"])
						_tally_add(ev.src, roundi(ev.amount))
				else:
					if roundi(ev.amount) > 0:
						var charge_time := _volley_time(roundi(ev.amount))
						var release_pt := _fx_local(enemy.weapon_position_at(enemy.release_time()))
						var volley_from := Vector2(minf(_enemy_c().x - 165.0, release_pt.x - 95.0), minf(_enemy_c().y - 10.0, release_pt.y - 25.0))
						enemy.prepare(charge_time)
						_weapon_charge(enemy, charge_time, Color("#b648f0"))
						await _charge_volley(volley_from, release_pt, roundi(ev.amount), Color("#a24dff"), Color("#e0c2ff"))
					enemy.release(HIT_HOLD)
					var target := _strike_fx(ev.tile, "hit")
					travel = CombatFX.TRAVEL
					await get_tree().create_timer(travel).timeout
					v_hp = ev.hp_after
					_impact(target, Color("#c697ff"))
					sfx.play("hurt")
					_shake(14.0)
					_react(hero, HERO_HOME, -14.0, Color("#ff6b6b"))
					_float_text("-%d" % roundi(ev.amount), HERO_HOME + Vector2(60, 0), Color("#ff4d5e"))
				_refresh()
				await get_tree().create_timer(HIT_HOLD - travel).timeout
			"heal":
				v_hp = ev.hp_after
				_float_text("+%d" % roundi(ev.amount), HERO_HOME + Vector2(60, 0), Color("#7be0a0"))
				_refresh()
			"shield":
				var st: int = int(ev.get("tile", -1))
				if st >= 0 and st < tile_btns.size() and ev.amount > 0:
					var sb: Control = tile_btns[st]
					await _charge_volley(_tile_target_pos(st) + sb.size * 0.5, _hero_c(), roundi(ev.amount), Color("#3b8cff"), Color("#bfe0ff"))   # blue balls gather, then fly to the hero
				_badge(ev.total)
				_impact(_hero_c() + Vector2(45, 0), Color("#7fb8ff"), true)
				_float_text("🛡+%d" % ev.amount, _tile_target_pos(ev.tile) + Vector2(36, -30), Color("#7fb8ff"))
			"strike":
				if ev.redirect == "enemy" or ev.dealt <= 0.0:
					enemy.release(HIT_HOLD)
				if ev.redirect == "" and ev.dealt <= 0.0:
					var target := _strike_fx(ev.tile, "blocked")
					await get_tree().create_timer(CombatFX.TRAVEL).timeout
					shield_hold_used = CombatFX.TRAVEL
					_impact(target, Color("#7fb8ff"), true)
					sfx.play("chime", 1.5)
					_float_text("กันได้!", HERO_HOME + Vector2(20, 0), Color("#7fb8ff"))
			"shield_break":
				if int(ev.get("left", 0)) > 0:
					_badge(int(ev.left))   # part of the shield is left
				else:
					_badge_break()
				_refresh()
				await get_tree().create_timer(maxf(0.01, 0.3 - shield_hold_used)).timeout
				shield_hold_used = 0.0
			"flag_move":
				if v_flag == ev.from:
					v_flag = ev.to
				else:
					v_flag2 = ev.to
				_refresh()
			"spawn":
				v_board[ev.tile] = {"color": ev.color, "kept": false}
				_refresh()
			"capped":
				_float_text("สุดทาง", Vector2(_tile_target_pos(ev.tile).x, COMBAT_ROW_Y - 120.0), Color("#c8c8d0"))
			"gold":
				var gt: int = int(ev.get("tile", -1))
				if ev.src == "base" and gt >= 0 and gt < tile_btns.size() and ev.amount > 0:
					var gb: Control = tile_btns[gt]
					await _charge_volley(_tile_target_pos(gt) + gb.size * 0.5, _hero_c(), roundi(ev.amount), Color("#ffa733"), Color("#ffe0a0"))   # coin Gem: orange balls gather and fly at the hero like attack / shield (not at the coin counter)
				v_gold = ev.total
				_float_text("+%d 🪙" % ev.amount, ENEMY_HOME + Vector2(40, 60), Color("#ffd966"))
				_refresh()
			"kill":
				result = ev.target
	_set_active_tile(-1)
	fire.visible = false
	if tally_lbl != null:
		tally_lbl.visible = false
	if result == "enemy":
		await _win()
	elif result == "hero":
		_badge_break()
		_refresh()
		await get_tree().create_timer(0.3).timeout
		_lose()
	else:
		await get_tree().create_timer(0.35).timeout
		_new_turn()


## Running damage counter near the enemy; a card's own damage floats over that card.
func _tally_add(src: String, amount: int) -> void:
	tally[src] = int(tally.get(src, 0)) + amount
	var total := 0
	for k in tally:
		total += int(tally[k])
	if tally_lbl == null:
		tally_lbl = _label("", 56, Vector2(980, 260), 340.0)
		tally_lbl.add_theme_color_override("font_color", Color("#ffd966"))
		tally_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		tally_lbl.add_theme_constant_override("outline_size", 10)
		tally_lbl.z_index = 20
		tally_lbl.pivot_offset = Vector2(170, 45)
	tally_lbl.text = "💥 %d" % total
	tally_lbl.visible = true
	tally_lbl.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(tally_lbl, "scale", Vector2.ONE, 0.2)
	if src != "base":
		var c := _card_center(src)
		if c != Vector2.ZERO:
			_float_text("+%d" % amount, c + Vector2(-24, -56), Color("#ffd966"))
		_show_artifact_fx(src, " +%d" % amount)


func _card_center(art: String) -> Vector2:
	for i in SLOTS:
		var d = slot_arr[i]
		if d != null and d.id == art:
			return slot_btns[i].get_global_rect().get_center()
	return Vector2.ZERO


func _src_name(src: String) -> String:
	if src == "base":
		return "🔥 ลูกไฟ"
	if src == "enemy":
		return "👹 บอส"
	for d in slot_arr:
		if d != null and d.id == src:
			return "%s %s" % [d.icon, d.name_th]
	return src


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
		_restart_button()
		_refresh()
		return
	msg.text = ""
	await _summary(hp_left, bonus, coins, gold_before)
	if sim.kind == "elite":
		await _reward(Reward.offer(sim))
	await _shop()   # a shop visit after every fight
	stage += 1
	var next_plan := sim.plan(stage)
	await _blinds(stage)   # adventure map; preview and confirm the next fixed encounter
	hand = []   # the new fight has a fresh deck: nothing left over to discard
	sim.start_fight(stage, next_plan.boss, next_plan.kind)   # heals fully and clears the board
	_new_turn()


## Encounter preview data, shared with the post-shop adventure map.
## Only the next encounter can be entered in M1-M2.
signal _blind_done

func _blind_text(s: int) -> String:
	var p := sim.plan(s)
	var st := sim.enemy_stats(s, p.kind, p.boss)
	var head := "ด่าน %d\n\n" % s
	var who: String
	var extra := ""
	if p.boss != null:
		who = "%s %s\nบอส" % [p.boss.icon, p.boss.name_th]
		extra = "\n\n" + p.boss.text_th
	elif p.kind == "elite":
		who = "💀 ศัตรูแกร่ง"
		extra = "\n\nชนะแล้วเลือก Artifact 1 ใน 3"
	else:
		who = "⚔ ศัตรูปกติ"
	return "%s%s\n\n❤ %d   ⚔ %s%s" % [head, who, st.hp, str(roundi(st.dmg * 10.0) / 10.0), extra]


func _blind_data(s: int) -> Dictionary:
	var p := sim.plan(s)
	var st := sim.enemy_stats(s, p.kind, p.boss)
	var icon := "⚔"
	var title := "ศัตรูปกติ"
	var kind := ""
	var extra := ""
	if p.boss != null:
		icon = p.boss.icon
		title = p.boss.name_th
		kind = " · บอส"
		extra = "\n\n" + p.boss.text_th
	elif p.kind == "elite":
		icon = "💀"
		title = "ศัตรูแกร่ง"
		extra = "\n\nชนะแล้วเลือก Artifact 1 ใน 3"
	return {"icon": icon, "title": title, "sub": "ด่าน %d%s" % [s, kind], "kind": "enemy", "foot": "ด่าน %d" % s, "act": "", "ok": true,
		"body": "❤ %d   ⚔ %s%s" % [st.hp, str(roundi(st.dmg * 10.0) / 10.0), extra]}


func _blinds(first: int) -> void:
	# Preserve the old entry point while isolating the new map presentation.
	var map := preload("res://scripts/visual/adventure_map.gd").new()
	reward_ui = map
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.z_index = 100
	add_child(map)
	map.configure(sim, first, MAX_STAGE)
	await map.confirmed
	map.queue_free()


## Summary screen between the win and the shop.
signal _summary_done

func _summary(hp_left: float, bonus: int, coins: int, gold_before: int) -> void:
	reward_ui = Control.new()
	reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	reward_ui.z_index = 100
	add_child(reward_ui)
	_rw_clear("สรุปด่าน %d" % stage)
	var l := Label.new()
	l.text = "❤ เลือดเหลือ  %d / %d

🪙 รางวัลชนะ  +%d
   (โบนัสเลือด +%d)

🪙 เหรียญก่อนหน้า  %d
🪙 รวมทั้งหมด  %d" % [
		roundi(hp_left), roundi(sim.max_hp), coins, bonus, gold_before, sim.gold]
	l.add_theme_font_size_override("font_size", 46)
	l.position = Vector2(0, 220)
	l.size = Vector2(1920, 560)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_ui.add_child(l)
	var go := _rw_button("ไปร้านค้า ▶", Vector2(810, 860), Vector2(300, 100), 40)
	go.pressed.connect(func(): _summary_done.emit())
	await _summary_done
	reward_ui.queue_free()


## Shop HP upgrade: show the new max HP on the hero bar.
func _sync_hero() -> void:
	v_hp = sim.hp
	v_max_hp = sim.max_hp
	_refresh()


func _lose() -> void:
	over = true
	sfx.play("lose")
	msg.text = "แพ้ที่ด่าน %d · แตะเพื่อเริ่มใหม่" % stage
	_restart_button()


func _restart_button() -> void:
	var b := Button.new()
	b.text = "เริ่มใหม่"
	b.position = Vector2(810, 700)
	b.size = Vector2(300, 100)
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(func(): get_tree().reload_current_scene())
	add_child(b)


signal reward_done


## Reward screen: pick 1 of the offered artifacts (or skip). With full slots the
## pick asks which owned artifact to replace.
func _reward(offers: Array) -> void:
	reward_ui = Control.new()
	reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	reward_ui.z_index = 100
	add_child(reward_ui)
	_reward_offers(offers)
	await reward_done
	reward_ui.queue_free()
	slot_sel = -1
	_apply_slots()
	_refresh_slots()


func _rw_clear(title: String) -> void:
	for c in reward_ui.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	reward_ui.add_child(dim)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 52)
	l.position = Vector2(0, 50)
	l.size = Vector2(1920, 90)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_ui.add_child(l)


func _rw_button(text: String, pos: Vector2, size: Vector2, font: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", font)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_ui.add_child(b)
	return b


func _reward_offers(offers: Array) -> void:
	_rw_clear("เลือก Artifact 1 ใบ")
	var panel := _detail_panel(Rect2(460, 450, 1000, 400))
	var cards: Array = []
	var x0 := (1920.0 - (offers.size() * 165.0 - 15.0)) * 0.5
	for i in offers.size():
		var d: Resource = offers[i]
		_add_card(reward_ui, cards, panel, Vector2(x0 + i * 165.0, 200), _art_info(d, "", "เลือก", true, _reward_pick.bind(d, offers)))
	var skip := _rw_button("ข้าม", Vector2(810, 890), Vector2(300, 100), 40)
	skip.pressed.connect(func(): reward_done.emit())


func _reward_pick(d: Resource, offers: Array) -> void:
	sfx.play("place", 1.3, -8.0)
	for i in SLOTS:
		if slot_arr[i] == null:
			slot_arr[i] = d
			reward_done.emit()
			return
	_rw_clear("ช่องเต็ม: เลือกช่องที่จะแทนด้วย %s %s" % [d.icon, d.name_th])
	var panel := _detail_panel(Rect2(460, 450, 1000, 400))
	var cards: Array = []
	var x0 := (1920.0 - (SLOTS * 165.0 - 15.0)) * 0.5
	for i in SLOTS:
		var o: Resource = slot_arr[i]
		_add_card(reward_ui, cards, panel, Vector2(x0 + i * 165.0, 200), _art_info(o, "ช่อง %d" % (i + 1), "แทนที่ด้วย %s %s" % [d.icon, d.name_th], true, func():
			slot_arr[i] = d
			reward_done.emit()))
	var back := _rw_button("กลับ", Vector2(810, 890), Vector2(300, 100), 40)
	back.pressed.connect(func(): _reward_offers(offers))


## Shop after a boss or on the shop door. Cards are small (same size as the game slots) and show only the icon and price;
## tap one to read it in the panel on the right and press its action button: 4 artifacts + 3 Chaos cards, 4 upgrades,
## the owned cards (sell for half price). Tab "Test" lists every card for free.
func _shop_debug_enabled() -> bool:
	if "--shop-debug" in OS.get_cmdline_user_args():
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shop') === 'legacy'", true))
	return false


func _shop() -> void:
	# Legacy debug tools remain available explicitly, never in normal gameplay.
	var legacy := "--shop-debug" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		legacy = legacy or bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shop') === 'legacy'", true))
	if legacy:
		await _shop_legacy()
		return
	var screen = preload("res://scripts/visual/shop_screen.gd").new()
	reward_ui = screen
	screen.game = self
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.z_index = 100
	add_child(screen)
	var stock: Array = Shop.stock(sim)
	if trace_qa == "shop":
		var golden: Resource = Catalog.get_def("golden_trace")
		stock.erase(golden)
		stock.push_front(golden)
		stock.resize(Shop.STOCK)
	var chaos_stock: Array = Chaos.stock(sim)
	var rerolls := 0
	var artifact_qa: bool = OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('voucherqa') === 'artifact' && new URLSearchParams(location.search).get('shop') === '1'", true))
	if artifact_qa:
		sim.vouchers.offer_region = floori(float(stage - 1) / Sim.REGION_SIZE)
		sim.vouchers.offer_id = "artifact_1"
	var pending: Dictionary = {}
	while true:
		_apply_slots()
		v_gold = sim.gold
		v_hp = sim.hp
		v_max_hp = sim.max_hp
		_refresh()
		screen.render(stock,chaos_stock,rerolls)
		if not pending.is_empty():
			screen.trade(pending)
			pending = {}
		if OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('voucherqa') === '1' || new URLSearchParams(location.search).get('voucherqa') === 'artifact'", true)):
			var state := {"gold":sim.gold,"owned":sim.vouchers.owned,"offer":sim.vouchers.offer_id,"hand":sim.hand_size,"discards":sim.discard_per_turn,"discount":sim.vouchers.modifier("discount_percent"),"capacity":SLOTS}
			JavaScriptBridge.eval("window.voucherQA = " + JSON.stringify(state), true)
		var action: Dictionary = await screen.chosen
		var i: int = action.get("index",-1)
		match String(action.action):
			"next":
				break
			"buy":
				var free := slot_arr.find(null)
				if free>=0 and free<SLOTS and i>=0 and i<stock.size() and stock[i]!=null:
					var cost := sim.vouchers.effective_price(Shop.price(stock[i]))
					if sim.gold>=cost:
						sim.gold -= cost
						slot_arr[free] = stock[i]
						stock[i] = null
						pending = action
						pending["target"] = Vector2(762+free*99,119)
			"sell":
				if i>=0 and i<SLOTS and slot_arr[i]!=null:
					sim.gold += Shop.sell_value(slot_arr[i])
					slot_arr[i] = null
					pending = action
			"chaos":
				if i>=0 and i<chaos_stock.size() and chaos_stock[i]!=null:
					var cc: Dictionary = chaos_stock[i]
					screen.clear()
					var picks: Array = [] if cc.kind=="global" else await _chaos_pick(cc)
					if (cc.kind=="global" or not picks.is_empty()) and Chaos.buy(sim,cc,picks):
						chaos_stock[i] = null
						pending = action
						pending["target"] = Vector2(197,990)
			"voucher":
				if sim.buy_voucher(String(action.get("id",""))):
					if artifact_qa and sim.vouchers.owned.has("artifact_1") and not sim.vouchers.owned.has("artifact_2"):
						sim.vouchers.offer_id = "artifact_2"
					pending = action
					pending["target"] = Vector2(197,990)
			"reroll":
				var cost := sim.vouchers.effective_price(Shop.reroll_cost(rerolls))
				if sim.gold>=cost:
					sim.gold -= cost
					rerolls += 1
					stock.assign(Shop.stock(sim))
		if not pending.is_empty():
			sfx.play("place",1.3,-8.0)
	screen.queue_free()
	slot_sel = -1
	_apply_slots()
	_refresh_slots()
	v_gold = sim.gold


func _shop_legacy() -> void:
	reward_ui = Control.new()
	reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	reward_ui.z_index = 100
	add_child(reward_ui)
	var stock: Array = Shop.stock(sim)
	var chaos_stock: Array = Chaos.stock(sim)
	var done := false
	var st := {"tab": 0, "rerolls": 0}
	while not done:
		_apply_slots()
		_rw_clear("ร้านค้า   🪙 %d" % sim.gold)
		for ti in (2 if _shop_debug_enabled() else 1):
			var tb := _rw_button(["ร้านค้า", "Test"][ti], Vector2(40 + ti * 190.0, 20), Vector2(180, 60), 30)
			tb.disabled = int(st.tab) == ti
			tb.pressed.connect(func():
				st.tab = ti
				_shop_step.emit(false))
		if int(st.tab) == 1:
			_shop_test_tab()
			var go_t := _rw_button("ไปต่อ ▶", Vector2(810, 960), Vector2(300, 80), 36)
			go_t.pressed.connect(func(): _shop_step.emit(true))
			done = await _shop_step
			continue
		var panel := _detail_panel(Rect2(1260, 110, 620, 520))
		var cards: Array = []
		var free := slot_arr.find(null)
		for i in stock.size():
			var d: Resource = stock[i]
			if d == null:
				continue   # already bought
			var cost := Shop.price(d)
			var can := sim.gold >= cost and free >= 0
			_add_card(reward_ui, cards, panel, Vector2(40 + i * 165.0, 110), _art_info(d, "%d 🪙" % cost, ("ซื้อ %d 🪙" % cost) if free >= 0 else "ช่องเต็ม: ขายก่อน", can, func():
				sim.gold -= cost
				slot_arr[free] = d
				stock[i] = null
				sfx.play("place", 1.3, -8.0)
				_shop_step.emit(false)))
		# Chaos cards: bought and used at once on the deck
		for i in chaos_stock.size():
			var cc = chaos_stock[i]
			if cc == null:
				continue   # already used
			var ccost := int(cc.price)
			_add_card(reward_ui, cards, panel, Vector2(740 + i * 165.0, 110), _chaos_info(cc, "%d 🪙" % ccost, "ใช้การ์ด %d 🪙" % ccost, sim.gold >= ccost, func():
				var picks: Array = [] if cc.kind == "global" else await _chaos_pick(cc)
				if (cc.kind == "global" or not picks.is_empty()) and Chaos.buy(sim, cc, picks):
					chaos_stock[i] = null
					sfx.play("place", 1.3, -8.0)
				_shop_step.emit(false)))
		# Upgrades
		var rc := Shop.reroll_cost(int(st.rerolls))
		var hc := Shop.hp_up_cost(sim)
		var hdc := Shop.hand_up_cost(sim)
		var maxed: bool = sim.hand_size >= Sim.MAX_HAND
		var dsc := Shop.discard_up_cost(sim)
		var dmaxed: bool = sim.discard_per_turn >= Sim.MAX_DISCARDS
		var ups := [
			{"icon": "❤", "title": "+%d HP สูงสุด" % Shop.HP_UP, "body": "เพิ่ม HP สูงสุดและฟื้นเท่ากัน\nตอนนี้ %d" % roundi(sim.max_hp), "cost": hc, "ok": sim.gold >= hc},
			{"icon": "✋", "title": "มือ +1 ช่อง", "body": "เพิ่มไพ่ในมือ 1 ช่อง\nตอนนี้ %d" % sim.hand_size, "cost": hdc, "ok": not maxed and sim.gold >= hdc, "max": maxed},
			{"icon": "🗑", "title": "ทิ้ง +1 ต่อรอบ", "body": "ทิ้งได้เพิ่ม 1 ครั้งต่อรอบ\nตอนนี้ %d" % sim.discard_per_turn, "cost": dsc, "ok": not dmaxed and sim.gold >= dsc, "max": dmaxed},
		]
		for i in ups.size():
			var u: Dictionary = ups[i]
			var label := "เต็มแล้ว" if u.get("max", false) else "%d 🪙" % u.cost
			_add_card(reward_ui, cards, panel, Vector2(40 + i * 165.0, 350), {"icon": u.icon, "title": u.title, "sub": "อัปเกรด", "body": u.body, "foot": label, "kind": "util",
				"state": "" if u.ok else "disabled", "act": "ซื้อ " + label, "ok": u.ok, "cb": func():
					match i:
						0:
							Shop.buy_hp(sim)
							_sync_hero()
						1:
							Shop.buy_hand(sim)
						2:
							Shop.buy_discard(sim)
					sfx.play("place", 1.3, -8.0)
					_shop_step.emit(false)})
		# Reroll is a plain button (not a card). Lambdas copy plain values, so the counter lives in `st` and the stock array is refilled in place.
		var rb := _rw_button("🎲 สุ่มใหม่  %d 🪙" % rc, Vector2(560, 400), Vector2(340, 110), 34)
		rb.disabled = sim.gold < rc
		rb.pressed.connect(func():
			sim.gold -= rc
			st.rerolls = int(st.rerolls) + 1
			stock.assign(Shop.stock(sim))
			sfx.play("place", 1.3, -8.0)
			_shop_step.emit(false))
		# Owned cards: sell
		for i in SLOTS:
			var o = slot_arr[i]
			var pos := Vector2(40 + i * 165.0, 590)
			if o == null:
				_make_card(reward_ui, pos, CARD_SZ, {"state": "empty", "kind": "art"})
				continue
			var sell := Shop.sell_value(o)
			_add_card(reward_ui, cards, panel, pos, _art_info(o, "+%d 🪙" % sell, "ขาย +%d 🪙" % sell, true, func():
				sim.gold += sell
				slot_arr[i] = null
				sfx.play("place", 1.0, -8.0)
				_shop_step.emit(false)))
		var go := _rw_button("ไปต่อ ▶", Vector2(810, 920), Vector2(300, 100), 40)
		go.pressed.connect(func(): _shop_step.emit(true))
		done = await _shop_step
	reward_ui.queue_free()
	slot_sel = -1
	_apply_slots()
	_refresh_slots()
	v_gold = sim.gold


## Test tab: every artifact and every Chaos card, free. Artifact: take / return a slot. Chaos: use on the run deck.
func _shop_test_tab() -> void:
	var panel := _detail_panel(Rect2(1400, 110, 480, 520))
	var cards: Array = []
	var arts: Array = Catalog.all()
	var free := slot_arr.find(null)
	for i in arts.size():
		var d: Resource = arts[i]
		var idx := slot_arr.find(d)
		var info := _art_info(d, "✔" if idx >= 0 else "", "คืนช่อง" if idx >= 0 else "ใช้ฟรี", idx >= 0 or free >= 0, func():
			if idx >= 0:
				slot_arr[idx] = null
			else:
				slot_arr[free] = d
			sfx.play("place", 1.3, -8.0)
			_shop_step.emit(false))
		if idx >= 0:
			info["state"] = ""
		_add_card(reward_ui, cards, panel, Vector2(40 + (i % 8) * 165.0, 110 + (i / 8) * 230.0), info)
		if idx >= 0:
			cards[cards.size() - 1].btn.add_theme_stylebox_override("normal", _card_style("art", d.rarity, "owned", "normal"))
			cards[cards.size() - 1].selected.visible = true
	for i in Chaos.CARDS.size():
		var cc: Dictionary = Chaos.CARDS[i]
		var used: bool = false
		_add_card(reward_ui, cards, panel, Vector2(40 + i * 165.0, 580), _chaos_info(cc, "ฟรี", "ใช้ฟรี", not used, func():
			var free_cc: Dictionary = cc.duplicate()
			free_cc.price = 0
			var picks: Array = [] if cc.kind == "global" else await _chaos_pick(free_cc)
			if (cc.kind == "global" or not picks.is_empty()) and Chaos.buy(sim, free_cc, picks):
				sfx.play("place", 1.3, -8.0)
			_shop_step.emit(false)))


## Chaos picker: choose which Gems of the run deck the card works on (one tap = one Gem).
## Returns the chosen colours, or [] when cancelled.
signal _chaos_step(act: String)

func _trace_gem_name(c: String, names: Dictionary) -> String:
	var base := c.trim_suffix(Chaos.TRACE_SUFFIX)
	return String(names[base]) + ((" · รอย +2" if sim.trace_enabled(c) else " · รอยล็อก") if c != base else "")



func _chaos_pick(card: Dictionary) -> Array:
	var picks: Array = []
	var names := {"red": "⚔ แดง", "red2": "⚔ แดง ⭐", "redcrit": "⚔⚡ แดงคริ", "redcrit2": "⚔⚡ แดงคริ ⭐", "orange": "🪙 ส้ม", "blue": "🛡 น้ำเงิน", "blue2": "🛡 น้ำเงิน ⭐"}
	var result: Array = []
	while true:
		_rw_clear("%s %s" % [card.icon, card.name])
		var info := Label.new()
		var chosen := "  ".join(picks.map(func(c): return _trace_gem_name(c, names)))
		info.text = "%s\n\nเลือกแล้ว %d / %d :  %s\nสำรับตอนนี้ %d ใบ" % [card.text, picks.size(), int(card.picks), chosen, Chaos.deck_total(sim)]
		info.add_theme_font_size_override("font_size", 36)
		info.position = Vector2(0, 170)
		info.size = Vector2(1920, 300)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward_ui.add_child(info)
		var cols: Array = []
		for cn in Chaos.COLORS:
			if cn in ["red", "orange", "blue"] or int(sim.run_deck.get(cn, 0)) > 0:
				cols.append(cn)
		var bw := 320.0 if cols.size() <= 4 else 230.0
		var per_row := mini(cols.size(), 7)
		for ci in cols.size():
			var c: String = cols[ci]
			var row := floori(float(ci) / per_row)
			var in_row := mini(per_row, cols.size() - row * per_row)
			var bx0 := (1920.0 - (in_row * (bw + 30.0) - 30.0)) * 0.5
			var used := picks.count(c)
			var left := int(sim.run_deck.get(c, 0)) - used
			var b := _rw_button("%s\nในสำรับ %d" % [_trace_gem_name(c, names), left], Vector2(bx0 + (ci % per_row) * (bw + 30.0), 490 + row * 135), Vector2(bw, 120), 36 if cols.size() <= 4 else 28)
			b.disabled = left <= 0 or picks.size() >= int(card.picks) or not Chaos.can_pick(card, c)
			b.pressed.connect(func(): _chaos_step.emit("pick:" + c))
		var ok_b := _rw_button("ใช้การ์ด %d 🪙" % int(card.price), Vector2(560, 800), Vector2(380, 100), 40)
		ok_b.disabled = not Chaos.valid(sim, card, picks)
		ok_b.pressed.connect(func(): _chaos_step.emit("ok"))
		var clr := _rw_button("ล้างที่เลือก", Vector2(960, 800), Vector2(220, 100), 32)
		clr.disabled = picks.is_empty()
		clr.pressed.connect(func(): _chaos_step.emit("clear"))
		var cancel := _rw_button("ยกเลิก", Vector2(1200, 800), Vector2(200, 100), 32)
		cancel.pressed.connect(func(): _chaos_step.emit("cancel"))
		var act: String = await _chaos_step
		if act.begins_with("pick:"):
			picks.append(act.substr(5))
		elif act == "clear":
			picks.clear()
		elif act == "ok":
			result = picks
			break
		else:
			break
	return result


signal _shop_step(leave: bool)
