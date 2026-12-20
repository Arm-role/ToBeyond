extends Control
## S1/S5 layout and animation port. This screen only emits choices; the
## Domino view applies the existing Shop/Chaos rules and owns the run.
signal chosen(action: Dictionary)
const Shop := preload("res://scripts/core/domino_shop.gd")
const Chaos := preload("res://scripts/core/domino_chaos.gd")
const Sim := preload("res://scripts/core/domino_sim.gd")
const Merchant := preload("res://scripts/ui/merchant_rig.gd")
const ArenaLayout := preload("res://scripts/ui/arena_layout.gd")
const FlatCharacter := preload("res://scripts/ui/flat_character.gd")
const FlatHP := preload("res://scripts/ui/flat_hp_bar.gd")
const GOLD := Color("#e6bb70")
const NAVY := Color("#20233e")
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

func _style(bg: Color, rim: Color, width: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rim
	s.set_border_width_all(width)
	s.set_corner_radius_all(13)
	return s

func _panel(parent: Control, r: Rect2, rim: Color = GOLD) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel",_style(NAVY,rim))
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
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _picture(parent: Control, file: String, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	p.texture = load("res://assets/flat-vector/"+file) as Texture2D
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _button(parent: Control, value: String, r: Rect2, fs: int = 26, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.position = r.position
	b.custom_minimum_size = Vector2.ZERO
	b.size = r.size
	b.add_theme_font_size_override("font_size",fs)
	var bg := Color("#efbd60") if primary else Color("#343650")
	var ink := Color("#38260d") if primary else Color("#fff3da")
	for state in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(state,_style(bg.lightened(0.12) if state == "hover" else bg,GOLD))
		b.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",ink)
	parent.add_child(b)
	return b

func _rarity(info: Dictionary) -> Color:
	return Color({"common":"#8aa0b8","uncommon":"#6fd08c","rare":"#ffcf5a","chaos":"#bd9be8","util":"#e3bc77"}.get(info.get("rarity",info.get("kind","common")),"#8aa0b8"))

func _card(data: Dictionary, r: Rect2, compact: bool = false) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.name = data.get("node","ShopCard")
	b.tooltip_text = ""
	var rim := _rarity(data)
	for st in ["normal","hover","pressed","disabled"]:
		if data.kind == "art":
			b.add_theme_stylebox_override(st,game._artifact_style(String(data.rarity)))
		else:
			b.add_theme_stylebox_override(st,_style(Color("#332a50") if data.kind == "chaos" else NAVY,rim))
	add_child(b)
	var w := r.size.x
	var h := r.size.y
	var tex: Texture2D = game._artifact_icon(String(data.get("id","")))
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(6,h*0.21 if not compact else 4)
		icon.size = Vector2(w-12,h*0.46 if not compact else h-8)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
	else:
		_text(b,String(data.icon),Rect2(0,h*0.22 if not compact else 0,w,h*0.45 if not compact else h),48 if not compact else 36,rim)
	if not compact:
		var title := _text(b,String(data.title).trim_prefix("Chaos "),Rect2(6,8,w-12,62),22)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text(b,String(data.get("rarity",data.kind)).to_upper(),Rect2(4,h-79,w-8,29),17,rim)
		_text(b,String(data.foot),Rect2(4,h-47,w-8,39),26,Color("#ffd681"))
	if not data.ok:
		b.modulate = Color(1,1,1,0.65)
	b.pressed.connect(_tooltip.bind(data,b))
	return b

func _art(d: Resource, kind: String, index: int, cost: int, ok: bool) -> Dictionary:
	var data: Dictionary = game._art_info(d,"◆ %d"%cost,"ขาย +%d"%cost if kind=="sell" else "ซื้อ %d"%cost,ok,func():pass)
	data["action"] = kind
	data["index"] = index
	data["cost"] = cost
	data["node"] = "Owned%d"%index if kind=="sell" else "Artifact%d"%index
	return data

func render(stock: Array, chaos: Array, rerolls: int) -> void:
	clear()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_picture(self,"environment.svg",Rect2(0,0,1920,1080)).stretch_mode = TextureRect.STRETCH_SCALE
	_panel(self,Rect2(42,28,360,68))
	_text(self,"ร้านค้า · หลังด่าน %d"%game.stage,Rect2(42,28,360,68),31)
	_panel(self,Rect2(1693,28,185,68))
	_text(self,"◆ %d"%game.sim.gold,Rect2(1693,28,185,68),38,Color("#ffd681"))
	_picture(self,"artifact-frame.svg",Rect2(650,15,620,174)).stretch_mode = TextureRect.STRETCH_SCALE
	_text(self,"Artifact %d/%d"%[game.sim.slots.size(),game.SLOTS],Rect2(805,22,310,40),25)
	for i in range(5):
		var d = game.slot_arr[i]
		var r := Rect2(720+i*99,78,84,83)
		if d == null:
			_picture(self,"artifact-empty.svg",r)
		else:
			_card(_art(d,"sell",i,Shop.sell_value(d),true),r,true)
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
	_text(self,"HP %d / %d"%[roundi(game.sim.hp),roundi(game.sim.max_hp)],ArenaLayout.HERO_HP_RECT,26)
	merchant = Merchant.new()
	merchant.name = "ShopMerchant"
	var merchant_box := ArenaLayout.merchant_rect()
	merchant.position = merchant_box.position
	merchant.size = merchant_box.size
	merchant.idle_time = idle_clock
	add_child(merchant)
	var shelf := _panel(self,Rect2(54,554,1812,343))
	shelf.name = "ShopShelf"
	_text(self,"ARTIFACT",Rect2(239,548,740,42),25)
	_text(self,"CHAOS",Rect2(990,548,554,42),25)
	_text(self,"VOUCHER",Rect2(1560,548,280,42),25)
	var rc: int = game.sim.vouchers.effective_price(Shop.reroll_cost(rerolls))
	var rb := _button(self,"สุ่มใหม่\n◆ %d"%rc,Rect2(78,631,150,112),25)
	rb.name = "Reroll"
	rb.disabled = game.sim.gold < rc
	rb.pressed.connect(func(): chosen.emit({"action":"reroll","cost":rc}))
	var free: int = game.slot_arr.find(null)
	for i in range(stock.size()):
		var d = stock[i]
		var r := Rect2(244+i*185,596,174,266)
		if d == null:
			_panel(self,r,Color("#55536d"))
			_text(self,"ขายแล้ว",r,22)
		else:
			var cost: int = game.sim.vouchers.effective_price(Shop.price(d))
			_card(_art(d,"buy",i,cost,free>=0 and free<game.SLOTS and game.sim.gold>=cost),r)
	for i in range(chaos.size()):
		var cc = chaos[i]
		var r := Rect2(988+i*185,596,174,266)
		if cc == null:
			_panel(self,r,Color("#55536d"))
			_text(self,"ใช้แล้ว",r,22)
		else:
			var cost: int = cc.price
			var data: Dictionary = game._chaos_info(cc,"◆ %d"%cost,"ใช้การ์ด %d"%cost,game.sim.gold>=cost,func():pass)
			data.merge({"action":"chaos","index":i,"cost":cost,"node":"Chaos%d"%i})
			_card(data,r)
	var id: String = game.sim.vouchers.offer(floori(float(game.stage - 1) / Sim.REGION_SIZE), game.sim.voucher_rng)
	var entry: Dictionary = game.sim.vouchers.definition(id)
	if entry.is_empty():
		_panel(self,Rect2(1560,596,280,266))
		_text(self,"ไม่มี Voucher",Rect2(1560,596,280,266),24)
	else:
		var cost: int = entry.cost
		var body: String = {"artifact_slots":"เพิ่มช่อง Artifact +1 ช่อง","hand_size":"เพิ่ม Gem ในมือ +1","discards":"เพิ่มจำนวนทิ้ง +1","discount_percent":"ลดราคา Artifact และสุ่มใหม่ 15%"}.get(entry.modifier,"")
		var data := {"kind":"util","title":entry.name,"sub":"Voucher · ตลอด Run","body":body,"foot":"◆ %d"%cost,"act":"ซื้อ %d"%cost,"ok":game.sim.gold>=cost,"action":"voucher","id":id,"cost":cost,"icon":"✦","node":"Voucher"}
		_card(data,Rect2(1560,596,280,266))
	var deck := _button(self,"สำรับ · %d ใบ"%Chaos.deck_total(game.sim),Rect2(54,935,286,110),29)
	deck.name = "ShopDeck"
	deck.pressed.connect(_deck)
	_text(self,"แตะการ์ดเพื่อดูความสามารถ · แตะพื้นที่ว่างเพื่อปิด",Rect2(390,955,1050,64),23)
	var next := _button(self,"ไปต่อ ▶",Rect2(1526,935,340,112),35,true)
	next.name = "ShopNext"
	next.pressed.connect(func(): chosen.emit({"action":"next"}))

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
	var x := clampf(r.get_center().x-235,20,1430)
	var y := r.end.y+12 if r.position.y<200 else r.position.y-265
	tip = _panel(self,Rect2(x,y,470,250),_rarity(data))
	tip.name = "ShopTooltip"
	tip.z_index = 20
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := _text(tip,data.title,Rect2(15,9,410,46),27)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text(tip,data.sub,Rect2(14,57,440,30),19,_rarity(data))
	var body := _text(tip,data.body,Rect2(22,87,426,90),23)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close := _button(tip,"×",Rect2(427,8,35,35),20)
	close.pressed.connect(_dismiss)
	var b := _button(tip,data.act if data.ok else "ไม่สามารถซื้อได้",Rect2(18,184,434,55),25,true)
	b.name = "ShopConfirm"
	b.disabled = not data.ok
	var selection := data.duplicate()
	selection["from"] = r.get_center()
	b.pressed.connect(func(): _dismiss(); chosen.emit(selection))

func _deck() -> void:
	_dismiss()
	tip = _panel(self,Rect2(420,180,1080,650))
	tip.z_index = 25
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	_text(tip,"สำรับ · %d ใบ"%Chaos.deck_total(game.sim),Rect2(0,15,1080,80),36)
	var kinds: Array = Chaos.COLORS.filter(func(c): return int(game.sim.run_deck.get(c,0))>0)
	var cols := mini(7,maxi(1,kinds.size()))
	var rows := ceili(float(kinds.size())/cols)
	var cell_w := 980.0/cols
	var cell_h := minf(205.0,430.0/maxi(rows,1))
	for i in kinds.size():
		var c: String = kinds[i]
		var amount: int = game.sim.run_deck.get(c,0)
		var p := TextureRect.new()
		p.texture = game._gem_tex(c)
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var icon_size := minf(150.0,minf(cell_w-12.0,cell_h-56.0))
		p.position = Vector2(50+(i%cols)*cell_w+(cell_w-icon_size)*0.5,100+floori(float(i)/cols)*cell_h)
		p.size = Vector2.ONE*icon_size
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tip.add_child(p)
		_text(tip,"× %d%s"%[amount," · รอย +2" if c.ends_with(Chaos.TRACE_SUFFIX) else ""],Rect2(50+(i%cols)*cell_w,p.position.y+icon_size,cell_w,44),20 if cols>4 else 26)
	var b := _button(tip,"ปิด",Rect2(420,550,240,75),30)
	b.pressed.connect(_dismiss)

func trade(data: Dictionary) -> void:
	if not is_instance_valid(merchant):
		return
	var selling: bool = data.action == "sell"
	merchant.react("sell" if selling else "buy")
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 30
	add_child(fx)
	elapsed = 0.0
	var start: Vector2 = data.get("from",Vector2(960,715))
	var merchant_point: Vector2 = merchant.trade_anchor()
	var end: Vector2 = merchant_point if selling else data.get("target",ArenaLayout.HERO_HP_RECT.get_center())
	var token := _panel(fx,Rect2(0,0,100,125),_rarity(data))
	var tex: Texture2D = game._artifact_icon(String(data.get("id","")))
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = Vector2(100,125)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		token.add_child(icon)
	else:
		_text(token,String(data.get("icon","◆")),Rect2(0,0,100,125),48)
	tokens.append({"node":token,"a":start,"b":end,"delay":0.04,"travel":0.53,"arc":85.0,"card":true,"follow_b":selling})
	var a := Vector2(1785,62) if not selling else merchant_point
	var b := merchant_point if not selling else Vector2(1785,62)
	for i in mini(int(data.cost),6):
		var coin := _text(fx,"◆",Rect2(0,0,44,44),36,Color("#ffd681"))
		tokens.append({"node":coin,"a":a,"b":b,"delay":0.1+i*0.045,"travel":0.37,"arc":55.0+i*7.0,"card":false,"follow_b":not selling})
	var delta := _text(fx,("%s%d Gold"%["+" if selling else "−",data.cost]),Rect2(1650,105,260,55),28,Color("#ffd681"))
	tokens.append({"node":delta,"a":Vector2(1780,142),"b":Vector2(1780,126),"delay":0.0,"travel":0.75,"arc":0.0,"card":false,"delta":true})
	_process(0.0)

func _process(delta: float) -> void:
	if not is_instance_valid(fx):
		return
	elapsed += delta/maxf(Engine.time_scale,0.001)
	for token in tokens:
		var n: Control = token.node
		var t := clampf((elapsed-float(token.delay))/float(token.travel),0.0,1.0)
		var k := t*t*(3.0-2.0*t)
		var dest: Vector2 = merchant.trade_anchor() if token.get("follow_b",false) else token.b
		n.position = Vector2(token.a).lerp(dest,k)-Vector2(0,float(token.arc)*4.0*k*(1.0-k))-n.size*0.5
		n.pivot_offset = n.size*0.5
		n.scale = Vector2.ONE*(1.0-0.58*k) if token.card else Vector2.ONE
		n.modulate.a = 0.0 if elapsed<token.delay else (1.0-clampf((elapsed-0.65)/0.4,0.0,1.0) if token.get("delta",false) else 1.0-clampf((t-0.84)/0.16,0.0,1.0))
	if elapsed>=1.05:
		fx.queue_free()
		fx = null
		tokens.clear()
