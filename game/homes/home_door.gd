class_name HomeDoor
extends HomeFurniture
## The outside of a home: a colored door against the building with a lamp, a mat and a name sign.
## Stands at the door spot and looks at the building, which is `wall_distance` ahead.


func build(text: String, color: Color, wall_distance: float, is_shop: bool) -> void:
	var width := 1.9 if is_shop else 1.1
	_place(0, 0, -wall_distance, 0)
	_block(0, 0, 0.05, width + 0.3, 2.4, 0.16, WHITE, 0.02)
	pen = pen.translated_local(Vector3(0, 0.04, 0.12))
	_leaf(-width * 0.5, width * 0.5, 2.15, color, true)
	_place(0, 0, -wall_distance, 0)
	_block(0, 0, 0.3, width + 0.3, 0.05, 0.5, Color("8f9296"))
	if is_shop:
		for i in 10:
			box(Vector3(-2.25 + i * 0.5, 2.85, 0.55), Vector3(0.5, 0.04, 1.1), color if i % 2 == 0 else WHITE, 0.0, PLAIN, [],
					Basis(Vector3.RIGHT, 0.35))
		_block(0, 3.15, 0.12, 4.6, 0.75, 0.12, color, 0.03)
		# A long name gets smaller letters, so it stays on the board.
		label(text, Vector3(0, 3.52, 0.19), minf(0.55, 4.2 / (maxi(text.length(), 1) * 0.3)), WHITE)
	else:
		_block(0, 2.48, 0.4, width + 0.7, 0.07, 0.8, DARK, 0.02)
		var board := maxf(1.2, text.length() * 0.085)
		_block(0, 2.6, 0.12, board, 0.28, 0.06, color, 0.02)
		label(text, Vector3(0, 2.74, 0.155), 0.17, WHITE)
	for side: float in [-1.0, 1.0]:
		_block(side * (width * 0.5 + 0.32), 1.75, 0.1, 0.1, 0.24, 0.12, DARK, 0.02)
		ball(Vector3(side * (width * 0.5 + 0.32), 1.8, 0.2), Vector3(0.08, 0.1, 0.08), Color("ffe3a0"), 10, 6, GLOW)
	for side: float in [-1.0, 1.0]:
		cylinder(Vector3(side * (width * 0.5 + 0.4), 0, 0.28), 0.13, 0.3, color.darkened(0.2), 0.17, 12)
		ball(Vector3(side * (width * 0.5 + 0.4), 0.48, 0.28), Vector3(0.22, 0.24, 0.22), LEAF, 10, 7)
	door_mat(0, 0.0, -wall_distance + 0.95, 0)
