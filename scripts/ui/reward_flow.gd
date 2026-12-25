extends RefCounted
## Handles post-combat overlays and meta flows: stage summary, artifact reward picker,
## shop integration, adventure map transition, chaos gem picker, and deck viewer.

const Catalog := preload("res://scripts/core/domino_catalog.gd")
const Shop := preload("res://scripts/core/domino_shop.gd")
const Chaos := preload("res://scripts/core/domino_chaos.gd")
const Voucher := preload("res://scripts/core/domino_voucher.gd")
const ArenaLayout := preload("res://scripts/ui/arena_layout.gd")

const CARD_SZ := Vector2(150, 215)
const RARITY_COL := {"common": "#8aa0b8", "uncommon": "#6fd08c", "rare": "#ffcf5a"}

signal _summary_done
signal reward_done
signal _chaos_step(act: String)


func card_style(v: Control, kind: String, rarity: String, state: String, st: String) -> StyleBox:
	if kind == "art":
		return v.hud.flat_style(v, "artifact-empty.svg") if state == "empty" else v.tray.artifact_style(v, rarity)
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


func make_card(v: Control, parent: Control, pos: Vector2, sz: Vector2, data: Dictionary) -> Dictionary:
	var b := Button.new()
	b.text = ""
	b.position = pos
	b.size = sz
	b.pivot_offset = sz * 0.5
	var state: String = data.get("state", "")
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, card_style(v, data.get("kind", "art"), data.get("rarity", ""), state, st))
	b.disabled = state == "empty"
	if state == "disabled" or state == "empty":
		b.modulate.a = 0.55
	parent.add_child(b)
	var h := sz.y
	var w := sz.x
	var c := {"btn": b}
	c["icon"] = v.hud.card_label(b, roundi(h * 0.32), Vector2(0, h * 0.10), Vector2(w, h * 0.52), HORIZONTAL_ALIGNMENT_CENTER)
	c["icon"].text = data.get("icon", "")
	var icon_texture: Texture2D = v.tray.artifact_icon(v, String(data.get("id", "")))
	if icon_texture != null:
		var icon_pic: TextureRect = v.hud.flat_picture(v, "icon-" + String(data.id) + ".svg", Rect2(0, h * 0.10, w, h * 0.52))
		icon_pic.texture = icon_texture
		b.add_child(icon_pic)
		c["icon"].hide()
	var selected_overlay: TextureRect = v.hud.flat_picture(v, "state-selected.svg", Rect2(Vector2.ZERO, sz))
	selected_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	selected_overlay.visible = state == "owned" and data.get("kind", "art") == "art"
	selected_overlay.z_index = 1
	b.add_child(selected_overlay)
	c["selected"] = selected_overlay
	var foot: Label = v.hud.card_label(b, 24, Vector2(0, h * 0.74), Vector2(w, h * 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	foot.add_theme_color_override("font_color", Color("#ffd966"))
	foot.text = data.get("foot", "")
	c["foot"] = foot
	return c


func art_info(v: Control, d: Resource, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary:
	return {"id": d.id, "icon": d.icon, "title": d.name_th, "sub": "%s · %s" % [v.ARCH_TH.get(d.archetype, ""), v.RARITY_TH.get(d.rarity, "")], "body": d.text_th,
		"foot": foot, "kind": "art", "rarity": d.rarity, "state": "" if ok else "disabled", "act": act, "ok": ok, "cb": cb}


func chaos_info(cc: Dictionary, foot: String, act: String, ok: bool, cb: Callable) -> Dictionary:
	return {"icon": cc.icon, "title": cc.name, "sub": "การ์ด Chaos", "body": cc.text, "foot": foot, "kind": "chaos",
		"state": "" if ok else "disabled", "act": act, "ok": ok, "cb": cb}


func detail_panel(v: Control, rect: Rect2) -> Control:
	var pn := Panel.new()
	pn.position = rect.position
	pn.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#2a2340")
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color("#8a7fb0")
	pn.add_theme_stylebox_override("panel", sb)
	v.reward_ui.add_child(pn)
	panel_label(pn, "แตะการ์ดเพื่อดูรายละเอียด", 30, Vector2(0, 0), rect.size, HORIZONTAL_ALIGNMENT_CENTER).modulate.a = 0.6
	return pn


func panel_label(pn: Control, text: String, fs: int, pos: Vector2, sz: Vector2, align: int) -> Label:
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


func add_card(v: Control, parent: Control, cards: Array, panel: Control, pos: Vector2, info: Dictionary) -> void:
	var c := make_card(v, parent, pos, CARD_SZ, info)
	cards.append({"btn": c.btn, "info": info, "selected": c.selected})
	var idx := cards.size() - 1
	c.btn.pressed.connect(func(): detail_show(v, panel, cards, idx))


func detail_show(v: Control, panel: Control, cards: Array, idx: int) -> void:
	for i in cards.size():
		var inf: Dictionary = cards[i].info
		var state := "owned" if i == idx else String(inf.get("state", ""))
		cards[i].selected.visible = state == "owned" and inf.get("kind", "") == "art"
		for st in ["normal", "hover", "pressed", "disabled"]:
			cards[i].btn.add_theme_stylebox_override(st, card_style(v, inf.get("kind", "art"), inf.get("rarity", ""), state, st))
	for ch in panel.get_children():
		ch.queue_free()
	var info: Dictionary = cards[idx].info
	var w := panel.size.x
	var h := panel.size.y
	var icon_texture: Texture2D = v.tray.artifact_icon(v, String(info.get("id", "")))
	if icon_texture == null:
		panel_label(panel, info.get("icon", ""), 90, Vector2(20, 20), Vector2(130, 130), HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var pic: TextureRect = v.hud.flat_picture(v, "icon-" + String(info.id) + ".svg", Rect2(20, 20, 130, 130))
		pic.texture = icon_texture
		panel.add_child(pic)
	panel_label(panel, info.get("title", ""), 40, Vector2(170, 20), Vector2(w - 190, 70), HORIZONTAL_ALIGNMENT_LEFT)
	var sub := panel_label(panel, info.get("sub", ""), 26, Vector2(170, 90), Vector2(w - 190, 50), HORIZONTAL_ALIGNMENT_LEFT)
	sub.modulate.a = 0.7
	var body := panel_label(panel, info.get("body", ""), 30, Vector2(24, 160), Vector2(w - 48, h - 280), HORIZONTAL_ALIGNMENT_LEFT)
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


func blind_text(v: Control, s: int) -> String:
	var p: Dictionary = v.sim.plan(s)
	var st: Dictionary = v.sim.enemy_stats(s, p.kind, p.boss)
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


func blinds(v: Control, first: int) -> void:
	var map := preload("res://scripts/ui/adventure_map.gd").new()
	v.reward_ui = map
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	map.z_index = 100
	v.add_child(map)
	map.configure(v.sim, first, v.MAX_STAGE)
	await map.confirmed
	map.queue_free()


func summary(v: Control, hp_left: float, bonus: int, coins: int, gold_before: int) -> void:
	v.reward_ui = Control.new()
	v.reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.reward_ui.z_index = 100
	v.add_child(v.reward_ui)
	rw_clear(v, "สรุปด่าน %d" % v.stage)
	var next_s: int = v.stage + 1
	var heal_ratio: float = v.sim.heal_ratio_for_stage(next_s)
	var heal_amt := roundi(v.sim.heal_amount_for_stage(next_s))
	var heal_line := "✨ เข้าภูมิภาคใหม่: ฟื้นเลือดเต็ม!" if heal_ratio >= 1.0 else "💚 ฟื้นเลือดก่อนด่าน %d: +%d (%d%%)" % [next_s, heal_amt, roundi(heal_ratio * 100.0)]
	var l := Label.new()
	l.text = "❤ เลือดเหลือ  %d / %d
%s

🪙 รางวัลชนะ  +%d  (โบนัสเลือด +%d)
🪙 เหรียญก่อนหน้า  %d  →  รวมทั้งหมด  %d" % [
		roundi(hp_left), roundi(v.sim.max_hp), heal_line, coins, bonus, gold_before, v.sim.gold]
	l.add_theme_font_size_override("font_size", 44)
	l.position = Vector2(0, 210)
	l.size = Vector2(1920, 580)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.reward_ui.add_child(l)
	var go := rw_button(v, "ไปร้านค้า ▶", Vector2(810, 860), Vector2(300, 100), 40)
	go.pressed.connect(func(): _summary_done.emit())
	await _summary_done
	v.reward_ui.queue_free()


func rw_clear(v: Control, title: String) -> void:
	for c in v.reward_ui.get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.reward_ui.add_child(dim)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 52)
	l.position = Vector2(0, 50)
	l.size = Vector2(1920, 90)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.reward_ui.add_child(l)


func rw_button(v: Control, text: String, pos: Vector2, size: Vector2, font: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", font)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.reward_ui.add_child(b)
	return b


func reward(v: Control, offers: Array) -> void:
	v.reward_ui = Control.new()
	v.reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.reward_ui.z_index = 100
	v.add_child(v.reward_ui)
	reward_offers(v, offers)
	await reward_done
	v.reward_ui.queue_free()
	v.slot_sel = -1
	v.tray.apply_slots(v)
	v.tray.refresh_slots(v)


func reward_offers(v: Control, offers: Array) -> void:
	rw_clear(v, "เลือก Artifact 1 ใบ")
	var panel := detail_panel(v, Rect2(460, 450, 1000, 400))
	var cards: Array = []
	var x0 := (1920.0 - (offers.size() * 165.0 - 15.0)) * 0.5
	for i in offers.size():
		var d: Resource = offers[i]
		add_card(v, v.reward_ui, cards, panel, Vector2(x0 + i * 165.0, 200), art_info(v, d, "", "เลือก", true, func(): reward_pick(v, d, offers)))
	var skip := rw_button(v, "ข้าม", Vector2(810, 890), Vector2(300, 100), 40)
	skip.pressed.connect(func(): reward_done.emit())


func reward_pick(v: Control, d: Resource, offers: Array) -> void:
	v.sfx.play("place", 1.3, -8.0)
	for i in v.SLOTS:
		if v.slot_arr[i] == null:
			v.slot_arr[i] = d
			reward_done.emit()
			return
	rw_clear(v, "ช่องเต็ม: เลือกช่องที่จะแทนด้วย %s %s" % [d.icon, d.name_th])
	var panel := detail_panel(v, Rect2(460, 450, 1000, 400))
	var cards: Array = []
	var x0: float = (1920.0 - (float(v.SLOTS) * 165.0 - 15.0)) * 0.5
	for i in v.SLOTS:
		var o: Resource = v.slot_arr[i]
		add_card(v, v.reward_ui, cards, panel, Vector2(x0 + i * 165.0, 200), art_info(v, o, "ช่อง %d" % (i + 1), "แทนที่ด้วย %s %s" % [d.icon, d.name_th], true, func():
			v.slot_arr[i] = d
			reward_done.emit()))
	var back := rw_button(v, "กลับ", Vector2(810, 890), Vector2(300, 100), 40)
	back.pressed.connect(func(): reward_offers(v, offers))


func shop(v: Control) -> void:
	var screen = preload("res://scripts/ui/shop_screen.gd").new()
	v.reward_ui = screen
	screen.game = v
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.z_index = 100
	v.add_child(screen)
	var stock: Array = Shop.stock(v.sim)
	if v.trace_qa == "shop":
		var golden: Resource = Catalog.get_def("golden_trace")
		stock.erase(golden)
		stock.push_front(golden)
		stock.resize(Shop.STOCK)
	var chaos_stock: Array = Chaos.stock(v.sim)
	var rerolls := 0
	var artifact_qa: bool = OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('voucherqa') === 'artifact' && new URLSearchParams(location.search).get('shop') === '1'", true))
	if artifact_qa:
		v.sim.vouchers.offer_region = floori(float(v.stage - 1) / v.sim.REGION_SIZE)
		v.sim.vouchers.offer_id = "artifact_1"
	var pending: Dictionary = {}
	while true:
		v.tray.apply_slots(v)
		v.v_gold = v.sim.gold
		v.v_hp = v.sim.hp
		v.v_max_hp = v.sim.max_hp
		v._refresh()
		screen.render(stock, chaos_stock, rerolls)
		if not pending.is_empty():
			screen.trade(pending)
			pending = {}
		if OS.has_feature("web") and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('voucherqa') === '1' || new URLSearchParams(location.search).get('voucherqa') === 'artifact'", true)):
			var state := {"gold": v.sim.gold, "owned": v.sim.vouchers.owned, "offer": v.sim.vouchers.offer_id, "hand": v.sim.hand_size, "discards": v.sim.discard_per_turn, "discount": v.sim.vouchers.modifier("discount_percent"), "capacity": v.SLOTS}
			JavaScriptBridge.eval("window.voucherQA = " + JSON.stringify(state), true)
		var action: Dictionary = await screen.chosen
		var i: int = action.get("index", -1)
		match String(action.action):
			"next":
				break
			"buy":
				var free: int = v.slot_arr.find(null)
				if free >= 0 and free < v.SLOTS and i >= 0 and i < stock.size() and stock[i] != null:
					var cost: int = v.sim.vouchers.effective_price(Shop.price(stock[i]))
					if v.sim.gold >= cost:
						v.sim.gold -= cost
						v.slot_arr[free] = stock[i]
						stock[i] = null
						pending = action
						var tx0: float = (1920.0 - (float(v.SLOTS) * v.CARD_W + float(v.SLOTS - 1) * v.CARD_GAP)) * 0.5
						pending["target"] = Vector2(tx0 + float(free) * (v.CARD_W + v.CARD_GAP) + v.CARD_W * 0.5, 396.0 + v.CARD_H * 0.5)
			"sell":
				if i >= 0 and i < v.SLOTS and v.slot_arr[i] != null:
					v.sim.gold += Shop.sell_value(v.slot_arr[i])
					v.slot_arr[i] = null
					pending = action
			"chaos":
				if i >= 0 and i < chaos_stock.size() and chaos_stock[i] != null:
					var cc: Dictionary = chaos_stock[i]
					screen.clear()
					var picks: Array = [] if cc.kind == "global" else await chaos_pick(v, cc)
					if (cc.kind == "global" or not picks.is_empty()) and Chaos.buy(v.sim, cc, picks):
						chaos_stock[i] = null
						pending = action
						pending["target"] = ArenaLayout.DECK_RECT.get_center()
			"voucher":
				if v.sim.buy_voucher(String(action.get("id", ""))):
					if artifact_qa and v.sim.vouchers.owned.has("artifact_1") and not v.sim.vouchers.owned.has("artifact_2"):
						v.sim.vouchers.offer_id = "artifact_2"
					pending = action
					pending["target"] = ArenaLayout.DECK_RECT.get_center()
			"reroll":
				var cost: int = v.sim.vouchers.effective_price(Shop.reroll_cost(rerolls))
				if v.sim.gold >= cost:
					v.sim.gold -= cost
					rerolls += 1
					stock.assign(Shop.stock(v.sim))
		if not pending.is_empty():
			v.sfx.play("place", 1.3, -8.0)
	screen.queue_free()
	v.slot_sel = -1
	v.tray.apply_slots(v)
	v.tray.refresh_slots(v)
	v.v_gold = v.sim.gold


func trace_gem_name(v: Control, c: String, names: Dictionary) -> String:
	var base := c.trim_suffix(Chaos.TRACE_SUFFIX)
	return String(names[base]) + ((" · รอย +2" if v.sim.trace_enabled(c) else " · รอยล็อก") if c != base else "")


func chaos_pick(v: Control, card: Dictionary) -> Array:
	var picks: Array = []
	var names := {"red": "⚔ แดง", "red2": "⚔ แดง ⭐", "redcrit": "⚔⚡ แดงคริ", "redcrit2": "⚔⚡ แดงคริ ⭐", "redburn": "⚔🔥 แดงเผา", "redburn2": "⚔🔥 แดงเผา ⭐", "orange": "🪙 ส้ม", "blue": "🛡 น้ำเงิน", "blue2": "🛡 น้ำเงิน ⭐", "bluechain": "🛡⛓ น้ำเงินโซ่", "bluechain2": "🛡⛓ น้ำเงินโซ่ ⭐"}
	var result: Array = []
	while true:
		rw_clear(v, "%s %s" % [card.icon, card.name])
		var info := Label.new()
		var chosen := "  ".join(picks.map(func(c): return trace_gem_name(v, c, names)))
		info.text = "%s\n\nเลือกแล้ว %d / %d :  %s\nสำรับตอนนี้ %d ใบ" % [card.text, picks.size(), int(card.picks), chosen, Chaos.deck_total(v.sim)]
		info.add_theme_font_size_override("font_size", 36)
		info.position = Vector2(0, 170)
		info.size = Vector2(1920, 300)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.reward_ui.add_child(info)
		var cols: Array = []
		for cn in Chaos.COLORS:
			if cn in ["red", "orange", "blue"] or int(v.sim.run_deck.get(cn, 0)) > 0:
				cols.append(cn)
		var bw := 320.0 if cols.size() <= 4 else 230.0
		var per_row := mini(cols.size(), 7)
		for ci in cols.size():
			var c: String = cols[ci]
			var row := floori(float(ci) / per_row)
			var in_row := mini(per_row, cols.size() - row * per_row)
			var bx0 := (1920.0 - (in_row * (bw + 30.0) - 30.0)) * 0.5
			var used := picks.count(c)
			var left := int(v.sim.run_deck.get(c, 0)) - used
			var b := rw_button(v, "%s\nในสำรับ %d" % [trace_gem_name(v, c, names), left], Vector2(bx0 + (ci % per_row) * (bw + 30.0), 490 + row * 135), Vector2(bw, 120), 36 if cols.size() <= 4 else 28)
			b.disabled = left <= 0 or picks.size() >= int(card.picks) or not Chaos.can_pick(card, c)
			b.pressed.connect(func(): _chaos_step.emit("pick:" + c))
		var ok_b := rw_button(v, "ใช้การ์ด %d 🪙" % int(card.price), Vector2(560, 800), Vector2(380, 100), 40)
		ok_b.disabled = not Chaos.valid(v.sim, card, picks)
		ok_b.pressed.connect(func(): _chaos_step.emit("ok"))
		var clr := rw_button(v, "ล้างที่เลือก", Vector2(960, 800), Vector2(220, 100), 32)
		clr.disabled = picks.is_empty()
		clr.pressed.connect(func(): _chaos_step.emit("clear"))
		var cancel := rw_button(v, "ยกเลิก", Vector2(1200, 800), Vector2(200, 100), 32)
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


func open_deck(v: Control) -> void:
	if v.busy or v.over:
		return
	for ch in v.deck_ui.get_children():
		ch.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: v.deck_ui.visible = false)
	v.deck_ui.add_child(dim)
	var title := Label.new()
	title.text = "สำรับ · เหลือ %d จาก %d ใบ" % [v.sim.deck.size(), v._deck_total()]
	title.add_theme_font_size_override("font_size", 48)
	title.position = Vector2(0, 122)
	title.size = Vector2(1920, 68)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.deck_ui.add_child(title)
	var owned: Array = v.sim.vouchers.owned
	var vbar := Panel.new()
	vbar.position = Vector2(200, 198)
	vbar.size = Vector2(1520, 76)
	vbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbar_sb := StyleBoxFlat.new()
	vbar_sb.bg_color = Color(0.08, 0.10, 0.17, 0.92)
	vbar_sb.border_color = Color("#e6bb70")
	vbar_sb.set_border_width_all(2)
	vbar_sb.set_corner_radius_all(12)
	vbar.add_theme_stylebox_override("panel", vbar_sb)
	v.deck_ui.add_child(vbar)
	if owned.is_empty():
		var vempty := Label.new()
		vempty.text = "Voucher ที่ถือครอง: ยังไม่มี (ซื้อได้ที่ร้านค้าบทละ 1 ใบ)"
		vempty.add_theme_font_size_override("font_size", 22)
		vempty.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		vempty.size = vbar.size
		vempty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vempty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vbar.add_child(vempty)
	else:
		var vhead := Label.new()
		vhead.text = "Voucher (%d/%d):" % [owned.size(), Voucher.DEFINITIONS.size()]
		vhead.add_theme_font_size_override("font_size", 22)
		vhead.add_theme_color_override("font_color", Color("#ffd681"))
		vhead.position = Vector2(16, 0)
		vhead.size = Vector2(164, 76)
		vhead.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vbar.add_child(vhead)
		var v_gap := 8.0
		var v_w := minf(210.0, (1320.0 - float(maxi(owned.size() - 1, 0)) * v_gap) / maxf(float(owned.size()), 1.0))
		for vi in owned.size():
			var vid := String(owned[vi])
			var ventry: Dictionary = Voucher.definition(vid)
			var pill := Panel.new()
			pill.position = Vector2(186.0 + float(vi) * (v_w + v_gap), 8)
			pill.size = Vector2(v_w, 60)
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var psb := StyleBoxFlat.new()
			psb.bg_color = Color("#282144")
			psb.border_color = Color("#e3bc77")
			psb.set_border_width_all(2)
			psb.set_corner_radius_all(8)
			pill.add_theme_stylebox_override("panel", psb)
			vbar.add_child(pill)
			var vtex: Texture2D = v.hud.tex(v, Voucher.icon_path(vid))
			if vtex != null:
				var vp := TextureRect.new()
				vp.texture = vtex
				vp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				vp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				vp.position = Vector2(6, 10)
				vp.size = Vector2(36, 40)
				vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pill.add_child(vp)
			var vtxt := Label.new()
			vtxt.text = "%s\n%s" % [String(ventry.get("name", vid)), Voucher.short_badge(vid)]
			vtxt.add_theme_font_size_override("font_size", 14)
			vtxt.add_theme_color_override("font_color", Color("#fff3da"))
			vtxt.position = Vector2(46, 5)
			vtxt.size = Vector2(v_w - 50.0, 50)
			vtxt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			vtxt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pill.add_child(vtxt)
	var left := {}
	for c in v.sim.deck:
		left[c] = int(left.get(c, 0)) + 1
	var names := {"red": "⚔ โจมตี", "red2": "⚔ โจมตี Lv2 ⭐", "redcrit": "⚔⚡ โจมตีคริ", "redcrit2": "⚔⚡ โจมตีคริ Lv2 ⭐", "redburn": "⚔🔥 โจมตีเผาไหม้", "redburn2": "⚔🔥 โจมตีเผาไหม้ Lv2 ⭐", "orange": "🪙 เหรียญ", "blue": "🛡 โล่", "blue2": "🛡 โล่ Lv2 ⭐", "bluechain": "🛡⛓ โล่โซ่สะท้อน", "bluechain2": "🛡⛓ โล่โซ่สะท้อน Lv2 ⭐"}
	var y := 0.0
	var rows: Array = []
	for rc in Chaos.COLORS:
		if rc in ["red", "orange", "blue"] or int(v.sim.run_deck.get(rc, 0)) > 0:
			rows.append(rc)
	var row_step := 210.0 if rows.size() <= 3 else clampf(640.0 / rows.size(), 110.0, 170.0)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(200, 290)
	scroll.size = Vector2(1540, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.deck_ui.add_child(scroll)
	var contents := Control.new()
	contents.custom_minimum_size = Vector2(1520, rows.size() * row_step)
	scroll.add_child(contents)
	for c in rows:
		var total := int(v.sim.run_deck.get(c, 0))
		var step := minf(76.0, 1500.0 / maxf(float(total), 1.0))
		var rem := int(left.get(c, 0))
		var lbl := Label.new()
		lbl.text = "%s   เหลือ %d / %d" % [trace_gem_name(v, c, names), rem, total]
		lbl.add_theme_font_size_override("font_size", 34)
		lbl.position = Vector2(0, y)
		lbl.size = Vector2(1520, 50)
		contents.add_child(lbl)
		for i in total:
			var t := TextureRect.new()
			t.texture = v._gem_tex(c)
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
	v.deck_ui.add_child(hint)
	v.deck_ui.visible = true


func _deck_breakdown_text(run_deck: Dictionary) -> String:
	var red := 0
	var blue := 0
	var orange := 0
	var lv2 := 0
	var crit := 0
	var traced := 0
	for k in run_deck:
		var n := int(run_deck[k])
		if n <= 0:
			continue
		var ks := String(k)
		if ks.ends_with("_trace"):
			traced += n
		var base := ks.trim_suffix("_trace")
		if base.ends_with("2"):
			lv2 += n
		if "crit" in base:
			crit += n
		if base.begins_with("red"):
			red += n
		elif base.begins_with("blue"):
			blue += n
		elif base.begins_with("orange"):
			orange += n
	var parts: Array[String] = ["⚔ แดง %d" % red, "🛡 น้ำเงิน %d" % blue, "🪙 ส้ม %d" % orange]
	var mods: Array[String] = []
	if lv2 > 0:
		mods.append("Lv2 %d" % lv2)
	if crit > 0:
		mods.append("Crit %d" % crit)
	if traced > 0:
		mods.append("Trace %d" % traced)
	if not mods.is_empty():
		parts.append("(%s)" % " · ".join(mods))
	return "  ·  ".join(parts)


func _summary_box(parent: Control, rect: Rect2, fill: Color, rim: Color, radius: int = 18) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = rim
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func run_end(v: Control, won: bool) -> void:
	if v.reward_ui != null and is_instance_valid(v.reward_ui):
		v.reward_ui.queue_free()
	v.reward_ui = Control.new()
	v.reward_ui.name = "RunSummary"
	v.reward_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.reward_ui.z_index = 120
	v.add_child(v.reward_ui)
	var st: Dictionary = v.sim.run_summary()
	var rim := Color("#f2d293") if won else Color("#d46a6a")
	var title := "🏆 พิชิต ToBeyond! ผ่านครบ %d ด่าน" % int(st.max_stage) if won else "💀 พ่ายแพ้ที่ด่าน %d" % int(st.stage)
	rw_clear(v, title)
	var card := _summary_box(v.reward_ui, Rect2(220, 155, 1480, 725), Color("#19182c", 0.96), rim, 22)
	var sub := Label.new()
	var region_idx := clampi(floori(float(int(st.stage) - 1) / float(v.sim.REGION_SIZE)), 0, 2)
	var region_names := ["ป่าคริสตัล (Forest)", "ทุ่งน้ำแข็ง (Icefield)", "ดินแดนเถ้าถ่าน (Ashland)"]
	var boss_note := (" · บอส: %s" % v.sim.boss.name_th) if (not won and v.sim.boss != null) else ""
	sub.text = "%s%s  |  ❤ เลือดสุดท้าย %d / %d  |  🪙 เหรียญคงเหลือ %d" % [
		region_names[region_idx], boss_note, maxi(0, roundi(float(st.hp))), roundi(float(st.max_hp)), int(st.gold)]
	sub.add_theme_font_size_override("font_size", 30)
	sub.add_theme_color_override("font_color", rim)
	sub.position = Vector2(40, 22)
	sub.size = Vector2(1400, 48)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(sub)

	# 2x3 KPI stats grid
	var kpis := [
		["ด่านที่ผ่าน", "%d / %d" % [int(st.stages_cleared), int(st.max_stage)]],
		["เทิร์นทั้งหมด", "%d รอบ" % int(st.walks)],
		["ดาเมจรวม", "%d" % int(st.damage_dealt)],
		["ดาเมจสูงสุด / รอบ", "%d" % int(st.max_walk_dmg)],
		["คอมโบป๊อปสูงสุด", "%d ครั้ง" % int(st.max_pops)],
		["เหรียญที่หาได้รวม", "%d 🪙" % int(st.gold_earned)],
	]
	for idx in kpis.size():
		var col := idx % 3
		var row := idx / 3
		var box := _summary_box(card, Rect2(48 + col * 468, 92 + row * 126, 444, 106), Color("#24233e"), Color("#4b4970"), 14)
		var kl := Label.new()
		kl.text = kpis[idx][0]
		kl.add_theme_font_size_override("font_size", 24)
		kl.add_theme_color_override("font_color", Color("#b5c1c1"))
		kl.position = Vector2(20, 12)
		kl.size = Vector2(404, 34)
		box.add_child(kl)
		var kv := Label.new()
		kv.text = kpis[idx][1]
		kv.add_theme_font_size_override("font_size", 38)
		kv.add_theme_color_override("font_color", Color("#f7e8c4"))
		kv.position = Vector2(20, 48)
		kv.size = Vector2(404, 48)
		box.add_child(kv)

	# Artifact build strip
	var build_box := _summary_box(card, Rect2(48, 362, 1384, 188), Color("#201f36"), Color("#4b4970"), 14)
	var bt := Label.new()
	bt.text = "บิลด์ Artifact (%d ช่อง)  ·  Voucher %d ใบ" % [int(st.slots_count), int(st.vouchers_count)]
	bt.add_theme_font_size_override("font_size", 26)
	bt.add_theme_color_override("font_color", Color("#f2d293"))
	bt.position = Vector2(24, 14)
	bt.size = Vector2(1336, 38)
	build_box.add_child(bt)
	if v.sim.slots.is_empty():
		var empty_l := Label.new()
		empty_l.text = "ไม่มี Artifact ในรันนี้"
		empty_l.add_theme_font_size_override("font_size", 28)
		empty_l.add_theme_color_override("font_color", Color("#8f9aa3"))
		empty_l.position = Vector2(24, 78)
		empty_l.size = Vector2(1336, 48)
		build_box.add_child(empty_l)
	else:
		var count: int = v.sim.slots.size()
		var cell_w := mini(186, int(1336 / maxi(1, count)) - 10)
		for i in count:
			var art: Resource = v.sim.slots[i]
			var pill := _summary_box(build_box, Rect2(24 + i * (cell_w + 10), 62, cell_w, 106), Color("#2c2a4a"), Color("#6d6a99"), 12)
			var icon_tex: Texture2D = v.tray.artifact_icon(v, art.id)
			if icon_tex != null:
				var tr := TextureRect.new()
				tr.texture = icon_tex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.position = Vector2(cell_w * 0.5 - 22, 10)
				tr.size = Vector2(44, 44)
				pill.add_child(tr)
			var an := Label.new()
			an.text = art.name_th
			an.add_theme_font_size_override("font_size", 20)
			an.add_theme_color_override("font_color", Color("#f7e8c4"))
			an.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			an.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			an.position = Vector2(6, 56 if icon_tex != null else 30)
			an.size = Vector2(cell_w - 12, 46)
			pill.add_child(an)

	# Final deck summary
	var deck_box := _summary_box(card, Rect2(48, 572, 1384, 122), Color("#201f36"), Color("#4b4970"), 14)
	var dt := Label.new()
	dt.text = "เด็คสุดท้าย (%d ใบ)" % int(st.deck_total)
	dt.add_theme_font_size_override("font_size", 26)
	dt.add_theme_color_override("font_color", Color("#f2d293"))
	dt.position = Vector2(24, 14)
	dt.size = Vector2(1336, 36)
	deck_box.add_child(dt)
	var dv := Label.new()
	dv.text = _deck_breakdown_text(st.run_deck)
	dv.add_theme_font_size_override("font_size", 30)
	dv.add_theme_color_override("font_color", Color("#f7e8c4"))
	dv.position = Vector2(24, 58)
	dv.size = Vector2(1336, 48)
	deck_box.add_child(dv)

	var restart := rw_button(v, "เริ่มรันใหม่", Vector2(780, 912), Vector2(360, 96), 40)
	restart.pressed.connect(func(): v.get_tree().reload_current_scene())
