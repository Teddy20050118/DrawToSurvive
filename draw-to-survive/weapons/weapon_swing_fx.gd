extends RefCounted


static func draw_shape(
	canvas: CanvasItem,
	kind: StringName,
	center_angle: float,
	reach: float,
	half_angle: float,
	progress: float,
	color: Color,
	special: bool
) -> void:
	match kind:
		&"axe":
			_draw_cleave(canvas, center_angle, reach, half_angle, color, special)
		&"hammer":
			_draw_impact(canvas, center_angle, reach, progress, color, special)
		&"spear":
			_draw_thrust(canvas, center_angle, reach, half_angle, progress, color, special)
		&"staff":
			_draw_spell(canvas, center_angle, reach, progress, color, special)
		_:
			_draw_slash(canvas, center_angle, reach, half_angle, color, special)


static func _draw_slash(
	canvas: CanvasItem, angle: float, reach: float, spread: float, color: Color, special: bool
) -> void:
	var rim := PackedVector2Array()
	var steps := 14
	var thickness := 7.0 if special else 4.0
	for index in range(steps + 1):
		var position := float(index) / steps
		var direction := Vector2.from_angle(angle + lerpf(-spread, spread, position))
		rim.append(direction * reach)

	var crescent := rim.duplicate()
	for index in range(steps - 1, 0, -1):
		var position := float(index) / steps
		var direction := Vector2.from_angle(angle + lerpf(-spread, spread, position))
		crescent.append(direction * (reach - sin(position * PI) * thickness))

	canvas.draw_colored_polygon(crescent, Color(color, color.a * 0.72))
	canvas.draw_polyline(rim, color, 1.0)


static func _draw_cleave(
	canvas: CanvasItem, angle: float, reach: float, spread: float, color: Color, special: bool
) -> void:
	var rim := PackedVector2Array([
		Vector2.from_angle(angle - spread) * (reach * 0.86),
		Vector2.from_angle(angle - spread * 0.34) * reach,
		Vector2.from_angle(angle + spread * 0.34) * reach,
		Vector2.from_angle(angle + spread) * (reach * 0.86),
	])
	var cleave := rim.duplicate()
	cleave.append(Vector2.from_angle(angle) * (reach * 0.47))
	canvas.draw_colored_polygon(cleave, Color(color, color.a * 0.32))
	canvas.draw_polyline(rim, color, 3.0 if special else 2.0)
	if special:
		var inner_rim := rim.duplicate()
		for index in range(inner_rim.size()):
			inner_rim[index] *= 0.8
		canvas.draw_polyline(inner_rim, Color(color, color.a * 0.58), 1.0)


static func _draw_impact(
	canvas: CanvasItem, angle: float, reach: float, progress: float, color: Color, special: bool
) -> void:
	var forward := Vector2.from_angle(angle)
	var side := forward.orthogonal()
	var point := forward * (reach * 0.63)
	var radius := reach * lerpf(0.12, 0.3, progress)
	if special:
		radius *= 1.2
	var wave := PackedVector2Array([
		point - side * radius,
		point + (forward * 0.65 - side) * radius,
		point + (forward * 0.88 - side * 0.55) * radius,
		point + (forward * 0.88 + side * 0.55) * radius,
		point + (forward * 0.65 + side) * radius,
		point + side * radius,
	])
	canvas.draw_polyline(wave, color, 3.0 if special else 2.0)
	if special:
		var inner_wave := wave.duplicate()
		for index in range(inner_wave.size()):
			inner_wave[index] = point.lerp(inner_wave[index], 0.7)
		canvas.draw_polyline(inner_wave, Color(color, color.a * 0.56), 1.0)
		for side_sign: float in [-1.0, 1.0]:
			var edge := point + side * radius * side_sign
			canvas.draw_polyline(PackedVector2Array([
				edge - forward * 5.0,
				edge + side * 3.0 * side_sign,
				edge + side * 6.0 * side_sign - forward * 2.0,
			]), color, 1.0)
	var flash := Color(color, color.a * (1.0 - progress))
	var width := 5.0 if special else 3.0
	canvas.draw_colored_polygon(PackedVector2Array([
		point - forward * width, point - side * width,
		point + forward * width, point + side * width,
	]), flash)


static func _draw_thrust(
	canvas: CanvasItem,
	angle: float,
	reach: float,
	spread: float,
	progress: float,
	color: Color,
	special: bool
) -> void:
	var forward := Vector2.from_angle(angle)
	var side := forward.orthogonal()
	var tip := forward * reach
	var shoulder := forward * (reach * 0.72)
	var tail := forward * (reach * lerpf(0.16, 0.43, progress))
	var width := 5.0 if special else 3.0
	canvas.draw_colored_polygon(PackedVector2Array([
		tail, shoulder - side * width, tip, shoulder + side * width,
	]), Color(color, color.a * 0.62))
	canvas.draw_line(tail, tip, color, 2.0 if special else 1.0)
	var accent := Color(color, color.a * 0.72)
	for offset: float in [-width - 2.0, width + 2.0]:
		canvas.draw_line(
			tail + side * offset, shoulder + side * offset, accent, 2.0 if special else 1.0
		)
	if special:
		for side_sign: float in [-1.0, 1.0]:
			var fork := forward.rotated(spread * 0.57 * side_sign) * (reach * 0.92)
			canvas.draw_line(tail + side * 2.0 * side_sign, fork, accent, 1.0)


static func _draw_spell(
	canvas: CanvasItem, angle: float, reach: float, progress: float, color: Color, special: bool
) -> void:
	var center := Vector2.from_angle(angle) * (reach * 0.62)
	var radius := reach * lerpf(0.17, 0.29, progress)
	canvas.draw_arc(center, radius, 0.0, TAU, 23, color, 2.0 if special else 1.0)
	var accent := Color(color, color.a * 0.6)
	if special:
		canvas.draw_arc(center, radius * 0.68, 0.0, TAU, 17, accent, 1.0)
	var count := 6 if special else 4
	for index in range(count):
		var direction := Vector2.from_angle(angle + TAU * index / count + progress * 0.4)
		var point := center + direction * (radius + 3.0)
		var side := direction.orthogonal() * 2.0
		canvas.draw_colored_polygon(PackedVector2Array([
			point - direction * 3.0, point - side, point + direction * 3.0, point + side,
		]), color)
