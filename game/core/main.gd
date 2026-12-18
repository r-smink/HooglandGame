extends Node
## Entry point of the game. Loads the world behind the title card and places the player.

const GENERATED: String = "res://world/generated"
const HERO_SELECT: PackedScene = preload("res://ui/hero_select.tscn")
const FADE_SECONDS: float = 0.5
## Below this height something fell out of the world.
const FALL_LIMIT: float = -8.0
## The game keeps the graphics card free while another window is used.
const BACKGROUND_FPS: int = 15

## Replaces the generated world in tests.
@export var test_level: PackedScene = null

var _is_travelling: bool = false
var _homes: HomeManager = null
var _missions: Missions = null
var _is_automated: bool = false
var _is_new_game: bool = false
var _last_place: Transform3D = Transform3D.IDENTITY

@onready var _title_card: Control = %TitleCard
@onready var _version: Label = %Version
@onready var _loading: Label = %Loading
@onready var _player: Player = %Player
@onready var _camera: FollowCamera = %FollowCamera
@onready var _vehicle: RaycastVehicle = %Hatchback
@onready var _world: GameWorld = %World
@onready var _hud: Hud = %Hud
@onready var _economy: Economy = %Economy
@onready var _teleport_menu: TeleportMenu = %TeleportMenu
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _tractor: RaycastVehicle = %Tractor
@onready var _vehicles: Array[RaycastVehicle] = [_vehicle, _tractor]


func _ready() -> void:
	_add_pad_to_menus()
	_version.text = tr("MAIN_VERSION") % ProjectSettings.get_setting("application/config/version")
	_camera.follow_player(_player)
	_hud.follow(_player, _camera)
	EventBus.player_entered_vehicle.connect(func(vehicle: RaycastVehicle) -> void: _hud.follow(vehicle, _camera))
	EventBus.player_exited_vehicle.connect(func(_left: RaycastVehicle) -> void: _hud.follow(_player, _camera))

	var options := LaunchOptions.from_args(OS.get_cmdline_user_args())
	_pause_menu.new_game_requested.connect(_on_new_game_requested)
	_pause_menu.quit_requested.connect(_on_quit_requested)
	_is_automated = options.is_automated()
	if not _is_automated:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# The choice of a hero waits for a person, so an automated run starts before it.
	if options.select and _is_automated:
		_start_automated_run(options)

	if test_level != null:
		_world.queue_free()
		_world = null
		add_child(test_level.instantiate())
		_title_card.hide()
	elif _world.info != null:
		await _choose_hero(options)
		if options.hour >= 0.0:
			DayNight.set_hour(options.hour)
		_add_gameplay()
		for item in options.give:
			GameState.add_item(item, options.give[item])
		for skill in options.skills:
			Skills.add_xp(skill, Skills.get_xp_for(skill, options.skills[skill]) - Skills.get_xp(skill))
		await _enter_world(options)
		if not options.home.is_empty():
			await _homes.enter(options.home)
			if not options.home_spot.is_empty():
				var spot := _homes.get_spot(options.home, options.home_spot)
				_player.teleport(spot.origin, spot.basis.get_euler().y)
				_camera.yaw = spot.basis.get_euler().y
		if _missions.book.by_id.has(options.mission):
			_missions.start_mission(_missions.book.by_id[options.mission])
	if _is_automated and not options.select:
		_start_automated_run(options)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not _is_automated:
		Engine.max_fps = BACKGROUND_FPS
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Engine.max_fps = 0


func _start_automated_run(options: LaunchOptions) -> void:
	var run := AutomatedRun.new()
	run.options = options
	run.player = _player
	run.vehicle = _tractor if options.tractor else _vehicle
	add_child(run)


## Decides who the farmer is. Must be done before _add_gameplay(), people and missions read it once.
func _choose_hero(options: LaunchOptions) -> void:
	var people := PeopleManager.load_people()
	_is_new_game = not _economy.save_game.is_loaded()
	if HeroSelect.is_needed(options, _economy.save_game.enabled, not _is_new_game):
		var screen: HeroSelect = HERO_SELECT.instantiate()
		# The last child gets the input first.
		add_child(screen)
		screen.open(people, options.hero if not options.hero.is_empty() else Cast.DEFAULT_HERO)
		GameState.hero = await screen.chosen
		screen.queue_free()
	elif _is_new_game and not options.hero.is_empty():
		GameState.hero = options.hero
	GameState.hero = HeroSelect.get_valid_hero(GameState.hero, people)
	_player.set_hero(GameState.hero, HeroSelect.get_look(GameState.hero, people))


## The engine has no controller button to press a focused button in a menu.
func _add_pad_to_menus() -> void:
	var press := InputEventJoypadButton.new()
	press.device = -1
	press.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", press):
		InputMap.action_add_event("ui_accept", press)


