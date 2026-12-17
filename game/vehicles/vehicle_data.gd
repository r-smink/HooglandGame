class_name VehicleData
extends Resource
## Tunable values of one vehicle type. Change the .tres file to change the handling.

@export var display_name: String = ""
## Kind of vehicle in missions and at the pump: car or tractor.
@export var type_id: StringName = &"car"
@export var mass: float = 1150.0
@export var body_size: Vector3 = Vector3(1.72, 1.45, 3.9)
## Center of mass relative to the vehicle origin. Lower is more stable.
@export var center_of_mass: Vector3 = Vector3(0.0, 0.42, -0.1)
@export var seats: int = 4
@export var has_radio: bool = true
## Multiplier on collision damage, used from M4.
@export var damage_sensitivity: float = 1.0
## A sudden change of speed above this, in m/s, hurts the driver. Damage per m/s above it.
@export var crash_speed: float = 6.0
@export var crash_damage: float = 4.0
@export var camera_distance: float = 5.8

@export_group("Engine")
## Total drive force in newton at standstill.
@export var engine_force: float = 6500.0
@export var top_speed_kmh: float = 165.0
@export var reverse_speed_kmh: float = 45.0
## Share of the drive force on the rear wheels. 0 is front wheel drive.
@export_range(0.0, 1.0) var rear_drive_share: float = 0.5
@export var brake_force: float = 13000.0
@export var air_drag: float = 0.35
## Slow down when no pedal is pressed, in newton.
@export var engine_brake_force: float = 900.0

@export_group("Fuel")
## petrol or diesel.
@export var fuel_type: StringName = &"petrol"
## Liters in a full tank. 0 is a vehicle that needs no fuel.
@export var fuel_capacity: float = 45.0
@export var fuel_per_km: float = 1.0
## Liters in the tank in a new game.
@export var start_fuel: float = 14.0
## Top speed with an empty tank, so nobody gets stranded.
@export var empty_speed_kmh: float = 8.0

@export_group("Grip")
## Friction limit as a multiple of the wheel load. Around 1 is realistic, higher is arcade.
@export var front_grip: float = 1.5
@export var rear_grip: float = 1.55
## Rear grip multiplier while the handbrake is pulled. Lower slides more.
@export_range(0.0, 1.0) var handbrake_grip: float = 0.6
@export var handbrake_force: float = 3500.0
## Seconds until the rear tires grip fully again after the handbrake.
@export var drift_recovery_time: float = 0.7
## Part of the sideways speed the tires remove per physics step.
@export_range(0.0, 1.0) var lateral_response: float = 0.55

@export_group("Steering")
@export var max_steer_degrees: float = 34.0
## Steering range at speed, in m/s2 of cornering it asks for. Higher turns sharper.
@export var steer_acceleration: float = 19.0
## Wheel movement in full ranges per second.
@export var steer_speed: float = 4.5
@export var steer_return_speed: float = 7.0

@export_group("Suspension")
@export var suspension_length: float = 0.3
@export var suspension_frequency: float = 1.9
@export var suspension_damping: float = 0.45
## Extra stiffness against leaning, in newton per meter.
@export var anti_roll: float = 9000.0
## 0 applies tire forces at the ground, 1 at center of mass height, which removes body roll.
@export_range(0.0, 1.0) var roll_reduction: float = 0.65

@export_group("In the air")
## Torque per kilogram from steering and pedals while airborne.
@export var air_control: float = 1.2
