extends GutTest
## Data of the homes and the interiors as plain shapes.

const HOUSEHOLDS: Array[StringName] = [&"rodel", &"degraaf", &"smink_koop", &"tolsma", &"vanleeuwen", &"smink_bik", &"kenn", &"vastenburg"]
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


func test_the_game_can_be_saved_in_every_home_but_not_in_the_shop() -> void:
	var homes := HomeManager.load_homes()
	for household in homes:
		assert_eq(homes[household].has("save_point"), household in HOUSEHOLDS, household)


func test_every_hero_starts_at_the_own_front_door() -> void:
	var people := PeopleManager.load_people()
	var starts: Dictionary[Vector3, bool] = {}
	for hero in HeroSelect.get_choices(people):
		var start := HomeManager.get_home_start(hero)
		assert_true(start.origin.is_finite(), hero)
		assert_eq(start.origin.y, 0.0, "%s starts outside" % hero)
		assert_false(starts.has(start.origin), hero)
		starts[start.origin] = true
		var household := HomeManager.get_household(hero)
		assert_eq(String(household), str(people[hero]["household"]))
		var door := HomeManager.get_door(HomeManager.load_homes()[household])
		assert_lt(start.origin.distance_to(door.origin), 2.0, hero)
		assert_gt((-start.basis.z).dot(door.basis.z), 0.99, "%s looks away from the house" % hero)
		assert_gt(start.origin.distance_to(HomeManager.get_visitor_place(household).origin), 1.5, hero)
		assert_gt(start.origin.distance_to(WorldPoints.resolve("farm_house").origin), 100.0, "%s does not live on the farm" % hero)


func test_boone_and_strangers_live_at_the_home_of_the_default_hero() -> void:
	var home := HomeManager.get_home_start(Cast.DEFAULT_HERO).origin
	for hero: StringName in [&"boone", &"", &"nobody", &"gerard", &"henk"]:
		assert_eq(HomeManager.get_household(hero), &"rodel", hero)
		assert_eq(HomeManager.get_home_start(hero).origin, home, hero)


func test_the_farm_of_henk_keeps_its_save_point_and_safe() -> void:
	var farm := WorldPoints.resolve("farm_house").origin
	var save_point := Vector3(HomeManager.FARM_SAVE_POINT[0], 0.0, HomeManager.FARM_SAVE_POINT[2])
	var safe := Vector3(HomeManager.FARM_SAFE[0], 0.0, HomeManager.FARM_SAFE[2])
	assert_lt(save_point.distance_to(farm), 20.0)
	assert_lt(safe.distance_to(save_point), 2.0)
	assert_eq(Safe.FARM, &"farm")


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
