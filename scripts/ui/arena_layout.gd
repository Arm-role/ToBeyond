extends RefCounted
## Shared 1920 x 1080 arena geometry. Combat rects are unchanged.
## Foot anchors measured on approved leg-only SVG renders at 4x native scale.
const HERO_RECT := Rect2(195,244,437,302)
const ENEMY_RECT := Rect2(1275,240,454,307)
const HERO_HP_RECT := Rect2(283,304,246,36)
const STAGE_RECT := Rect2(180,20,214,56)
const STAGE_LBL_RECT := Rect2(254,20,118,56)
const GOLD_RECT := Rect2(1734,20,152,56)
const GOLD_LBL_RECT := Rect2(1795,20,72,56)
const DECK_RECT := Rect2(36,932,268,110)
const GO_RECT := Rect2(1614,924,270,116)
const HERO_NATIVE := Vector2(1140,825)
const ENEMY_NATIVE := Vector2(1185,840)
const MERCHANT_NATIVE := Vector2(624,624)
const HERO_FOOT := Vector2(550,802.375)
const ENEMY_FOOT := Vector2(762,818.875)
const MERCHANT_FOOT := Vector2(294.875,598.625)
const MERCHANT_SIZE := Vector2(306,306)

static func project(rect: Rect2, native: Vector2, point: Vector2) -> Vector2:
	var factor := minf(rect.size.x/native.x,rect.size.y/native.y)
	return rect.position+(rect.size-native*factor)*0.5+point*factor

static func hero_anchor() -> Vector2:
	return project(HERO_RECT,HERO_NATIVE,HERO_FOOT)

static func opponent_anchor() -> Vector2:
	return project(ENEMY_RECT,ENEMY_NATIVE,ENEMY_FOOT)

static func merchant_rect() -> Rect2:
	var box := Rect2(Vector2.ZERO,MERCHANT_SIZE)
	box.position = opponent_anchor()-project(box,MERCHANT_NATIVE,MERCHANT_FOOT)
	return box
