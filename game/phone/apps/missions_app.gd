class_name MissionsApp
extends PhoneApp
## The missions app on the phone: the running mission with its steps, the missions that can be started and the
## progress per chain. It only reads: nothing is started or cancelled here, a button only sets the waypoint.

enum StepState { DONE, CURRENT, HIDDEN }

const GROUP_STORY: StringName = &"story"
const GROUP_SIDE: StringName = &"side"
const GROUP_FRIENDS: StringName = &"friends"
const GROUPS: Array[StringName] = [GROUP_STORY, GROUP_SIDE, GROUP_FRIENDS]
const STORY_CHAIN: String = "story"
## The chains of the households. Every other chain that is not the story is a side quest.
const FRIEND_CHAINS: PackedStringArray = [
	"rodel", "degraaf", "smink_koop", "tolsma", "vanleeuwen", "smink_bik", "kenn", "vastenburg",
]
## The first story mission of every chapter and the key of its name.
const CHAPTERS: Array[Array] = [
	["story_01", "PHONE_MIS_CHAPTER_1"], ["story_02", "PHONE_MIS_CHAPTER_2"], ["story_07", "PHONE_MIS_CHAPTER_3"],
	["story_11", "PHONE_MIS_CHAPTER_4"], ["story_17", "PHONE_MIS_CHAPTER_5"], ["story_fest1", "PHONE_MIS_CHAPTER_6"],
]
const GOAL_BLIP: StringName = &"goal"
const STREETS_FILE: String = "res://world/generated/streets.json"
const HIDDEN_STEP: String = "..."
const MARGIN: int = 10
const TITLE_SIZE: int = 17
const TEXT_SIZE: int = 13
const SMALL_SIZE: int = 12
const BACKGROUND := Color(0.09, 0.1, 0.13)
const CARD_COLOR := Color(0.16, 0.18, 0.23)
const FOCUS_COLOR := Color(1.0, 0.8, 0.2)
const DIM_COLOR := Color(0.62, 0.66, 0.72)
const DONE_COLOR := Color(0.5, 0.85, 0.55)
const GROUP_COLORS: Dictionary[StringName, Color] = {
	GROUP_STORY: Color(1.0, 0.8, 0.2), GROUP_SIDE: Color(0.35, 0.75, 1.0), GROUP_FRIENDS: Color(0.95, 0.45, 0.8),
}

static var _streets: StreetIndex = null

## Other things to do that are not in the mission book, for example a game of chess that a friend asks for. Each is
## `func() -> Array[Dictionary]` and gives what can be done now: {"id", "title", "summary", "giver", "at"}, and
## "group" for another group than GROUP_SIDE. They are listed with the missions, with a waypoint button.
var quest_sources: Array[Callable] = []
## Where the map shows the goal of the running mission, as told by the missions themselves. INF without a place.
var _goal_at: Vector3 = Vector3.INF
var _scroll: ScrollContainer = null
var _list: VBoxContainer = null
var _timer_label: Label = null
var _current_label: Label = null
## What the screen was built for, to see when it has to be built again.
var _shown_state: String = ""
var _is_dirty: bool = false


func get_id() -> StringName:
	return &"missions"


func get_title() -> String:
	return tr("PHONE_MIS_TITLE")


func get_color() -> Color:
	return Color(0.85, 0.6, 0.15)


func get_glyph() -> String:
	return "M"


func _ready() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 6)
	_scroll.add_child(_list)
	EventBus.blip_changed.connect(_on_blip_changed)
	EventBus.mission_started.connect(func(_id: StringName) -> void: _is_dirty = true)
	EventBus.mission_finished.connect(func(_id: StringName) -> void: _is_dirty = true)
	EventBus.mission_failed.connect(func(_id: StringName, _reason: String) -> void: _is_dirty = true)
	EventBus.flag_set.connect(func(_flag: StringName) -> void: _is_dirty = true)


func opened() -> void:
	refresh()
	_scroll.scroll_vertical = 0
	_focus_first.call_deferred()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _is_dirty or _get_state() != _shown_state:
		refresh()
		return
	var missions := _get_missions()
	if missions == null or missions.run == null:
		return
	if _timer_label != null:
		_timer_label.text = _get_time_text(missions.run)
	if _current_label != null:
		_current_label.text = "> " + _get_step_text(missions, missions.run.get_step())


