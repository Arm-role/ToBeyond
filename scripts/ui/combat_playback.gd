extends RefCounted
## Replays deterministic DominoSim walk events with character animations, laser/orb VFX,
## floating numbers, damage tally, and screen shake.

const CombatFX := preload("res://scripts/vfx/combat_effect.gd")
const ChargeOrb := preload("res://scripts/vfx/charge_orb.gd")
const BeamFX := preload("res://scripts/vfx/laser_beam.gd")

const HIT_HOLD := 0.4   # pause after each hit so the attack lands before the fireball moves on
var _recent_floats: Array = []   # [position, time ms] of floating texts still on screen


func react(v: Control, node: Control, home: Vector2, dx: float, tint: Color, s: float = 1.0) -> void:
	if v._react_tw.has(node) and v._react_tw[node].is_valid():
		v._react_tw[node].kill()
	node.position = home
	node.scale = Vector2.ONE
	node.rotation = 0.0
	node.modulate = tint
	var tw := v.create_tween()
	v._react_tw[node] = tw
	tw.tween_property(node, "position:x", home.x + dx, 0.05)
	tw.parallel().tween_property(node, "scale", Vector2(s, s), 0.05)
	tw.parallel().tween_property(node, "modulate", Color.WHITE, 0.15)
	tw.tween_property(node, "position:x", home.x, 0.10)
	tw.parallel().tween_property(node, "scale", Vector2.ONE, 0.10)


func windup(v: Control) -> void:
	if v.enemy.pose_time <= 0.0:
		v.enemy.prepare(0.46)
	var ft := v.create_tween()
	ft.tween_property(v.flag, "scale", Vector2(1.3, 1.3), 0.06)
	ft.tween_property(v.flag, "scale", Vector2.ONE, 0.10)
	if v.flag2.visible:
		var ft2 := v.create_tween()
		ft2.tween_property(v.flag2, "scale", Vector2(1.3, 1.3), 0.06)
		ft2.tween_property(v.flag2, "scale", Vector2.ONE, 0.10)


func badge_show(v: Control, block: int) -> void:
	if v._react_tw.has(v.badge) and v._react_tw[v.badge].is_valid():
		v._react_tw[v.badge].kill()
	v.badge.modulate = Color.WHITE
	v.badge.scale = Vector2.ONE
	v.badge.visible = block > 0
	v.badge.text = "🛡%d" % block
	if block > 0:
		var tw := v.create_tween()
		v._react_tw[v.badge] = tw
		tw.tween_property(v.badge, "scale", Vector2(1.3, 1.3), 0.05)
		tw.tween_property(v.badge, "scale", Vector2.ONE, 0.08)


func badge_break(v: Control) -> void:
	if not v.badge.visible:
		return
	if v._react_tw.has(v.badge) and v._react_tw[v.badge].is_valid():
		v._react_tw[v.badge].kill()
	var tw := v.create_tween()
	v._react_tw[v.badge] = tw
	tw.tween_property(v.badge, "scale", Vector2(1.5, 1.5), 0.12)
	tw.parallel().tween_property(v.badge, "modulate:a", 0.0, 0.12)
	tw.tween_callback(func(): v.badge.visible = false)


func hero_c(v: Control) -> Vector2:
	return fx_local(v, v.hero.body_position())


func enemy_c(v: Control) -> Vector2:
	return fx_local(v, v.enemy.body_position())


func fx_local(v: Control, point: Vector2) -> Vector2:
	return v.get_global_transform().affine_inverse() * point


func effect(v: Control, kind: String, a: Vector2, b: Vector2, tint: Color) -> CombatFX:
	var fx := CombatFX.new()
	fx.configure(kind, a, b, tint)
	v.add_child(fx)
	return fx


func weapon_charge(v: Control, actor: Control, seconds: float, tint: Color) -> void:
	var fx := CombatFX.new()
	fx.configure("charge", Vector2.ZERO, Vector2.ZERO, tint)
	fx.follow_weapon(actor, v, seconds)
	v.add_child(fx)


