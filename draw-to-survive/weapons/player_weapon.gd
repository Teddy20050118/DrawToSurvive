extends Node2D

signal attack_readiness_changed(primary: float, special: float)

const WoodenCrate = preload("res://world/wooden_crate.gd")
const WeaponSwingFx = preload("res://weapons/weapon_swing_fx.gd")
const ZOMBIE_LAYER := 1 << 2
const SOLID_LAYER := 1
const ARTWORK_SIZE := 32.0
const GRIP_OFFSET := 5.0
const MIN_STAT := 1
const MAX_STAT := 10
const EFFECT_COLORS := {
	&"slash": [Color(0.68, 1.0, 0.86), Color(1.0, 0.76, 0.25)],
	&"embers": [Color("f7ac60"), Color("ff784d")],
	&"frost": [Color("87ddf1"), Color("baf2ff")],
	&"sparks": [Color("f5dd72"), Color("fff4a5")],
	&"runes": [Color("bf96f4"), Color("efa2f5")],
}

var _damage := 0.0
var _reach := 0.0
var _arc_offset := 0.0
var _attack_delay := 0.0
var _special_delay := 0.0
var _attack_cooldown := 0.0
var _attack_recovery_duration := 0.0
var _special_cooldown := 0.0

var _aim := Vector2.RIGHT
var _swing_aim := Vector2.RIGHT
var _swing_time := 0.0
var _swing_remaining := 0.0
var _swing_reach := 0.0
var _swing_half_angle := 0.0
var _swing_color := Color.WHITE
var _special_swing := false
var _effect := &"slash"
var _weapon_kind := &"blade"
var _artwork_rest_x := 0.0

@onready var _artwork: Sprite2D = $Artwork


func _ready() -> void:
	var loadout := get_node_or_null("/root/WeaponLoadout")
	if loadout == null:
		return
	var profile: Dictionary = loadout.get("profile")
	var drawing := loadout.get("artwork") as Texture2D
	if profile.is_empty() or drawing == null:
		return

	_damage = lerpf(1.0, 3.0, _stat_progress(profile, "attack"))
	_reach = lerpf(26.0, 38.0, _stat_progress(profile, "reach"))
	var speed := _stat_progress(profile, "speed")
	_attack_delay = lerpf(0.50, 0.28, speed)
	_special_delay = lerpf(2.45, 1.65, speed)

	var effect := StringName(str(profile.get("effect", "slash")))
	if EFFECT_COLORS.has(effect):
		_effect = effect

	_weapon_kind = StringName(str(profile.get("type", "blade")))
	match _weapon_kind:
		&"axe":
			_reach -= 1.0
			_arc_offset = 6.0
		&"hammer":
			_reach -= 3.0
			_arc_offset = 8.0
		&"spear":
			_reach += 7.0
			_arc_offset = -8.0
		&"staff":
			_reach += 4.0

	_artwork.texture = drawing
	var size := drawing.get_size()
	var art_scale := ARTWORK_SIZE / maxf(size.x, size.y)
	_artwork.scale = Vector2.ONE * art_scale
	_artwork_rest_x = GRIP_OFFSET + size.x * art_scale / 2.0
	_artwork.position.x = _artwork_rest_x
	show()
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)


func _stat_progress(profile: Dictionary, property: String) -> float:
	var level := clampi(int(profile.get(property, MAX_STAT)), MIN_STAT, MAX_STAT)
	return inverse_lerp(MIN_STAT, MAX_STAT, level)


func _exit_tree() -> void:
	if visible:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func finish() -> void:
	if visible:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		hide()


func update_aim_and_attack(delta: float) -> void:
	if not visible:
		return
	var offset := get_global_mouse_position() - global_position
	if offset.length_squared() > 1.0:
		_aim = offset.normalized()

	var was_recovering := _attack_cooldown > 0.0 or _special_cooldown > 0.0
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_special_cooldown = maxf(0.0, _special_cooldown - delta)
	if _swing_remaining > 0.0:
		_swing_remaining = maxf(0.0, _swing_remaining - delta)
		queue_redraw()

	if _attack_cooldown <= 0.0:
		if Input.is_action_just_pressed(&"attack_special") and _special_cooldown <= 0.0:
			_strike(true)
		elif Input.is_action_just_pressed(&"attack_primary"):
			_strike(false)

	if was_recovering or _attack_cooldown > 0.0:
		# Both attacks wait for the shared recovery. The special also has its own cooldown.
		var primary := 1.0 - _attack_cooldown / _attack_recovery_duration
		var special := 1.0 - maxf(_attack_cooldown, _special_cooldown) / _special_delay
		attack_readiness_changed.emit(primary, special)

	var direction := _swing_aim if _swing_remaining > 0.0 else _aim
	rotation = direction.angle()
	_artwork.flip_v = direction.x < 0.0
	_artwork.position.x = _artwork_rest_x
	if _swing_remaining > 0.0:
		var progress := 1.0 - _swing_remaining / _swing_time
		if _weapon_kind == &"spear":
			_artwork.position.x += sin(progress * PI) * (12.0 if _special_swing else 6.0)
		else:
			var side := -1.0 if direction.x < 0.0 else 1.0
			rotation += lerpf(-_swing_half_angle, _swing_half_angle, progress) * side