# What the app knows, also without its screen

## The running mission, empty when there is none: {"id", "title", "summary", "giver", "street", "steps", "seconds",
## "reward", "goal"}. A step is {"text", "state"} with a StepState: steps that are still to come have no text yet.
## "seconds" is the time that is left, INF without a limit. "goal" is INF when the goal has no place.
func get_running() -> Dictionary:
	var missions := _get_missions()
	if missions == null or missions.run == null:
		return {}
	var run := missions.run
	var mission := run.mission
	var steps: Array[Dictionary] = []
	var all_steps: Array = mission["steps"]
	for index in all_steps.size():
		var step: Dictionary = all_steps[index]
		if index < run.step_index:
			steps.append({"text": missions.get_text(str(step["text"]), mission), "state": StepState.DONE})
		elif index == run.step_index:
			steps.append({"text": _get_step_text(missions, step), "state": StepState.CURRENT})
		else:
			steps.append({"text": HIDDEN_STEP, "state": StepState.HIDDEN})
	var result := _describe(missions, mission)
	result["steps"] = steps
	result["seconds"] = minf(run.mission_seconds, run.race_seconds)
	result["reward"] = get_reward_text(mission)
	result["goal"] = _goal_at
	return result


## The missions that can be started now in a group (GROUP_STORY, GROUP_SIDE or GROUP_FRIENDS), without the running
## one, and what the quest sources offer: {"id", "chain", "group", "title", "summary", "giver", "street", "at"}.
## "at" is INF when the start has no known place.
func get_offers(group: StringName) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var missions := _get_missions()
	if missions != null and missions.book != null:
		var running := str(missions.run.mission["id"]) if missions.run != null else ""
		for mission in missions.book.get_available():
			if get_group(str(mission["chain"])) == group and str(mission["id"]) != running:
				offers.append(_describe(missions, mission))
	for quest in _get_quests():
		if quest["group"] == group:
			offers.append(quest)
	return offers


## Finished and all missions per chain, the story first: {"chain", "group", "name", "done", "total"}.
func get_progress() -> Array[Dictionary]:
	var progress: Array[Dictionary] = []
	var missions := _get_missions()
	if missions == null or missions.book == null:
		return progress
	for group in GROUPS:
		for chain in missions.book.chains:
			if get_group(chain) != group:
				continue
			var done := 0
			for mission: Dictionary in missions.book.chains[chain]:
				if GameState.is_finished(StringName(str(mission["id"]))):
					done += 1
			progress.append({"chain": chain, "group": group, "name": get_chain_name(chain), "done": done,
					"total": missions.book.chains[chain].size()})
	return progress


## Finished missions (x) of all missions (y).
func get_total_progress() -> Vector2i:
	var total := Vector2i.ZERO
	for chain in get_progress():
		total += Vector2i(int(chain["done"]), int(chain["total"]))
	return total


## Where the story is: {"number", "count", "name", "mission", "missions", "finished"}. "mission" is the number of the
## next story mission, "number" the chapter it belongs to. Empty without a story.
func get_chapter() -> Dictionary:
	var missions := _get_missions()
	if missions == null or missions.book == null or not missions.book.chains.has(STORY_CHAIN):
		return {}
	var story: Array = missions.book.chains[STORY_CHAIN]
	var next := story.size()
	for index in story.size():
		if not GameState.is_finished(StringName(str(story[index]["id"]))):
			next = index
			break
	var ids: Array = story.map(func(mission: Dictionary) -> String: return str(mission["id"]))
	var number := 1
	for chapter in CHAPTERS.size():
		var first := ids.find(str(CHAPTERS[chapter][0]))
		if first >= 0 and first <= mini(next, story.size() - 1):
			number = chapter + 1
	return {"number": number, "count": CHAPTERS.size(), "name": tr(str(CHAPTERS[number - 1][1])),
			"mission": mini(next + 1, story.size()), "missions": story.size(), "finished": next >= story.size()}


## Puts the waypoint on the goal of the running mission. False when that goal has no place.
func set_goal_waypoint() -> bool:
	if not _goal_at.is_finite() or get_running().is_empty():
		return false
	PhoneState.set_waypoint(_goal_at)
	return true


