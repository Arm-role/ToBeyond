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
var pose_time: float = 0.0:
	set(v):
		pose_time = v
		queue_redraw()
var pose_tween: Tween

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
	seek(0.0)

func prepare(seconds: float) -> void:
	stop_pose()
	pose_tween = create_tween()
	pose_tween.tween_property(self, "pose_time", release_time(), maxf(seconds, 0.01))
	pose_tween.tween_callback(func(): seek(release_time()))

func release(seconds: float = 0.4) -> void:
	if pose_tween != null and pose_tween.is_valid():
		pose_tween.kill()
	seek(release_time())
	pose_tween = create_tween()
	pose_tween.tween_property(self, "pose_time", duration(), maxf(seconds, 0.01))
	pose_tween.tween_callback(func(): seek(0.0))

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

func part_transform(id: String, t: float) -> Transform2D:
	if id.ends_with("-leg"):
		return Transform2D.IDENTITY
	var a := sample(t)
	if side == "hero":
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
	return weapon_position_at(pose_time)

func weapon_position_at(t: float) -> Vector2:
	var id := "staff" if side == "hero" else "mace"
	var point := Vector2(961, 201) if side == "hero" else Vector2(275, 620)
	return get_global_transform() * (_native_to_local() * (part_transform(id, t) * point))

func body_position() -> Vector2:
	var point := Vector2(565, 455) if side == "hero" else Vector2(751, 440)
	return get_global_transform() * (_native_to_local() * (part_transform("body", pose_time) * point))

func _draw() -> void:
	if master == null:
		return
	var projection := _native_to_local()
	var rect := Rect2(Vector2.ZERO, native_size)
	# Idle uses the original composite, keeping the approved render intact.
	if is_zero_approx(pose_time) or pose_time >= (1.25 if side == "hero" else 1.18):
		draw_set_transform_matrix(projection)
		draw_texture_rect(master, rect, false)
	else:
		for id in names:
			var tex: Texture2D = parts.get(id)
			if tex != null:
				draw_set_transform_matrix(projection * part_transform(id, pose_time))
				draw_texture_rect(tex, rect, false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
