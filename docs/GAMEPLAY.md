# Gameplay contract

Shared rules for money, missions, people, homes, farm and fuel. All Dutch game text in mission and people data is plain
Dutch in the JSON files. Texts in code and scenes use keys in `game/i18n/nl.po`.

## Tone and real people
The friends of the owner are in the game at the owner's request. They are real people, two of them small children.
- Always friendly and funny, never mean. Invent no private facts: nothing about health, debts, crime, drink, drugs,
  relationships, religion, work or looks beyond what is written here. Jokes are about the farm, the village, the weather.
- Hanna (preschooler) and Hugo (baby) are always at home near their parents and only have sweet, harmless scenes: a lost
  cuddly toy, cookies, looking at cows. Never in a vehicle, in danger, hurt, scared or alone. Never mention their age.
- Friends, story people and children cannot be hit, shot or run over. They step aside.
- No house numbers and no family names in texts on screen. First name or nickname, and the street, are fine.
- No family names on screen. Personal data lives only in `game/people/data/` and `game/homes/homes.json`.
- All other characters, shops and companies are fictional. The fuel station is called "Peut", as text, without a logo.

## People ids
| Household | Ids (name, nickname) | Home |
|---|---|---|
| rodel | `jorrit` (Jorrit, Duitser), `rosan` (Rosan), `hanna` (Hanna, child), `hugo` (Hugo, baby) | Sportlaan, `door_rodel` |
| degraaf | `wouter` (Wouter, Vis) | Hamseweg, 2nd floor above the supermarket, `door_degraaf` |
| smink_koop | `rick` (Rick, Pagga), `esmee` (Esmee) | De Koop, `door_smink_koop` |
| tolsma | `jurn` (Jurn, Willem) | Zuivelhof, 2nd floor of a flat, `door_tolsma` |
| vanleeuwen | `colin` (Colin, Kale), `cherly` (Cherly) | Waterschorpioen in Nieuwland, `door_vanleeuwen` |
| smink_bik | `roy` (Roy, Ed), `michelle` (Michelle) | De Bik, `door_smink_bik` |
| kenn | `kenn` (Kenn, Mark), `alesha` (Alesha) | De Bik, `door_kenn` |
| vastenburg | `mitch` (Mitch, Mitetchh), `lusanne` (Lusanne) | De Koop, `door_vastenburg` |
The player is Boone (`who`: `boone`), a farmer. Fictional people use other ids, in their own file in `people/data/`.

## Life on the street
- **Residents** (`street/`): fictional adults without names who walk on the pavements. The player can punch them: cartoonish,
  without blood. They fall over, get up, and walk off angrily or run. Vehicles make them jump aside or tumble, they always get up.
- **Traffic** (`traffic/`): cheap cars that follow the roads and become a real `RaycastVehicle` when the player takes one.
  The driver steps out (`EventBus.driver_left`). Drivers and cars are fictional and have no real brands.
- A body that can be punched is on the layer CHARACTERS and has `take_hit(from: Vector3, strength: float) -> void`.
  `Person` does not have it.
- **Health and stamina** (`player/`): 0 to 100. Health drops by `EventBus.player_hurt` (crashes, falls, being hit by a car),
  stamina by sprinting, punching and `EventBus.effort_spent` (hard work). Without health the player wakes up at home.
- **Air rifle** (`airgun/`): an item (`air_rifle`) for rats and tin cans only. It cannot be fired at people or animals other than rats.
- **Saving**: in every home at the point "Opslaan", and after every mission.

## Choosing a hero (`core/cast.gd`)
At a new game the player chooses who to be: Boone, or a person with `"playable": true` in the people data: `jorrit`, `rick`, `wouter`, `jurn`, `kenn`, `colin`, `roy` and `mitch`.
The chosen person becomes the farmer. The hero keeps living at their own address: start, saving and waking up happen there. Boone plays the hero's role in
missions as a visitor, outside at the hero's front door. A mission with a field `own` is done by the giver without Boone.
- Mission data does not change. `boone` is the role of the player, `jorrit` is the role of the giver at the Sportlaan.
- `Cast.get_actor(role)` gives who is seen and named. `Cast.swap_names(text, hero_names)` swaps names inside texts.
- A mission with both names of the hero in one line gives Boone the nickname Boontje.
- `GameState.hero` is the choice, saved in `extra`. It only changes at a new game, before the main scene loads its managers.