## Puts the waypoint on the start of a mission that can be started. False when it is not offered or has no place.
func set_start_waypoint(mission_id: StringName) -> bool:
	for group in GROUPS:
		for offer in get_offers(group):
			var at: Vector3 = offer["at"]
			if StringName(str(offer["id"])) == mission_id and at.is_finite():
				PhoneState.set_waypoint(at)
				return true
	return false


static func get_group(chain: String) -> StringName:
	if chain == STORY_CHAIN:
		return GROUP_STORY
	return GROUP_FRIENDS if FRIEND_CHAINS.has(chain) else GROUP_SIDE


## The name of a chain on screen: the people of the household, or a name from the translations.
func get_chain_name(chain: String) -> String:
	var people := _get_people()
	if FRIEND_CHAINS.has(chain) and people != null:
		var names := PackedStringArray()
		for id in people.get_ids():
			var person := people.get_person(id)
			if str(person.get("household", "")) == chain and str(person.get("kind", "adult")) == "adult":
				names.append(people.get_display_name(id))
		if not names.is_empty():
			return " en ".join(names)
	var key := "PHONE_MIS_CHAIN_" + chain.to_upper()
	var text := tr(key)
	return chain.capitalize() if text == key else text


## What finishing the mission pays now, for example "€ 70,00 + 2x Koekjes".
func get_reward_text(mission: Dictionary) -> String:
	var reward := MissionBook.get_reward(mission)
	var parts := PackedStringArray()
	if float(reward.get("euros", 0.0)) > 0.0:
		parts.append(DutchFormat.euros(float(reward["euros"])))
	var rates: Dictionary = reward.get("euros_per", {})
	for field: String in rates:
		var key := "PHONE_MIS_UNIT_" + field.to_upper()
		parts.append(tr("PHONE_MIS_REWARD_PER") % [DutchFormat.euros(float(rates[field])), field if tr(key) == key else tr(key)])
	var items: Dictionary = reward.get("items", {})
	for item: String in items:
		parts.append("%dx %s" % [roundi(float(items[item])), SafeMenu.get_item_name(StringName(item))])
	return " + ".join(parts)


## What the quest sources offer now, in the shape of get_offers().
func _get_quests() -> Array[Dictionary]:
	var quests: Array[Dictionary] = []
	for source in quest_sources:
		if not source.is_valid():
			continue
		var offered: Variant = source.call()
		if not offered is Array:
			continue
		for quest: Variant in offered:
			if not quest is Dictionary or str((quest as Dictionary).get("id", "")).is_empty():
				continue
			var data: Dictionary = quest
			var place: Variant = data.get("at")
			var at: Vector3 = place if place is Vector3 else Vector3.INF
			quests.append({
				"id": str(data["id"]), "chain": "", "group": StringName(str(data.get("group", GROUP_SIDE))),
				"title": str(data.get("title", "")), "summary": str(data.get("summary", "")),
				"giver": str(data.get("giver", "")), "street": _get_street(at), "at": at,
			})
	return quests


func _describe(missions: Missions, mission: Dictionary) -> Dictionary:
	var start: Dictionary = mission["start"]
	var at := Vector3.INF
	var people := _get_people()
	if start.has("person"):
		if people != null:
			at = people.get_person_position(StringName(str(start["person"])))
	else:
		at = WorldPoints.resolve(start["at"]).origin
	return {
		"id": str(mission["id"]), "chain": str(mission["chain"]), "group": get_group(str(mission["chain"])),
		"title": missions.get_text(str(mission["title"]), mission),
		"summary": missions.get_text(str(mission["summary"]), mission),
		"giver": missions.get_display_name(str(start.get("person", start.get("who", ""))), mission),
		"street": _get_street(at), "at": at,
	}


## The goal of a step as the game shows it, with the count for steps that take more than one.
func _get_step_text(missions: Missions, step: Dictionary) -> String:
	if step.is_empty():
		return ""
	var run := missions.run
	var text := missions.get_text(str(step["text"]), run.mission)
	var target := run.get_target()
	if run.get_type() in ["collect", "race", "event"] and target > 1.0:
		text += " (%d/%d)" % [floori(run.progress), roundi(target)]
	return text