## People, homes, farm and missions only make sense on the real map.
func _add_gameplay() -> void:
	_homes = preload("res://homes/home_manager.tscn").instantiate()
	_homes.player = _player
	add_child(_homes)
	var people: PeopleManager = preload("res://people/people_manager.tscn").instantiate()
	people.player = _player
	add_child(people)
	var residents: Residents = preload("res://street/residents.tscn").instantiate()
	residents.player = _player
	add_child(residents)
	var farm: Farm = preload("res://farm/farm.tscn").instantiate()
	farm.player = _player
	farm.tractor = _tractor
	add_child(farm)
	_missions = preload("res://missions/missions.tscn").instantiate()
	_missions.player = _player
	_missions.people = people
	_missions.homes = _homes
	_missions.vehicles = _vehicles
	add_child(_missions)
	var scooters: ScooterOwner = preload("res://scooter/scooter_owner.tscn").instantiate()
	scooters.player = _player
	scooters.vehicles = _vehicles
	add_child(scooters)
	var bikes: BikeOwner = preload("res://bike/bike_owner.tscn").instantiate()
	bikes.player = _player
	bikes.vehicles = _vehicles
	add_child(bikes)
	var traffic: Traffic = preload("res://traffic/traffic.tscn").instantiate()
	traffic.player = _player
	traffic.vehicles = _vehicles
	traffic.streamer = _world.streamer
	add_child(traffic)
	var air_gun: AirGun = preload("res://airgun/airgun.tscn").instantiate()
	air_gun.player = _player
	air_gun.missions = _missions
	air_gun.homes = _homes
	add_child(air_gun)
	_player.can_punch = func() -> bool: return not _missions.hud.dialogue.visible and not air_gun.is_active()
	var skills: SkillsPanel = preload("res://skills/skills_panel.tscn").instantiate()
	add_child(skills)
	var police: Police = preload("res://police/police.tscn").instantiate()
	police.name = "Police"
	police.player = _player
	police.vehicles = _vehicles
	police.traffic = traffic
	police.travel = _bring_home
	police.is_busy = _missions.is_talking
	police.arrested.connect(func(_level: int, _fine: float) -> void: _missions.fail("MISSION_ARRESTED"))
	add_child(police)
	var garages: Garages = preload("res://garage/garages.tscn").instantiate()
	garages.player = _player
	garages.vehicles = _vehicles
	garages.police = police
	add_child(garages)
	traffic.ran_red_light.connect(func(at: Vector3) -> void: EventBus.crime_committed.emit(&"reckless", at))
	var gym: Gym = preload("res://gym/gym.tscn").instantiate()
	gym.player = _player
	add_child(gym)
	var buddy := Buddy.new()
	buddy.name = "Buddy"
	buddy.player = _player
	buddy.homes = _homes
	buddy.people = people
	buddy.missions = _missions
	buddy.gym = gym
	buddy.bikes = bikes
	add_child(buddy)
	var fishing: Fishing = preload("res://fishing/fishing.tscn").instantiate()
	fishing.name = "Fishing"
	fishing.player = _player
	fishing.is_busy = _missions.is_talking
	add_child(fishing)
	var digging: Digging = preload("res://digging/digging.tscn").instantiate()
	digging.player = _player
	add_child(digging)
	var pass_out: PassOut = preload("res://player/pass_out.tscn").instantiate()
	pass_out.player = _player
	pass_out.travel = _bring_home
	add_child(pass_out)
	var drunk: Drunk = preload("res://drunk/drunk.tscn").instantiate()
	drunk.player = _player
	add_child(drunk)
	var parts := GameParts.new()
	parts.name = "Parts"
	parts.player = _player
	parts.camera = _camera
	parts.hud = _hud
	parts.homes = _homes
	parts.people = people
	parts.missions = _missions
	parts.economy = _economy
	parts.police = police
	parts.traffic = traffic
	parts.streamer = _world.streamer
	parts.vehicles = _vehicles
	add_child(parts)


func _on_new_game_requested() -> void:
	_economy.start_new_game()
	get_tree().reload_current_scene()


func _on_quit_requested() -> void:
	_economy.save_game.save()
	get_tree().quit()


