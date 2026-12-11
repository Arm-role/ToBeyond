extends Control
## V10.1 asset-only preview: no simulation, rules, or animations.
const Assets := preload("res://scripts/visual/flat_vector_assets.gd")
var textures: Dictionary
var arena: Control
var gallery: Control
var toggle: Button
var status: Label

func _ready() -> void:
	textures = Assets.load_all()
	arena = Control.new()
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(arena)
	_picture(arena, "environment.svg", Rect2(0, 0, 1920, 1080))
	_picture(arena, "hero.svg", Rect2(195, 246, 437, 315))
	_picture(arena, "enemy.svg", Rect2(1275, 240, 454, 322))
	gallery = Control.new()
	gallery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gallery)
	var backdrop := ColorRect.new()
	backdrop.color = Color("#24243d")
	backdrop.size = Vector2(1920, 1080)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gallery.add_child(backdrop)
	var files := Assets.SIZES.keys()
	files.sort()
	for i in range(files.size()):
		var name: String = files[i]
		var pos := Vector2(26 + (i % 8) * 235, 118 + floori(i / 8.0) * 153)
		var plate := ColorRect.new()
		plate.position = pos
		plate.size = Vector2(224, 142)
		plate.color = Color("#353656")
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gallery.add_child(plate)
		_picture(gallery, name, Rect2(pos + Vector2(10, 5), Vector2(204, 102)))
		_label(gallery, name, pos + Vector2(0, 107), Vector2(224, 34), 17)
	gallery.hide()
	toggle = Button.new()
	toggle.text = "Asset atlas"
	toggle.position = Vector2(24, 20)
	toggle.size = Vector2(255, 64)
	toggle.add_theme_font_size_override("font_size", 28)
	add_child(toggle)
	toggle.pressed.connect(_toggle)
	status = _label(self, "V10.1 / Imported textures: %d/%d" % [textures.size(), Assets.SIZES.size()], Vector2(304, 20), Vector2(760, 64), 28)
	status.add_theme_color_override("font_shadow_color", Color("#15152e"))
	status.add_theme_constant_override("shadow_offset_x", 2)
	status.add_theme_constant_override("shadow_offset_y", 2)
	if textures.size() == Assets.SIZES.size():
		print("TB_FLAT_VECTOR_WEB_OK assets=%d" % textures.size())
	else:
		push_error("Incomplete flat vector asset catalog")

func _picture(parent: Control, file: String, box: Rect2) -> void:
	var picture := TextureRect.new()
	picture.texture = textures.get(file) as Texture2D
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = box.position
	picture.size = box.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(picture)

func _label(parent: Control, value: String, pos: Vector2, dimensions: Vector2, font: int) -> Label:
	var label := Label.new()
	label.text = value
	label.position = pos
	label.size = dimensions
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _toggle() -> void:
	gallery.visible = not gallery.visible
	arena.visible = not gallery.visible
	toggle.text = "Arena preview" if gallery.visible else "Asset atlas"
