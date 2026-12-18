class_name Phone
extends CanvasLayer
## The phone of the hero: a screen with apps, taken out with the action "phone". What is on it lives in PhoneState.
## Apps are the scripts in APPS that exist and extend PhoneApp. The game goes on while the phone is out: the hero
## stands still or rolls on, the mouse is free, and Escape or the action puts the phone away.

signal opened
signal closed
signal app_shown(app: StringName)
## A banner came on screen.
signal notice_shown(title: String, text: String, app: StringName)

const GROUP: StringName = &"phone"
const ACTION: StringName = &"phone"
const APPS: PackedStringArray = [
	"res://phone/apps/messages_app.gd",
	"res://phone/apps/contacts_app.gd",
	"res://phone/apps/map_app.gd",
	"res://phone/apps/missions_app.gd",
	"res://phone/apps/rick_doors_app.gd",
	"res://phone/apps/rick_police_app.gd",
]
## Size of the screen that an app gets, in pixels.
const SCREEN_SIZE := Vector2(340, 600)
## Start option after "--": --phone starts with the phone out, --phone=<app> in an app, --phone=notice with a banner.
## For screenshots.
const DEMO_OPTION: String = "--phone"
const DEMO_NOTICE: String = "notice"
const SETTINGS: PhoneSettings = preload("res://phone/data/phone.tres")
## Actions that keep working while the phone is out. The actions of menus ("ui_") always do.
const KEPT_ACTIONS: Array[StringName] = [&"phone", &"release_mouse", &"toggle_debug_overlay"]
const ICON_COLOR := Color(0.2, 0.45, 0.62)

## The systems of the game, for the apps. Any of them can be null in a test.
var parts: GameParts = null
## Anybody can add a check that returns true while the hero cannot use the phone, for example during a sport.
var blockers: Array[Callable] = []
## Without a captured mouse another menu is open. Automated runs never capture it.
var needs_mouse: bool = DisplayServer.get_name() != "headless"

var _apps: Dictionary[StringName, PhoneApp] = {}
var _current: StringName = &""
var _is_open: bool = false
var _screen: Control = null
var _frame: PhoneFrame = null
var _catcher: Control = null
var _notices: PhoneNotices = null
var _ping: AudioStreamPlayer = null
var _tick: AudioStreamPlayer = null
var _slide: float = 0.0
var _slide_tween: Tween = null
var _mouse_mode_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
## The events of the actions of the game, taken away while the phone is out.
var _taken_events: Dictionary[StringName, Array] = {}
var _waiting: Array[Dictionary] = []
var _notice: Dictionary = {}
var _answer_app: StringName = &""
var _answer_left: float = 0.0
var _refresh_left: float = 0.0
var _demo: String = ""
var _has_demo: bool = false


static func find(from: Node) -> Phone:
	return from.get_tree().get_first_node_in_group(GROUP) as Phone if from.is_inside_tree() else null


## The key that takes the phone out, as text for a hint: "P".
static func get_key_text() -> String:
	if InputMap.has_action(ACTION):
		for event in InputMap.action_get_events(ACTION):
			var key := event as InputEventKey
			if key != null:
				var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
				return OS.get_keycode_string(code)
	return ""


## Called once, before the phone enters the tree.
func setup(game_parts: GameParts) -> void:
	parts = game_parts


func _ready() -> void:
	add_to_group(GROUP)
	layer = 20
	_add_action()
	_notices = PhoneNotices.new()
	add_child(_notices)
	_catcher = Control.new()
	_catcher.name = "Catcher"
	_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.hide()
	add_child(_catcher)
	_frame = PhoneFrame.new()
	_frame.hide()
	add_child(_frame)
	_screen = _frame.screen
	_frame.app_pressed.connect(show_app)
	_frame.back_pressed.connect(go_back)
	_frame.home_pressed.connect(go_home)
	_ping = _add_sound("Ping", PhoneSounds.get_ping())
	_tick = _add_sound("Tick", PhoneSounds.get_tick())
	for path in APPS:
		if ResourceLoader.exists(path):
			add_app((load(path) as GDScript).new() as PhoneApp)
	get_viewport().size_changed.connect(_place)
	_place()
	for option in OS.get_cmdline_user_args():
		if option == DEMO_OPTION or option.begins_with(DEMO_OPTION + "="):
			_demo = option.trim_prefix(DEMO_OPTION).trim_prefix("=")
			_has_demo = true


func _exit_tree() -> void:
	if _is_open:
		_give_input_back()
		Input.mouse_mode = _mouse_mode_before


