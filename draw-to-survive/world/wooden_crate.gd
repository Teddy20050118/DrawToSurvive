extends CharacterBody2D

const CRATE_LAYER := 1 << 3
const MAX_HEALTH := 3.0
const BREAK_SHEET := preload("res://assets/terrain/decor/wooden_crate_break.png")
const FRAGMENT_REGION := Rect2i(10, 7, 9, 8)

var _overhead_probe := PhysicsShapeQueryParameters2D.new()
var _top_edge := Vector2.ZERO
var _health := MAX_HEALTH
var _hit_flash: Tween

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	var solid_shape := _collision.shape as RectangleShape2D
	var probe_shape := RectangleShape2D.new()
	# Sample across the top edge, with a small inset to clear side neighbors.
	probe_shape.size = Vector2(solid_shape.size.x - 0.25, 2.0)
	_top_edge.y = -solid_shape.size.y / 2.0
	_overhead_probe.shape = probe_shape
	_overhead_probe.collision_mask = CRATE_LAYER
	_overhead_probe.exclude = [get_rid()]


func _physics_process(delta: float) -> void:
	velocity += get_gravity() * delta
	move_and_slide()


func push_horizontally(distance: float) -> void:
	if not is_on_floor() or is_queued_for_deletion():
		return

	var probe_transform := _collision.global_transform
	probe_transform.origin = _collision.to_global(_top_edge)
	_overhead_probe.transform = probe_transform
	if not get_world_2d().direct_space_state.intersect_shape(_overhead_probe, 1).is_empty():
		return

	move_and_collide(Vector2(distance, 0.0))


func take_weapon_hit(damage: float, knockback: Vector2) -> void:
	if damage <= 0.0 or is_queued_for_deletion():
		return

	_health -= damage
	if _health <= 0.0:
		_spawn_fragments(knockback.x)
		# Keep the solid box in the space until the current swing finishes.
		queue_free()
		return

	if _hit_flash != null and _hit_flash.is_valid():
		_hit_flash.kill()
	_sprite.self_modulate = Color(1.35, 0.78, 0.60)
	_hit_flash = create_tween()
	_hit_flash.tween_property(_sprite, ^"self_modulate", Color.WHITE, 0.14)


func _spawn_fragments(impact_x: float) -> void:
	var fragments := CPUParticles2D.new()
	fragments.position = position
	fragments.z_index = 1
	fragments.texture = ImageTexture.create_from_image(BREAK_SHEET.get_image().get_region(FRAGMENT_REGION))
	fragments.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fragments.amount = 8
	fragments.lifetime = 0.36
	fragments.one_shot = true
	fragments.explosiveness = 1.0
	fragments.direction = Vector2(signf(impact_x) * 0.35, -1.0).normalized()
	fragments.spread = 62.0
	fragments.gravity = Vector2(0.0, 430.0)
	fragments.initial_velocity_min = 35.0
	fragments.initial_velocity_max = 82.0
	fragments.scale_amount_min = 0.55
	fragments.scale_amount_max = 0.9
	fragments.finished.connect(fragments.queue_free)
	get_parent().add_child(fragments)
