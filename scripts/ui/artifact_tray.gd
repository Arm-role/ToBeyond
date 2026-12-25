extends RefCounted
## Manages the Balatro-style Artifact (Joker) tray, slot swapping, tooltips, order badges,
## and trigger pulse/callout animations.

const Catalog := preload("res://scripts/core/domino_catalog.gd")


func artifact_icon(v: Control, id: String) -> Texture2D:
	var derived := "res://assets/flat-vector-derived/artifacts/icon-" + id + ".svg"
	if ResourceLoader.exists(derived):
		return v.hud.tex(v, derived)
	var base := "res://assets/flat-vector/icon-" + id + ".svg"
	if ResourceLoader.exists(base):
		return v.hud.tex(v, base)
	return null


func artifact_style(v: Control, rarity: String) -> StyleBoxTexture:
	var key := rarity if rarity in ["common", "uncommon", "rare"] else "common"
	return v.hud.flat_style(v, "card-" + key + ".svg")


func on_slot(v: Control, i: int) -> void:
	if v.busy or v.over:
		return
	if v.slot_sel == -1:
		if v.slot_arr[i] != null:
			v.slot_sel = i
			slot_tip(v, v.slot_arr[i])
	elif v.slot_sel == i:
		v.slot_sel = -1
	else:
		var t = v.slot_arr[v.slot_sel]
		v.slot_arr[v.slot_sel] = v.slot_arr[i]
		v.slot_arr[i] = t
		v.slot_sel = -1
		apply_slots(v)
		v.sfx.play("place", 1.3, -8.0)
	refresh_slots(v)


func slot_tip(v: Control, d: Resource) -> void:
	v.art_pop_l.icon.text = d.icon
	v.art_pop_l.icon_pic.texture = artifact_icon(v, String(d.id))
	v.art_pop_l.icon_pic.visible = v.art_pop_l.icon_pic.texture != null
	v.art_pop_l.icon.visible = not v.art_pop_l.icon_pic.visible
	v.art_pop_l.title.text = d.name_th
	v.art_pop_l.sub.text = "%s · %s" % [v.ARCH_TH.get(d.archetype, ""), v.RARITY_TH.get(d.rarity, "")]
	v.art_pop_l.body.text = d.text_th


func apply_slots(v: Control) -> void:
	var owned: Array = []
	for i in mini(v.SLOTS, v.slot_arr.size()):
		var d = v.slot_arr[i]
		if d != null:
			owned.append(d)
	v.sim.slots = owned


func card_target_y(v: Control, i: int) -> float:
	if v.combat_phase:
		return v.COMBAT_CARD_Y
	var d = v.slot_arr[i]
	return v.CARD_Y - (12.0 if i == v.slot_sel and d != null else 0.0)


func card_target_scale() -> Vector2:
	return Vector2.ONE


func joker_card_style(rarity: String, filled: bool, picked: bool, st: String) -> StyleBoxFlat:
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


func process_hover(v: Control, delta: float) -> void:
	v._joker_time += delta
	for i in v.slot_btns.size():
		var b: Button = v.slot_btns[i]
		if v.slot_arr.size() <= i or v.slot_arr[i] == null:
			b.rotation = 0.0
			continue
		if v._react_tw.has(b) and v._react_tw[b].is_valid() and v._react_tw[b].is_running():
			continue
		var sway := sin(v._joker_time * 1.9 + float(i) * 1.25) * 0.022
		b.rotation = (-0.06 if i == v.slot_sel and not v.busy else 0.0) + sway


func refresh_slots(v: Control) -> void:
	var width: float = float(v.SLOTS) * v.CARD_W + float(v.SLOTS - 1) * v.CARD_GAP
	var x0: float = (1920.0 - width) * 0.5
	v.joker_tray.position.x = x0 - v.TRAY_PAD_X
	v.joker_tray.size.x = width + v.TRAY_PAD_X * 2.0
	v.cards_lbl.position.x = x0 - v.TRAY_PAD_X
	for i in v.MAX_SLOTS:
		v.slot_btns[i].visible = i < v.SLOTS
		v.slot_btns[i].position.x = x0 + float(i) * (v.CARD_W + v.CARD_GAP)
	for i in v.SLOTS:
		var d = v.slot_arr[i]
		var b: Button = v.slot_btns[i]
		var c: Dictionary = v.slot_cards[i]
		var filled := d != null
		b.text = ""
		b.tooltip_text = d.text_th if filled else ""
		b.disabled = v.busy
		if v._phase_tw == null or not v._phase_tw.is_valid() or not v._phase_tw.is_running():
			b.position.y = card_target_y(v, i)
		c.art_win.visible = filled
		c.empty_mark.visible = not filled
		c.icon.text = d.icon if filled else ""
		c.icon_pic.texture = artifact_icon(v, String(d.id)) if filled else null
		c.icon_pic.visible = c.icon_pic.texture != null
		c.icon.visible = filled and not c.icon_pic.visible
		c.name.text = d.name_th if filled else ""
		c.name.modulate = Color.WHITE
		c.sub.visible = filled
		c.sub.text = ("%d · %s" % [i + 1, v.ARCH_TH.get(d.archetype, "")]) if filled else ""
		var rar := String(d.rarity) if filled else "common"
		if filled:
			var chip_sb := StyleBoxFlat.new()
			chip_sb.bg_color = {"common": Color("#367bd6"), "uncommon": Color("#28aa63"), "rare": Color("#d98622")}.get(rar, Color("#367bd6"))
			chip_sb.set_corner_radius_all(5)
			c.sub.add_theme_stylebox_override("normal", chip_sb)
		var picked: bool = i == v.slot_sel and filled and not v.busy
		c.selected.visible = picked
		for st in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(st, joker_card_style(rar, filled, picked, st))
		var orders: Array = v.card_orders.get(String(d.id), []) if filled else []
		show_art_orders(v, c, orders)
	var owned := 0
	for o in v.slot_arr:
		if o != null:
			owned += 1
	v.cards_lbl.text = "%d / %d" % [owned, v.SLOTS]
	v.art_pop.visible = v.slot_sel >= 0 and v.slot_arr[v.slot_sel] != null and not v.busy


