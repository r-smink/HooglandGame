class_name PhoneCalls
extends RefCounted
## Calling somebody with the phone. The phone rings a moment, then the game event "phone_called" is sent and the
## handlers are asked. When none of them takes the call the friend picks up for a short chat, or the voicemail does.
## The lines, and the small talk of the app Messages, are in FILE.

const FILE: String = "res://phone/data/small_talk.json"
## "who" of a line in a general call: whoever was called.
const FRIEND: String = "friend"
const RATE: int = 22050
const RING_VOLUME_DB: float = -10.0

## Asked in this order when somebody picks up: `func(person: StringName) -> bool`. True means the handler takes
## the call and says what there is to say itself. Add one in _ready() and erase it in _exit_tree().
static var handlers: Array[Callable] = []

static var _data: Dictionary = {}
static var _is_calling: bool = false
static var _person: StringName = &""
## The runner that says the lines of the call that goes on, to see when they are over.
static var _talking: Missions = null
static var _random: RandomNumberGenerator = RandomNumberGenerator.new()
static var _last: Dictionary[String, int] = {}
static var _ring: AudioStreamWAV = null
## Decides whether a friend with a "blauw hartje" in the agenda says no. A test gives it a seed.
static var blue_heart_random: RandomNumberGenerator = RandomNumberGenerator.new()


## The hero calls somebody. Does nothing while another call goes on. Without a phone in the tree, as in a test,
## nothing rings and the call is answered at once.
static func call_person(person: StringName, phone: Phone) -> void:
	if person.is_empty() or is_calling():
		return
	_is_calling = true
	_person = person
	var seconds := float(get_data().get("ring_seconds", 0.0))
	if phone == null or not phone.is_inside_tree() or seconds <= 0.0:
		_pick_up(person, phone)
		return
	var ring := AudioStreamPlayer.new()
	ring.stream = get_ring()
	ring.volume_db = RING_VOLUME_DB
	phone.add_child(ring)
	ring.play()
	phone.get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(ring):
			ring.queue_free()
		if is_instance_valid(phone):
			_pick_up(person, phone)
		else:
			_end())


## True from the first ring until the last line of the call. A handler that takes a call ends it here at once:
## what is said after that is its own.
static func is_calling() -> bool:
	if _is_calling and _talking != null and not (is_instance_valid(_talking) and _talking.is_talking()):
		# The dialogue was replaced or cleared by something else.
		_end()
	return _is_calling


## Who is called now, empty when no call goes on.
static func get_person() -> StringName:
	return _person if is_calling() else &""


## False when the voicemail answers: at night, and now and then by day. Some friends always pick up.
static func picks_up(person: StringName, hour: float) -> bool:
	var data := get_data()
	if (data.get("always_picks_up", []) as Array).has(String(person)):
		return true
	if is_in_hours(hour, data.get("night")):
		return false
	return _random.randf() >= float(data.get("no_answer_chance", 0.0))


## The lines of a call that nobody took over, as Missions.say_lines() wants them: [{"who", "text"}].
static func get_call_lines(person: StringName, is_answered: bool) -> Array[Dictionary]:
	var key := "calls" if is_answered else "voicemail"
	var options := get_options(get_data().get(key), person)
	if options.is_empty():
		return [] as Array[Dictionary]
	return _to_lines(options[pick_index("%s_%s" % [key, person], options.size())], person)


## The table of somebody who now and then has a blue heart in the agenda: {"chance", "calls", "voicemail",
## "messages"}. Empty for everybody else.
static func get_blue_heart(person: StringName) -> Dictionary:
	var table: Variant = get_data().get("blue_heart")
	var own: Variant = (table as Dictionary).get(String(person)) if table is Dictionary else null
	return own if own is Dictionary else {}


## True when somebody says no because of the blue heart in the agenda: only outside missions, never for the hero
## himself, and only as often as "chance" says (4 of 5 times for Jorrit). Rolls the dice of blue_heart_random.
static func has_blue_heart(person: StringName, is_mission_running: bool) -> bool:
	var table := get_blue_heart(person)
	if table.is_empty() or is_mission_running or person == GameState.hero:
		return false
	return blue_heart_random.randf() < float(table.get("chance", 0.0))


