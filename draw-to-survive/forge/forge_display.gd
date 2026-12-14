extends Node

var _window: Window
var _previous_scale_mode: Window.ContentScaleMode


func _enter_tree() -> void:
	_window = get_window()
	_previous_scale_mode = _window.content_scale_mode
	_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


func _exit_tree() -> void:
	if is_instance_valid(_window):
		_window.content_scale_mode = _previous_scale_mode
