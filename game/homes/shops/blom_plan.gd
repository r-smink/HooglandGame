extends HomeFurniture
## Blom Hoogland, the bike shop at the Zevenhuizerstraat: a row of new bikes along the wall, a stage with more of
## them, the counter with the till, helmets and bags, and in the back corner the workshop where Willem works.
## Meters from the entrance door, -Z goes into the shop.
##
## The bikes and the wheels on the wall are the meshes of BicycleBuilder. build() only notes where they stand, so it
## stays safe in a thread, and commit() merges them into one mesh on the main thread.

const HALF: float = 5.5
const DEPTH: float = 12.0
const BACK: float = -DEPTH + 0.07
const SIDE: float = HALF - 0.075
## The workshop is the back corner on the right, from these lines to the walls.
const SHOP_X: float = 1.1
const SHOP_Z: float = -7.9
## The row of new bikes along the left wall, and the stage in the middle.
const ROW_X: float = -4.45
const ROW_FIRST_Z: float = -1.75
const ROW_STEP: float = 0.92
const ROW_COUNT: int = 9
const STAGE_X: float = -1.2
const STAGE_Z: float = -5.3
const STAGE_HEIGHT: float = 0.12
## Where the bike hangs in the work stand, and how high its wheels are off the floor.
const STAND := Vector3(3.2, 0, -10.35)
const STAND_LIFT: float = 0.42
const OUT := Color("9a5a44")
const PLASTER := Color("eef0ee")
const FLOOR := Color("d9dcdf")
const RUBBER := Color("2a2b2e")
const BENCH := Color("8a8f96")
const BOARD := Color("c7a877")
const CARTON := Color("c9a06b")
const GREEN := Color("4caf6a")
## The paint of the new bikes, in the order of the row.
const PAINTS: PackedColorArray = [Color("1f4e79"), Color("b3261e"), Color("e9e4d6"), Color("2f6b4f"), Color("f08a1c")]
## The paint of the bike that Willem is working on, as old as the one at his own door.
const OLD_PAINT := Color(0.8, 0.45, 0.12)
## Where the parts of a standing bike are, as seen from the bike.
const CRANK_TURN: float = 0.6

## Each bike is {"at": Transform3D, "paint": Color, "front": has a front wheel, "electric": with a battery}.
var _bikes: Array[Dictionary] = []
## Loose wheels, the axle along their own x axis.
var _wheels: Array[Transform3D] = []

## The arrays of every mesh of BicycleBuilder that was read, by the id of the mesh. The builder keeps its meshes
## for the whole game, so reading them back happens once. Only used on the main thread.
static var _sources: Dictionary[int, Array] = {}


func build(household: StringName) -> void:
	var home: Dictionary = HomeManager.load_homes()[household]
	var texts: Dictionary = home.get("texts", {})
	var color := Color(str(home["color"]))
	var accent := Color(str(home.get("accent", "f08a1c")))
	_room(color)
	_new_bikes(str(texts.get("new", "")), str(texts.get("sale", "")), color, accent)
	_counter(str(home["sign"]), str(texts.get("sub", "")), color, accent)
	_rack(str(texts.get("rack", "")), color)
	_poster(texts, color, accent)
	_workshop(str(texts.get("workshop", "")), str(texts.get("repair", "")), color, accent)
	_lamps()
	pen = Transform3D.IDENTITY


## The meshes of BicycleBuilder are made and merged here, on the main thread.
func commit() -> Node3D:
	var root := super()
	var stock := MeshInstance3D.new()
	stock.name = "Bikes"
	stock.mesh = merge_bikes()
	stock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stock)
	return root


func get_bike_count() -> int:
	return _bikes.size()


