extends Control
## Balatro-style shop layout paired with the combat arena HUD and owned artifact tray.
signal chosen(action: Dictionary)
const Shop := preload("res://scripts/core/domino_shop.gd")
const Chaos := preload("res://scripts/core/domino_chaos.gd")
const Martial := preload("res://scripts/core/domino_martial.gd")
const Sim := preload("res://scripts/core/domino_sim.gd")
const Voucher := preload("res://scripts/core/domino_voucher.gd")
const Merchant := preload("res://scripts/ui/merchant_rig.gd")
const ArenaLayout := preload("res://scripts/ui/arena_layout.gd")
const FlatCharacter := preload("res://scripts/ui/flat_character.gd")
const FlatHP := preload("res://scripts/ui/flat_hp_bar.gd")
const GOLD := Color("#e6bb70")
const NAVY := Color("#20233e")
const WELL_BG := Color(0.08, 0.10, 0.17, 0.92)
const WELL_RIM := Color(0.32, 0.38, 0.56, 0.65)
const SHOP_TRAY_Y := 396.0
var game
var merchant: Control
var tip: Panel
var fx: Control
var tokens: Array = []
var elapsed := 0.0
var idle_clock := 0.0


func clear() -> void:
	if is_instance_valid(merchant):
		idle_clock = merchant.idle_time
	tokens.clear()
	tip = null
	fx = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _style(bg: Color, rim: Color, width: int = 3, radius: int = 13) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	return s


func _panel(parent: Control, r: Rect2, bg: Color = NAVY, rim: Color = GOLD, radius: int = 13, width: int = 3) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", _style(bg, rim, width, radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _text(parent: Control, value: String, r: Rect2, fs: int = 24, color: Color = Color("#fff3da")) -> Label:
	var l := Label.new()
	l.text = value
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _picture(parent: Control, file: String, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	p.texture = load("res://assets/flat-vector/" + file) as Texture2D
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _button(parent: Control, value: String, r: Rect2, fs: int = 26, primary: bool = false, custom_bg: Color = Color(-1, 0, 0)) -> Button:
	var b := Button.new()
	b.text = value
	b.position = r.position
	b.custom_minimum_size = Vector2.ZERO
	b.size = r.size
	b.add_theme_font_size_override("font_size", fs)
	var bg := custom_bg if custom_bg.r >= 0.0 else (Color("#efbd60") if primary else Color("#343650"))
	var rim := Color(1.0, 1.0, 1.0, 0.25) if custom_bg.r >= 0.0 else GOLD
	var ink := Color("#fff8ee") if custom_bg.r >= 0.0 else (Color("#38260d") if primary else Color("#fff3da"))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var st_bg := bg.darkened(0.45) if state == "disabled" else (bg.lightened(0.12) if state == "hover" else (bg.darkened(0.10) if state == "pressed" else bg))
		var sb := _style(st_bg, rim, 3, 12)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 4)
		b.add_theme_stylebox_override(state, sb)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink if state != "disabled" else Color(1, 1, 1, 0.45))
	parent.add_child(b)
	return b


func _rarity(info: Dictionary) -> Color:
	return Color({"common": "#8aa0b8", "uncommon": "#6fd08c", "rare": "#ffcf5a", "chaos": "#bd9be8", "util": "#e3bc77", "martial": "#f0c659"}.get(info.get("rarity", info.get("kind", "common")), "#8aa0b8"))


func _rarity_chip_color(rar: String) -> Color:
	return {"common": Color("#367bd6"), "uncommon": Color("#28aa63"), "rare": Color("#d98622")}.get(rar, Color("#367bd6"))


func _price_tag(card_rect: Rect2, price_text: String) -> void:
	if price_text == "":
		return
	var pw := 74.0
	var ph := 28.0
	var pr := Rect2(card_rect.get_center().x - pw * 0.5, card_rect.position.y - ph + 4.0, pw, ph)
	var tag := _panel(self, pr, Color("#11131e"), Color("#3e4663"), 9, 2)
	tag.z_index = 4
	var lbl := _text(tag, price_text, Rect2(Vector2.ZERO, pr.size), 17, Color("#ffd681"))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)


