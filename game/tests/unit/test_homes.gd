extends GutTest
## Data of the homes and the interiors as plain shapes.

const HOUSEHOLDS: Array[StringName] = [&"rodel", &"degraaf", &"smink_koop", &"tolsma", &"vanleeuwen", &"smink_bik", &"kenn"]
const SPOTS: Array[String] = ["living", "kitchen", "table", "sofa", "play", "entrance"]


func test_every_household_has_a_door_and_spots() -> void:
	var homes := HomeManager.load_homes()
	for household in HOUSEHOLDS:
		assert_true(homes.has(household), household)
		assert_true(WorldPoints.resolve(homes[household]["door"]).origin.is_finite(), "Door of " + household)
		for spot in SPOTS:
			assert_true(homes[household]["spots"].has(spot), "%s %s" % [household, spot])
	assert_true(homes[&"rodel"]["spots"].has("play2"))
	assert_true(homes[&"supermarket"]["spots"].has("counter"))


func test_spots_are_known_before_interiors_exist() -> void:
	var manager: HomeManager = load("res://homes/home_manager.tscn").instantiate()
	add_child_autofree(manager)
	for household in HOUSEHOLDS:
		for spot in SPOTS:
			var at := WorldPoints.resolve("home_%s_%s" % [household, spot]).origin
			assert_true(at.is_finite() and at.y >= HomeManager.HEIGHT, "%s %s" % [household, spot])
			var door := manager.get_entrance(household)
			assert_lt(Vector2(at.x - door.x, at.z - door.z).length(), 18.0, "Above the real building")
	assert_false(manager.is_inside())
	assert_eq(manager.get_entrance(&"nobody"), Vector3.INF)


func test_signs_show_no_house_numbers() -> void:
	var homes := HomeManager.load_homes()
	var digits := RegEx.create_from_string("[0-9](?!e verdieping)")
	for household in homes:
		assert_null(digits.search(homes[household]["sign"]), household)


func test_interiors_stay_small() -> void:
	for household in HomeManager.load_homes():
		var start := Time.get_ticks_msec()
		var plan := HomeManager.create_plan(household)
		gut.p("%s: %d triangles, %d colliders, %d ms" % [
				household, plan.get_triangle_count(), plan.get_collider_count(), Time.get_ticks_msec() - start])
		assert_gt(plan.get_collider_count(), 20)
		assert_lt(plan.get_triangle_count(), 200000)
