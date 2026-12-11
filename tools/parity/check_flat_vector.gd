extends SceneTree
const Assets := preload("res://scripts/visual/flat_vector_assets.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var textures := Assets.load_all()
	if textures.size() != Assets.SIZES.size():
		printerr("Asset import failed: %d/%d" % [textures.size(), Assets.SIZES.size()])
		quit(1)
		return
	print("TB_FLAT_VECTOR_IMPORT_OK assets=%d" % textures.size())
	quit(0)
