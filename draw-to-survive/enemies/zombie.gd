extends CharacterBody2D

const PLAYER_SCRIPT = preload("res://player/player.gd")
const WALK_SPEED := 68.0
const JUMP_SPEED := 355.0
const JUMP_COOLDOWN := 0.85
const ATTACK_START_RANGE := 21.0
const ATTACK_STRIKE_RANGE := 30.0
const ATTACK_VERTICAL_RANGE := 17.0
const ATTACK_HIT_FRAME := 2
const ATTACK_RECOVERY := 0.28
const MAX_HEALTH := 4.0
const KNOCKBACK_DECELERATION := 310.0

enum State {CHASE, ATTACK, RECOVERY, HURT, DEAD}

var target: PLAYER_SCRIPT

var _health := MAX_HEALTH
var _state := State.CHASE
var _recovery_time_left := 0.0
var _jump_time_left := 0.0
var _facing := 1.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	_sprite.frame_changed.connect(_on_attack_frame_changed)
	_sprite.animation_finished.connect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	_jump_time_left = maxf(0.0, _jump_time_left - delta)

	if _state == State.HURT or _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, KNOCKBACK_DECELERATION * delta)
		move_and_slide()
		return

	velocity.x = 0.0
	if not is_instance_valid(target) or not target.is_alive():
		_state = State.CHASE
		_play_animation(&"idle")
	elif _state == State.CHASE:
		_chase(target.global_position - global_position)
	elif _state == State.RECOVERY:
		_recovery_time_left -= delta
		if _recovery_time_left <= 0.0:
			_state = State.CHASE

	move_and_slide()


func take_weapon_hit(damage: float, knockback: Vector2) -> void:
	if damage <= 0.0 or _state == State.DEAD:
		return
	_health -= damage
	velocity = knockback

	if _health <= 0.0:
		_state = State.DEAD
		set_deferred(&"collision_layer", 0)
		_play_animation(&"death")
		return

	_state = State.HURT
	_play_animation(&"hurt")
	_sprite.set_frame_and_progress(0, 0.0)


func _chase(offset: Vector2) -> void:
	var direction := signf(offset.x) if absf(offset.x) > 3.0 else 0.0
	if direction != 0.0:
		_facing = direction
		_sprite.flip_h = direction < 0.0

	if is_on_floor() and _in_reach(offset, ATTACK_START_RANGE):
		_state = State.ATTACK
		_play_animation(&"attack")
		return

	velocity.x = direction * WALK_SPEED
	if is_on_floor() and _jump_time_left <= 0.0:
		var wall_ahead := is_on_wall() and get_wall_normal().x * direction < -0.5
		var platform_in_reach := offset.y < -20.0 and offset.y >= -64.0 and absf(offset.x) <= 48.0
		if wall_ahead or platform_in_reach:
			velocity.y = -JUMP_SPEED
			_jump_time_left = JUMP_COOLDOWN

	_play_animation(&"walk" if direction != 0.0 else &"idle")


func _on_attack_frame_changed() -> void:
	if _state != State.ATTACK or _sprite.frame != ATTACK_HIT_FRAME:
		return
	if not is_instance_valid(target) or not target.is_alive():
		return
	var offset := target.global_position - global_position
	if _in_reach(offset, ATTACK_STRIKE_RANGE) and offset.x * _facing >= -5.0:
		target.take_hit()


func _on_animation_finished() -> void:
	if _state == State.DEAD:
		queue_free()
	elif _state == State.ATTACK:
		_state = State.RECOVERY
		_recovery_time_left = ATTACK_RECOVERY
		_play_animation(&"idle")
	elif _state == State.HURT:
		_state = State.CHASE
		_play_animation(&"idle")


func _in_reach(offset: Vector2, distance: float) -> bool:
	return absf(offset.x) <= distance and absf(offset.y) <= ATTACK_VERTICAL_RANGE


func _play_animation(animation: StringName) -> void:
	if _sprite.animation != animation:
		_sprite.play(animation)