## The stolen bike (`story_bike`, second story mission)
Gerard's very small bike with side wheels is stolen. People ids: `gerard`, `kevin`, both in `people/data/bike.json`.
- Gerard is a short adult. The humor is his temper, his pride in his bike and the absurd clues, never his body. He hops
  because he is furious. No words like "liliputter", "dwerg" or jokes about short legs. He is clever and gets good lines.
- Kevin is only seen: by pure chance he walks out of a back garden with keys that look like they fit a small padlock.
  Nobody calls him a thief, nothing is proven, the mission ends as an open cliffhanger.
- Clue items: `mini_lock`, `mini_bags`, `mini_trumpet`. Flag `kevin_seen` makes Kevin appear.

Optional fields of a person:
| Field | Meaning |
|---|---|
| `playable` | can be chosen as hero |
| `appears_with`, `disappears_with` | flag that makes the person appear or leave |
| `gait` | `walk` (default) or `hop` |
| `comes_to_player` | walks up to the player once within this many meters, stops at 2 m |
| `path` | `[[x, z], ...]`, walked once after appearing, the person stays at the end |
| `holds` | prop in the right hand, `res://props/<name>.tscn`, for example `keys` |

## Story outline (21 missions, chain `story`)
Boone takes over the run-down farm of his fictional uncle Teun at the Droevendalsesteeg. The fictional company Grijpstaal
Vastgoed, led by the smooth Diederik van Grijpstaal, wants to cover Hoogland-West with distribution halls. The farm must pay
its way, the village must stand together, and the Hooglandse Boerendag must become a success.
- `story_bike` is played after `story_01`.
- Missions 1-10 (`story_01`..`story_10`): arriving, learning walking, driving, tractor, fuel, milking, mowing and selling,
  meeting the friends, first trouble with Grijpstaal. `story_10` sets flag `red_diesel`: the pump of Peut may sell red
  diesel to Boone's tractor from then on ("oude voorraad voor echte boeren").
- Missions 11-20 (`story_11`..`story_20`): the friends team up, harvest of maize and grain, collecting signatures and
  evidence, sabotage that is solved peacefully, the Boerendag, the finale and a happy ending.

## Missions
Files: `game/missions/data/<file>.json` with `{"missions": [...]}`. Chains are played in `order`, one at a time. Chains: `story`,
`side` (32 missions, `side_01`..`side_32`), and one per household: `rodel`, `degraaf`, `smink_koop`, `tolsma`, `vanleeuwen`,
`smink_bik`, `kenn`, `vastenburg`, and `rats`.
```
{"id": "side_01", "chain": "side", "order": 1, "title": "Kratje kwijt", "summary": "One sentence.",
 "requires": ["story_02"], "requires_flags": [],
 "start": {"person": "jorrit"}            or {"at": "centrum", "who": "Buurvrouw Riet"},
 "reward": {"euros": 60, "items": {"hay": 2}, "flags": ["red_diesel"]},
 "intro": [{"who": "jorrit", "text": "..."}], "outro": [...],
 "seconds": 180,                           optional time limit for the whole mission
 "steps": [...]}
```
`who` is a person id, `boone`, or a display name. A position (`at`) is a name from `game/world/points.json`, a home spot
`home_<household>_<spot>` or coordinates `[x, z]`.

| Step | Fields | Done when |
|---|---|---|
| `goto` | `at`, `radius` (5), `vehicle` (`any`, `foot`, `car`, `tractor`) | the player is there, in that vehicle |
| `talk` | `person`, `lines` | the dialogue is over |
| `collect` | `item`, `at` (one position or a list), `label` | all glowing pickups are taken |
| `deliver` | `item`, `count` (1), `at`, `radius` (4) | the player is there, the items are taken |
| `work` | `at`, `seconds`, `label`, `radius` (3) | E is held at that spot for that long |
| `event` | `event`, `count` (1), `match`, `sum` | the event happened often enough. `sum` adds up that data field instead |
| `pay` | `euros` | the amount is paid |
| `race` | `points`, `seconds`, `vehicle`, `radius` (9) | all checkpoints are passed in time |
A step may have `flags`, set when it is done, and `spawn`: `{"kind": "can" | "rat", "at": place, "points": [[x, z], ...]}` for the air rifle.
A mission may have `own`: other `start`, `summary`, `intro`, `outro` or `steps` for when the hero is `start.person`. `boone` is then the hero. Every step has `text`, the goal on screen, and may have `lines` that are shown when it starts (for `talk`: the dialogue).