## Adds an app. The apps in APPS are added by the phone itself.
func add_app(app: PhoneApp) -> void:
	if app == null or app.get_id().is_empty() or _apps.has(app.get_id()):
		return
	app.setup(self)
	app.name = String(app.get_id()).to_pascal_case()
	app.size = SCREEN_SIZE
	app.hide()
	_apps[app.get_id()] = app
	_screen.add_child(app)
	_frame.add_icon(app)


func get_app(app: StringName) -> PhoneApp:
	return _apps.get(app)


func get_app_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_apps.keys())
	return ids


## The apps with an icon on the home screen: the installed ones, in the order of the icons.
func get_shown_apps() -> Array[StringName]:
	_frame.refresh()
	return _frame.get_shown_apps()


func is_open() -> bool:
	return _is_open


## The app on screen, empty on the home screen or when the phone is away.
func get_current_app() -> StringName:
	return _current


## False while the hero cannot use the phone: in a menu, in a dialogue, on the ground or with the police.
func can_open() -> bool:
	if not is_inside_tree() or get_tree().paused:
		return false
	for blocker in blockers:
		if blocker.is_valid() and blocker.call() == true:
			return false
	if parts == null:
		return true
	if is_instance_valid(parts.player) and (parts.player.is_down or not parts.player.can_act()):
		return false
	if is_instance_valid(parts.missions) and parts.missions.is_talking():
		return false
	return not (is_instance_valid(parts.police) and parts.police.is_arresting())


## Takes the phone out, on the home screen or in an app. Returns false when the hero cannot use it now.
## Without an app, it opens the app of the notification that just came in.
func open(app: StringName = &"") -> bool:
	if not _is_open:
		if not can_open():
			return false
		_is_open = true
		_mouse_mode_before = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_take_input()
		_catcher.show()
		_frame.show()
		_frame.refresh()
		_refresh_left = SETTINGS.refresh_seconds
		_slide_to(1.0)
		_play(_tick)
		opened.emit()
	if app.is_empty() and _answer_left > 0.0:
		app = _answer_app
	_answer_app = &""
	_answer_left = 0.0
	_notices.hide_banner()
	_show_mark()
	show_app(app)
	return true


func close() -> void:
	if not _is_open:
		return
	show_app(&"")
	_is_open = false
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _frame.is_ancestor_of(focused):
		focused.release_focus()
	_catcher.hide()
	_give_input_back()
	Input.mouse_mode = _mouse_mode_before
	_slide_to(0.0)
	_play(_tick)
	_show_mark()
	closed.emit()


## Shows an app, or the home screen with an empty id.
func show_app(app: StringName) -> void:
	var before := _current
	if _apps.has(_current):
		_apps[_current].closed()
		_apps[_current].hide()
	_current = app if _apps.has(app) and _apps[app].is_installed() else &""
	_frame.show_home(_current.is_empty())
	if _apps.has(_current):
		_apps[_current].size = SCREEN_SIZE
		_apps[_current].show()
		_apps[_current].opened()
		_focus_app.call_deferred(_current)
	elif _is_open:
		_frame.refresh()
		_frame.focus_home(before)
	app_shown.emit(_current)


## The back button: the app may use it itself, otherwise it goes to the home screen. On the home screen it puts the
## phone away.
func go_back() -> void:
	if not _is_open:
		return
	if _apps.has(_current):
		if not _apps[_current].go_back():
			show_app(&"")
	else:
		close()


func go_home() -> void:
	if _is_open:
		show_app(&"")


## Reads the badges and which apps are installed again.
func refresh() -> void:
	_frame.refresh()
	_show_mark()


## A short banner at the top of the game screen, also while the phone is away. `app` is opened when the hero
## takes the phone out next. Banners wait for each other.
func notify(title: String, text: String, app: StringName = &"") -> void:
	_waiting.append({"title": title, "text": text, "app": app})
	while _waiting.size() > SETTINGS.max_waiting:
		_waiting.pop_front()
	if not _notices.is_banner_shown():
		_show_next_notice()


## The banner on screen: {"title", "text", "app"}, empty without one.
func get_notice() -> Dictionary:
	return _notice if _notices.is_banner_shown() else {}


## Banners on screen and waiting.
func get_notice_count() -> int:
	return _waiting.size() + (1 if _notices.is_banner_shown() else 0)


## The number beside the small phone at the edge of the screen, 0 when it is hidden.
func get_mark_count() -> int:
	return _notices.get_mark_count()


## Moves the banners and the clock on. Called every frame, and by tests.
func tick(delta: float) -> void:
	_answer_left = maxf(_answer_left - delta, 0.0)
	_notices.tick(delta)
	if not _notices.is_banner_shown() and not _waiting.is_empty():
		_show_next_notice()
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		_refresh_left = SETTINGS.refresh_seconds
		_show_mark()
		if _is_open:
			_frame.refresh()


