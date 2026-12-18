extends GutTest
## The water of the real map: found at banks, not found on dry land, and fast enough to ask often.

## On the grass, 1.5 m from the big pond east of the village.
const LAKE_BANK := Vector3(1189.3, 0.0, 322.3)
const LAKE_MIDDLE := Vector3(1289.6, 0.0, 298.6)
## Beside a ditch at Zeldert.
const DITCH_BANK := Vector3(-1011.8, 0.0, -1396.2)
## The start on the Hamseweg and the centre of the village, both far from water.
const DRY: Array[Vector3] = [Vector3(-81.6, 0.0, 867.1), Vector3(473.9, 0.0, -333.4)]


func test_the_map_has_water() -> void:
	assert_gt(FishingWater.get_edge_count(), 5000)
	assert_almost_eq(FishingWater.level, -0.45, 0.01)


func test_a_lake_is_found_from_its_bank() -> void:
	var water := Fishing.find_water(LAKE_BANK)
	assert_false(water.is_empty(), "water within reach")
	assert_eq(water["kind"], FishingWater.LAKE)
	assert_almost_eq(float(water["distance"]), 1.5, 0.2)
	assert_false(water["in_water"])
	assert_gt(float(water["width"]), FishingWater.CANAL_WIDTH)
	assert_gt(float(water["area"]), 40000.0)
	assert_almost_eq((water["direction"] as Vector3).length(), 1.0, 0.001)
	assert_almost_eq((water["edge"] as Vector3).y, FishingWater.level, 0.001)
	assert_true(_is_wet(water["cast"]), "the cast point lies on the water")
	assert_true(_is_wet(FishingWater.get_cast_point(water, 12.0)), "a far cast too")


func test_a_ditch_is_found_and_the_cast_stays_in_it() -> void:
	var water := Fishing.find_water(DITCH_BANK)
	assert_false(water.is_empty(), "water within reach")
	assert_eq(water["kind"], FishingWater.DITCH)
	assert_between(float(water["width"]), 1.0, FishingWater.DITCH_WIDTH)
	for distance: float in [0.0, 1.0, 5.0, 50.0]:
		var cast := FishingWater.get_cast_point(water, distance)
		assert_true(_is_wet(cast), "a cast of %.0f m stays in the ditch" % distance)
		assert_lt((water["edge"] as Vector3).distance_to(cast), float(water["width"]))


func test_no_water_far_from_water() -> void:
	for at in DRY:
		assert_true(Fishing.find_water(at).is_empty(), str(at))
	assert_true(Fishing.find_water(LAKE_BANK + Vector3(-8, 0, 0)).is_empty(), "a few steps back from the bank")
	assert_true(Fishing.find_water(LAKE_MIDDLE).is_empty(), "no bank within reach in the middle of the lake")


func test_open_water_is_wider_than_a_ditch() -> void:
	assert_almost_eq(FishingWater.get_open_width(LAKE_MIDDLE), FishingWater.MAX_OPEN * 2.0, 0.01)
	var ditch := Fishing.find_water(DITCH_BANK)
	assert_lt(FishingWater.get_open_width(ditch["cast"]), FishingWater.DITCH_WIDTH)
	var lake := Fishing.find_water(LAKE_BANK)
	assert_gt(FishingWater.get_open_width(FishingWater.get_cast_point(lake, 12.0)),
			FishingWater.get_open_width(FishingWater.get_cast_point(lake, 2.0)))


func test_the_search_is_cheap() -> void:
	FishingWater.load_water()
	var start := Time.get_ticks_usec()
	for i: int in 500:
		Fishing.find_water(LAKE_BANK + Vector3(i % 7, 0, i % 5))
		Fishing.find_water(DRY[0])
	var each := (Time.get_ticks_usec() - start) / 1000.0
	gut.p("1000 searches: %.1f ms" % each)
	assert_lt(each, 150.0, "well below a millisecond per search")


func _is_wet(point: Vector3) -> bool:
	var found := FishingWater.find(point, 40.0)
	return not found.is_empty() and found["in_water"]
