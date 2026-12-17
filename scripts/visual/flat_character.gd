extends Control
## Rigid SVG-part rig. Geometry and stacking order are from approved masters.
## Keyframes ported from V7.1 / V8.1 attack.js. Combat playback owns timing.
const HERO_KEYS := [
	[0.0,0,0,0,0,0,0], [0.20,-3,-6,8,2,-5,2], [0.52,-3,-8,16,0,-3,0],
	[0.63,5,-7,54,-2,7,-4], [0.71,7,-8,53,-3,10,-5], [0.80,3,-5,54,-1,4,-2],
	[0.95,1,-3,28,0,1,0], [1.25,0,0,0,0,0,0], [1.36,0,0,0,0,0,0]]
const ENEMY_KEYS := [
	[0.0,0,0,0,0,0], [0.24,4,-12,12,2,-7], [0.46,5,-18,23,3,-8],
	[0.58,-7,54,15,-3,8], [0.66,-8,58,12,-3,7], [0.76,-4,36,7,-1,3],
	[1.18,0,0,0,0,0], [1.44,0,0,0,0,0]]
const HERO_PARTS := ["cape","left-leg","right-leg","staff","body","right-arm","left-arm","head","main-hair","scarf","magic-orbit"]
const ENEMY_PARTS := ["right-arm","right-leg","left-leg","body","main-hair","right-horn","head","left-horn","left-arm","mace"]
var side: String = ""
var master: Texture2D
var parts: Dictionary = {}
var names: Array = []
var native_size := Vector2.ONE
signal pose_updated
var pose_time: float = 0.0:
	set(v):
		pose_time = v
		pose_updated.emit()
		queue_redraw()
var pose_tween: Tween
# Idle is opt-in for live combat/shop actors; existing pose labs remain exact.
const IDLE_PERIOD := 3.2
const ENEMY_IDLE_PERIOD := 4.2
const IDLE_BLEND := 0.24
var idle_enabled := false
var idle_time := 0.0
var idle_weight := 1.0
var attack_active := false
var entering_attack := false
var entry_angles: Array = [0.0,0.0,0.0,0.0,0.0,0.0]

static func live_idle_allowed() -> bool:
	if "--no-hero-idle" in OS.get_cmdline_user_args():
		return false
	if OS.has_feature("web"):
		return not bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('idle') === '0'",true))
	return true

func enable_idle(enabled: bool = true) -> void:
	idle_enabled = enabled and side in ["hero","enemy"]
	idle_weight = 1.0
	queue_redraw()

func idle_period() -> float:
	return IDLE_PERIOD if side == "hero" else ENEMY_IDLE_PERIOD

func _process(delta: float) -> void:
	if not idle_enabled:
		return
	var dt := delta / maxf(Engine.time_scale,0.001)
	idle_time = fposmod(idle_time + dt, idle_period())
	if not attack_active:
		idle_weight = minf(1.0,idle_weight + dt / IDLE_BLEND)
		queue_redraw()

# upper / shoulder / wrist / head / cape / scarf angles.
# A calm weight shift, visible staff rock, delayed cloth follow-through.
# All terms vanish at the loop seam and preserve the original grip.
func idle_angles(t: float) -> Array:
	var period := idle_period()
	var phase := TAU * fposmod(t,period) / period
	var breath := (1.0-cos(phase))*0.5
	var sway := sin(phase)*breath
	# Enemy uses a slower, heavier forward weight shift. Head/horns/hair
	# remain a unit, and the club wrist rotates about its existing grip.
	if side == "enemy":
		return [-3.2*breath+1.4*sway, 8.0*breath+2.0*sway, 7.0*breath-2.0*sway, 3.5*breath-1.6*sway, -4.5*breath+1.8*sway]
	var cloth := sin(phase-0.65)*breath
	return [2.8*breath+1.6*sway, -6.5*breath+2.8*sway, 12.0*breath-3.5*sway, -3.8*breath+1.2*sway, 6.5*cloth+3.5*breath, -9.0*cloth-3.0*breath]

func _weighted_idle() -> Array:
	var angles := idle_angles(idle_time)
	for i in angles.size():
		angles[i] = float(angles[i])*idle_weight
	return angles

func idle_transform(id: String,t: float) -> Transform2D:
	return _actor_transform(id,idle_angles(t))

func current_transform(id: String) -> Transform2D:
	if not idle_enabled:
		return part_transform(id,pose_time)
	if not attack_active and is_zero_approx(pose_time):
		return _actor_transform(id,_weighted_idle())
	if entering_attack:
		var a := sample(pose_time)
		var w := 1.0-clampf(pose_time/0.20,0.0,1.0)
		w = w*w*(3.0-2.0*w)
		for i in a.size():
			a[i] = float(a[i])+float(entry_angles[i])*w
		return _actor_transform(id,a)
	return part_transform(id,pose_time)

func configure(kind: String) -> void:
	side = kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	master = load("res://assets/flat-vector/" + side + ".svg") as Texture2D
	names = HERO_PARTS if side == "hero" else ENEMY_PARTS
	native_size = Vector2(1140, 825) if side == "hero" else Vector2(1185, 840)
	for id in names:
		var path := "res://assets/flat-vector-derived/characters/%s/%s.svg" % [side, id]
		parts[id] = load(path) as Texture2D
	queue_redraw()