func show_art_orders(v: Control, c: Dictionary, orders: Array) -> void:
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
		badge.add_theme_stylebox_override("normal", v.hud.flat_style(v, "order-badge.svg"))
	else:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("#ffd966")
		bs.set_corner_radius_all(15)
		badge.add_theme_color_override("font_color", Color("#1a1428"))
		badge.add_theme_stylebox_override("normal", bs)


func cards_reset(v: Control) -> void:
	v.card_orders.clear()
	v.fire_hold_used = 0.0
	v.fired_arts.clear()
	v.last_cause = -1
	v.tally.clear()
	if v.tally_lbl != null:
		v.tally_lbl.visible = false
	for c in v.slot_cards:
		show_art_orders(v, c, [])


func fire_link(v: Control, ev: Dictionary) -> void:
	var t: int = ev.get("tile", -1)
	if t < 0 or t >= v.N:
		return
	for i in v.SLOTS:
		var d = v.slot_arr[i]
		if d != null and d.id == ev.art:
			var from: Vector2 = v.tile_btns[t].get_global_rect().get_center()
			var to: Vector2 = v.slot_btns[i].get_global_rect().get_center()
			v.playback.laser(v, from, to, Color("#ffd966"), 6.0)
			return


func card_fire(v: Control, art: String, order: int) -> void:
	for i in v.SLOTS:
		var d = v.slot_arr[i]
		if d == null or d.id != art:
			continue
		var list: Array = v.card_orders.get(art, [])
		list.append(order)
		v.card_orders[art] = list
		show_art_orders(v, v.slot_cards[i], list)
		var b: Button = v.slot_btns[i]
		var base := card_target_scale()
		if v._react_tw.has(b) and v._react_tw[b].is_valid():
			v._react_tw[b].kill()
		b.scale = base
		b.modulate = Color(1.5, 1.4, 1.0)
		v.create_tween().tween_property(b, "modulate", Color.WHITE, 0.22)
		var tw := v.create_tween()
		tw.tween_property(b, "scale", base * 1.15, 0.08)
		tw.parallel().tween_property(b, "rotation", 0.14, 0.08)
		tw.tween_property(b, "scale", base, 0.11)
		tw.parallel().tween_property(b, "rotation", -0.07, 0.07)
		tw.tween_property(b, "rotation", 0.0, 0.08)
		v._react_tw[b] = tw
		show_artifact_fx(v, art)
		return


func show_artifact_fx(v: Control, art: String, bonus_text: String = "") -> void:
	if v.artifact_fx_lbl == null:
		return
	var title := ""
	if art == "enemy":
		title = v.v_boss.name_th if v.v_boss != null else "ศัตรู"
	else:
		for d in v.slot_arr:
			if d != null and d.id == art:
				title = d.name_th
				break
	if title == "":
		return
	v.artifact_fx_lbl.text = "✨ %s %s" % [title, bonus_text if bonus_text != "" else "ทำงาน"]
	v.artifact_fx_lbl.visible = true
	v.artifact_fx_lbl.modulate.a = 1.0
	if v._fx_callout_tw != null and v._fx_callout_tw.is_valid():
		v._fx_callout_tw.kill()
	v._fx_callout_tw = v.create_tween()
	v._fx_callout_tw.tween_interval(0.55)
	v._fx_callout_tw.tween_property(v.artifact_fx_lbl, "modulate:a", 0.0, 0.25)
	v._fx_callout_tw.tween_callback(func(): if v.artifact_fx_lbl: v.artifact_fx_lbl.visible = false)


func card_center(v: Control, art: String) -> Vector2:
	for i in v.SLOTS:
		var d = v.slot_arr[i]
		if d != null and d.id == art:
			return v.slot_btns[i].get_global_rect().get_center()
	return Vector2.ZERO


func start_arts(v: Control) -> void:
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
		if d != null and i < v.SLOTS:
			v.slot_arr[i] = d
			i += 1
	apply_slots(v)