func impact(v: Control, at: Vector2, tint: Color, shield: bool = false) -> void:
	effect(v, "shield" if shield else "impact", at, at, tint)


func player_beam(v: Control, a: Vector2, b: Vector2) -> void:
	var fx := BeamFX.new()
	fx.configure(a, b)
	v.add_child(fx)


func laser(v: Control, a: Vector2, b: Vector2, col: Color, w: float = 15.0) -> void:
	var l := Line2D.new()
	l.default_color = col
	l.width = w
	l.z_index = 30
	l.add_point(a)
	l.add_point(a)
	v.add_child(l)
	var tw := v.create_tween()
	tw.tween_method(func(p: Vector2): l.set_point_position(1, p), a, b, 0.08)
	tw.tween_interval(0.03)
	tw.tween_property(l, "modulate:a", 0.0, 0.10)
	tw.tween_callback(l.queue_free)


func volley_time(count: int) -> float:
	var n := clampi(count, 1, 12)
	var g0 := minf(0.12, 0.8 / n)
	var duration := 0.10 + 0.16 + 0.22 + minf(0.015, 0.08 / n) * (n - 1)
	for i in range(n - 1):
		duration += g0 * lerpf(1.0, 0.5, float(i) / maxf(1.0, n - 1.0))
	return duration


