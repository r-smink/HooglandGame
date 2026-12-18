class_name BicycleData
extends VehicleData
## Extra values of a bicycle: pedalling, wear and repair. The values of VehicleData for the engine are not used.

@export_group("Pedalling")
@export var calm_speed_kmh: float = 18.5
## With the sprint key, standing on the pedals.
@export var sprint_speed_kmh: float = 30.5
## With empty stamina.
@export var tired_speed_kmh: float = 9.0
## Backwards, with the feet on the ground.
@export var back_speed_kmh: float = 4.0
## Push on the pedals in newton at standstill.
@export var calm_force: float = 240.0
@export var sprint_force: float = 430.0
## Stamina per second while speeding up. Stamina goes from 0 to 100.
@export var calm_effort: float = 2.0
@export var sprint_effort: float = 7.0
## Share of the effort that is left when the bike rides at its pace.
@export_range(0.0, 1.0) var cruise_effort_share: float = 0.3
## After running empty the rider stays tired until the stamina is back at this ratio.
@export_range(0.0, 1.0) var tired_until_ratio: float = 0.6
## Resistance of the tyres in newton, and the brake that brings a bike back to its pace.
@export var rolling_force: float = 15.0
@export var pace_brake_force: float = 180.0
## Turns of the wheel for one turn of the pedals.
@export var gear_ratio: float = 2.4

@export_group("Electric")
## The name of a bike that was rebuilt with a motor. The motor only helps while the rider pedals.
@export var electric_display_name: String = "Elektrische fiets"
## The paces with the motor, instead of the three above.
@export var electric_calm_speed_kmh: float = 25.0
@export var electric_sprint_speed_kmh: float = 36.0
@export var electric_tired_speed_kmh: float = 16.0
## Push of legs and motor together in newton at standstill.
@export var electric_calm_force: float = 360.0
@export var electric_sprint_force: float = 580.0
## Share of the effort that is left for the legs.
@export_range(0.0, 1.0) var electric_effort_share: float = 0.5

@export_group("Damage")
## A sudden change of speed above this, in m/s, damages the bike. Condition lost per m/s above it.
@export var impact_speed: float = 3.0
@export var impact_damage: float = 6.0
## Being hit by another vehicle counts this many times.
@export var vehicle_hit_factor: float = 1.6
## A wheel that jumps this many meters in one step at this speed in m/s hits a kerb or a stair.
@export var kerb_height: float = 0.06
@export var kerb_speed: float = 5.5
## Or the bike is thrown up or caught by this many m/s within a few steps.
@export var kerb_jolt: float = 0.45
## Condition lost on a kerb that is just high enough, at that speed. A higher kerb and more speed cost more.
@export var kerb_damage: float = 2.0
## The parts break when the condition drops to these values.
@export var mudguard_below: float = 80.0
@export var wheel_below: float = 55.0
@export var tyre_below: float = 30.0
@export var chain_below: float = 8.0
## Meters over rough ground that are always safe, and the chance of a flat tyre for every meter after that.
@export var rough_safe_meters: float = 250.0
@export var flat_chance_per_meter: float = 0.002
@export var flat_damage: float = 8.0

@export_group("Broken parts")
## Share of the speed that is left.
@export_range(0.0, 1.0) var bent_wheel_speed: float = 0.75
@export_range(0.0, 1.0) var flat_tyre_speed: float = 0.5
## Steering angle in degrees that a bent wheel pulls to one side, and that it swings to and fro.
@export var bent_wheel_pull: float = 0.6
@export var bent_wheel_wobble: float = 1.2
## Extra resistance in newton and extra effort with a flat tyre.
@export var flat_tyre_force: float = 45.0
@export var flat_tyre_effort: float = 1.8

@export_group("Repair")
## Euros per kind of damage at the bike repair.
@export var repair_checkup: float = 3.0
@export var repair_mudguard: float = 4.0
@export var repair_wheel: float = 12.0
@export var repair_tyre: float = 7.0
@export var repair_chain: float = 9.0
## Extra when the bike has to be fetched.
@export var fetch_fee: float = 5.0
