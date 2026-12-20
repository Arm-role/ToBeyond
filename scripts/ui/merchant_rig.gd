extends Control
## Port of approved S5.3B and S5.4 transforms in the 624-unit SVG space.
const ROOT := "res://assets/flat-vector-derived/merchant/"
const PARTS := ["shadow","right-leg","left-leg","body","right-arm","right-shoulder","left-arm","left-shoulder","belt","right-pouch","pouch-scroll","left-pouch","potion","hat","hat-accessories","head","face-expression","beard","mustache"]
const PIVOTS := {
	"shadow": Vector2(304, 584),
	"right-leg": Vector2(236, 515),
	"left-leg": Vector2(366, 515),
	"body": Vector2(286, 392),
	"right-arm": Vector2(221, 302),
	"right-shoulder": Vector2(230, 294),
	"left-arm": Vector2(383, 305),
	"left-shoulder": Vector2(365, 295),
	"belt": Vector2(279, 410),
	"right-pouch": Vector2(202, 403),
	"pouch-scroll": Vector2(206, 404),
	"left-pouch": Vector2(371, 421),
	"potion": Vector2(324, 418),
	"hat": Vector2(306, 187),
	"hat-accessories": Vector2(402, 133),
	"head": Vector2(295, 256),
	"face-expression": Vector2(299, 215),
	"beard": Vector2(282, 260),
	"mustache": Vector2(277, 239),
}
const KEYS := [[0.0,0.0],[0.48,-5.0],[1.12,25.0],[1.58,15.0],[2.03,29.0],[2.48,17.0],[2.94,25.0],[3.65,0.0],[4.8,0.0]]
const PERIOD := 4.8
const TRADE_TIME := 1.05
const VISUAL_SCALE := 0.6850
var textures: Dictionary = {}
var master: Texture2D
var idle_time := 0.0
var trade_time := TRADE_TIME
var buying := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	master = load(ROOT + "merchant-master.svg") as Texture2D
	for id in PARTS:
		textures[id] = load(ROOT + id + ".svg") as Texture2D
	queue_redraw()

func react(kind: String) -> void:
	buying = kind == "buy"
	trade_time = 0.0

func _process(delta: float) -> void:
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	idle_time = fposmod(idle_time + dt, PERIOD)
	trade_time = minf(TRADE_TIME, trade_time + dt)
	queue_redraw()

func _sample(t: float) -> float:
	for i in range(1, KEYS.size()):
		if t <= KEYS[i][0]:
			var u := clampf((t - float(KEYS[i-1][0])) / (float(KEYS[i][0]) - float(KEYS[i-1][0])), 0.0, 1.0)
			return lerpf(KEYS[i-1][1], KEYS[i][1], u*u*(3.0-2.0*u))
	return 0.0

func _rot(angle: float, p: Vector2) -> Transform2D:
	var a := deg_to_rad(angle)
	return Transform2D(a, p - p.rotated(a))

func pose(id: String, t: float, trade: float = TRADE_TIME) -> Transform2D:
	if id in ["shadow", "right-leg", "left-leg"]:
		return Transform2D.IDENTITY
	var theta := TAU * t / PERIOD
	var breath := (1.0-cos(theta))*0.5
	var sway := sin(theta*2.0)*breath
	var u := clampf(trade / TRADE_TIME, 0.0, 1.0)
	var pulse := sin(PI*u) if u < 1.0 else 0.0
	var bounce := sin(TAU*u)*pulse
	var greeting := _sample(t)+(20.0 if buying else -14.0)*pulse
	var lift := maxf(0.0,greeting)/29.0
	var pivot := Vector2(300,515)
	var scale_xy := Vector2(1.0+0.014*breath,1.0+0.012*breath)
	var scaling := Transform2D(Vector2(scale_xy.x,0),Vector2(0,scale_xy.y),pivot-pivot*scale_xy)
	var upper := _rot(2.6*lift+0.6*sway+(5.0 if buying else -4.0)*pulse,pivot)*scaling
	var face := upper*_rot(-4.5*lift+1.6*sway-5.0*pulse,PIVOTS["head"])
	var hat := face*_rot(2.8*lift+1.6*sway+3.0*bounce,PIVOTS["hat"])
	match id:
		"right-arm": return upper*_rot(greeting,PIVOTS[id])
		"left-arm": return upper*_rot(-5.0*lift+2.0*sway+(-12.0 if buying else 10.0)*pulse,PIVOTS[id])
		"head","face-expression","mustache": return face
		"beard": return face*_rot(2.8*sway,PIVOTS[id])
		"hat","hat-accessories": return hat
		"potion": return upper*_rot(11.0*sway-4.0*lift+9.0*bounce,PIVOTS[id])
	return upper

func _projection() -> Transform2D:
	var factor := minf(size.x,size.y)/624.0
	var offset := (size-Vector2.ONE*624.0*factor)*0.5
	var foot := Vector2(294.875,598.625)
	var foot_local := foot*factor+offset
	var sf := factor*VISUAL_SCALE
	return Transform2D(Vector2(sf,0),Vector2(0,sf),foot_local-foot*sf)

## Coordinates in the parent shop, not screen pixels.
func trade_anchor() -> Vector2:
	return get_transform() * (_projection() * (pose("left-pouch",idle_time,trade_time) * Vector2(371,435)))

func _draw() -> void:
	if master == null:
		return
	var p := _projection()
	var rect := Rect2(Vector2.ZERO,Vector2(624,624))
	for id in PARTS:
		var tex: Texture2D = textures.get(id)
		if tex != null:
			draw_set_transform_matrix(p*pose(id,idle_time,trade_time))
			draw_texture_rect(tex,rect,false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