func _get_time_text(run: MissionRun) -> String:
	var seconds := minf(run.mission_seconds, run.race_seconds)
	if not is_finite(seconds):
		return ""
	var left := maxi(ceili(seconds), 0)
	return tr("PHONE_MIS_TIME_LEFT") % ("%d:%02d" % [floori(left / 60.0), left % 60])


static func _get_street(at: Vector3) -> String:
	if not at.is_finite():
		return ""
	if _streets == null:
		_streets = StreetIndex.load_from(STREETS_FILE) if FileAccess.file_exists(STREETS_FILE) else StreetIndex.new()
	return _streets.get_street(at)


func _get_missions() -> Missions:
	return phone.parts.missions if phone != null and phone.parts != null else null


func _get_people() -> PeopleManager:
	return phone.parts.people if phone != null and phone.parts != null else null


func _on_blip_changed(id: StringName, at: Vector3, _color: Color) -> void:
	if id == GOAL_BLIP:
		_goal_at = at


# The screen

## Builds the screen again from what is true now.
func refresh() -> void:
	if _list == null:
		return
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_name := String(focused.name) if focused != null and _list.is_ancestor_of(focused) else ""
	for child in _list.get_children():
		_list.remove_child(child)
		child.free()
	_timer_label = null
	_current_label = null
	_is_dirty = false
	_shown_state = _get_state()
	_add_running()
	_add_offers()
	_add_progress()
	if focus_name.is_empty():
		return
	var again := _list.find_child(focus_name, true, false) as Control
	if again != null:
		again.grab_focus()
	else:
		_focus_first()


## Changes when another mission or step runs, or when other missions can be started.
func _get_state() -> String:
	var state := ""
	var missions := _get_missions()
	if missions != null and missions.book != null:
		state = "%s:%d" % [missions.run.mission["id"], missions.run.step_index] if missions.run != null else "-"
		for mission in missions.book.get_available():
			state += "," + str(mission["id"])
	for quest in _get_quests():
		state += "," + str(quest["id"])
	return state


func _add_running() -> void:
	_add_header(tr("PHONE_MIS_RUNNING"), GROUP_COLORS[GROUP_STORY])
	var running := get_running()
	if running.is_empty():
		_add_label(_list, tr("PHONE_MIS_NONE_RUNNING"), SMALL_SIZE, DIM_COLOR)
		return
	var card := _add_card("Running")
	_add_label(card, str(running["title"]), TITLE_SIZE, Color.WHITE)
	_add_label(card, _get_giver_text(running), SMALL_SIZE, DIM_COLOR)
	_add_label(card, str(running["summary"]), TEXT_SIZE, Color.WHITE)
	_timer_label = _add_label(card, _get_time_text(_get_missions().run), TEXT_SIZE, FOCUS_COLOR)
	_timer_label.name = "Timer"
	_timer_label.visible = is_finite(float(running["seconds"]))
	var steps: Array[Dictionary] = running["steps"]
	for index in steps.size():
		var step := steps[index]
		var label: Label = null
		match int(step["state"]):
			StepState.DONE:
				label = _add_label(card, "[x] " + str(step["text"]), SMALL_SIZE, DONE_COLOR)
			StepState.CURRENT:
				label = _add_label(card, "> " + str(step["text"]), TEXT_SIZE, FOCUS_COLOR)
				_current_label = label
			_:
				label = _add_label(card, "[ ] " + HIDDEN_STEP, SMALL_SIZE, DIM_COLOR)
		label.name = "Step%d" % (index + 1)
	if not str(running["reward"]).is_empty():
		_add_label(card, tr("PHONE_MIS_REWARD") % running["reward"], SMALL_SIZE, DIM_COLOR)
	var button := _add_button(card, "GoalWaypoint")
	button.pressed.connect(func() -> void: _show_result(button, set_goal_waypoint()))