func charge_volley(v: Control, from: Vector2, to: Vector2, count: int, fill: Color, rim: Color) -> void:
	var n := clampi(count, 1, 12)
	var g0 := minf(0.12, 0.8 / n)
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
		v.add_child(ball)
		balls.append(ball)
		var tw := v.create_tween()
		tw.tween_property(ball, "scale", Vector2(1.5, 1.5), 0.06)
		tw.tween_property(ball, "scale", Vector2.ONE, 0.06)
		pops.append(tw)
		if v.sfx != null:
			v.sfx.step(i)
		var gap := g0 * lerpf(1.0, 0.5, float(i) / maxf(1.0, n - 1.0))
		await v.get_tree().create_timer(gap if i < n - 1 else 0.10).timeout
	for i in n:
		pops[i].kill()
		var ball: Control = balls[i]
		var ang := TAU * i / n - PI * 0.5
		var pt := v.create_tween().set_parallel(true)
		pt.tween_property(ball, "scale", Vector2(1.3, 1.3), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pt.tween_property(ball, "position", from + Vector2(cos(ang), sin(ang)) * radius * 0.8 - Vector2(13, 13), 0.16)
		pt.chain().tween_property(ball, "scale", Vector2.ONE, 0.06)
	await v.get_tree().create_timer(0.16).timeout
	if v.sfx != null:
		v.sfx.play("whoosh", 1.0, -8.0)
	var last: Tween = null
	for i in n:
		var ball: Control = balls[i]
		var spread := Vector2(0, (i - (n - 1) * 0.5) * 5.0)
		var tw := v.create_tween()
		tw.tween_interval(minf(0.015, 0.08 / n) * i)
		tw.tween_property(ball, "position", to - Vector2(13, 13) + spread, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(ball.queue_free)
		last = tw
	await last.finished


func strike_fx(v: Control, _t: int, kind: String) -> Vector2:
	if kind == "riposte":
		var target := enemy_c(v)
		laser(v, hero_c(v), target, Color("#ffd966"), 22.0)
		return target
	var target := hero_c(v)
	if kind == "blocked":
		target += Vector2(45, 0)
	effect(v, "shockwave", fx_local(v, v.enemy.weapon_position()), target, Color("#c697ff"))
	return target


func pop(v: Control, b: Control, s: float) -> void:
	var base: Vector2 = v.hud.tile_target_scale() if b in v.tile_btns else Vector2.ONE
	var tw := v.create_tween()
	tw.tween_property(b, "scale", base * s, 0.07)
	tw.tween_property(b, "scale", base, 0.12)


func float_text(v: Control, text: String, at: Vector2, col: Color) -> void:
	var now := Time.get_ticks_msec()
	_recent_floats = _recent_floats.filter(func(r): return now - r[1] < 700)
	var stacked := 0
	for r in _recent_floats:
		if absf(r[0].x - at.x) < 110.0 and absf(r[0].y - at.y) < 70.0 * (stacked + 1):
			stacked += 1
	_recent_floats.append([at, now])
	at.y -= 60.0 * stacked
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 64)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.position = at
	l.z_index = 20
	v.add_child(l)
	var tw := v.create_tween()
	tw.tween_property(l, "position:y", at.y - 90.0, 0.6)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func shake(v: Control, amount: float) -> void:
	var tw := v.create_tween()
	for k in 5:
		tw.tween_property(v, "position", Vector2(randf_range(-amount, amount), randf_range(-amount, amount)), 0.04)
	tw.tween_property(v, "position", Vector2.ZERO, 0.05)


func _next_pass(evs: Array, j: int) -> int:
	for q in range(j + 1, evs.size()):
		if evs[q].k == "pass":
			return q
	return -1


func _pass_is_empty(evs: Array, j: int, prev_tile: int) -> bool:
	if prev_tile < 0 or j + 1 >= evs.size() or evs[j + 1].k != "pass":
		return false
	var t: int = evs[j].tile
	var n: int = evs[j + 1].tile
	return (prev_tile < t and t < n) or (prev_tile > t and t > n)


func _strike_after(evs: Array, p: int) -> bool:
	for q in range(p + 1, evs.size()):
		if evs[q].k == "pass":
			return false
		if evs[q].k == "strike":
			return true
	return false


func play_walk(v: Control, evs: Array) -> void:
	v.hud.set_combat_phase(v, true)
	var steps := 0
	for ev in evs:
		if ev.k == "pass":
			steps += 1
	v.combat_step = 0
	v.combat_total_steps = v.N
	if v.step_lbl != null:
		v.step_lbl.text = "0 / %d" % v.N
	var step_dur: float = minf(0.42, v.MAX_WALK_TIME / float(maxi(steps, 1)))
	var seen := 0
	var prev_tile := -1
	var result := ""
	var shield_hold_used := 0.0
	for j in evs.size():
		var ev: Dictionary = evs[j]
		match ev.k:
			"ignite":
				v.tray.cards_reset(v)
				v.hud.reset_martial_slots(v)
				v.fire.position = Vector2(v.HERO_HOME.x + 20.0, v.COMBAT_ROW_Y - 26.0)
				v.fire.visible = true
				badge_show(v, 0)
				react(v, v.hero, v.HERO_HOME, 0.0, Color.WHITE, 1.15)
			"pass":
				seen += 1
				v.hud.set_active_tile(v, ev.tile)
				v.combat_step = ev.tile + 1
				if v.step_lbl != null:
					v.step_lbl.text = "%d / %d" % [v.combat_step, v.N]
				if v._smoke() and (absi(ev.tile - v.v_flag) <= 2 or (v.v_flag2 >= 0 and absi(ev.tile - v.v_flag2) <= 2)):
					v.flag_seen = true
					v._refresh()
				var np := _next_pass(evs, j)
				if np >= 0 and _strike_after(evs, np):
					windup(v)
				var fire_target := Vector2(v.hud.tile_target_pos(v, ev.tile).x, v.COMBAT_ROW_Y - 26.0)
				if ev.tile == prev_tile:
					await v.get_tree().create_timer(0.08).timeout
				elif _pass_is_empty(evs, j, prev_tile):
					pass
				else:
					var dur: float = lerpf(step_dur, step_dur * 0.6, float(seen) / float(maxi(steps, 1)))
					var tw := v.create_tween()
					tw.tween_property(v.fire, "position", fire_target, dur)
					await tw.finished
				prev_tile = ev.tile
			"fire":
				await _handle_fire(v, ev)
			"martial_trigger":
				await _handle_martial(v, ev)
			"pop":
				v.sfx.step(ev.nth - 1)
				pop(v, v.tile_btns[ev.tile], 1.3)
				if ev.get("crit", false):
					float_text(v, "คริ! ×2", v.ENEMY_HOME + Vector2(60, -50), Color("#ffb347"))
					shake(v, 8.0)
					await v.get_tree().create_timer(0.12).timeout
				if ev.get("nullified", false):
					float_text(v, "0", v.ENEMY_HOME + Vector2(60, 0), Color("#9a9aa6"))
			"hit":
				await _handle_hit(v, ev)
			"heal":
				v.v_hp = ev.hp_after
				float_text(v, "+%d" % roundi(ev.amount), v.HERO_HOME + Vector2(60, 0), Color("#7be0a0"))
				v._refresh()
			"shield":
				var st: int = int(ev.get("tile", -1))
				if st >= 0 and st < v.tile_btns.size() and ev.amount > 0:
					var sb: Control = v.tile_btns[st]
					await charge_volley(v, v.hud.tile_target_pos(v, st) + sb.size * 0.5, hero_c(v), roundi(ev.amount), Color("#3b8cff"), Color("#bfe0ff"))
				badge_show(v, ev.total)
				impact(v, hero_c(v) + Vector2(45, 0), Color("#7fb8ff"), true)
				float_text(v, "🛡+%d" % ev.amount, v.hud.tile_target_pos(v, ev.tile) + Vector2(36, -30), Color("#7fb8ff"))
			"strike":
				if ev.redirect == "enemy" or ev.dealt <= 0.0:
					v.enemy.release(HIT_HOLD)
				if ev.redirect == "" and ev.dealt <= 0.0:
					var target := strike_fx(v, ev.tile, "blocked")
					await v.get_tree().create_timer(CombatFX.TRAVEL).timeout
					shield_hold_used = CombatFX.TRAVEL
					impact(v, target, Color("#7fb8ff"), true)
					v.sfx.play("chime", 1.5)
					float_text(v, "กันได้!", v.HERO_HOME + Vector2(20, 0), Color("#7fb8ff"))
			"shield_break":
				if int(ev.get("left", 0)) > 0:
					badge_show(v, int(ev.left))
				else:
					badge_break(v)
				v._refresh()
				await v.get_tree().create_timer(maxf(0.01, 0.3 - shield_hold_used)).timeout
				shield_hold_used = 0.0
			"flag_move":
				if v.v_flag == ev.from:
					v.v_flag = ev.to
				else:
					v.v_flag2 = ev.to
				v._refresh()
			"spawn":
				v.v_board[ev.tile] = {"color": ev.color, "kept": false}
				v._refresh()
			"capped":
				float_text(v, "สุดทาง", Vector2(v.hud.tile_target_pos(v, ev.tile).x, v.COMBAT_ROW_Y - 120.0), Color("#c8c8d0"))
			"gold":
				var gt: int = int(ev.get("tile", -1))
				if ev.src == "base" and gt >= 0 and gt < v.tile_btns.size() and ev.amount > 0:
					var gb: Control = v.tile_btns[gt]
					await charge_volley(v, v.hud.tile_target_pos(v, gt) + gb.size * 0.5, hero_c(v), roundi(ev.amount), Color("#ffa733"), Color("#ffe0a0"))
				v.v_gold = ev.total
				float_text(v, "+%d 🪙" % ev.amount, v.ENEMY_HOME + Vector2(40, 60), Color("#ffd966"))
				v._refresh()
			"kill":
				result = ev.target
	v.hud.set_active_tile(v, -1)
	v.fire.visible = false
	if v.tally_lbl != null:
		v.tally_lbl.visible = false
	if result == "enemy":
		await v._win()
	elif result == "hero":
		badge_break(v)
		v._refresh()
		await v.get_tree().create_timer(0.3).timeout
		v._lose()
	else:
		await v.get_tree().create_timer(0.35).timeout
		v._new_turn()


func _handle_fire(v: Control, ev: Dictionary) -> void:
	v.tray.card_fire(v, ev.art, ev.order)
	v.tray.fire_link(v, ev)
	v.sfx.play("chime", 1.0 + 0.06 * mini(ev.order, 10), -10.0)
	var is_boss: bool = ev.art == "enemy"
	if is_boss:
		react(v, v.enemy, v.ENEMY_HOME, 10.0, Color("#c9a0ff"), 1.08)
	var shown: bool = is_boss or v.slot_arr.any(func(d): return d != null and d.id == ev.art)
	var first: bool = shown and not v.fired_arts.has(ev.art)
	v.fired_arts[ev.art] = true
	var same_pop: bool = ev.get("cause_i", -1) == v.last_cause and v.last_cause >= 0
	v.last_cause = ev.get("cause_i", -1)
	if same_pop and shown:
		await v.get_tree().create_timer(v.FIRE_HOLD * 0.6).timeout
	elif first:
		await v.get_tree().create_timer(v.FIRE_HOLD * 1.8).timeout
	elif shown and v.fire_hold_used < v.FIRE_HOLD_MAX:
		v.fire_hold_used += v.FIRE_HOLD
		await v.get_tree().create_timer(v.FIRE_HOLD).timeout


func _handle_hit(v: Control, ev: Dictionary) -> void:
	var travel := BeamFX.RELEASE
	if ev.target == "enemy":
		if ev.via == "reflect":
			var target := strike_fx(v, ev.tile, "riposte")
			await v.get_tree().create_timer(travel).timeout
			v.v_enemy_hp = roundi(ev.hp_after)
			impact(v, target, Color("#ffd966"))
			v.sfx.play("hit")
			shake(v, 10.0)
			react(v, v.enemy, v.ENEMY_HOME, 24.0, Color("#ffe08a"), 1.1)
			float_text(v, "↩ -%d" % roundi(ev.amount), v.ENEMY_HOME + Vector2(40, 0), Color("#ffd966"))
			tally_add(v, ev.src, roundi(ev.amount))
		else:
			if ev.src == "base":
				var tb: Control = v.tile_btns[ev.tile]
				var charge_time := volley_time(roundi(ev.amount))
				v.hero.prepare(charge_time)
				weapon_charge(v, v.hero, charge_time, Color("#ff9d65"))
				await charge_volley(v, v.hud.tile_target_pos(v, ev.tile) + tb.size * 0.5, fx_local(v, v.hero.weapon_position_at(v.hero.release_time())), roundi(ev.amount), Color("#ff3b3b"), Color("#ffc2a8"))
			else:
				v.hero.prepare(0.16)
				weapon_charge(v, v.hero, 0.16, Color("#ff9d65"))
				await v.get_tree().create_timer(0.16).timeout
			v.hero.release(HIT_HOLD)
			var target := enemy_c(v)
			player_beam(v, fx_local(v, v.hero.weapon_position()), target)
			await v.get_tree().create_timer(travel).timeout
			v.v_enemy_hp = roundi(ev.hp_after)
			impact(v, target, Color("#ff9360"))
			v.sfx.play("hit")
			shake(v, 6.0)
			react(v, v.enemy, v.ENEMY_HOME, 14.0, Color("#ff9a9a"))
			float_text(v, "-%d" % roundi(ev.amount), v.ENEMY_HOME + Vector2(60, 0), v.COL["red"])
			tally_add(v, ev.src, roundi(ev.amount))
	else:
		if roundi(ev.amount) > 0:
			var charge_time := volley_time(roundi(ev.amount))
			var release_pt := fx_local(v, v.enemy.weapon_position_at(v.enemy.release_time()))
			var volley_from := Vector2(minf(enemy_c(v).x - 165.0, release_pt.x - 95.0), minf(enemy_c(v).y - 10.0, release_pt.y - 25.0))
			v.enemy.prepare(charge_time)
			weapon_charge(v, v.enemy, charge_time, Color("#b648f0"))
			await charge_volley(v, volley_from, release_pt, roundi(ev.amount), Color("#a24dff"), Color("#e0c2ff"))
		v.enemy.release(HIT_HOLD)
		var target := strike_fx(v, ev.tile, "hit")
		travel = CombatFX.TRAVEL
		await v.get_tree().create_timer(travel).timeout
		v.v_hp = ev.hp_after
		impact(v, target, Color("#c697ff"))
		v.sfx.play("hurt")
		shake(v, 14.0)
		react(v, v.hero, v.HERO_HOME, -14.0, Color("#ff6b6b"))
		float_text(v, "-%d" % roundi(ev.amount), v.HERO_HOME + Vector2(60, 0), Color("#ff4d5e"))
	v._refresh()
	await v.get_tree().create_timer(HIT_HOLD - travel).timeout


func tally_add(v: Control, src: String, amount: int) -> void:
	v.tally[src] = int(v.tally.get(src, 0)) + amount
	var total := 0
	for k in v.tally:
		total += int(v.tally[k])
	if v.tally_lbl == null:
		v.tally_lbl = v.hud.add_label(v, "", 56, Vector2(980, 260), 340.0)
		v.tally_lbl.add_theme_color_override("font_color", Color("#ffd966"))
		v.tally_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		v.tally_lbl.add_theme_constant_override("outline_size", 10)
		v.tally_lbl.z_index = 20
		v.tally_lbl.pivot_offset = Vector2(170, 45)
	v.tally_lbl.text = "💥 %d" % total
	v.tally_lbl.visible = true
	v.tally_lbl.scale = Vector2(1.3, 1.3)
	v.create_tween().tween_property(v.tally_lbl, "scale", Vector2.ONE, 0.2)
	if src != "base":
		var c: Vector2 = v.tray.card_center(v, src)
		if c != Vector2.ZERO:
			float_text(v, "+%d" % amount, c + Vector2(-24, -56), Color("#ffd966"))
		v.tray.show_artifact_fx(v, src, " +%d" % amount)


func _handle_martial(v: Control, ev: Dictionary) -> void:
	v.hud.mark_martial_triggered(v, int(ev.get("slot", -1)))
	if v.sfx != null:
		v.sfx.play("chime", 1.35, -6.0)
	react(v, v.hero, v.HERO_HOME, 26.0, Color("#ffd966"), 1.18)
	var eff := String(ev.get("effect", ""))
	var amt := int(ev.get("amount", 0))
	var res_txt := "+%d DMG" % amt if eff == "damage" else ("+%d 🛡" % amt if eff == "shield" else ("+%d 🛡 · +%d DMG" % [amt, amt] if eff == "counter" else "×%d" % amt))
	var box := Panel.new()
	box.size = Vector2(390, 92)
	box.position = Vector2(v.HERO_HOME.x + 210.0, v.HERO_HOME.y - 36.0)
	box.pivot_offset = box.size * 0.5
	box.z_index = 35
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1d1433", 0.94)
	sb.border_color = Color("#ffd966")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	box.add_theme_stylebox_override("panel", sb)
	v.add_child(box)
	var l1 := Label.new()
	l1.text = "%s %s!  Lv.%d" % [String(ev.get("icon", "🥋")), String(ev.get("name", "")), int(ev.get("level", 1))]
	l1.position = Vector2(12, 8)
	l1.size = Vector2(366, 38)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 28)
	l1.add_theme_color_override("font_color", Color("#ffd966"))
	l1.add_theme_color_override("font_outline_color", Color.BLACK)
	l1.add_theme_constant_override("outline_size", 5)
	box.add_child(l1)
	var l2 := Label.new()
	l2.text = "%s   ·   %s" % [String(ev.get("pattern", "")), res_txt]
	l2.position = Vector2(12, 48)
	l2.size = Vector2(366, 34)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 22)
	l2.add_theme_color_override("font_color", Color("#fff4db"))
	box.add_child(l2)
	box.scale = Vector2(0.82, 0.82)
	var tw := v.create_tween()
	tw.tween_property(box, "scale", Vector2(1.06, 1.06), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(0.55)
	tw.tween_property(box, "position:y", box.position.y - 34.0, 0.28)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 0.28)
	tw.tween_callback(box.queue_free)
	await v.get_tree().create_timer(0.32).timeout
