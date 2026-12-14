extends Node2D

const Player = preload("res://player/player.gd")
const Zombie = preload("res://enemies/zombie.gd")
const SurvivalHud = preload("res://ui/survival_hud.gd")
const PlayerWeapon = preload("res://weapons/player_weapon.gd")
const WoodenCrate = preload("res://world/wooden_crate.gd")
const FORGE_SCENE := "res://forge/weapon_forge.tscn"

enum Phase { WAVE, REST, FINISHED }

const WAVE_COUNT := 3
const ZOMBIES_PER_WAVE := 2
const SPAWN_CHECK_SECONDS := 1.0
const ZOMBIE_MIN_DISTANCE := 144.0
const ZOMBIE_SPACING := 36.0
const HEART_MIN_DISTANCE := 72.0
const HEART_MAX_DISTANCE := 320.0
const HEART_LIFETIME := 30.0
# Clear the zombie's hitbox and the path of a falling heart.
const SPAWN_CLEARANCE := Vector2(16.0, 56.0)

@export var zombie_scene: PackedScene
@export var heart_pickup_scene: PackedScene
@export_range(5.0, 180.0) var wave_duration := 25.0
@export_range(1.0, 60.0) var rest_duration := 7.0
@export_range(0.1, 30.0) var first_zombie_delay := 4.0
@export_range(1.0, 120.0) var seconds_per_zombie := 10.0
@export_range(1, 20) var max_zombies := 8
@export var heart_drop_interval := Vector2(45.0, 70.0)

var _elapsed := 0.0
var _displayed_seconds := 0
var _phase := Phase.WAVE
var _wave := 1
var _displayed_wave_seconds := -1
var _heart_pickup: Node2D
var _spawn_clearance := PhysicsShapeQueryParameters2D.new()

@onready var _player: Player = $Player
@onready var _weapon: PlayerWeapon = $Player/Weapon
@onready var _hud: SurvivalHud = $SurvivalHud
@onready var _zombies: Node2D = $Zombies
@onready var _pickups: Node2D = $Pickups
@onready var _spawn_points: Array[Node] = $SpawnPoints.get_children()
@onready var _zombie_timer: Timer = $ZombieTimer
@onready var _heart_timer: Timer = $HeartTimer
@onready var _heart_expiry: Timer = $HeartExpiry
@onready var _phase_timer: Timer = $PhaseTimer
@onready var _music: AudioStreamPlayer = $BackgroundMusic


func _ready() -> void:
	var clearance_shape := RectangleShape2D.new()
	clearance_shape.size = SPAWN_CLEARANCE
	_spawn_clearance.shape = clearance_shape
	_spawn_clearance.collision_mask = WoodenCrate.CRATE_LAYER

	_hud.set_hearts(_player.get_hearts())
	_hud.set_survival_time(0)
	_hud.set_attack_bars_visible(_weapon.visible)
	_weapon.attack_readiness_changed.connect(_hud.set_attack_readiness)
	_player.hearts_changed.connect(_hud.set_hearts)
	_player.died.connect(_on_player_died)
	_hud.restart_requested.connect(_on_restart_requested)
	_hud.forge_requested.connect(_on_forge_requested)
	_zombie_timer.timeout.connect(_try_spawn_zombie)
	_heart_timer.timeout.connect(_try_drop_heart)
	_heart_expiry.timeout.connect(_expire_heart)
	_phase_timer.timeout.connect(_advance_phase)
	_begin_wave()
	_schedule_heart_drop()


func _process(delta: float) -> void:
	_elapsed += delta
	var seconds := floori(_elapsed)
	if seconds != _displayed_seconds:
		_displayed_seconds = seconds
		_hud.set_survival_time(seconds)
	_update_wave_status()


func _update_wave_status() -> void:
	var seconds := ceili(_phase_timer.time_left)
	if seconds != _displayed_wave_seconds:
		_displayed_wave_seconds = seconds
		_hud.set_wave_status(_wave, WAVE_COUNT, seconds, _phase == Phase.REST)


func _start_phase_timer(duration: float) -> void:
	_phase_timer.start(duration)
	_displayed_wave_seconds = -1
	_update_wave_status()