func _add_offers() -> void:
	var count := 0
	for group in GROUPS:
		var offers := get_offers(group)
		if offers.is_empty():
			continue
		_add_header(tr("PHONE_MIS_GROUP_" + String(group).to_upper()), GROUP_COLORS[group])
		for offer in offers:
			count += 1
			var card := _add_card("Offer_" + str(offer["id"]))
			_add_label(card, str(offer["title"]), TEXT_SIZE + 1, Color.WHITE)
			_add_label(card, _get_giver_text(offer), SMALL_SIZE, DIM_COLOR)
			_add_label(card, str(offer["summary"]), SMALL_SIZE, Color.WHITE)
			var button := _add_button(card, "Waypoint_" + str(offer["id"]))
			var id := StringName(str(offer["id"]))
			button.pressed.connect(func() -> void: _show_result(button, set_start_waypoint(id)))
	if count == 0:
		_add_header(tr("PHONE_MIS_AVAILABLE"), DIM_COLOR)
		_add_label(_list, tr("PHONE_MIS_NONE_AVAILABLE"), SMALL_SIZE, DIM_COLOR)


func _add_progress() -> void:
	_add_header(tr("PHONE_MIS_PROGRESS"), DIM_COLOR)
	var card := _add_card("Progress")
	# The card takes the focus itself, so the keys and the stick can scroll down to it.
	card.get_parent_control().focus_mode = Control.FOCUS_ALL
	var chapter := get_chapter()
	if not chapter.is_empty():
		var text := tr("PHONE_MIS_STORY_DONE") if chapter["finished"] else tr("PHONE_MIS_CHAPTER") % [
				chapter["number"], chapter["count"], chapter["name"], chapter["mission"], chapter["missions"]]
		_add_label(card, text, TEXT_SIZE, GROUP_COLORS[GROUP_STORY]).name = "Chapter"
	var total := get_total_progress()
	_add_label(card, tr("PHONE_MIS_TOTAL") % [total.x, total.y], TEXT_SIZE, Color.WHITE).name = "Total"
	for chain in get_progress():
		var is_done: bool = chain["done"] >= chain["total"]
		_add_label(card, "%s: %d / %d" % [chain["name"], chain["done"], chain["total"]], SMALL_SIZE,
				DONE_COLOR if is_done else GROUP_COLORS[chain["group"]]).name = "Chain_" + str(chain["chain"])


func _get_giver_text(mission: Dictionary) -> String:
	var parts := PackedStringArray()
	for part: String in [str(mission["giver"]), str(mission["street"])]:
		if not part.is_empty():
			parts.append(part)
	var text := " - ".join(parts)
	var at: Vector3 = mission["at"]
	var player := phone.parts.player if phone != null and phone.parts != null else null
	if player != null and at.is_finite():
		var here := player.global_position
		text += " (%d m)" % roundi(Vector2(at.x - here.x, at.z - here.z).length())
	return text


func _show_result(button: Button, is_set: bool) -> void:
	button.text = tr("PHONE_MIS_WAYPOINT_SET") if is_set else tr("PHONE_MIS_NO_PLACE")


func _add_header(text: String, color: Color) -> void:
	_add_label(_list, text.to_upper(), SMALL_SIZE, color)


func _add_label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)
	return label


## A panel with its content below each other. Returns the box that takes the content.
func _add_card(card_name: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = card_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", _create_box(CARD_COLOR, CARD_COLOR))
	panel.focus_entered.connect(func() -> void:
		panel.add_theme_stylebox_override(&"panel", _create_box(CARD_COLOR, FOCUS_COLOR)))
	panel.focus_exited.connect(func() -> void:
		panel.add_theme_stylebox_override(&"panel", _create_box(CARD_COLOR, CARD_COLOR)))
	_list.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	panel.add_child(box)
	return box


func _add_button(parent: Control, button_name: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = tr("PHONE_MIS_WAYPOINT")
	button.focus_mode = Control.FOCUS_ALL
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override(&"font_size", SMALL_SIZE)
	button.add_theme_stylebox_override(&"focus", _create_box(Color(0, 0, 0, 0), FOCUS_COLOR))
	parent.add_child(button)
	return button


func _create_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(8)
	return box


func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	var first := _find_focusable(_list)
	if first != null:
		first.grab_focus()


func _find_focusable(from: Node) -> Control:
	for child in from.get_children():
		var control := child as Control
		if control != null and control.focus_mode == Control.FOCUS_ALL and not control is ScrollContainer:
			return control
		var inside := _find_focusable(child)
		if inside != null:
			return inside
	return null
