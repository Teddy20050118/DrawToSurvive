extends Area2D

const HeartArt = preload("res://ui/heart_art.gd")
const DROP_HEIGHT := 44.0
const DROP_DURATION := 0.4

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_sprite.texture = HeartArt.make_texture(true)

	var ground_y := position.y
	position.y -= DROP_HEIGHT
	var drop := create_tween()
	drop.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drop.tween_property(self, "position:y", ground_y, DROP_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body.has_method(&"heal") and body.call(&"heal"):
			set_physics_process(false)
			queue_free()
			return