## Every bike and loose wheel of the shop in one mesh with one material. The vertices of each part are moved to
## their place as whole arrays, which is many times faster than adding them one by one.
func merge_bikes() -> ArrayMesh:
	# Vertices, normals and colors.
	var merged: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var fork := Transform3D(Basis(Vector3.RIGHT, BicycleBuilder.FORK_TILT), BicycleBuilder.FRONT_AXLE)
	var turn := Basis(Vector3.RIGHT, CRANK_TURN)
	for bike in _bikes:
		var at: Transform3D = bike["at"]
		var meshes := BicycleBuilder.build(bike["paint"])
		var parts: Dictionary[String, Array] = {
			"frame": [Transform3D.IDENTITY], "saddle": [Transform3D.IDENTITY],
			"mudguard": [Transform3D(Basis.IDENTITY, BicycleBuilder.REAR_AXLE)],
			"wheel": [Transform3D(Basis.IDENTITY, BicycleBuilder.REAR_AXLE)],
			"crank": [Transform3D(turn, BicycleBuilder.BRACKET)],
			"pedal": [], "fork": [fork],
		}
		for side: float in [-1.0, 1.0]:
			var arm := Vector3(side * BicycleBuilder.PEDAL_OUT, -side * BicycleBuilder.CRANK_LENGTH, 0.0)
			parts["pedal"].append(Transform3D(Basis.IDENTITY, BicycleBuilder.BRACKET + turn * arm))
		if bike["front"]:
			parts["wheel"].append(Transform3D(Basis.IDENTITY, BicycleBuilder.FRONT_AXLE))
		# The battery and the display only exist on a builder that knows electric bikes.
		if bike["electric"]:
			parts["electric"] = [Transform3D.IDENTITY]
			parts["display"] = [fork]
		for part in parts:
			if not meshes.has(part):
				continue
			for place: Transform3D in parts[part]:
				_add_mesh(merged, meshes[part], at * place)
	var wheel: ArrayMesh = BicycleBuilder.build(PAINTS[0])["wheel"]
	for place in _wheels:
		_add_mesh(merged, wheel, place)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = merged[0]
	arrays[Mesh.ARRAY_NORMAL] = merged[1]
	arrays[Mesh.ARRAY_COLOR] = merged[2]
	var stock := ArrayMesh.new()
	stock.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	stock.surface_set_material(0, ScooterBuilder.get_material())
	return stock


