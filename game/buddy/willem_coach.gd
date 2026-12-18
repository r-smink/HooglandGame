class_name WillemCoach
extends Node
## The talking part of training together with Willem. In the morning he asks the hero along to the gym, in the gym
## he coaches, after a session he says how it went, and once the hero is his mate he sends him to the bike shop.
## The state is in WillemBuddy. Missions asks this part first when the player talks to Willem.

## The lines of a talk have started: [{"who": role id, "text": text}].
signal said(lines: Array)

const GROUP: StringName = &"willem_coach"
## The role id of the hero in lines.
const HERO: String = "boone"
## How many different talks there are of each kind, see the keys in nl.po.
const INVITES: int = 3
const INVITES_MATE: int = 2
const COACH_LINES: int = 6
const COACH_LINES_MATE: int = 4
const SHOP_LINES: int = 4
const TRAINED_LINES: int = 6
const TRAINED_LINES_MATE: int = 3
## Who speaks in the talk in which Willem calls the hero his mate, WILLEM_MATE_1 and further.
const MATE_SPEECH: PackedStringArray = ["jurn", "boone", "jurn", "jurn", "boone"]
## Who speaks in an invite, WILLEM_INVITE_1_A to _C.
const INVITE_SPEAKERS: PackedStringArray = ["jurn", "boone", "jurn"]

var _buddy: Buddy = null
## The next line of each kind, by the start of its key.
var _next: Dictionary[String, int] = {}
## What Willem says about the last session, as soon as the result is off the screen.
var _waiting: Array[Dictionary] = []


## The coach in the tree of a node, or null when there is none.
static func find(from: Node) -> WillemCoach:
	return from.get_tree().get_first_node_in_group(GROUP) as WillemCoach if from.is_inside_tree() else null


func setup(buddy: Buddy) -> void:
	_buddy = buddy


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.game_event.connect(_on_game_event)


## The player talks to somebody. When that is Willem and he asks the hero along now, he does and this returns true.
func try_invite(person: StringName) -> bool:
	if person != WillemBuddy.PERSON or not WillemBuddy.can_invite() or _is_in_shop():
		return false
	var invite := _take("WILLEM_INVITE_MATE", INVITES_MATE) if WillemBuddy.is_mate() else _take("WILLEM_INVITE", INVITES)
	var lines: Array[Dictionary] = []
	for index in INVITE_SPEAKERS.size():
		lines.append({"who": INVITE_SPEAKERS[index], "text": tr("%s_%s" % [invite, "ABC"[index]])})
	# He leaves for the gym when the talk is over.
	return _say(lines, func() -> void: WillemBuddy.invite())


## The player talks to Willem and no mission needs him. Returns true when he said something about training or
## about the bike shop, false when his own chatter is next.
func try_talk(person: StringName) -> bool:
	if person != WillemBuddy.PERSON or not WillemBuddy.is_available() or _is_in_shop():
		return false
	var key := ""
	if WillemBuddy.wants_bike():
		key = _take("WILLEM_SHOP", SHOP_LINES)
	elif WillemBuddy.is_invited():
		key = _take("WILLEM_COACH_MATE", COACH_LINES_MATE) if WillemBuddy.is_mate() else _take("WILLEM_COACH", COACH_LINES)
	if key.is_empty():
		return false
	return _say([{"who": String(WillemBuddy.PERSON), "text": tr(key)}])


## True while Willem still has something to say about the last session.
func is_waiting() -> bool:
	return not _waiting.is_empty()


func _process(_delta: float) -> void:
	if _waiting.is_empty() or not _can_speak():
		return
	var lines := _waiting
	_waiting = []
	_say(lines)


func _on_game_event(event: StringName, _data: Dictionary) -> void:
	if event != Gym.EVENT:
		return
	var was_mate := WillemBuddy.is_mate()
	if not WillemBuddy.note_training():
		return
	_waiting.clear()
	if WillemBuddy.is_mate() and not was_mate:
		for index in MATE_SPEECH.size():
			_waiting.append({"who": MATE_SPEECH[index], "text": tr("WILLEM_MATE_%d" % (index + 1))})
		return
	var key := _take("WILLEM_TRAINED_MATE", TRAINED_LINES_MATE) if was_mate else _take("WILLEM_TRAINED", TRAINED_LINES)
	_waiting.append({"who": String(WillemBuddy.PERSON), "text": tr(key)})


## The key of the next line of a kind: "WILLEM_COACH" gives "WILLEM_COACH_1", then "WILLEM_COACH_2".
func _take(kind: String, count: int) -> String:
	var index: int = _next.get(kind, 0)
	_next[kind] = (index + 1) % count
	return "%s_%d" % [kind, index % count + 1]


## The shop has its own talk with Willem.
func _is_in_shop() -> bool:
	return _buddy != null and _buddy.homes != null and _buddy.homes.get_current_home() == WillemBuddy.SHOP


## Not during a session, not over the result of it and not through somebody else.
func _can_speak() -> bool:
	if _buddy == null:
		return true
	if _buddy.gym != null and (_buddy.gym.is_training() or _buddy.gym.hud.is_showing_result()):
		return false
	return _buddy.missions == null or not _buddy.missions.is_talking()


## Returns false when the lines could not start.
func _say(lines: Array[Dictionary], then: Callable = Callable()) -> bool:
	if _buddy != null and _buddy.missions != null:
		if not _buddy.missions.say_lines(lines, then):
			return false
	elif then.is_valid():
		# Without subtitles there is nothing to wait for.
		then.call()
	said.emit(lines)
	return true