func _process(delta: float) -> void:
	tick(delta)
	if _is_open and not can_open():
		close()
	if _has_demo:
		_run_demo()


## Comes before the pause menu, which also listens to Esc.
func _input(event: InputEvent) -> void:
	if not _is_open or not event.is_pressed() or event.is_echo():
		return
	var is_typing := event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit
	if event.is_action_pressed("release_mouse") or (event.is_action_pressed(ACTION) and not is_typing):
		close()
	elif event.is_action_pressed("ui_cancel") or (_is_key(event, KEY_BACKSPACE) and not is_typing):
		go_back()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not _is_open and _may_open():
		open()
		get_viewport().set_input_as_handled()


func _may_open() -> bool:
	return not needs_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _is_key(event: InputEvent, keycode: Key) -> bool:
	var key := event as InputEventKey
	return key != null and key.pressed and (key.physical_keycode == keycode or key.keycode == keycode)


func _show_next_notice() -> void:
	_notice = _waiting.pop_front()
	var app := StringName(str(_notice["app"]))
	var shown: PhoneApp = _apps.get(app)
	_play(_ping)
	# No banner about the app that the hero is looking at.
	if _is_open and not app.is_empty() and app == _current:
		_notice = {}
		return
	_notices.show_banner(str(_notice["title"]), str(_notice["text"]), shown.get_color() if shown != null else ICON_COLOR,
			shown.get_glyph() if shown != null else "i", SETTINGS.banner_seconds, SETTINGS.banner_fade_seconds)
	if not _is_open:
		_answer_app = app
		_answer_left = SETTINGS.answer_seconds
	notice_shown.emit(str(_notice["title"]), str(_notice["text"]), app)


## The small phone at the edge, only while it is in the pocket.
func _show_mark() -> void:
	_notices.show_mark(0 if _is_open else PhoneState.get_unread(), get_key_text())


## Gives the focus to something in the app, so keys and the controller work at once.
func _focus_app(app: StringName) -> void:
	if not _is_open or app != _current or not _apps.has(app):
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _apps[app].is_ancestor_of(focused) and focused.is_visible_in_tree():
		return
	var first := _find_focusable(_apps[app])
	if first != null:
		first.grab_focus()
	else:
		_frame.focus_back()


func _find_focusable(from: Control) -> Control:
	for child in from.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		if control.focus_mode == Control.FOCUS_ALL and not (control is BaseButton and (control as BaseButton).disabled):
			return control
		var inside := _find_focusable(control)
		if inside != null:
			return inside
	return null


## The hero stands still and a vehicle rolls on: the actions of the game lose their keys until the phone is away.
func _take_input() -> void:
	for action in InputMap.get_actions():
		if KEPT_ACTIONS.has(action) or String(action).begins_with("ui_"):
			continue
		_taken_events[action] = InputMap.action_get_events(action)
		InputMap.action_erase_events(action)
		Input.action_release(action)


func _give_input_back() -> void:
	for action in _taken_events:
		if not InputMap.has_action(action):
			continue
		for event: InputEvent in _taken_events[action]:
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)
	_taken_events.clear()


func _slide_to(target: float) -> void:
	if _slide_tween != null:
		_slide_tween.kill()
	_slide_tween = create_tween()
	_slide_tween.tween_method(_set_slide, _slide, target, maxf(SETTINGS.slide_seconds * absf(target - _slide), 0.01)) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_callback(func() -> void: _frame.visible = _is_open)


func _set_slide(share: float) -> void:
	_slide = share
	_place()


## At the right of the screen, on the bottom edge. Away it is past the right edge.
func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	var device := PhoneFrame.get_device_size()
	var fit := minf(1.0, (view.y - 16.0) / device.y)
	_frame.scale = Vector2(fit, fit)
	var shown := view - device * fit - SETTINGS.edge_margin
	shown.y = maxf(shown.y, 8.0)
	_frame.position = Vector2(lerpf(view.x + 40.0, shown.x, _slide), shown.y)


func _add_sound(sound_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.name = sound_name
	sound.stream = stream
	sound.volume_db = SETTINGS.ping_volume_db
	add_child(sound)
	return sound


func _play(sound: AudioStreamPlayer) -> void:
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()


## Until core/input_settings.gd has run, as in a test without the autoload.
func _add_action() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_P
	InputMap.action_add_event(ACTION, key)


func _run_demo() -> void:
	if _demo == DEMO_NOTICE:
		_has_demo = false
		notify(tr("PHONE_HINT_TITLE"), tr("PHONE_HINT") % get_key_text())
	elif open(StringName(_demo)):
		_has_demo = false