func _joker_card(d: Resource, data: Dictionary, r: Rect2, chip_text: String, chip_color: Color, empty_mode: bool = false) -> Button:
	var cw := r.size.x
	var ch := r.size.y
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.name = data.get("node", "ShopCard")
	b.tooltip_text = ""
	var rar := String(d.rarity) if d != null else "common"
	b.disabled = empty_mode
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, game.tray.joker_card_style(rar, not empty_mode, false, st))
	add_child(b)
	if empty_mode:
		_text(b, "+", Rect2(0, 0, cw, ch), 26, Color(0.62, 0.72, 0.92, 0.26))
		return b
	var compact := cw < 100.0
	var win_h := 48.0 if compact else 58.0
	var win_pad := 9.0 if compact else 10.0
	var art_win := Panel.new()
	art_win.position = Vector2(win_pad, win_pad)
	art_win.size = Vector2(cw - win_pad * 2.0, win_h)
	art_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var win_sb := StyleBoxFlat.new()
	win_sb.bg_color = Color(0, 0, 0, 0.28)
	win_sb.set_corner_radius_all(8)
	win_sb.set_border_width_all(1)
	win_sb.border_color = Color(1, 1, 1, 0.16)
	art_win.add_theme_stylebox_override("panel", win_sb)
	b.add_child(art_win)
	var tex: Texture2D = game._artifact_icon(String(d.id))
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(win_pad + 4.0, win_pad + 3.0)
		pic.size = Vector2(cw - (win_pad + 4.0) * 2.0, win_h - 6.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
	else:
		_text(b, String(d.icon), Rect2(win_pad, win_pad, cw - win_pad * 2.0, win_h), 32 if compact else 38)
	var name_y := win_pad + win_h + 2.0
	var name_lbl := _text(b, String(d.name_th), Rect2(6, name_y, cw - 12, 36 if compact else 42), 12 if compact else 15, Color("#f8f4ec"))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var chip_h := 16.0 if compact else 20.0
	var chip := _text(b, chip_text, Rect2(8, ch - chip_h - 8.0, cw - 16, chip_h), 10 if compact else 12, Color.WHITE)
	var chip_sb := StyleBoxFlat.new()
	chip_sb.bg_color = chip_color
	chip_sb.set_corner_radius_all(5)
	chip.add_theme_stylebox_override("normal", chip_sb)
	if not data.get("ok", true):
		b.modulate = Color(1, 1, 1, 0.72)
	b.pressed.connect(_tooltip.bind(data, b))
	return b


func _card(data: Dictionary, r: Rect2) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.name = data.get("node", "ShopCard")
	b.tooltip_text = ""
	var rim := _rarity(data)
	var bg := Color("#2c1e4a") if data.kind == "chaos" else Color("#282144")
	for st in ["normal", "hover", "pressed", "disabled"]:
		var st_bg := bg.lightened(0.10) if st == "hover" else (bg.lightened(0.18) if st == "pressed" else bg)
		var sb := _style(st_bg, rim, 3, 12)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 4)
		b.add_theme_stylebox_override(st, sb)
	add_child(b)
	var w := r.size.x
	var h := r.size.y
	var win := Panel.new()
	win.position = Vector2(9, 9)
	win.size = Vector2(w - 18.0, 52.0)
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.25), Color(rim.r, rim.g, rim.b, 0.35), 1, 8))
	b.add_child(win)
	var icon_tex: Texture2D = data.get("icon_tex", null) as Texture2D
	if icon_tex != null:
		var pic := TextureRect.new()
		pic.texture = icon_tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(13.0, 12.0)
		pic.size = Vector2(w - 26.0, 46.0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
	else:
		_text(b, String(data.icon), Rect2(9, 9, w - 18.0, 52.0), 34, rim)
	var raw_title := String(data.title).trim_prefix("Chaos ")
	var title_fs := 11 if raw_title.length() > 12 else 13
	var title := _text(b, raw_title, Rect2(6, 65, w - 12, 46), title_fs, Color("#f8f4ec"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var chip_lbl := String(data.get("chip", "CHAOS" if data.kind == "chaos" else "VOUCHER"))
	var chip := _text(b, chip_lbl, Rect2(8, h - 26.0, w - 16.0, 18), 10, Color.WHITE)
	var chip_bg := Color("#6a45a8") if data.kind == "chaos" else (Color("#b57b1f") if data.kind == "martial" else Color("#9e752a"))
	chip.add_theme_stylebox_override("normal", _style(chip_bg, Color(0, 0, 0, 0), 0, 5))
	if not data.ok:
		b.modulate = Color(1, 1, 1, 0.68)
	b.pressed.connect(_tooltip.bind(data, b))
	return b


func _art(d: Resource, kind: String, index: int, cost: int, ok: bool) -> Dictionary:
	var data: Dictionary = game._art_info(d, "◆ %d" % cost, "ขาย +%d" % cost if kind == "sell" else "ซื้อ %d" % cost, ok, func(): pass)
	data["action"] = kind
	data["index"] = index
	data["cost"] = cost
	data["node"] = "Owned%d" % index if kind == "sell" else "Artifact%d" % index
	return data


func _render_owned_tray(slots: int) -> void:
	var cw: float = game.CARD_W
	var ch: float = game.CARD_H
	var gap: float = game.CARD_GAP
	var pad_x: float = game.TRAY_PAD_X
	var pad_top: float = game.TRAY_PAD_TOP
	var pad_bot: float = game.TRAY_PAD_BOT
	var width: float = float(slots) * cw + float(slots - 1) * gap
	var x0: float = (1920.0 - width) * 0.5
	var tray := _panel(self, Rect2(x0 - pad_x, SHOP_TRAY_Y - pad_top, width + pad_x * 2.0, ch + pad_top + pad_bot), Color(0.06, 0.08, 0.13, 0.76), Color(0.46, 0.56, 0.78, 0.42), 16, 2)
	tray.name = "ShopArtifactTray"
	var cnt := _text(self, "%d / %d" % [game.sim.slots.size(), slots], Rect2(x0 - pad_x, SHOP_TRAY_Y - pad_top - 28.0, 96, 24), 16, Color("#f4efe2"))
	cnt.add_theme_stylebox_override("normal", _style(Color(0.07, 0.09, 0.15, 0.88), Color(0.55, 0.65, 0.85, 0.45), 1, 8))
	for i in range(slots):
		var d = game.slot_arr[i]
		var r := Rect2(x0 + float(i) * (cw + gap), SHOP_TRAY_Y, cw, ch)
		if d == null:
			_joker_card(null, {"node": "Owned%d" % i}, r, "", Color.TRANSPARENT, true)
		else:
			var rar := String(d.rarity)
			_joker_card(d, _art(d, "sell", i, Shop.sell_value(d), true), r, "%d · %s" % [i + 1, game.ARCH_TH.get(d.archetype, "")], _rarity_chip_color(rar))


func _render_martial_tray() -> void:
	var x0 := 32.0
	var y0 := 92.0
	var w := 156.0
	var h := 78.0
	var gap := 8.0
	for i in Martial.MAX_SLOTS:
		var r := Rect2(x0 + float(i) * (w + gap), y0, w, h)
		var entry = game.sim.martial_slots[i]
		if entry == null:
			var p := _panel(self, r, Color(0.08, 0.10, 0.17, 0.58), Color(0.55, 0.62, 0.78, 0.28), 10, 2)
			_text(p, "🥋 ช่องว่าง %d" % (i + 1), Rect2(Vector2.ZERO, r.size), 15, Color(1, 1, 1, 0.35))
		else:
			var card := Martial.by_id(String(entry.get("id", "")))
			var lv := int(entry.get("level", 1))
			var sell_val := Martial.sell_value(entry)
			var b := Button.new()
			b.position = r.position
			b.size = r.size
			b.name = "OwnedMartial%d" % i
			for st in ["normal", "hover", "pressed", "disabled"]:
				var bg := Color("#281f45").lightened(0.12 if st == "hover" else (0.20 if st == "pressed" else 0.0))
				b.add_theme_stylebox_override(st, _style(bg, Color("#f0c659"), 3, 10))
			add_child(b)
			_text(b, "%s %s  Lv.%d" % [String(card.get("icon", "🥋")), String(card.get("name", "")), lv], Rect2(6, 4, w - 12, 26), 14, Color("#fff4db"))
			_text(b, Martial.pattern_icons(card.get("pattern", [])), Rect2(6, 30, w - 12, 24), 17, Color.WHITE)
			_text(b, "แตะเพื่อดู/ขาย +%d ◆" % sell_val, Rect2(6, 54, w - 12, 18), 11, Color("#ffd966"))
			var mdata := {
				"kind": "martial", "icon": String(card.get("icon", "🥋")), "title": "%s (Lv.%d)" % [String(card.get("name", "")), lv],
				"sub": "วิทยายุทธ์ · %s · ติดตั้งช่อง %d" % [String(card.get("category", "")), i + 1],
				"body": Martial.card_description(card, lv),
				"act": "ขาย +%d ◆" % sell_val, "ok": true, "action": "martial_sell", "index": i, "cost": sell_val,
			}
			b.pressed.connect(_tooltip.bind(mdata, b))


func render(stock: Array, chaos: Array, rerolls: int, martial: Array = []) -> void:
	clear()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_picture(self, "environment.svg", Rect2(0, 0, 1920, 1080)).stretch_mode = TextureRect.STRETCH_SCALE
	var shop_tag := _panel(self, Rect2(32, 20, 138, 56))
	shop_tag.name = "ShopTag"
	_text(self, "ร้านค้า", Rect2(32, 20, 138, 56), 24, Color("#f6dca0"))
	_picture(self, "stage.svg", ArenaLayout.STAGE_RECT)
	_text(self, "ด่าน %d" % game.stage, ArenaLayout.STAGE_LBL_RECT, 24)
	_picture(self, "gold.svg", ArenaLayout.GOLD_RECT)
	var glbl := _text(self, str(game.sim.gold), ArenaLayout.GOLD_LBL_RECT, 26)
	glbl.add_theme_color_override("font_outline_color", Color.BLACK)
	glbl.add_theme_constant_override("outline_size", 4)
	_render_owned_tray(game.SLOTS)
	_render_martial_tray()
	var hero := FlatCharacter.new()
	hero.name = "ShopHero"
	hero.position = ArenaLayout.HERO_RECT.position
	hero.size = ArenaLayout.HERO_RECT.size
	hero.configure("hero")
	hero.enable_idle(game.hero.idle_enabled)
	hero.idle_time = game.hero.idle_time
	hero.idle_weight = game.hero.idle_weight
	add_child(hero)
	var hp := FlatHP.new()
	hp.name = "ShopHeroHP"
	hp.position = ArenaLayout.HERO_HP_RECT.position
	hp.size = ArenaLayout.HERO_HP_RECT.size
	hp.configure("hero")
	hp.max_value = game.sim.max_hp
	hp.value = game.sim.hp
	add_child(hp)
	var hp_txt := _text(self, "HP %d / %d" % [roundi(game.sim.hp), roundi(game.sim.max_hp)], ArenaLayout.HERO_HP_RECT, 20)
	hp_txt.add_theme_color_override("font_outline_color", Color.BLACK)
	hp_txt.add_theme_constant_override("outline_size", 5)
	merchant = Merchant.new()
	merchant.name = "ShopMerchant"
	var merchant_box := ArenaLayout.merchant_rect()
	merchant.position = merchant_box.position
	merchant.size = merchant_box.size
	merchant.idle_time = idle_clock
	add_child(merchant)

	# Balatro 2-row shop frame: left column has Next Round + Reroll; right top well has Artifacts;
	# bottom-left has Voucher; bottom-right has Chaos cards.
	var shelf := _panel(self, Rect2(330, 554, 1260, 416), Color(0.11, 0.13, 0.22, 0.96), Color("#e6bb70"), 18, 3)
	shelf.name = "ShopShelf"
	var next := _button(self, "ไปต่อ ▶", Rect2(352, 574, 220, 84), 28, false, Color("#d94e4e"))
	next.name = "ShopNext"
	next.pressed.connect(func(): chosen.emit({"action": "next"}))
	var rc: int = game.sim.vouchers.effective_price(Shop.reroll_cost(rerolls))
	var rb := _button(self, "สุ่มใหม่\n◆ %d" % rc, Rect2(352, 668, 220, 84), 23, false, Color("#2f9c66"))
	rb.name = "Reroll"
	rb.disabled = game.sim.gold < rc
	rb.pressed.connect(func(): chosen.emit({"action": "reroll", "cost": rc}))

	# Top-right well: 4 Balatro-style Artifact cards (matching the 5-slot tray look).
	_panel(self, Rect2(592, 570, 976, 190), WELL_BG, WELL_RIM, 14, 2)
	var free: int = game.slot_arr.find(null)
	var art_w := 106.0
	var art_h := 148.0
	var art_gap := 76.0
	var art_x0 := 592.0 + (976.0 - (4.0 * art_w + 3.0 * art_gap)) * 0.5
	for i in range(stock.size()):
		var d = stock[i]
		var r := Rect2(art_x0 + float(i) * (art_w + art_gap), 600, art_w, art_h)
		if d == null:
			_panel(self, r, Color(0.05, 0.06, 0.11, 0.7), Color(1, 1, 1, 0.12), 12, 2)
			_text(self, "ขายแล้ว", r, 18, Color(1, 1, 1, 0.45))
		else:
			var cost: int = game.sim.vouchers.effective_price(Shop.price(d))
			var rar := String(d.rarity)
			_joker_card(d, _art(d, "buy", i, cost, free >= 0 and free < game.SLOTS and game.sim.gold >= cost), r, game.RARITY_TH.get(rar, rar), _rarity_chip_color(rar))
			_price_tag(r, "◆ %d" % cost)

	# Bottom-left well: Voucher slot (Balatro Ante Voucher card).
	_panel(self, Rect2(352, 774, 176, 178), WELL_BG, WELL_RIM, 14, 2)
	var id: String = game.sim.vouchers.offer(floori(float(game.stage - 1) / Sim.REGION_SIZE), game.sim.voucher_rng)
	var entry: Dictionary = game.sim.vouchers.definition(id)
	var vr := Rect2(388, 800, 104, 146)
	if entry.is_empty():
		_panel(self, vr, Color(0.05, 0.06, 0.11, 0.7), Color(1, 1, 1, 0.12), 12, 2)
		_text(self, game.sim.vouchers.empty_label(), vr, 16, Color(1, 1, 1, 0.55))
	else:
		var cost: int = entry.cost
		var body: String = Voucher.effect_text(id, game.sim.vouchers.owned)
		var v_tex: Texture2D = game.hud.tex(game, Voucher.icon_path(id))
		var v_data := {"kind": "util", "title": entry.name, "sub": "Voucher · ตลอด Run", "body": body, "foot": "◆ %d" % cost, "act": "ซื้อ %d" % cost, "ok": game.sim.gold >= cost, "action": "voucher", "id": id, "cost": cost, "icon": "✦", "icon_tex": v_tex, "node": "Voucher"}
		_card(v_data, vr)
		_price_tag(vr, "◆ %d" % cost)

	# Bottom-middle well: Martial Arts cards (buy new or duplicate to Level Up).
	_panel(self, Rect2(544, 774, 384, 178), WELL_BG, WELL_RIM, 14, 2)
	var ma_w := 136.0
	var ma_h := 146.0
	var ma_gap := 48.0
	var ma_x0 := 544.0 + (384.0 - (float(martial.size()) * ma_w + float(maxi(martial.size() - 1, 0)) * ma_gap)) * 0.5
	for i in range(martial.size()):
		var mc = martial[i]
		var mr := Rect2(ma_x0 + float(i) * (ma_w + ma_gap), 800, ma_w, ma_h)
		if mc == null:
			_panel(self, mr, Color(0.05, 0.06, 0.11, 0.7), Color(1, 1, 1, 0.12), 12, 2)
			_text(self, "ซื้อแล้ว", mr, 18, Color(1, 1, 1, 0.45))
		else:
			var chk := Martial.can_buy(game.sim, String(mc.id))
			var cost: int = int(chk.cost)
			var next_lv: int = int(chk.next_level)
			var is_up: bool = chk.mode == "upgrade" or (chk.mode == "no_gold" and Martial.find_equipped(game.sim, String(mc.id)) >= 0)
			var act_txt := ("อัปเกรด Lv.%d (◆ %d)" % [next_lv, cost]) if is_up else (("เลเวลตันแล้ว" if chk.mode == "max_level" else ("ช่องเต็ม (ขายใบเดิมก่อน)" if chk.mode == "full" else "ซื้อ ◆ %d" % cost)))
			var chip_txt := ("⬆️ Lv.%d" % next_lv) if is_up else ("MAX" if chk.mode == "max_level" else Martial.pattern_icons(mc.pattern))
			var m_data := {
				"kind": "martial", "icon": String(mc.icon), "title": "%s
%s" % [String(mc.name), Martial.pattern_icons(mc.pattern)],
				"sub": "วิทยายุทธ์ · %s%s" % [String(mc.category), " · อัปเลเวล" if is_up else ""],
				"body": Martial.card_description(mc, next_lv),
				"foot": "◆ %d" % cost, "act": act_txt, "ok": bool(chk.ok), "chip": chip_txt,
				"action": "martial_buy", "id": String(mc.id), "index": i, "cost": cost, "node": "Martial%d" % i,
			}
			_card(m_data, mr)
			_price_tag(mr, "◆ %d" % cost)

	# Bottom-right well: Chaos cards.
	_panel(self, Rect2(944, 774, 624, 178), WELL_BG, WELL_RIM, 14, 2)
	var ch_w := 104.0
	var ch_h := 146.0
	var ch_gap := 56.0
	var ch_x0 := 944.0 + (624.0 - (float(chaos.size()) * ch_w + float(maxi(chaos.size() - 1, 0)) * ch_gap)) * 0.5
	for i in range(chaos.size()):
		var cc = chaos[i]
		var r := Rect2(ch_x0 + float(i) * (ch_w + ch_gap), 800, ch_w, ch_h)
		if cc == null:
			_panel(self, r, Color(0.05, 0.06, 0.11, 0.7), Color(1, 1, 1, 0.12), 12, 2)
			_text(self, "ใช้แล้ว", r, 18, Color(1, 1, 1, 0.45))
		else:
			var cost: int = cc.price
			var data: Dictionary = game._chaos_info(cc, "◆ %d" % cost, "ใช้การ์ด %d" % cost, game.sim.gold >= cost, func(): pass)
			data.merge({"action": "chaos", "index": i, "cost": cost, "node": "Chaos%d" % i})
			_card(data, r)
			_price_tag(r, "◆ %d" % cost)

	var v_btn := _button(self, "✦ Voucher (%d)" % game.sim.vouchers.owned.size(), Rect2(36, 876, 268, 44), 20, false, Color("#2b2349"))
	v_btn.name = "ShopVouchers"
	v_btn.pressed.connect(_vouchers_modal)
	var deck := Button.new()
	deck.position = ArenaLayout.DECK_RECT.position
	deck.size = ArenaLayout.DECK_RECT.size
	deck.pivot_offset = ArenaLayout.DECK_RECT.size * 0.5
	deck.name = "ShopDeck"
	add_child(deck)
	game.hud.flat_control(game, deck, "deck", Rect2(120, 8, 132, 94), 24, Color("#fff1d9"))
	game.hud.flat_text(deck, "สำรับ\n%d / %d" % [game.sim.deck.size(), Chaos.deck_total(game.sim)])
	deck.pressed.connect(_deck)
	_text(self, "แตะการ์ดเพื่อดูความสามารถ · แตะพื้นที่ว่างเพื่อปิด", Rect2(330, 990, 1260, 44), 21, Color(1, 1, 1, 0.72))


func _dismiss() -> void:
	if is_instance_valid(tip):
		remove_child(tip)
		tip.queue_free()
	tip = null


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_dismiss()


func _tooltip(data: Dictionary, source: Control) -> void:
	_dismiss()
	var r := source.get_rect()
	var x := clampf(r.get_center().x - 235, 20, 1430)
	var y := r.end.y + 12 if r.position.y < 200 else r.position.y - 265
	tip = _panel(self, Rect2(x, y, 470, 250), NAVY, _rarity(data))
	tip.name = "ShopTooltip"
	tip.z_index = 20
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := _text(tip, data.title, Rect2(15, 9, 410, 46), 27)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(tip, data.sub, Rect2(14, 57, 440, 30), 19, _rarity(data))
	var body := _text(tip, data.body, Rect2(22, 87, 426, 90), 23)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(tip, "×", Rect2(427, 8, 35, 35), 20)
	close.pressed.connect(_dismiss)
	var b := _button(tip, data.act if data.ok else "ไม่สามารถซื้อได้", Rect2(18, 184, 434, 55), 25, true)
	b.name = "ShopConfirm"
	b.disabled = not data.ok
	var selection := data.duplicate()
	selection["from"] = r.get_center()
	b.pressed.connect(func(): _dismiss(); chosen.emit(selection))


func _vouchers_modal() -> void:
	_dismiss()
	var owned: Array = game.sim.vouchers.owned
	tip = _panel(self, Rect2(380, 210, 1160, 560), NAVY, GOLD)
	tip.name = "ShopVoucherList"
	tip.z_index = 25
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	_text(tip, "Voucher ที่ถือครอง (%d / %d)" % [owned.size(), Voucher.DEFINITIONS.size()], Rect2(0, 18, 1160, 58), 34)
	if owned.is_empty():
		_text(tip, "ยังไม่มี Voucher ใน Run นี้\nสามารถซื้อได้ที่ช่อง Voucher ด้านล่างซ้าย (บทละ 1 ใบ)", Rect2(80, 160, 1000, 180), 26, Color(1, 1, 1, 0.65))
	else:
		var cols := mini(4, owned.size())
		var bw := 248.0
		var bh := 152.0
		var gap := 22.0
		var rows := ceili(float(owned.size()) / 4.0)
		var start_y := 105.0 if rows > 1 else 165.0
		for idx in owned.size():
			var vid := String(owned[idx])
			var entry: Dictionary = Voucher.definition(vid)
			var row := int(floori(float(idx) / 4.0))
			var row_cnt := mini(4, owned.size() - row * 4)
			var x0 := (1160.0 - (float(row_cnt) * bw + float(row_cnt - 1) * gap)) * 0.5
			var r := Rect2(x0 + float(idx % 4) * (bw + gap), start_y + float(row) * (bh + 18.0), bw, bh)
			var card := _panel(tip, r, Color("#282144"), Color("#e3bc77"), 12, 2)
			var v_tex: Texture2D = game.hud.tex(game, Voucher.icon_path(vid))
			if v_tex != null:
				var pic := TextureRect.new()
				pic.texture = v_tex
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pic.position = Vector2(92, 12)
				pic.size = Vector2(64, 54)
				pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				card.add_child(pic)
			_text(card, String(entry.get("name", vid)), Rect2(10, 70, bw - 20.0, 34), 22, Color("#fff3da"))
			_text(card, Voucher.short_badge(vid), Rect2(14, 108, bw - 28.0, 30), 18, Color("#ffd681"))
	var b := _button(tip, "ปิด", Rect2(460, 468, 240, 68), 28)
	b.pressed.connect(_dismiss)


func _deck() -> void:
	_dismiss()
	tip = _panel(self, Rect2(420, 165, 1080, 690))
	tip.z_index = 25
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	_text(tip, "สำรับ · %d ใบ" % Chaos.deck_total(game.sim), Rect2(0, 12, 1080, 64), 34)
	var kinds: Array = Chaos.deck_kinds(game.sim)
	var cols := mini(7, maxi(1, kinds.size()))
	var rows := ceili(float(kinds.size()) / cols)
	var cell_w := 980.0 / cols
	var cell_h := minf(180.0, 330.0 / maxi(rows, 1))
	for i in kinds.size():
		var c: String = kinds[i]
		var amount: int = game.sim.run_deck.get(c, 0)
		var p := TextureRect.new()
		p.texture = game._gem_tex(c)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_size := minf(132.0, minf(cell_w - 12.0, cell_h - 50.0))
		p.position = Vector2(50 + (i % cols) * cell_w + (cell_w - icon_size) * 0.5, 84 + floori(float(i) / cols) * cell_h)
		p.size = Vector2.ONE * icon_size
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.add_child(p)
		_text(tip, "%s× %d%s" % [Chaos.trait_badges(c), amount, " · รอย +2" if c.ends_with(Chaos.TRACE_SUFFIX) else ""], Rect2(50 + (i % cols) * cell_w, p.position.y + icon_size, cell_w, 42), 18 if cols > 4 else 24)
	var owned: Array = game.sim.vouchers.owned
	_panel(tip, Rect2(46, 446, 988, 126), WELL_BG, WELL_RIM, 12, 2)
	_text(tip, "Voucher ที่ถือครอง (%d / %d)" % [owned.size(), Voucher.DEFINITIONS.size()], Rect2(64, 452, 952, 32), 20, GOLD)
	if owned.is_empty():
		_text(tip, "ยังไม่มี Voucher", Rect2(64, 492, 952, 60), 21, Color(1, 1, 1, 0.5))
	else:
		var v_gap := 8.0
		var v_w := minf(210.0, (944.0 - float(maxi(owned.size() - 1, 0)) * v_gap) / maxf(float(owned.size()), 1.0))
		var v_x0 := 540.0 - (float(owned.size()) * v_w + float(owned.size() - 1) * v_gap) * 0.5
		for vi in owned.size():
			var vid := String(owned[vi])
			var ventry: Dictionary = Voucher.definition(vid)
			var vr := Rect2(v_x0 + float(vi) * (v_w + v_gap), 490, v_w, 70)
			var vpill := _panel(tip, vr, Color("#282144"), Color("#e3bc77"), 9, 2)
			var vt: Texture2D = game.hud.tex(game, Voucher.icon_path(vid))
			if vt != null:
				var vp := TextureRect.new()
				vp.texture = vt
				vp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				vp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				vp.position = Vector2(8, 13)
				vp.size = Vector2(40, 44)
				vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				vpill.add_child(vp)
			_text(vpill, "%s\n%s" % [String(ventry.get("name", vid)), Voucher.short_badge(vid)], Rect2(50, 6, v_w - 56.0, 58), 14, Color("#fff3da"))
	var b := _button(tip, "ปิด", Rect2(420, 592, 240, 74), 30)
	b.pressed.connect(_dismiss)


func trade(data: Dictionary) -> void:
	if not is_instance_valid(merchant):
		return
	var selling: bool = data.action == "sell" or data.action == "martial_sell"
	merchant.react("sell" if selling else "buy")
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 30
	add_child(fx)
	elapsed = 0.0
	var start: Vector2 = data.get("from", Vector2(960, 715))
	var merchant_point: Vector2 = merchant.trade_anchor()
	var end: Vector2 = merchant_point if selling else data.get("target", ArenaLayout.HERO_HP_RECT.get_center())
	var token := _panel(fx, Rect2(0, 0, 100, 125), NAVY, _rarity(data))
	var tex: Texture2D = game._artifact_icon(String(data.get("id", "")))
	if tex == null:
		tex = data.get("icon_tex", null) as Texture2D
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(100, 125)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.add_child(icon)
	else:
		_text(token, String(data.get("icon", "◆")), Rect2(0, 0, 100, 125), 48)
	tokens.append({"node": token, "a": start, "b": end, "delay": 0.04, "travel": 0.53, "arc": 85.0, "card": true, "follow_b": selling})
	var a := ArenaLayout.GOLD_LBL_RECT.get_center() if not selling else merchant_point
	var b := merchant_point if not selling else ArenaLayout.GOLD_LBL_RECT.get_center()
	for i in mini(int(data.cost), 6):
		var coin := _text(fx, "◆", Rect2(0, 0, 44, 44), 36, Color("#ffd681"))
		tokens.append({"node": coin, "a": a, "b": b, "delay": 0.1 + i * 0.045, "travel": 0.37, "arc": 55.0 + i * 7.0, "card": false, "follow_b": not selling})
	var delta := _text(fx, ("%s%d Gold" % ["+" if selling else "−", data.cost]), Rect2(1650, 105, 260, 55), 28, Color("#ffd681"))
	tokens.append({"node": delta, "a": Vector2(1780, 142), "b": Vector2(1780, 126), "delay": 0.0, "travel": 0.75, "arc": 0.0, "card": false, "delta": true})
	_process(0.0)


func _process(delta: float) -> void:
	if not is_instance_valid(fx):
		return
	elapsed += delta / maxf(Engine.time_scale, 0.001)
	for token in tokens:
		var n: Control = token.node
		var t := clampf((elapsed - float(token.delay)) / float(token.travel), 0.0, 1.0)
		var k := t * t * (3.0 - 2.0 * t)
		var dest: Vector2 = merchant.trade_anchor() if token.get("follow_b", false) else token.b
		n.position = Vector2(token.a).lerp(dest, k) - Vector2(0, float(token.arc) * 4.0 * k * (1.0 - k)) - n.size * 0.5
		n.pivot_offset = n.size * 0.5
		n.scale = Vector2.ONE * (1.0 - 0.58 * k) if token.card else Vector2.ONE
		n.modulate.a = 0.0 if elapsed < token.delay else (1.0 - clampf((elapsed - 0.65) / 0.4, 0.0, 1.0) if token.get("delta", false) else 1.0 - clampf((t - 0.84) / 0.16, 0.0, 1.0))
	if elapsed >= 1.05:
		fx.queue_free()
		fx = null