## The lines of a call when the blue heart says no, as get_call_lines() gives them.
static func get_blue_heart_lines(person: StringName, is_answered: bool) -> Array[Dictionary]:
	var key := "calls" if is_answered else "voicemail"
	var options: Variant = get_blue_heart(person).get(key)
	if not options is Array or (options as Array).is_empty():
		return [] as Array[Dictionary]
	return _to_lines((options as Array)[pick_index("blue_%s_%s" % [key, person], (options as Array).size())], person)


## The answer to a message when the blue heart says no. Empty when the person has none.
static func get_blue_heart_text(person: StringName) -> String:
	var options: Variant = get_blue_heart(person).get("messages")
	if not options is Array or (options as Array).is_empty():
		return ""
	return str((options as Array)[pick_index("blue_messages_%s" % person, (options as Array).size())])


## One option of a table as lines: a text of the person, or [{"who", "text"}] where "friend" is the person.
static func _to_lines(chosen: Variant, person: StringName) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if chosen is String:
		lines.append({"who": String(person), "text": chosen})
	elif chosen is Array:
		for line: Variant in chosen:
			if line is Dictionary and (line as Dictionary).has("text"):
				var who := str((line as Dictionary).get("who", FRIEND))
				lines.append({"who": String(person) if who == FRIEND else who, "text": str((line as Dictionary)["text"])})
	return lines


## The file with the small talk and the calls. Read once.
static func get_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("Not a small talk file: " + FILE)
	return _data


## What a table {"general": [...], "colin": [...]} has for somebody: the own list, or the general one.
static func get_options(table: Variant, person: StringName) -> Array:
	if not table is Dictionary:
		return []
	var own: Variant = (table as Dictionary).get(String(person))
	if own is Array and not (own as Array).is_empty():
		return own
	var general: Variant = (table as Dictionary).get("general")
	return general if general is Array else []


## A random index below `size`, never the same one twice in a row for the same key.
static func pick_index(key: String, size: int) -> int:
	if size <= 1:
		return 0
	var index := _random.randi_range(0, size - 1)
	if index == _last.get(key, -1):
		index = (index + 1 + _random.randi_range(0, size - 2)) % size
	_last[key] = index
	return index


## True when the hour is inside [from, to]. The hours may run past midnight: [23, 7].
static func is_in_hours(hour: float, hours: Variant) -> bool:
	if not hours is Array or (hours as Array).size() != 2:
		return false
	var from := float((hours as Array)[0])
	var to := float((hours as Array)[1])
	return (hour >= from and hour < to) if from <= to else (hour >= from or hour < to)


## The tone that the hero hears while it rings on the other side: two long beeps.
static func get_ring() -> AudioStreamWAV:
	if _ring != null:
		return _ring
	var seconds := maxf(float(get_data().get("ring_seconds", 2.4)), 0.5)
	var beep := seconds * 0.4
	var count := roundi(RATE * seconds)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var time := float(i) / RATE
		var age := time if time < seconds * 0.5 else time - seconds * 0.6
		var value := 0.0
		if age >= 0.0 and age < beep:
			# Soft start and end, so it does not click.
			value = sin(TAU * 425.0 * age) * minf(minf(age, beep - age) * 60.0, 1.0)
		bytes.encode_s16(i * 2, roundi(value * 0.5 * 32767.0))
	_ring = AudioStreamWAV.new()
	_ring.format = AudioStreamWAV.FORMAT_16_BITS
	_ring.mix_rate = RATE
	_ring.data = bytes
	return _ring


static func _pick_up(person: StringName, phone: Phone) -> void:
	# The phone goes to the ear of the hero, so the lines can be read.
	if phone != null:
		phone.close()
	PhoneState.call_person(person)
	for handler: Callable in handlers.duplicate():
		if handler.is_valid() and handler.call(person) == true:
			_end()
			return
	var missions: Missions = phone.parts.missions if phone != null and phone.parts != null else null
	var is_answered := picks_up(person, DayNight.get_hour())
	var lines: Array[Dictionary] = []
	if has_blue_heart(person, missions != null and missions.run != null):
		lines = get_blue_heart_lines(person, is_answered)
	if lines.is_empty():
		lines = get_call_lines(person, is_answered)
	if missions == null or lines.is_empty() or not missions.say_lines(lines, func() -> void: _end()):
		_end()
		return
	_talking = missions


static func _end() -> void:
	_is_calling = false
	_person = &""
	_talking = null
