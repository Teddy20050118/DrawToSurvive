extends RefCounted

const SILHOUETTES := ["straight", "curved", "broad"]
const PALETTES := ["steel", "ember", "frost", "violet"]

# Clockwise angle from the source sprite to the weapon's right-pointing pose.
const SPRITES := {
	"blade": {
		"straight": [preload("res://assets/weapons/Sword_03.png"), 90],
		"curved": [preload("res://assets/weapons/Sword_02.png"), 90],
		"broad": [preload("res://assets/weapons/Sword_04.png"), 45],
	},
	"axe": {
		"straight": [preload("res://assets/weapons/Axe_06.png"), 45],
		"curved": [preload("res://assets/weapons/Axe_04.png"), 90],
		"broad": [preload("res://assets/weapons/Axe_07.png"), 45],
	},
	"hammer": {
		"straight": [preload("res://assets/weapons/Axe_01.png"), 90],
		"curved": [preload("res://assets/weapons/Axe_02.png"), 90],
		"broad": [preload("res://assets/weapons/Axe_02.png"), 90],
	},
	"spear": {
		"straight": [preload("res://assets/weapons/Spear_01.png"), 45],
	},
	"staff": {
		"straight": [preload("res://assets/weapons/Stick.png"), 55],
	},
}
const FINISH_COLORS := {
	"ember": Color("#ffd097"),
	"frost": Color("#91dfff"),
	"violet": Color("#e0a6ff"),
}
const PADDING := 1


static func build(profile: Dictionary) -> Image:
	var kind := str(profile.get("type", "blade"))
	var variants: Dictionary = SPRITES.get(kind, SPRITES["blade"])
	var variant: Array = variants.get(str(profile.get("silhouette", "straight")), variants["straight"])
	var texture: Texture2D = variant[0]
	var image := texture.get_image().duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	var angle: int = variant[1]
	if angle == 90:
		image.rotate_90(CLOCKWISE)
	else:
		image = _rotate_nearest(image, deg_to_rad(angle))

	var palette := str(profile.get("palette", "steel"))
	if FINISH_COLORS.has(palette):
		_apply_finish(image, FINISH_COLORS[palette], kind == "staff")

	return _pad_around_grip(image)


static func _rotate_nearest(image: Image, angle: float) -> Image:
	var source_size := image.get_size()
	var side := ceili(Vector2(source_size).length())
	var rotated := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var source_center := (Vector2(source_size) - Vector2.ONE) * 0.5
	var target_center := Vector2.ONE * (side - 1) * 0.5
	var source_bounds := Rect2i(Vector2i.ZERO, source_size)
	var inverse := Transform2D(-angle, source_center)

	for y in range(side):
		for x in range(side):
			var source := Vector2i((inverse * (Vector2(x, y) - target_center)).round())
			if source_bounds.has_point(source):
				rotated.set_pixel(x, y, image.get_pixelv(source))
	return rotated


static func _apply_finish(image: Image, tint: Color, wooden_staff: bool) -> void:
	var used := image.get_used_rect()
	var tip_start := used.position.x + roundi(used.size.x * 0.58)
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.a == 0.0 or pixel.v < 0.28:
				continue
			var warm_wood := pixel.r > pixel.g + 0.08 and pixel.g > pixel.b + 0.04
			if warm_wood and (not wooden_staff or x < tip_start):
				continue
			var finish := Color(tint.r * pixel.v, tint.g * pixel.v, tint.b * pixel.v, pixel.a)
			image.set_pixel(x, y, pixel.lerp(finish, 0.72))


static func _pad_around_grip(image: Image) -> Image:
	var used := image.get_used_rect()
	# The leftmost pixels form the grip. Keep them vertically centered for aiming.
	var grip_top := used.end.y
	var grip_bottom := used.position.y
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, mini(used.position.x + 4, used.end.x)):
			if image.get_pixel(x, y).a > 0.0:
				grip_top = mini(grip_top, y)
				grip_bottom = maxi(grip_bottom, y + 1)
	var grip_y := (grip_top + grip_bottom) >> 1
	var half_height := maxi(grip_y - used.position.y, used.end.y - grip_y) + PADDING
	var result := Image.create_empty(used.size.x + PADDING * 2, half_height * 2, false, Image.FORMAT_RGBA8)
	result.blit_rect(image, used, Vector2i(PADDING, half_height + used.position.y - grip_y))
	return result