## Adds a mesh at a place to the merged vertices, normals and colors.
static func _add_mesh(merged: Array, mesh: ArrayMesh, place: Transform3D) -> void:
	var id := mesh.get_instance_id()
	if not _sources.has(id):
		_sources[id] = _get_triangles(mesh)
	var source: Array = _sources[id]
	var vertices: PackedVector3Array = merged[0]
	var normals: PackedVector3Array = merged[1]
	var colors: PackedColorArray = merged[2]
	vertices.append_array(place * (source[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	normals.append_array(Transform3D(place.basis, Vector3.ZERO) * (source[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	colors.append_array(source[Mesh.ARRAY_COLOR] as PackedColorArray)
	merged[0] = vertices
	merged[1] = normals
	merged[2] = colors


## The arrays of a mesh as loose triangles: three vertices per triangle, without an index.
static func _get_triangles(mesh: ArrayMesh) -> Array:
	var arrays := mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_INDEX] == null:
		return arrays
	var loose := SurfaceTool.new()
	loose.create_from(mesh, 0)
	loose.deindex()
	return loose.commit_to_arrays()


## A bike of BicycleBuilder on its wheels. With `yaw` 0 its front wheel points to -Z.
func _bike(x: float, y: float, z: float, yaw: float, paint: Color, has_front: bool = true, is_electric: bool = false) -> void:
	_bikes.append({"at": Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z)), "paint": paint,
			"front": has_front, "electric": is_electric})


func _room(color: Color) -> void:
	backdrop(Vector3(0, 0, -DEPTH * 0.5), 53)
	slab(-HALF, -DEPTH, HALF, 0, 0, &"floor_tiles", FLOOR)
	slab(-HALF, -DEPTH, HALF, 0, STOREY, &"concrete")
	wall(Vector2(-HALF, 0), Vector2(HALF, 0), 0, OUT, PLASTER,
			[window(2.4, 3.4, 0.45, 2.3), closed_door(HALF, color, true), window(8.6, 3.4, 0.45, 2.3)])
	wall(Vector2(-HALF, -DEPTH), Vector2(HALF, -DEPTH), 0, PLASTER, OUT)
	wall(Vector2(-HALF, -DEPTH), Vector2(-HALF, 0), 0, OUT, PLASTER)
	wall(Vector2(HALF, -DEPTH), Vector2(HALF, 0), 0, PLASTER, OUT)
	# A band in the color of the shop runs around the walls.
	pen = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		_block(side * (SIDE - 0.004), 2.42, -DEPTH * 0.5, 0.012, 0.16, DEPTH - 0.16, color, 0.0)
	_block(-2.2, 2.42, BACK + 0.004, HALF * 2.0 - 4.5, 0.16, 0.012, color, 0.0)
	door_mat(0, 0, -0.7, 0, RUBBER)
	wall_clock(-SIDE, 2.05, -0.9, 90, color)
	plant(-0.9, 0, -0.55, 1.2, color)


## Nine bikes with their rear wheel to the left wall, and four on a stage in the middle of the shop.
func _new_bikes(title: String, note: String, color: Color, accent: Color) -> void:
	pen = Transform3D.IDENTITY
	var last_z := ROW_FIRST_Z - (ROW_COUNT - 1) * ROW_STEP
	var middle_z := (ROW_FIRST_Z + last_z) * 0.5
	var length := ROW_FIRST_Z - last_z + 1.0
	# A dark strip of carpet with a steel rail that holds the front wheels.
	_block(ROW_X, 0, middle_z, 2.0, 0.012, length, RUBBER, 0.0)
	_rod(Vector3(ROW_X + 0.78, 0.16, ROW_FIRST_Z + 0.4), Vector3(ROW_X + 0.78, 0.16, last_z - 0.4), 0.015, STEEL)
	for i in ROW_COUNT:
		var z := ROW_FIRST_Z - i * ROW_STEP
		_bike(ROW_X, 0.012, z, -90, PAINTS[i % PAINTS.size()])
		for side: float in [-1.0, 1.0]:
			_rod(Vector3(ROW_X + 0.78, 0, z + side * 0.05), Vector3(ROW_X + 0.78, 0.16, z + side * 0.05), 0.008, STEEL)
		_price_tag(Vector3(ROW_X + 0.38, 1.02, z + 0.2), 90, accent if i % 3 == 0 else WHITE)
		collider(Vector3(ROW_X, 0.55, z), Vector3(2.0, 1.1, ROW_STEP), PhysicsLayers.PROPS)
	_place(-SIDE, 0, middle_z, 90)
	_block(0, 2.0, 0.01, 2.6, 0.34, 0.03, color, 0.01)
	label(title, Vector3(0, 2.17, 0.03), 0.2, WHITE)
	# The stage.
	pen = Transform3D.IDENTITY
	_block(STAGE_X, 0, STAGE_Z, 2.2, STAGE_HEIGHT, 3.5, color.darkened(0.25), 0.02)
	_block(STAGE_X, STAGE_HEIGHT, STAGE_Z, 2.1, 0.008, 3.4, Color("4a4d52"), 0.0)
	for i in 4:
		_bike(STAGE_X, STAGE_HEIGHT + 0.008, STAGE_Z + 1.2 - i * 0.8, -90, PAINTS[(i * 3 + 2) % PAINTS.size()])
		_price_tag(Vector3(STAGE_X + 0.38, STAGE_HEIGHT + 1.03, STAGE_Z + 1.4 - i * 0.8), 90, WHITE if i % 2 == 0 else accent)
	collider(Vector3(STAGE_X, 0.6, STAGE_Z), Vector3(2.2, 1.2, 3.5), PhysicsLayers.PROPS)
	# A small stand on the stage with a note.
	_place(STAGE_X + 1.02, STAGE_HEIGHT, STAGE_Z + 1.62, 90)
	_rod(Vector3(0, 0, 0), Vector3(0, 1.05, 0), 0.012, STEEL)
	_block(0, 1.05, 0, 0.62, 0.24, 0.016, WHITE, 0.004)
	label(note, Vector3(0, 1.17, 0.012), 0.062, color)


## A tag that hangs from a handlebar and faces the customer.
func _price_tag(at: Vector3, yaw: float, color: Color) -> void:
	pen = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
	box(Vector3(0, -0.07, 0), Vector3(0.09, 0.13, 0.004), color)
	box(Vector3(0, 0.005, 0), Vector3(0.004, 0.03, 0.004), DARK)
	pen = Transform3D.IDENTITY


## The counter stands along the right wall and faces the shop. Behind it hang the name and the small parts.
func _counter(title: String, sub: String, color: Color, accent: Color) -> void:
	_place(3.6, 0, -4.6, -90)
	_block(0, 0, 0.35, 2.6, 0.96, 0.7, WHITE, 0.01)
	_block(0, 0.06, 0.704, 2.6, 0.2, 0.01, accent, 0.0)
	_block(0, 0.96, 0.36, 2.7, 0.05, 0.8, OAK, 0.015)
	label(title, Vector3(0, 0.72, 0.712), 0.2, color)
	label(sub, Vector3(0, 0.46, 0.712), 0.13, DARK)
	# The till, with its screen to the staff, a pin device and a bell for when Willem is in the back.
	var tilt := Basis(Vector3.RIGHT, -0.2)
	box(Vector3(-0.75, 1.07, 0.3), Vector3(0.4, 0.12, 0.36), DARK, 0.02)
	box(Vector3(-0.75, 1.33, 0.3), Vector3(0.36, 0.28, 0.04), DARK, 0.015, PLAIN, [], tilt)
	box(Vector3(-0.75, 1.33, 0.273), Vector3(0.31, 0.23, 0.01), Color("a6e0c0"), 0.0, GLOW, [], tilt)
	_block(-0.3, 1.01, 0.55, 0.09, 0.03, 0.16, DARK, 0.008)
	cylinder(Vector3(0.1, 1.01, 0.5), 0.05, 0.012, DARK, -1.0, 12)
	ball(Vector3(0.1, 1.03, 0.5), Vector3(0.045, 0.035, 0.045), Color("d9b76a"), 10, 6)
	# A tray with bells and a box with lamps.
	_block(0.85, 1.01, 0.38, 0.5, 0.03, 0.3, STEEL, 0.006)
	for i in 6:
		@warning_ignore("integer_division")
		var spot := Vector3(0.7 + (i % 3) * 0.15, 1.04, 0.3 + (i / 3) * 0.15)
		ball(spot + Vector3.UP * 0.02, Vector3(0.04, 0.032, 0.04), [STEEL, RED, BLUE, YELLOW, GREEN, WHITE][i], 10, 6)
	_solid(0, 0.36, 2.7, 0.8, 1.02)
	# On the wall behind the counter.
	shop_shelf(SIDE, 0, -4.6, -90, 2.6, 4, 1.5)
	label(title, Vector3(0, 2.07, 0.02), 0.3, color)
	label(sub, Vector3(0, 1.76, 0.02), 0.16, accent)


## Helmets on two shelves and bags on hooks, against the right wall beside the door.
func _rack(title: String, color: Color) -> void:
	_place(SIDE, 0, -1.9, -90)
	var width := 2.4
	_block(0, 0.3, 0.01, width, 1.75, 0.02, BOARD, 0.0)
	for i in 8:
		_block(0, 0.42 + i * 0.2, 0.021, width, 0.012, 0.004, BOARD.darkened(0.25), 0.0)
	_block(0, 2.12, 0.012, width, 0.26, 0.03, color, 0.01)
	label(title, Vector3(0, 2.25, 0.03), 0.15, WHITE)
	var shells: PackedColorArray = [RED, WHITE, BLUE, YELLOW, DARK, GREEN, PINK, Color("f08a1c"), WHITE, BLUE]
	for level in 2:
		var y := 1.3 + level * 0.42
		_block(0, y, 0.15, width - 0.1, 0.02, 0.28, WHITE, 0.0)
		for i in 5:
			var at := Vector3(-0.92 + i * 0.46, y + 0.02, 0.15)
			# A helmet: a shell, a darker rim and a strap.
			ball(at + Vector3.UP * 0.07, Vector3(0.12, 0.1, 0.15), shells[level * 5 + i], 10, 6)
			_block(at.x, at.y, at.z, 0.22, 0.03, 0.28, DARK, 0.012)
	# Double bags over a rail, and single ones on hooks below.
	_rod(Vector3(-width * 0.5 + 0.1, 1.02, 0.16), Vector3(width * 0.5 - 0.1, 1.02, 0.16), 0.012, STEEL)
	var cloths: PackedColorArray = [DARK, Color("7a2e2e"), Color("2f4a36"), color, Color("8a6a4c")]
	for i in 5:
		var x := -0.92 + i * 0.46
		_block(x, 0.62, 0.16, 0.34, 0.38, 0.13, cloths[i], 0.03)
		_block(x, 0.86, 0.228, 0.3, 0.12, 0.01, cloths[i].lightened(0.12), 0.004)
		_block(x, 0.99, 0.16, 0.05, 0.04, 0.14, cloths[i].darkened(0.2), 0.0)
	_solid(0, 0.15, width, 0.3, 1.9)


## The poster for electric bikes on the back wall, with an electric bike below it.
func _poster(texts: Dictionary, color: Color, accent: Color) -> void:
	_place(-2.2, 0, BACK, 0)
	_block(0, 0.95, 0.008, 2.5, 1.3, 0.016, color, 0.0)
	_block(0, 0.95, 0.012, 2.5, 0.07, 0.016, accent, 0.0)
	_block(0, 2.18, 0.012, 2.5, 0.07, 0.016, accent, 0.0)
	label(str(texts.get("poster", "")), Vector3(0.25, 1.82, 0.03), 0.27, WHITE)
	label(str(texts.get("poster_sub", "")), Vector3(0.25, 1.48, 0.03), 0.17, accent)
	label(str(texts.get("poster_note", "")), Vector3(0.25, 1.2, 0.03), 0.1, WHITE)
	# A flash of lightning.
	var lean := Basis(Vector3.BACK, -0.5)
	box(Vector3(-0.92, 1.86, 0.022), Vector3(0.13, 0.42, 0.006), YELLOW, 0.0, PLAIN, [], lean)
	box(Vector3(-0.92, 1.62, 0.022), Vector3(0.36, 0.09, 0.006), YELLOW, 0.0)
	box(Vector3(-0.92, 1.38, 0.022), Vector3(0.13, 0.42, 0.006), YELLOW, 0.0, PLAIN, [], lean)
	# The stage below it, with a charger on the floor.
	_block(0, 0, 0.55, 2.6, STAGE_HEIGHT, 0.95, color.darkened(0.25), 0.02)
	_block(0, STAGE_HEIGHT, 0.55, 2.5, 0.008, 0.85, Color("4a4d52"), 0.0)
	_block(1.05, STAGE_HEIGHT + 0.008, 0.3, 0.2, 0.07, 0.12, DARK, 0.01)
	box(Vector3(1.05, STAGE_HEIGHT + 0.06, 0.362), Vector3(0.03, 0.012, 0.004), GREEN, 0.0, GLOW)
	_rod(Vector3(1.0, STAGE_HEIGHT + 0.03, 0.36), Vector3(0.75, STAGE_HEIGHT + 0.02, 0.62), 0.006, DARK)
	_solid(0, 0.55, 2.6, 0.95, 1.25)
	pen = Transform3D.IDENTITY
	_bike(-2.2, STAGE_HEIGHT + 0.008, BACK + 0.55, 90, accent, true, true)
	# Bikes come in boxes. A few of them wait in the corner.
	for i in 3:
		box(Vector3(-4.95 + i * 0.07, 0.42 + i * 0.01, BACK + 0.2 + i * 0.19), Vector3(1.0 - i * 0.05, 0.84, 0.17),
				CARTON.darkened(0.06 * i), 0.01, PLAIN, [], Basis(Vector3.RIGHT, -0.08))
	collider(Vector3(-4.9, 0.45, BACK + 0.4), Vector3(1.1, 0.9, 0.8), PhysicsLayers.PROPS)


## The corner of Willem: a rubber floor, a bench with a tool board, a bike in the work stand, wheels and tyres
## on the wall and a compressor.
func _workshop(title: String, note: String, color: Color, accent: Color) -> void:
	pen = Transform3D.IDENTITY
	_block((SHOP_X + HALF) * 0.5, 0, (SHOP_Z - DEPTH) * 0.5, HALF - SHOP_X - 0.07, 0.01, DEPTH + SHOP_Z - 0.07, RUBBER, 0.0)
	# The line on the floor: yellow with black.
	for i in 11:
		_block(SHOP_X + 0.2 + i * 0.4, 0.004, SHOP_Z, 0.4, 0.008, 0.09, YELLOW if i % 2 == 0 else DARK, 0.0)
		_block(SHOP_X, 0.004, SHOP_Z - 0.2 - i * 0.37, 0.09, 0.008, 0.37, DARK if i % 2 == 0 else YELLOW, 0.0)
	# The board that hangs above the line.
	_block(3.3, 2.2, SHOP_Z, 1.9, 0.34, 0.04, color, 0.01)
	label(title, Vector3(3.3, 2.37, SHOP_Z + 0.025), 0.2, WHITE)
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(3.3 + side * 0.8, 2.54, SHOP_Z), Vector3(3.3 + side * 0.8, CEILING, SHOP_Z), 0.008, DARK)
	_bench(note, color, accent)
	_work_stand(accent)
	# Wheels on hooks on the right wall, and tyres over a peg.
	for i in 3:
		var at := Vector3(SIDE - 0.07, 1.78, -9.0 - i * 0.76)
		_wheels.append(Transform3D(Basis.IDENTITY, at))
		_rod(Vector3(SIDE, at.y + 0.3, at.z), Vector3(SIDE - 0.14, at.y + 0.31, at.z), 0.008, STEEL)
	for i in 4:
		_tyre(Vector3(SIDE - 0.05 - i * 0.045, 1.72, -11.3), 0.33 - 0.004 * i)
	_rod(Vector3(SIDE, 2.04, -11.3), Vector3(SIDE - 0.26, 2.05, -11.3), 0.012, STEEL)
	# The front wheel of the bike in the stand leans against the back wall.
	_wheels.append(Transform3D(Basis(Vector3.RIGHT, -0.18) * Basis(Vector3.UP, PI * 0.5),
			Vector3(1.55, BicycleBuilder.WHEEL_RADIUS - 0.005, BACK + 0.12)))
	# The compressor in the corner by the wall.
	_place(4.85, 0, SHOP_Z - 0.75, 0)
	cylinder(Vector3(-0.3, 0.34, 0), 0.19, 0.6, RED, -1.0, 12, PLAIN, Basis(Vector3.BACK, -PI * 0.5))
	for x: float in [-0.2, 0.2]:
		_block(x, 0, 0, 0.05, 0.16, 0.3, DARK, 0.0)
	_block(0, 0.53, 0, 0.26, 0.16, 0.2, DARK, 0.02)
	cylinder(Vector3(0.2, 0.53, 0), 0.03, 0.1, STEEL, -1.0, 8)
	_rod(Vector3(-0.2, 0.5, 0.1), Vector3(-0.5, 0.02, 0.45), 0.008, YELLOW)
	_rod(Vector3(-0.5, 0.02, 0.45), Vector3(-1.1, 0.02, 0.3), 0.008, YELLOW)
	_solid(0, 0, 0.7, 0.4, 0.7)


## The bench along the back wall, with a vice, a battery that waits for its bike and the tool board above it.
func _bench(note: String, color: Color, accent: Color) -> void:
	_place(3.65, 0, BACK, 0)
	var width := 3.3
	for x: float in [-width * 0.5 + 0.05, 0.0, width * 0.5 - 0.05]:
		_block(x, 0, 0.32, 0.06, 0.86, 0.6, BENCH.darkened(0.3), 0.0)
	_block(0, 0.2, 0.32, width - 0.1, 0.03, 0.58, BENCH.darkened(0.2), 0.0)
	_block(0, 0.86, 0.33, width, 0.06, 0.68, OAK.darkened(0.25), 0.012)
	# Drawers on the right.
	_block(1.1, 0.26, 0.33, 0.9, 0.6, 0.6, color, 0.01)
	for i in 3:
		_block(1.1, 0.3 + i * 0.19, 0.632, 0.82, 0.15, 0.008, color.lightened(0.1), 0.004)
		_block(1.1, 0.365 + i * 0.19, 0.642, 0.3, 0.02, 0.014, STEEL, 0.004)
	# A vice, a battery with its lights, a can of oil and a roll of tape.
	_block(-1.2, 0.92, 0.5, 0.14, 0.1, 0.24, BLUE.darkened(0.3), 0.01)
	_block(-1.2, 1.02, 0.56, 0.16, 0.07, 0.05, STEEL, 0.006)
	_block(-1.2, 1.02, 0.44, 0.16, 0.07, 0.05, STEEL, 0.006)
	_rod(Vector3(-1.2, 0.99, 0.62), Vector3(-1.2, 0.99, 0.76), 0.008, STEEL)
	_block(-0.3, 0.92, 0.36, 0.5, 0.07, 0.15, Color("8f9499"), 0.012)
	for i in 4:
		box(Vector3(-0.12 + i * 0.03, 0.965, 0.437), Vector3(0.018, 0.012, 0.004), GREEN, 0.0, GLOW)
	cylinder(Vector3(0.35, 0.92, 0.4), 0.04, 0.12, accent, -1.0, 10)
	cylinder(Vector3(0.35, 1.04, 0.4), 0.008, 0.06, STEEL, 0.004, 6)
	cylinder(Vector3(0.6, 0.92, 0.5), 0.05, 0.03, DARK, -1.0, 12)
	# Boxes with parts below the bench.
	_block(-0.9, 0.23, 0.32, 0.5, 0.3, 0.4, CARTON, 0.01)
	_block(-0.25, 0.23, 0.32, 0.4, 0.22, 0.36, CARTON.darkened(0.12), 0.01)
	# The tool board, with the shape of every tool painted behind it.
	_block(-0.2, 1.12, 0.012, 2.6, 1.05, 0.024, BOARD, 0.0)
	for i in 6:
		var x := -1.35 + i * 0.2
		var tall := 0.2 + 0.035 * (5 - i)
		_block(x, 1.86 - tall, 0.03, 0.03, tall, 0.012, STEEL, 0.004)
		_block(x, 1.86, 0.03, 0.075, 0.05, 0.012, STEEL, 0.004)
		_block(x, 1.81 - tall, 0.03, 0.06, 0.05, 0.012, STEEL, 0.004)
	for i in 4:
		var x := -0.05 + i * 0.17
		_block(x, 1.62, 0.03, 0.018, 0.18, 0.018, STEEL, 0.004)
		_block(x, 1.8, 0.03, 0.04, 0.13, 0.04, [RED, YELLOW, BLUE, RED][i], 0.012)
	# A hammer, pliers and a hand pump.
	_block(0.78, 1.5, 0.03, 0.03, 0.34, 0.025, OAK, 0.006)
	_block(0.78, 1.82, 0.03, 0.14, 0.05, 0.045, DARK, 0.006)
	for side: float in [-1.0, 1.0]:
		box(Vector3(0.98 + side * 0.02, 1.62, 0.03), Vector3(0.022, 0.24, 0.014), RED, 0.004, PLAIN, [], Basis(Vector3.BACK, side * 0.1))
	_block(0.98, 1.74, 0.03, 0.05, 0.12, 0.014, STEEL, 0.004)
	_rod(Vector3(-1.3, 1.3, 0.05), Vector3(-0.75, 1.3, 0.05), 0.02, accent)
	_rod(Vector3(-0.75, 1.3, 0.05), Vector3(-0.62, 1.3, 0.05), 0.008, STEEL)
	# Spokes in a row and a note for the customers.
	for i in 9:
		_rod(Vector3(-0.4 + i * 0.03, 1.2, 0.04), Vector3(-0.4 + i * 0.03, 1.48, 0.04), 0.003, STEEL)
	_block(0.55, 1.2, 0.026, 0.86, 0.2, 0.006, WHITE, 0.0)
	label(note, Vector3(0.55, 1.3, 0.036), 0.055, color)
	_solid(0, 0.34, width, 0.68, 0.95)


## The work stand with a bike in its clamp, the front wheel taken out.
func _work_stand(accent: Color) -> void:
	_place(STAND.x, 0, STAND.z, 0)
	var pole := Vector3(0, 0, -0.42)
	for i in 3:
		var foot := Vector3(0.4, 0.02, 0).rotated(Vector3.UP, TAU * i / 3.0 + 0.5)
		_rod(pole + foot, pole + Vector3(0, 0.3, 0), 0.016, DARK)
	_rod(pole + Vector3(0, 0.28, 0), pole + Vector3(0, 1.4, 0), 0.022, STEEL)
	_rod(pole + Vector3(0, 1.36, 0), Vector3(0.25, 1.24, 0), 0.018, DARK)
	_block(0.25, 1.16, 0, 0.1, 0.13, 0.08, accent, 0.01)
	# A tray for tools on the pole.
	_block(pole.x - 0.02, 0.95, pole.z, 0.34, 0.03, 0.2, DARK, 0.008)
	_block(pole.x - 0.08, 0.98, pole.z, 0.16, 0.014, 0.03, STEEL, 0.004)
	collider(Vector3(0, 0.75, -0.05), Vector3(1.95, 1.48, 0.95), PhysicsLayers.PROPS)
	pen = Transform3D.IDENTITY
	_bike(STAND.x, STAND_LIFT, STAND.z, 90, OLD_PAINT, false)


## A tyre that hangs flat against the right wall.
func _tyre(center: Vector3, radius: float) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		_rod(center + Vector3(0, cos(a), sin(a)) * radius, center + Vector3(0, cos(b), sin(b)) * radius, 0.022, RUBBER)


func _lamps() -> void:
	pen = Transform3D.IDENTITY
	for at: Vector2 in [Vector2(-2.9, -2.6), Vector2(-2.9, -7.0), Vector2(1.6, -2.6), Vector2(1.6, -6.2), Vector2(-2.2, -10.2)]:
		_block(at.x, CEILING - 0.06, at.y, 0.22, 0.06, 1.3, WHITE, 0.0)
		box(Vector3(at.x, CEILING - 0.07, at.y), Vector3(0.14, 0.02, 1.2), Color("f4f8ff"), 0.0, GLOW)
		light(Vector3(at.x, CEILING - 0.5, at.y), Color("f6f4ee"), 0.95, 7.5)
	# A work lamp hangs low above the stand.
	pendant(3.3, 0, -9.9, DARK, 1.0, 6.5, 0.45)