func _enter_world(options: LaunchOptions) -> void:
	var info := _world.info
	_hud.setup_map(load(GENERATED.path_join("minimap.png")), info.minimap_bounds,
			StreetIndex.load_from(GENERATED.path_join("streets.json")))
	var menu_places: Array[Dictionary] = []
	for place in info.places:
		menu_places.append({"name": place.name, "x": place.position.x, "z": place.position.z, "yaw": place.yaw})
	_teleport_menu.setup(menu_places)
	_teleport_menu.place_selected.connect(_on_place_selected)

	_world.streamer.target = _player
	_world.streamer.chunk_loaded.connect(_on_chunks_changed)
	_world.streamer.chunk_unloaded.connect(_on_chunks_changed)
	_world.streamer.load_progress.connect(_on_load_progress)
	var start := info.places[clampi(options.place, 0, info.places.size() - 1)]
	var saved := _economy.save_game.get_player_start()
	var has_point := WorldPoints.has_point(options.point)
	if saved.origin.is_finite() and not has_point:
		await _continue_game(saved)
		return
	var place := Transform3D(Basis(Vector3.UP, start.yaw), start.position)
	if has_point:
		place = WorldPoints.resolve(options.point)
	# The hero starts at their own home in the village, the farm belongs to Henk.
	var starts_at_home := _is_new_game and not has_point and options.place == 0 and Cast.is_swapped()
	if starts_at_home:
		place = HomeManager.get_home_start(GameState.hero)
		_put_down_at_home()
	elif _is_new_game:
		_put_down(place)
	if _is_new_game:
		# Saved before loading, so the choice is never lost.
		_economy.save_game.save_start()
	await _travel(place, starts_at_home)


## Like _travel(), but every vehicle goes to where it was saved.
func _continue_game(at: Transform3D) -> void:
	_is_travelling = true
	_last_place = at
	_set_active(false)
	if await _world.streamer.load_around(at.origin):
		_player.teleport(at.origin + Vector3.UP * 0.2, at.basis.get_euler().y)
		_economy.save_game.place_vehicles(_world.streamer)
		_camera.yaw = at.basis.get_euler().y
	_set_active(true)
	_is_travelling = false
	_hide_title_card()


func _on_place_selected(place: Dictionary) -> void:
	_travel(Transform3D(Basis(Vector3.UP, place["yaw"]), Vector3(place["x"], 0.0, place["z"])))


## Moves the car to a place, with the player in it or next to it.
func _travel(place: Transform3D, is_home: bool = false) -> void:
	if _is_travelling:
		return
	_is_travelling = true
	_last_place = place
	_title_card.modulate.a = 1.0
	_title_card.show()
	_set_active(false)
	if await _world.streamer.load_around(place.origin):
		if is_home:
			_put_down_at_home()
		else:
			_put_down(place)
	_set_active(true)
	_is_travelling = false
	_hide_title_card()


## Brings the player to a place without the vehicles, behind the dark screen of PassOut.
func _bring_home(place: Transform3D) -> void:
	while _is_travelling:
		await get_tree().process_frame
	_is_travelling = true
	_last_place = place
	_set_active(false)
	if await _world.streamer.load_around(place.origin):
		_player.teleport(place.origin + Vector3.UP * 0.1, place.basis.get_euler().y)
		_camera.yaw = place.basis.get_euler().y
	_set_active(true)
	_is_travelling = false


func _put_down(place: Transform3D) -> void:
	var vehicle := _player.vehicle if _player.is_driving() else _vehicle
	vehicle.teleport(place.translated(Vector3.UP * 0.3))
	if not _player.is_driving():
		_player.teleport(place * Vector3(-2.4, 0.2, 2.0), place.basis.get_euler().y)
	_camera.yaw = place.basis.get_euler().y


## The player at the own front door and the car beside it.
func _put_down_at_home() -> void:
	var start := HomeManager.get_home_start(GameState.hero)
	_vehicle.teleport(HomeManager.get_home_parking(GameState.hero).translated(Vector3.UP * 0.3))
	_player.teleport(start.origin + Vector3.UP * 0.2, start.basis.get_euler().y)
	_camera.yaw = start.basis.get_euler().y


func _hide_title_card() -> void:
	var tween := create_tween()
	tween.tween_property(_title_card, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(_title_card.hide)


func _set_active(active: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	_player.process_mode = mode
	for vehicle in _vehicles:
		vehicle.process_mode = mode
	_update_parked_vehicles()


func _physics_process(_delta: float) -> void:
	if _world != null and not _is_travelling and _player.global_position.y < FALL_LIMIT:
		_travel(_last_place)


func _on_load_progress(done: int, total: int) -> void:
	_loading.text = "%s %d%%" % [tr("LOADING"), roundi(100.0 * done / maxi(total, 1))]


func _on_chunks_changed(_chunk: Vector2i) -> void:
	_update_parked_vehicles()


func _process(_delta: float) -> void:
	if _world == null:
		return
	# Only the own car and the tractor, not the stolen cars that traffic adds.
	for vehicle: RaycastVehicle in [_vehicle, _tractor]:
		var at := Vector3.INF if vehicle.has_driver else vehicle.global_position
		EventBus.blip_changed.emit(StringName(vehicle.name), at, Color(0.95, 0.95, 0.95))


## A parked vehicle must not fall when the ground below it is not loaded.
func _update_parked_vehicles() -> void:
	for vehicle in _vehicles:
		vehicle.freeze = not vehicle.has_driver and not _world.streamer.is_ground_ready(vehicle.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
