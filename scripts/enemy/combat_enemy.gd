extends "res://scripts/ui/flat_character.gd"
## Stage-specific combat enemy facade. Builds SVG layer rigs and delegates idle and attack
## kinematics to enemy_idle.gd and enemy_attacks.gd.

const Layers = preload("res://scripts/enemy/enemy_layers.gd")
const Layout = preload("res://scripts/ui/arena_layout.gd")
const Idle = preload("res://scripts/enemy/enemy_idle.gd")
const Attacks = preload("res://scripts/enemy/enemy_attacks.gd")

# Stage order, idle profile, target height scale, emitter [key, x, y], body anchor key.
const ROSTER = [
	["forest-slime", 0, 142, ["body", 143, 724], "body"],
	["crystal-beetle", 3, 251, ["left-horn", 100, 520], "shell"],
	["thorn-sprout", 4, 221, ["mouth", 291, 353], "trunk"],
	["crystal-guardian", 5, 400, ["left-hand", 813, 806], "torso"],
	["ancient-treant", 6, 463, ["right-hand", 189, 679], "trunk"],
	["frozen-sentinel", 7, 414, ["right-hand", 230, 862], "torso"],
	["frost-wraith", 1, 207, ["right-hand", 194, 441], "torso"],
	["glacier-knight", 8, 334, ["sword", 77, 932], "torso"],
	["ice-oracle", 9, 307, ["focus", 232, 266], "torso"],
	["frost-sovereign", 10, 485, ["staff", 139, 210], "torso"],
	["ash-hound", 11, 208, ["head", 97, 680], "torso"],
	["magma-brute", 2, 356, ["right-hand", 186, 896], "torso"],
	["ember-cultist", 12, 289, ["flame", 232, 245], "torso"],
	["infernal-knight", 13, 399, ["axe", 130, 802], "torso"],
	["ashen-king", 14, 458, ["sword", 460, 959], "torso"],
]

# Legacy flat emitter index expected by check_enemy_attacks.gd.
const EMITTERS = [
	["body", 143, 724], ["left-horn", 100, 520], ["mouth", 291, 353],
	["left-hand", 813, 806], ["right-hand", 189, 679], ["right-hand", 230, 862],
	["right-hand", 194, 441], ["sword", 77, 932], ["focus", 232, 266],
	["staff", 139, 210], ["head", 97, 680], ["right-hand", 186, 896],
	["flame", 232, 245], ["axe", 130, 802], ["sword", 460, 959],
]

var stage_id := 0
var rig: Node2D
var pieces := {}
var profile := 0
var center := Vector2.ZERO
var _bounds := Rect2()


func configure(kind: String) -> void:
	if not pose_updated.is_connected(_on_pose_updated):
		pose_updated.connect(_on_pose_updated)
	side = kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _on_pose_updated() -> void:
	if rig:
		animate()


func enable_idle(enabled: bool = true) -> void:
	super.enable_idle(enabled)
	if rig:
		animate()


func idle_period() -> float:
	return 6.0


func select_stage(number: int) -> void:
	if stage_id == number:
		return
	var entry: Array = ROSTER[number - 1]
	var next := Node2D.new()
	var layers := {}
	var bounds := Rect2i()
	for key in Layers.DATA[entry[0]]:
		var spec: Array = Layers.DATA[entry[0]][key]
		var img := Image.new()
		if img.load_svg_from_string(spec[2], 0.5) != OK:
			next.free()
			push_error("Missing enemy layer: " + key)
			return
		var box := img.get_used_rect()
		bounds = box if layers.is_empty() else bounds.merge(box)
		var tex := img.get_region(box)
		tex.fix_alpha_edges()
		tex.generate_mipmaps()
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.texture = ImageTexture.create_from_image(tex)
		sprite.centered = false
		sprite.offset = Vector2(box.position)
		sprite.scale = Vector2.ONE * 2
		var holder := Node2D.new()
		next.add_child(holder)
		holder.add_child(sprite)
		layers[key] = [holder, Vector2(spec[0], spec[1])]
	if rig:
		rig.free()
	rig = next
	add_child(rig)
	pieces = layers
	stage_id = number
	profile = entry[1]
	center = Vector2(bounds.get_center()) * 2
	rig.scale = Vector2.ONE * float(entry[2]) / 1024.0
	rig.position = Layout.opponent_anchor() - Layout.ENEMY_RECT.position - Vector2(512, bounds.end.y * 2) * rig.scale
	_bounds = Rect2(bounds.position, bounds.size)
	idle_time = 0
	animate()


func visual_rect() -> Rect2:
	if not rig or _bounds.size == Vector2.ZERO:
		return Rect2(position, size)
	return Rect2(position + rig.position + _bounds.position * 2.0 * rig.scale, _bounds.size * 2.0 * rig.scale)


func _process(delta: float) -> void:
	super._process(delta)
	if rig:
		animate()


func animate() -> void:
	var t := idle_time if idle_enabled else 0.0
	Idle.apply(pieces, profile, t)
	if pose_time > 0.0:
		_apply_attack()


func _attack_pose(key: String, t: float, rest: Transform2D) -> Transform2D:
	return Attacks.pose(stage_id, pieces, key, t, release_time(), duration(), rest)


func _apply_attack() -> void:
	for key in pieces:
		var node: Node2D = pieces[key][0]
		node.transform = _attack_pose(key, pose_time, node.transform)


func weapon_position_at(t: float) -> Vector2:
	var spec: Array = ROSTER[stage_id - 1][3]
	var key: String = spec[0]
	var pose: Transform2D = pieces[key][0].transform
	if not is_equal_approx(t, pose_time) or is_equal_approx(t, release_time()):
		pose = _attack_pose(key, t, Transform2D.IDENTITY)
	return rig.global_transform * (pose * Vector2(spec[1], spec[2]))


func weapon_position() -> Vector2:
	return weapon_position_at(pose_time)


func body_position() -> Vector2:
	var body_key: String = ROSTER[stage_id - 1][4]
	var node: Node2D = pieces[body_key][0]
	return node.global_transform * center