func release_time() -> float:
	return 0.63 if side == "hero" else 0.58

func duration() -> float:
	return 1.36 if side == "hero" else 1.44

func seek(t: float) -> void:
	pose_time = clampf(t, 0.0, duration())

func stop_pose() -> void:
	if pose_tween != null and pose_tween.is_valid():
		pose_tween.kill()
	attack_active = false
	entering_attack = false
	idle_weight = 0.0
	seek(0.0)

func prepare(seconds: float) -> void:
	var from := _weighted_idle() if idle_enabled and not attack_active and is_zero_approx(pose_time) else sample(0.0)
	stop_pose()
	entry_angles = from
	attack_active = true
	entering_attack = idle_enabled
	pose_tween = create_tween()
	pose_tween.tween_property(self, "pose_time", release_time(), maxf(seconds, 0.01))
	pose_tween.tween_callback(func(): seek(release_time()))

func release(seconds: float = 0.4) -> void:
	if pose_tween != null and pose_tween.is_valid():
		pose_tween.kill()
	attack_active = true
	entering_attack = false
	seek(release_time())
	pose_tween = create_tween()
	pose_tween.tween_property(self, "pose_time", duration(), maxf(seconds, 0.01))
	pose_tween.tween_callback(func():
		attack_active = false
		idle_weight = 0.0
		seek(0.0))

func sample(t: float) -> Array:
	var keys: Array = HERO_KEYS if side == "hero" else ENEMY_KEYS
	if t <= 0.0:
		return keys[0].slice(1)
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if t <= float(b[0]):
			var a: Array = keys[i - 1]
			var u := clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			var angles: Array = []
			for j in range(1, a.size()):
				angles.append(lerpf(float(a[j]), float(b[j]), u))
			return angles
	return keys.back().slice(1)

func _rot(degrees: float, pivot: Vector2) -> Transform2D:
	var angle := deg_to_rad(degrees)
	return Transform2D(angle, pivot - pivot.rotated(angle))

func _hero_transform(id: String, a: Array) -> Transform2D:
	if id.ends_with("-leg"):
		return Transform2D.IDENTITY
	var upper := _rot(a[0], Vector2(565, 506))
	var arm := _rot(a[1], Vector2(638, 390))
	var wrist := _rot(a[2], Vector2(779, 437))
	match id:
		"staff", "magic-orbit": return upper * arm * wrist
		"left-arm": return upper * arm
		"right-arm": return upper * _rot(-float(a[1]) * 0.17, Vector2(472, 389))
		"head", "main-hair": return upper * _rot(a[3], Vector2(568, 326))
		"cape": return upper * _rot(a[4], Vector2(485, 350))
		"scarf": return upper * _rot(a[5], Vector2(560, 355))
	return upper

func part_transform(id: String, t: float) -> Transform2D:
	return _actor_transform(id,sample(t))

func _actor_transform(id: String,a: Array) -> Transform2D:
	if id.ends_with("-leg"):
		return Transform2D.IDENTITY
	if side == "hero":
		return _hero_transform(id,a)
	var upper := _rot(a[0], Vector2(751, 540))
	var arm := _rot(a[1], Vector2(540, 410))
	match id:
		"mace": return upper * arm * _rot(a[2], Vector2(445, 596))
		"right-arm": return upper * arm
		"head", "main-hair", "left-horn", "right-horn": return upper * _rot(a[3], Vector2(609, 310))
		"left-arm": return upper * _rot(a[4], Vector2(907, 321))
	return upper

func _native_to_local() -> Transform2D:
	var factor := minf(size.x / native_size.x, size.y / native_size.y)
	var offset := (size - native_size * factor) * 0.5
	return Transform2D(Vector2(factor, 0), Vector2(0, factor), offset)

func weapon_position() -> Vector2:
	var id := "staff" if side == "hero" else "mace"
	var point := Vector2(961,201) if side == "hero" else Vector2(275,620)
	return get_global_transform() * (_native_to_local() * (current_transform(id) * point))

func weapon_position_at(t: float) -> Vector2:
	var id := "staff" if side == "hero" else "mace"
	var point := Vector2(961, 201) if side == "hero" else Vector2(275, 620)
	return get_global_transform() * (_native_to_local() * (part_transform(id, t) * point))

func body_position() -> Vector2:
	var point := Vector2(565, 455) if side == "hero" else Vector2(751, 440)
	return get_global_transform() * (_native_to_local() * (current_transform("body") * point))

func _draw() -> void:
	if master == null:
		return
	var projection := _native_to_local()
	var rect := Rect2(Vector2.ZERO, native_size)
	# Static labs retain the composite. Live idle uses the same approved parts.
	if not idle_enabled and (is_zero_approx(pose_time) or pose_time >= (1.25 if side == "hero" else 1.18)):
		draw_set_transform_matrix(projection)
		draw_texture_rect(master, rect, false)
	else:
		for id in names:
			var tex: Texture2D = parts.get(id)
			if tex != null:
				draw_set_transform_matrix(projection * current_transform(id))
				draw_texture_rect(tex, rect, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
