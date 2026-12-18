class_name FishingRules
extends RefCounted
## What bites on which bait, how heavy it is and what it is worth. No nodes, so it can be tested alone.

const ROD: StringName = &"fishing_rod"
const WORMS: StringName = &"worms"
const CORN: StringName = &"corn"
const BREAD: StringName = &"bread"
const ROACH: StringName = &"roach"
const CARP: StringName = &"carp"
const BREAM: StringName = &"bream"
const PIKE: StringName = &"pike"
const BAITS: Array[StringName] = [WORMS, CORN, BREAD, ROACH]
const FISH: Array[StringName] = [ROACH, BREAM, CARP, PIKE]
## Things that are not fish. The translation key is FISHING_JUNK_ plus the name in capitals.
const JUNK: Array[StringName] = [&"boot", &"bike_frame"]
## Key in GameState.extra: {"kilos": total, "count": {fish: number}, "records": {fish: kilos}}.
const KEY: String = "fishing"


## The baits the player carries, in a fixed order.
static func get_baits() -> Array[StringName]:
	var result: Array[StringName] = []
	for bait in BAITS:
		if GameState.count_item(bait) >= 1.0:
			result.append(bait)
	return result


## A roach as live bait needs a level, everything else always works.
static func can_use(data: FishingData, bait: StringName, level: int) -> bool:
	return bait != ROACH or level >= data.pike_level


## The kind of fish that takes a bait. Empty for a bait that cannot be used.
static func pick_fish(data: FishingData, bait: StringName, water_kind: StringName, level: int,
		rng: RandomNumberGenerator) -> StringName:
	if not can_use(data, bait, level):
		return &""
	match bait:
		WORMS:
			return BREAM
		ROACH:
			return PIKE
		CORN, BREAD:
			var chance: float = data.carp_chance.get(water_kind, 0.5) + data.carp_level_bonus * (level - 1)
			if bait == CORN:
				chance += data.corn_carp_bonus
			return CARP if rng.randf() < chance else ROACH
	return &""


## Kilos of a fish, in steps of 100 grams. Open water and a high level give heavier ones.
static func pick_kilos(data: FishingData, fish: StringName, open_width: float, level: int,
		rng: RandomNumberGenerator) -> float:
	var kind := data.get_species(fish)
	var share := get_size_share(data, open_width)
	var heaviest := lerpf(kind.min_kilos, kind.max_kilos, lerpf(data.small_water_share, 1.0, share))
	var skew := maxf(data.weight_skew - data.weight_level_cut * (level - 1), 1.0)
	return snappedf(lerpf(kind.min_kilos, heaviest, pow(rng.randf(), skew)), 0.1)


## 0.0 for a narrow ditch, 1.0 for open water.
static func get_size_share(data: FishingData, open_width: float) -> float:
	return clampf((open_width - 2.0) / (data.big_water_width - 2.0), 0.0, 1.0)


## 0.0 for the lightest fish of its kind, 1.0 for the heaviest.
static func get_weight_share(data: FishingData, fish: StringName, kilos: float) -> float:
	var kind := data.get_species(fish)
	return clampf(inverse_lerp(kind.min_kilos, kind.max_kilos, kilos), 0.0, 1.0)


static func get_xp(data: FishingData, fish: StringName, kilos: float) -> float:
	return roundf(data.get_species(fish).xp * (1.0 + get_weight_share(data, fish, kilos)))


static func is_junk(data: FishingData, rng: RandomNumberGenerator) -> bool:
	return rng.randf() < data.junk_chance


static func get_wait(data: FishingData, bait: StringName, water_kind: StringName, level: int,
		rng: RandomNumberGenerator) -> float:
	var factor: float = data.bait_wait.get(bait, 1.0) * data.water_wait.get(water_kind, 1.0)
	factor *= maxf(1.0 - data.wait_level_cut * (level - 1), 0.4)
	return rng.randf_range(data.wait_seconds.x, data.wait_seconds.y) * factor


static func get_bite_window(data: FishingData, level: int) -> float:
	return data.bite_seconds + data.bite_level_bonus * (level - 1)


# --- Records --------------------------------------------------------------------------------

## Adds a catch to the saved totals. Returns true when it is the heaviest of its kind so far.
static func record(fish: StringName, kilos: float) -> bool:
	var stored: Dictionary = GameState.extra.get(KEY, {})
	var counts: Dictionary = stored.get("count", {})
	var records: Dictionary = stored.get("records", {})
	var is_record := kilos > float(records.get(String(fish), 0.0))
	if is_record:
		records[String(fish)] = kilos
	counts[String(fish)] = int(counts.get(String(fish), 0)) + 1
	stored["kilos"] = snappedf(float(stored.get("kilos", 0.0)) + kilos, 0.1)
	stored["count"] = counts
	stored["records"] = records
	GameState.extra[KEY] = stored
	return is_record


## Heaviest catch of a kind in kilos, 0.0 when none was caught.
static func get_record(fish: StringName) -> float:
	return float(((GameState.extra.get(KEY, {}) as Dictionary).get("records", {}) as Dictionary).get(String(fish), 0.0))


static func get_count(fish: StringName) -> int:
	return int(((GameState.extra.get(KEY, {}) as Dictionary).get("count", {}) as Dictionary).get(String(fish), 0))


static func get_total_kilos() -> float:
	return float((GameState.extra.get(KEY, {}) as Dictionary).get("kilos", 0.0))