func facing_x() -> float:
	return (_swing_aim if _swing_remaining > 0.0 else _aim).x


func _strike(special: bool) -> void:
	_attack_cooldown = _attack_delay
	if special:
		_special_cooldown = _special_delay
		_attack_cooldown = maxf(_attack_cooldown, 0.42)
	_attack_recovery_duration = _attack_cooldown

	_swing_aim = _aim
	_swing_reach = _reach * (1.35 if special else 1.0)
	_swing_half_angle = deg_to_rad((72.0 if special else 36.0) + _arc_offset)
	_swing_time = 0.30 if special else 0.14
	_swing_remaining = _swing_time
	_special_swing = special
	_swing_color = EFFECT_COLORS[_effect][1 if special else 0]
	queue_redraw()
	_hit_targets(_damage + (1.0 if special else 0.0), 150.0 if special else 88.0)


func _hit_targets(damage: float, knockback: float) -> void:
	var circle := CircleShape2D.new()
	circle.radius = _swing_reach
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = ZOMBIE_LAYER | WoodenCrate.CRATE_LAYER
	var space := get_world_2d().direct_space_state
	var hit_targets: Dictionary[int, bool] = {}

	for hit in space.intersect_shape(query, 32):
		var target := hit["collider"] as CharacterBody2D
		if target == null or not target.has_method(&"take_weapon_hit"):
			continue
		var id := target.get_instance_id()
		if hit_targets.has(id):
			continue
		var point := _attack_point(target, int(hit["shape"]))
		var offset := point - global_position
		if offset.length_squared() > _swing_reach * _swing_reach:
			continue
		if not offset.is_zero_approx():
			if offset.normalized().dot(_swing_aim) < cos(_swing_half_angle):
				continue
			var sight := PhysicsRayQueryParameters2D.create(global_position, point, SOLID_LAYER)
			var obstruction := space.intersect_ray(sight)
			if not obstruction.is_empty() and obstruction["collider"] != target:
				continue
		hit_targets[id] = true
		var push := offset.normalized() if not offset.is_zero_approx() else _swing_aim
		target.call(&"take_weapon_hit", damage, Vector2(push.x * knockback, -knockback * 0.34))


func _attack_point(target: CharacterBody2D, shape_index: int) -> Vector2:
	var owner := target.shape_find_owner(shape_index)
	var shape_transform := target.global_transform * target.shape_owner_get_transform(owner)
	if target is WoodenCrate:
		var box := target.shape_owner_get_shape(owner, 0) as RectangleShape2D
		if box != null:
			var local_hand := shape_transform.affine_inverse() * global_position
			var half_size := box.size * 0.5
			return shape_transform * local_hand.clamp(-half_size, half_size)
	return shape_transform.origin


func _draw() -> void:
	if _swing_remaining <= 0.0:
		return
	var arc_center := _swing_aim.angle() - rotation
	var color := _swing_color
	color.a = _swing_remaining / _swing_time
	WeaponSwingFx.draw_shape(
		self, _weapon_kind, arc_center, _swing_reach, _swing_half_angle,
		1.0 - color.a, color, _special_swing
	)
	if _effect != &"slash":
		_draw_effect_marks(arc_center, color)


func _draw_effect_marks(arc_center: float, color: Color) -> void:
	var spread := _swing_half_angle * 0.78
	var count := 5 if _special_swing else 3
	var radius := _swing_reach + lerpf(2.0, 8.0, 1.0 - color.a)
	for index in range(count):
		var angle := arc_center + lerpf(-spread, spread, float(index) / (count - 1))
		var direction := Vector2.from_angle(angle)
		var tangent := direction.orthogonal()
		var point := direction * radius
		match _effect:
			&"embers":
				draw_rect(Rect2(point.round(), Vector2(2, 2)), color)
				var trail := point - direction * 3.0 + tangent * 2.0
				draw_rect(Rect2(trail.round(), Vector2.ONE), color)
			&"frost":
				draw_line(point - direction * 3.0, point + direction * 3.0, color, 1.0)
				draw_line(point - tangent * 2.0, point + tangent * 2.0, color, 1.0)
			&"sparks":
				draw_polyline(PackedVector2Array([
					point - direction * 3.0, point + tangent * 2.0,
					point - tangent * 2.0, point + direction * 3.0,
				]), color, 1.0)
			&"runes":
				var outer := point + direction * 3.0
				draw_polyline(PackedVector2Array([
					outer, point + tangent * 2.0, point - direction * 3.0,
					point - tangent * 2.0, outer,
				]), color, 1.0)