Events, sent with `EventBus.game_event.emit(event, data)`:
| Event | Data |
|---|---|
| `cow_milked` | `liters` |
| `grass_mown` | `m2` |
| `crop_harvested` | `crop` (`maize`, `grain`), `kg` |
| `sold` | `item`, `count`, `euros` |
| `bought` | `item`, `count`, `euros` |
| `fuel_bought` | `fuel` (`petrol`, `diesel`, `red_diesel`), `liters`, `euros`, `vehicle` |
| `vehicle_entered` | `vehicle` (`car`, `tractor`) |
| `home_entered` | `home` (household id) |
| `rat_shot` | `target` (`rat`, `can`) |
Example: `{"type": "event", "event": "grass_mown", "sum": "m2", "count": 400, "text": "Maai 400 m2 gras"}`.

Only these steps exist. A story like "repair the fence" is a `work` step, "deliver soup" is `collect` plus `deliver`.
No mission may depend on shooting, police, traffic, other moving vehicles or animals that follow the player.
A mission may never become impossible: tell the player where to buy what is needed, and give enough time.

## Economy
`GameState.earn(euros, reason)`, `pay(euros, reason) -> bool`, `add_item`, `take_item`, `count_item`, `set_flag`, `extra` for saved system data.
Start with 50 euros. Side missions pay 30 to 150, household missions 50 to 200, story missions 75 to 750.
| Item | Meaning | Price |
|---|---|---|
| `milk` | liters, sold at `farm_milk_tank` | sells 0.60 per liter, about 25 liters per cow, a cow refills in 5 minutes |
| `grass` | m2 mown, sold as hay at `coop` | sells 0.12 per m2 |
| `maize`, `grain` | kilograms, sold at `coop` | sells 0.18 and 0.24 per kg |
| `coffee`, `sausage_roll`, `bread`, `cheese`, `flowers`, `cookies`, `jerrycan` | shop goods | buys 2.50, 3.50, 2.80, 6.00, 8.00, 2.20, 15.00 |
| fuel | petrol for the car, diesel or red diesel for the tractor | 2.09, 1.79, red 1.09 per liter |
Fuel and goods are sold at `peut_pump`, goods also in the supermarket (`supermarket_door`, inside `home_degraaf`'s building).
An empty tank never strands the player: the engine then runs at walking pace.

## Code
| Part | Files | Class |
|---|---|---|
| State | `core/game_state.gd` | autoload `GameState` |
| Points | `world/world_points.gd`, `world/points.json` | `WorldPoints.resolve(spec) -> Transform3D`, `register(name, transform)` |
| Missions | `missions/` | `MissionBook`, `Missions` (runner), mission HUD and markers |
| People | `people/` | `PeopleManager`, `Person`, `PersonVisual` |
| Homes | `homes/` | `HomeManager` |
| Farm | `farm/`, `vehicles/tractor.tscn` | `Farm` |
| Economy | `economy/`, fuel in `vehicles/` | `FuelStation`, `Shop`, `SaveGame` |
Every manager is one scene that is placed under `Main` and has `@export var player: Player`, filled by `main.gd` before it enters the tree.
Everything that needs ground must wait: the world loads around the player only (900 m), check `WorldStreamer.is_ground_ready(position)`
or place things on y 0 without physics. Create actors only within about 150 m of the player and remove them again.

Interiors are built at the real x and z of the building, 300 m up, so the map and street names keep working.
Doors are `Interactable` zones that move the player.

## Finding positions
From `tools/mapgen`, with `.venv/Scripts/python -X utf8 -m mapgen.locate`: `street "Kerklaan"`, `address "Kerklaan" 12`, `near x z radius`, `check x z`.
Every coordinate in the data must be `free`. Goals for the car must be at most 12 m from a road (`radius` 5 to 10).
Do not add real addresses of other people to the data, only positions along the road.
