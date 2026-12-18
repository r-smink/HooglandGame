class_name ShopCounter
extends Node3D
## The till of one shop inside a building: the zone to buy, the cashier, and what happens in a robbery.
## Nothing is ever fired. Aiming long enough is all it takes.

const ZONE_SIZE := Vector3(2.4, 2.0, 2.0)
const CHEST_HEIGHT: float = 1.2
const NOTICE_DISTANCE: float = 7.0
const EYE_HEIGHT: float = 1.6
const CASHIER_LINES: int = 3
const REFUSE_LINES: int = 2
const HANDS_SPEED: float = 6.0

var shop: Shop = null
## Our own cashier, or null when a person from the people data works here.
var cashier: ShopCashier = null
var staff: StringName = &""
## Where the crime is reported: the door on the street.
var street_position: Vector3 = Vector3.INF

var _cashier_place: Transform3D = Transform3D.IDENTITY
var _progress: float = 0.0
var _hands: float = 0.0
var _hands_seconds: float = 0.0
var _time: float = 0.0
var _has_answered: bool = false


func setup(shop_id: StringName) -> void:
	name = "Counter_" + shop_id
	var data := PriceList.get_shop(shop_id)
	staff = data.get("staff", &"")
	shop = Shop.new()
	shop.shop_id = shop_id
	shop.add_zone(ZONE_SIZE)
	shop.prompt_key = "PROMPT_BUY"
	add_child(shop)
	if staff.is_empty():
		cashier = ShopCashier.new()
		add_child(cashier)
		cashier.setup(shop_id, str(data.get("apron", "")))


## `counter` is where the customer stands, `cashier_place` where the cashier stands.
func place(counter: Transform3D, cashier_place: Transform3D) -> void:
	shop.global_transform = counter
	_cashier_place = cashier_place if cashier_place.origin.is_finite() else counter.translated_local(Vector3(0, 0, -2.0))
	if cashier != null:
		cashier.global_transform = _cashier_place


func get_progress() -> float:
	return _progress


func has_hands_up() -> bool:
	return _hands > 0.5


## The line of somebody who refuses to sell.
func get_refusal() -> String:
	if not staff.is_empty():
		return tr("SHOP_REFUSED_" + String(staff).to_upper())
	return tr("SHOP_REFUSED_%d" % (1 + absi(hash(String(shop.shop_id))) % REFUSE_LINES))


## `from` and `direction` are the line along which the player looks. `staff_body` is the person from the people
## data who works here, when around.
func update(delta: float, player_position: Vector3, is_aiming: bool, from: Vector3, direction: Vector3,
		staff_body: Node3D = null) -> void:
	_time += delta
	var body_position := staff_body.global_position if staff_body != null else _cashier_place.origin
	var chest := body_position + Vector3.UP * CHEST_HEIGHT
	var till := shop.global_transform * Vector3(0, 1.0, -1.0)
	var radius := PriceList.get_robbery("aim_radius")
	var is_near := player_position.distance_to(body_position) <= PriceList.get_robbery("distance")
	var is_threat := is_aiming and is_near and (is_aimed_at(from, direction, chest, radius)
			or is_aimed_at(from, direction, till, radius))
	if is_threat:
		_progress += delta
		if _progress >= PriceList.get_robbery("seconds"):
			_progress = 0.0
			_hand_over(player_position)
	else:
		_progress = maxf(_progress - delta * 2.0, 0.0)
		_has_answered = _has_answered and is_aiming
	_hands_seconds = maxf(_hands_seconds - delta, 0.0)
	var wants_hands := _hands_seconds > 0.0 or _progress > 0.3
	_hands = lerpf(_hands, 1.0 if wants_hands else 0.0, 1.0 - exp(-HANDS_SPEED * delta))
	var eyes := player_position + Vector3.UP * EYE_HEIGHT if player_position.distance_to(body_position) < NOTICE_DISTANCE \
			else Vector3.INF
	if cashier != null:
		cashier.update(delta, eyes, _hands)
	elif staff_body != null and staff_body.has_node("Visual"):
		ShopCashier.raise_hands(staff_body.get_node("Visual") as Node3D, _hands, _time)


func _hand_over(player_position: Vector3) -> void:
	_hands_seconds = PriceList.get_robbery("hands_seconds")
	if _has_answered:
		return
	_has_answered = true
	var ending := "_" + String(staff).to_upper() if not staff.is_empty() else ""
	if ShopDays.is_robbed_today(shop.shop_id):
		EventBus.message_requested.emit(tr("ROBBERY_EMPTY" + ending))
		return
	var euros := float(PriceList.get_shop(shop.shop_id).get("till", 0.0))
	ShopDays.mark_robbed(shop.shop_id)
	GameState.earn(euros, tr("ROBBERY_REASON") % shop.get_title())
	var line := "ROBBERY_LINE" + (ending if not ending.is_empty() else "_%d" % (1 + absi(hash(String(shop.shop_id))) % CASHIER_LINES))
	EventBus.message_requested.emit(tr(line))
	EventBus.game_event.emit(&"shop_robbed", {"shop": String(shop.shop_id), "euros": euros})
	EventBus.crime_committed.emit(&"robbery", street_position if street_position.is_finite() else player_position)


## True when the line passes the target closely enough, in front of the eye.
static func is_aimed_at(from: Vector3, direction: Vector3, target: Vector3, radius: float) -> bool:
	var along := (target - from).dot(direction)
	return along > 0.0 and (from + direction * along).distance_to(target) <= radius
