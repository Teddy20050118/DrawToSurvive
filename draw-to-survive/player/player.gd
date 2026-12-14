extends CharacterBody2D

signal hearts_changed(remaining: int)
signal died

const WoodenCrate = preload("res://world/wooden_crate.gd")
const PlayerWeapon = preload("res://weapons/player_weapon.gd")
const MOVE_SPEED := 150.0
const JUMP_SPEED := 365.0
const CRATE_PUSH_SPEED := 90.0
const MAX_HEARTS := 3
const HIT_PROTECTION_SECONDS := 1.25
const HIT_TINT := Color(1.0, 0.55, 0.55)

var _hearts := MAX_HEARTS
var _hit_protection_left := 0.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _weapon: PlayerWeapon = $Weapon


func get_hearts() -> int:
	return _hearts


func is_alive() -> bool:
	return _hearts > 0


func take_hit() -> bool:
	if not is_alive() or _hit_protection_left > 0.0:
		return false

	_hearts -= 1
	_hit_protection_left = HIT_PROTECTION_SECONDS
	_sprite.modulate = HIT_TINT
	hearts_changed.emit(_hearts)
	if not is_alive():
		_weapon.finish()
		died.emit()
	return true


func heal() -> bool:
	if not is_alive() or _hearts >= MAX_HEARTS:
		return false

	_hearts += 1
	hearts_changed.emit(_hearts)
	return true


func _physics_process(delta: float) -> void:
	if not is_alive():
		return

	if _hit_protection_left > 0.0:
		_hit_protection_left = maxf(0.0, _hit_protection_left - delta)
		var flash := ceili(_hit_protection_left * 10.0) % 2 != 0
		_sprite.modulate = HIT_TINT if flash else Color.WHITE

	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_on_floor() and Input.is_action_just_pressed(&"jump"):
		velocity.y = -JUMP_SPEED

	var direction := Input.get_axis(&"move_left", &"move_right")
	velocity.x = direction * MOVE_SPEED
	move_and_slide()
	_push_contacted_crate(direction, delta)
	_weapon.update_aim_and_attack(delta)
	_update_animation(_weapon.facing_x() if _weapon.visible else direction)


func _push_contacted_crate(direction: float, delta: float) -> void:
	if not is_on_floor() or is_zero_approx(direction):
		return

	for index in get_slide_collision_count():
		var collision := get_slide_collision(index)
		if collision.get_normal().x * direction >= -0.5:
			continue
		var crate := collision.get_collider() as WoodenCrate
		if crate != null:
			crate.push_horizontally(direction * CRATE_PUSH_SPEED * delta)
			return


func _update_animation(direction: float) -> void:
	if not is_zero_approx(direction):
		_sprite.flip_h = direction < 0.0

	var animation: StringName = &"idle"
	if not is_on_floor():
		animation = &"jump" if velocity.y < 0.0 else &"fall"
	elif not is_zero_approx(get_real_velocity().x):
		animation = &"run"

	if _sprite.animation != animation:
		_sprite.play(animation)
