extends Control

signal sketch_changed

const PIXEL_SIZE := Vector2i(256, 120)
const INK_COLOR := Color("304339")
const PAPER_COLOR := Color("dad6c1")
const GRID_COLOR := Color(0.43, 0.42, 0.37, 0.13)
const GRID_SPACING := 16
const EXPORT_PADDING := 3

var editable := true:
	set(value):
		editable = value
		if not value:
			_stroke_button = MOUSE_BUTTON_NONE

var _paper: Image
var _paper_texture: ImageTexture
var _ink_pixels := 0
var _stroke_button := MOUSE_BUTTON_NONE
var _last_point := Vector2i(-1, -1)


func _ready() -> void:
	_paper = Image.create_empty(PIXEL_SIZE.x, PIXEL_SIZE.y, false, Image.FORMAT_RGBA8)
	_paper.fill(Color.TRANSPARENT)
	_paper_texture = ImageTexture.create_from_image(_paper)
	resized.connect(queue_redraw)


func has_ink() -> bool:
	return _ink_pixels > 0


func clear_sketch() -> void:
	_stroke_button = MOUSE_BUTTON_NONE
	if not has_ink():
		return
	_paper.fill(Color.TRANSPARENT)
	_ink_pixels = 0
	_publish_edit()


func export_sketch() -> Image:
	if not has_ink():
		return null
	var used := _paper.get_used_rect()
	var padding := Vector2i(EXPORT_PADDING, EXPORT_PADDING)
	var output_size := used.size + padding * 2
	var artwork := Image.create_empty(output_size.x, output_size.y, false, Image.FORMAT_RGBA8)
	artwork.fill(Color.TRANSPARENT)
	artwork.blit_rect(_paper, used, padding)
	return artwork


func _draw() -> void:
	var board := _board_rect()
	draw_rect(board, PAPER_COLOR)
	var scale_to_screen := board.size / Vector2(PIXEL_SIZE)
	for x in range(GRID_SPACING, PIXEL_SIZE.x, GRID_SPACING):
		var column := floorf(board.position.x + x * scale_to_screen.x) + 0.5
		draw_line(Vector2(column, board.position.y), Vector2(column, board.end.y), GRID_COLOR, 0.5, true)
	for y in range(GRID_SPACING, PIXEL_SIZE.y, GRID_SPACING):
		var row := floorf(board.position.y + y * scale_to_screen.y) + 0.5
		draw_line(Vector2(board.position.x, row), Vector2(board.end.x, row), GRID_COLOR, 0.5, true)
	if _paper_texture != null:
		draw_texture_rect(_paper_texture, board, false)


func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	var board := _board_rect()
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT and event.button_index != MOUSE_BUTTON_RIGHT:
			return
		if event.pressed and board.has_point(event.position):
			_stroke_button = event.button_index
			_last_point = _pixel_at(event.position, board)
			_stroke(_last_point, _last_point, _stroke_button == MOUSE_BUTTON_RIGHT)
		elif event.button_index == _stroke_button:
			_stroke_button = MOUSE_BUTTON_NONE
		accept_event()
	elif event is InputEventMouseMotion and _stroke_button != MOUSE_BUTTON_NONE:
		var mask := MOUSE_BUTTON_MASK_RIGHT if _stroke_button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_LEFT
		if not (event.button_mask & mask):
			_stroke_button = MOUSE_BUTTON_NONE
			return
		if not board.has_point(event.position):
			_last_point = Vector2i(-1, -1)
			return
		var next := _pixel_at(event.position, board)
		if _last_point.x < 0:
			_last_point = next
		_stroke(_last_point, next, _stroke_button == MOUSE_BUTTON_RIGHT)
		_last_point = next
		accept_event()


func _board_rect() -> Rect2:
	var scale_to_screen := minf(size.x / PIXEL_SIZE.x, size.y / PIXEL_SIZE.y)
	var board_size := Vector2(PIXEL_SIZE) * scale_to_screen
	return Rect2(((size - board_size) / 2.0).round(), board_size)


func _pixel_at(local: Vector2, board: Rect2) -> Vector2i:
	return Vector2i((local - board.position) * Vector2(PIXEL_SIZE) / board.size)


func _stroke(start: Vector2i, end: Vector2i, erasing: bool) -> void:
	var previous_ink := _ink_pixels
	var delta := Vector2(end - start)
	var steps := maxi(1, ceili(delta.length()))
	for step in range(steps + 1):
		var point := Vector2i((Vector2(start) + delta * float(step) / steps).round())
		_paint_dab(point, erasing)
	if previous_ink != _ink_pixels:
		_publish_edit()


func _paint_dab(point: Vector2i, erasing: bool) -> void:
	var radius := 5 if erasing else 2
	var color := Color.TRANSPARENT if erasing else INK_COLOR
	for y in range(maxi(0, point.y - radius), mini(PIXEL_SIZE.y, point.y + radius + 1)):
		for x in range(maxi(0, point.x - radius), mini(PIXEL_SIZE.x, point.x + radius + 1)):
			if point.distance_squared_to(Vector2i(x, y)) > radius * radius:
				continue
			var already_inked := _paper.get_pixel(x, y).a > 0.0
			if already_inked == erasing:
				_paper.set_pixel(x, y, color)
				_ink_pixels += -1 if erasing else 1


func _publish_edit() -> void:
	_paper_texture.update(_paper)
	queue_redraw()
	sketch_changed.emit()
