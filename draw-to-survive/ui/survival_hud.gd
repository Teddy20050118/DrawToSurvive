extends CanvasLayer

signal restart_requested
signal forge_requested

const HeartArt := preload("res://ui/heart_art.gd")

@onready var _hearts: HBoxContainer = %Hearts
@onready var _clock: Label = %Clock
@onready var _attack_bars: VBoxContainer = %AttackBars
@onready var _primary_recovery: ProgressBar = %PrimaryRecovery
@onready var _special_recovery: ProgressBar = %SpecialRecovery
@onready var _wave_status: Label = %WaveStatus
@onready var _game_over: ColorRect = %GameOver
@onready var _title: Label = %Title
@onready var _result: Label = %Result
@onready var _restart: Button = %Restart

var _full_heart: Texture2D
var _empty_heart: Texture2D


func _ready() -> void:
	_full_heart = HeartArt.make_texture(true)
	_empty_heart = HeartArt.make_texture(false)
	set_hearts(_hearts.get_child_count())
	_restart.pressed.connect(restart_requested.emit)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		forge_requested.emit()


func set_hearts(remaining: int) -> void:
	for index in range(_hearts.get_child_count()):
		var slot := _hearts.get_child(index) as TextureRect
		slot.texture = _full_heart if index < remaining else _empty_heart


func set_survival_time(seconds: int) -> void:
	_clock.text = _format_time(seconds)


func set_attack_bars_visible(available: bool) -> void:
	_attack_bars.visible = available


func set_attack_readiness(primary: float, special: float) -> void:
	_primary_recovery.set_value_no_signal(primary)
	_special_recovery.set_value_no_signal(special)


func set_wave_status(wave: int, total: int, remaining_seconds: int, resting: bool) -> void:
	var countdown := _format_time(maxi(remaining_seconds, 0))
	if resting:
		_wave_status.text = "休息  %s\n下一波  %d / %d" % [countdown, mini(wave + 1, total), total]
	else:
		_wave_status.text = "第 %d 波 / 共 %d 波\n剩餘  %s" % [wave, total, countdown]
	_wave_status.show()


func show_game_over(seconds: int) -> void:
	_show_result("你倒下了", "存活時間", seconds)


func show_victory(seconds: int) -> void:
	_show_result("挑戰成功", "完成用時", seconds)


func _show_result(title: String, time_label: String, seconds: int) -> void:
	_title.text = title
	_result.text = "%s  %s" % [time_label, _format_time(seconds)]
	_attack_bars.hide()
	_game_over.show()
	_restart.grab_focus()


func _format_time(seconds: int) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
