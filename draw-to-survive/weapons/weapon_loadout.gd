extends Node

var profile: Dictionary = {}
var artwork: ImageTexture


func equip(weapon_profile: Dictionary, weapon_image: Image) -> void:
	profile = weapon_profile.duplicate(true)
	artwork = ImageTexture.create_from_image(weapon_image)
