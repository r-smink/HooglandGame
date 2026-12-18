class_name HeroSelect
extends CanvasLayer
## "Wie ben jij?" Shown before a new game starts, pauses everything until somebody is chosen.
## Moving the focus shows a hero, pressing a name goes to the start button, and that one starts the game.

signal chosen(hero: StringName)

const BOONE_SCENE: PackedScene = preload("res://characters/boone.tscn")
const PERSON_SCENE: PackedScene = preload("res://people/person_visual.tscn")
const COLUMNS: int = 3
const BUTTON_SIZE := Vector2(300, 64)
## Radians per second.
const TURN_SPEED: float = 0.45
## A new figure starts by looking just past the player.
const FIRST_YAW: float = PI - 0.45

const NAME_SIZE: int = 26
const SUB_NAME_SIZE: int = 15

var _people: Dictionary[StringName, Dictionary] = {}
var _buttons: Dictionary[StringName, Button] = {}
var _current: StringName = &""
var _figure: Boone = null

@onready var _background: Control = %Background
@onready var _margin: Control = %Margin
@onready var _pivot: Node3D = %Pivot
@onready var _heroes: GridContainer = %Heroes
@onready var _name: Label = %HeroName
@onready var _real_name: Label = %HeroRealName
@onready var _trade: Label = %Trade
@onready var _start: Button = %Start


## True when the player still has to choose. can_save is false in tests and automated runs.
static func is_needed(options: LaunchOptions, can_save: bool, is_continued: bool) -> bool:
	if is_continued:
		return false
	return options.select or (can_save and options.hero.is_empty())


## Boone and every playable adult, in the order of the people data.
static func get_choices(people: Dictionary[StringName, Dictionary]) -> Array[StringName]:
	var choices: Array[StringName] = [Cast.BOONE]
	for id in people:
		if people[id].get("playable", false) == true and str(people[id].get("kind", "adult")) == "adult":
			choices.append(id)
	return choices


## The hero itself, or Boone when nobody with this id can be played.
static func get_valid_hero(hero: StringName, people: Dictionary[StringName, Dictionary]) -> StringName:
	return hero if hero in get_choices(people) else Cast.BOONE


## The look of a hero for Player.set_hero(), empty for Boone.
static func get_look(hero: StringName, people: Dictionary[StringName, Dictionary]) -> Dictionary:
	if hero == Cast.BOONE or not people.has(hero):
		return {}
	return people[hero].get("look", {})


func _ready() -> void:
	# An exported game can lose the anchors of an instanced scene.
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heroes.columns = COLUMNS
	_start.pressed.connect(_on_start_pressed)
	hide()


## Shows the screen with this hero in front.
func open(people: Dictionary[StringName, Dictionary], first: StringName = Cast.BOONE) -> void:
	_people = people
	var group := ButtonGroup.new()
	for id in get_choices(people):
		var button := Button.new()
		_fill_button(button, id)
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = BUTTON_SIZE
		button.toggle_mode = true
		button.button_group = group
		button.focus_entered.connect(show_hero.bind(id))
		button.pressed.connect(_on_hero_pressed.bind(id))
		_heroes.add_child(button)
		_buttons[id] = button
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_buttons[get_valid_hero(first, people)].grab_focus()


func get_current() -> StringName:
	return _current


func show_hero(id: StringName) -> void:
	if id == _current:
		return
	_current = id
	_buttons[id].set_pressed_no_signal(true)
	var hero_name := _get_name(id)
	var nickname := str(_get_data(id).get("nickname", ""))
	_name.text = hero_name if nickname.is_empty() else nickname
	_real_name.text = "" if nickname.is_empty() else hero_name
	if id == Cast.BOONE:
		_trade.text = tr("HERO_IS_BOONE")
	else:
		_trade.text = tr("HERO_TRADE").format({"hero": hero_name})
	_start.text = tr("HERO_START") % hero_name
	# From the start button, up goes back to the chosen name.
	_start.focus_neighbor_top = _start.get_path_to(_buttons[id])
	_start.focus_previous = _start.focus_neighbor_top
	_show_figure(id)


## The nickname in large letters with the real name small below it.
func _fill_button(button: Button, id: StringName) -> void:
	var nickname := str(_get_data(id).get("nickname", ""))
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override(&"separation", -2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var texts := PackedStringArray([_get_name(id)])
	if not nickname.is_empty():
		texts.insert(0, nickname)
	for i in texts.size():
		var label := Label.new()
		label.text = texts[i]
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override(&"font_size", NAME_SIZE if i == 0 else SUB_NAME_SIZE)
		if i > 0:
			label.modulate.a = 0.7
		lines.add_child(label)
	button.add_child(lines)
	button.tooltip_text = ""


func _get_data(id: StringName) -> Dictionary:
	return _people.get(id, {})


func _get_name(id: StringName) -> String:
	return "Boone" if id == Cast.BOONE else str(_get_data(id).get("name", id))


func _show_figure(id: StringName) -> void:
	if _figure != null:
		_figure.queue_free()
	if id == Cast.BOONE:
		_figure = BOONE_SCENE.instantiate()
	else:
		var person: PersonVisual = PERSON_SCENE.instantiate()
		person.setup(get_look(id, _people))
		_figure = person
	_pivot.rotation.y = FIRST_YAW
	_pivot.add_child(_figure)


func _process(delta: float) -> void:
	if _figure == null:
		return
	_pivot.rotate_y(TURN_SPEED * delta)
	var person := _figure as PersonVisual
	if person != null:
		person.animate(0.0, delta)
	else:
		_figure.update_motion(0.0, 0.0, true, delta)


## The pause menu must stay closed, closing it would start the game.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("release_mouse"):
		get_viewport().set_input_as_handled()


func _on_hero_pressed(id: StringName) -> void:
	show_hero(id)
	_start.grab_focus()


func _on_start_pressed() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	chosen.emit(_current)