func _begin_wave() -> void:
	_phase = Phase.WAVE
	_start_phase_timer(wave_duration)
	_zombie_timer.start(first_zombie_delay if _wave == 1 else SPAWN_CHECK_SECONDS)


func _advance_phase() -> void:
	if _phase == Phase.FINISHED or not _player.is_alive():
		return
	if _phase == Phase.REST:
		_wave += 1
		_begin_wave()
		return

	_zombie_timer.stop()
	for zombie in _zombies.get_children():
		zombie.process_mode = Node.PROCESS_MODE_DISABLED
		zombie.queue_free()
	if _wave == WAVE_COUNT:
		_phase = Phase.FINISHED
		_update_wave_status()
		_hud.show_victory(floori(_elapsed))
		_music.stop()
		get_tree().paused = true
	else:
		_phase = Phase.REST
		_start_phase_timer(rest_duration)


func _try_spawn_zombie() -> void:
	if _phase != Phase.WAVE or _phase_timer.time_left <= 0.0:
		return
	_zombie_timer.start(SPAWN_CHECK_SECONDS)
	var wave_elapsed := wave_duration - _phase_timer.time_left
	var target_count := mini(
		max_zombies, _wave * ZOMBIES_PER_WAVE + floori(wave_elapsed / seconds_per_zombie)
	)
	if _zombies.get_child_count() >= target_count:
		return

	var best_point: Marker2D
	var best_distance := INF
	for point: Marker2D in _spawn_points:
		var distance := absf(point.global_position.x - _player.global_position.x)
		if distance < ZOMBIE_MIN_DISTANCE or distance >= best_distance:
			continue
		if _zombie_near(point.global_position.x) or _crate_at_spawn_point(point):
			continue
		best_point = point
		best_distance = distance

	if best_point != null:
		var zombie := zombie_scene.instantiate() as Zombie
		zombie.target = _player
		zombie.position = _zombies.to_local(best_point.global_position)
		_zombies.add_child(zombie)


func _zombie_near(x: float) -> bool:
	for zombie: Node2D in _zombies.get_children():
		if absf(zombie.global_position.x - x) < ZOMBIE_SPACING:
			return true
	return false


func _crate_at_spawn_point(point: Marker2D) -> bool:
	_spawn_clearance.transform = Transform2D(
		0.0, point.global_position - Vector2(0.0, SPAWN_CLEARANCE.y / 2.0)
	)
	return not get_world_2d().direct_space_state.intersect_shape(_spawn_clearance, 1).is_empty()


func _schedule_heart_drop() -> void:
	var first := maxf(0.1, minf(heart_drop_interval.x, heart_drop_interval.y))
	var last := maxf(first, maxf(heart_drop_interval.x, heart_drop_interval.y))
	_heart_timer.start(randf_range(first, last))


func _try_drop_heart() -> void:
	_schedule_heart_drop()
	if is_instance_valid(_heart_pickup):
		return

	var nearby: Array[Marker2D] = []
	for point: Marker2D in _spawn_points:
		var distance := absf(point.global_position.x - _player.global_position.x)
		if (
			distance >= HEART_MIN_DISTANCE
			and distance <= HEART_MAX_DISTANCE
			and not _crate_at_spawn_point(point)
		):
			nearby.append(point)

	if not nearby.is_empty():
		var point: Marker2D = nearby.pick_random()
		_heart_pickup = heart_pickup_scene.instantiate() as Node2D
		_heart_pickup.position = _pickups.to_local(point.global_position)
		_pickups.add_child(_heart_pickup)
		_heart_expiry.start(HEART_LIFETIME)


func _expire_heart() -> void:
	if is_instance_valid(_heart_pickup):
		_heart_pickup.queue_free()


func _on_player_died() -> void:
	_phase = Phase.FINISHED
	_hud.show_game_over(floori(_elapsed))
	_music.stop()
	get_tree().paused = true


func _on_restart_requested() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_forge_requested() -> void:
	var tree := get_tree()
	_music.stop()
	if tree.change_scene_to_file(FORGE_SCENE) == OK:
		tree.paused = false
