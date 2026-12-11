extends RefCounted
## Approved flat-vector asset catalog. Runtime uses imported Texture2D resources,
## never raw SVG parsing or the composite gameplay preview.
const ROOT := "res://assets/flat-vector/"
const SIZES := {
	"artifact-empty.svg": Vector2i(81, 78),
	"artifact-frame.svg": Vector2i(530, 170),
	"board-frame.svg": Vector2i(1390, 250),
	"card-common.svg": Vector2i(81, 78),
	"card-rare.svg": Vector2i(81, 78),
	"card-uncommon.svg": Vector2i(81, 78),
	"deck-disabled.svg": Vector2i(286, 147),
	"deck-hover.svg": Vector2i(286, 147),
	"deck-normal.svg": Vector2i(286, 147),
	"deck-pressed.svg": Vector2i(286, 147),
	"discard-disabled.svg": Vector2i(202, 88),
	"discard-hover.svg": Vector2i(202, 88),
	"discard-normal.svg": Vector2i(202, 88),
	"discard-pressed.svg": Vector2i(202, 88),
	"enemy-1024.svg": Vector2i(1024, 1024),
	"enemy-hp.svg": Vector2i(270, 44),
	"enemy.svg": Vector2i(1185, 840),
	"environment.svg": Vector2i(1672, 941),
	"flag-normal.svg": Vector2i(76, 72),
	"flag-threat.svg": Vector2i(79, 85),
	"gem-blue.svg": Vector2i(180, 178),
	"gem-red.svg": Vector2i(176, 178),
	"gold.svg": Vector2i(160, 63),
	"hero-1024.svg": Vector2i(1024, 1024),
	"hero-hp.svg": Vector2i(255, 44),
	"hero.svg": Vector2i(380, 275),
	"icon-coal.svg": Vector2i(81, 78),
	"icon-echo.svg": Vector2i(81, 78),
	"icon-mirror.svg": Vector2i(81, 78),
	"icon-ring.svg": Vector2i(81, 78),
	"icon-riposte.svg": Vector2i(81, 78),
	"intent.svg": Vector2i(355, 65),
	"order-badge.svg": Vector2i(30, 30),
	"slot-normal.svg": Vector2i(144, 140),
	"slot-threat.svg": Vector2i(149, 140),
	"speed.svg": Vector2i(183, 67),
	"stage.svg": Vector2i(240, 67),
	"state-selected.svg": Vector2i(81, 78),
	"state-triggered.svg": Vector2i(81, 78),
	"walk-disabled.svg": Vector2i(286, 127),
	"walk-hover.svg": Vector2i(286, 127),
	"walk-normal.svg": Vector2i(286, 127),
	"walk-pressed.svg": Vector2i(286, 127),
}

static func load_all() -> Dictionary:
	var textures := {}
	for file: String in SIZES:
		var texture := ResourceLoader.load(ROOT + file, "Texture2D") as Texture2D
		if texture == null:
			push_error("Flat vector asset missing: " + file)
			continue
		var expected: Vector2i = SIZES[file]
		if Vector2i(texture.get_width(), texture.get_height()) != expected:
			push_error("Flat vector dimensions differ: " + file)
			continue
		textures[file] = texture
	return textures
