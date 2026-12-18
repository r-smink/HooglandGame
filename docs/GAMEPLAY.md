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
| vastenburg | `mitch` (Mitch, Miettch), `lusanne` (Lusanne) | De Koop, `door_vastenburg` |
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

## Shops, police and time (version 0.4)
- **Real names at the owner's request**, as plain text without logos or house styles: cafetaria 't Toetje (`toetje`, Kraailandhof,
  point `door_toetje`), AH (`ah`, Kraailandhof, `door_ah`), Aldi (the existing `supermarket`, below Wouter, `supermarket_door`),
  Nettorama (`nettorama`, Hamseweg, `door_nettorama`). No house numbers on screen. Staff are fictional and have no names, except Ali.
- **Ali** runs 't Toetje. He is a real person: always friendly, funny and capable, never described by origin. Id `ali`.
- **Robert** is the only police officer, always him. He is a real person: fair, calm, dry humor, a bit too fond of his job, never a fool
  or a brute. Id `robert`. He cannot be hit, shot or run over. Arresting is gentle: a talk, a fine and a lift to the front of the home.
- **A shop is one file** `homes/shops/<id>.json` in the format of `homes.json`, plus `"plan": "res://homes/shops/<id>_plan.gd"`
  (a script that extends `HomeFurniture` with `build(household: StringName)`), `"shop": true`, the spots `entrance`, `counter`
  (customer, 1 m in front of the till, facing it) and `cashier`, and
  `"goods": [{"item": "fries", "name": "Patat met", "price": 3.5, "health": 25, "stamina": 30}]`.
  Food and drink give health and stamina when eaten with G. The economy places the counter, the cashier and the menu.
- **Robbery**: aiming the air rifle at the cashier for a few seconds. Nobody is shot. The cashier raises the hands and hands over the
  till, then `EventBus.crime_committed.emit(&"robbery", position)`. A shop can be robbed once per game day.
- **Police**: `EventBus.crime_committed(kind, position)` raises the wanted level, `EventBus.wanted_changed(level)` tells everybody.
  Crimes only count when Robert or a resident is near enough to see them.
- **Time**: one game day takes 48 minutes. `EventBus.time_changed(hour)`; the clock is saved in `GameState.extra["clock"]` (hour as float).
  A new game starts at 9.0. Systems that need the hour without waiting read that value.
- **Air rifle**: the player only owns it after the rats mission (`rats_01`, story mission 4). Pellets are the item `pellets`,
  sold only at Roy's home. Without pellets it does not fire, but it can still be aimed.
- **Scooter**: reward of `story_toetje` (story mission 3), flag `scooter`. From then on it stands at the hero's home.
- **Safe**: every home has one. Items and money can be put in and taken out, saved in `GameState.extra["safe"]`.
- **Story order**: 23 missions: 1 `story_01`, 2 `story_bike`, 3 `story_toetje`, 4 `rats_01`, then `story_02` to `story_20`.
  The chain `rats` only holds `rats_02`. A step may have `"give": {"pellets": 50}` (items lent for the step) and `vehicle`
  accepts `scooter` or any vehicle type id.
- **Pellets**: a tin of 50 costs 12 euros at the crate in Roy's hall (`ammo_crate` in `homes.json`), 6 when Roy is the hero.
- **Safe**: field `safe` in `homes.json`; the key of the farm is `farm`.
- **Shops**: optional fields `till`, `apron`, `staff` (a person id instead of a fictional cashier) and `group` on a good.
  Event `shop_robbed` (`shop`, `euros`). The old food (bread, cheese, coffee, sausage roll) keeps its fixed effect from
  the `food` list in `prices.json`. Ali is in `people/data/toetje.json`.
- **Scooter**: `vehicle_entered` has `vehicle: scooter`; saved in `GameState.extra["scooter"]`.
- **Police**: scene `police/police.tscn`. Crimes: `reckless` (also running a red light), `car_theft`, `assault`, `hit_and_run`,
  `robbery`, `officer`. `Police.is_excused` lets a caller switch crimes off, as the test robot does.
- **Traffic lights**: `Traffic.is_red_for(position, direction)` and the signal `Traffic.ran_red_light(position)`.
- **Clock**: `DayNight.get_hour()`, `get_day()` (`GameState.extra["day"]`), `is_night()`, `get_lamp_power()`, `set_hour()`.
  Start option `--hour=22`.
- New HUD parts are a `CanvasLayer` inside the scene of the system itself, not in `ui/hud.tscn`.

## Going out, sport and fishing (version 0.5)
- **Places**, real names at the owner's request, plain text without logos, no house numbers on screen:
  gyms `gym_altis` (Schothorsterlaan, `door_gym_altis`) and `gym_hamseweg` (above the building market, `door_gym_hamseweg`);
  bars `noot` (Cafe de Noot, `door_noot`), `faam` (De Faam, `door_faam`), `kolk` (De Kolk, `door_kolk`);
  cafetaria `hamse` (De Hamse, `door_hamse`); restaurant `happy_garden` (Happy Garden, up a stair, `door_happy_garden`);
  car garages at `garage_lunsen` and `garage_smink` (outside, no interior). The door points may be moved by the agent
  that builds the place: it reports the new coordinates.
- **Interiors** are files in `homes/shops/` as in version 0.4. Everybody who works there is fictional and has no name,
  except Ali. Nobody is described by origin, and nobody talks with an accent.
- **Skills**: `Skills` in `core/skills.gd`: `fitness`, `shooting`, `fishing`, level 1 to 10, `Skills.add_xp(skill, amount)`,
  `Skills.get_level(skill)`, `EventBus.skill_changed(skill, level)`. Steps per level are in `core/data/skills.json`.
- **Fitness**: training in a gym gives fitness experience. Each level makes stamina drain slower.
- **Alcohol**: a good with `"alcohol": 1.0` (one glass) is drunk at the counter at once and is never carried.
  The level is kept by the `Drunk` system (`game/drunk/`), falls with time, and is told with `EventBus.drunk_changed(amount)`
  (0.0 to 1.0). Drunk gives a blurred, swaying screen and wobbly walking. Driving drunk is a crime `reckless` when seen.
- **Fishing**: items `fishing_rod`, `spade`, baits `worms`, `corn`, `bread`, `roach` (voorn as live bait); fish `carp`, `bream`,
  `pike`, `roach`. Worms catch bream; corn and bread catch carp or roach; roach catches pike, from fishing level 5.
  Corn and bread come from the supermarkets, worms are dug with the spade on grass.
- **Shooting**: hits with the air rifle give shooting experience. From level 5 Roy sells a scope (item `scope`).
- **Respray**: a garage gives the vehicle you drive another colour for money. Unseen, it also ends the wanted level.
  After half of all missions the player can do it for free at Roy's garage.
- **Bike**: vehicle type `bike`, scene `bike/bike_owner.tscn`, saved in `GameState.extra["bike"]`. The player owns one at
  home from the start. No fuel: pedalling costs stamina, the sprint key is fast. Parts break in steps (`mudguard`, `wheel`,
  `tyre`, `chain`). Willem (the nickname of `jurn`) repairs it at the bike corner beside `door_tolsma` for a price per part,
  and fetches it for a fee. When the hero is Jurn he repairs it himself for free.
- **Goods fields**: `alcohol` (glasses), `sober` (glasses taken away). Events `drank {item, alcohol, shop}`, `ate {item}`,
  `slept {}`, `fish_caught {fish, kilos, water, bait}`, `worms_dug {count, wet, ground}`, `gym_trained {gym, machine, quality, xp}`,
  `resprayed {vehicle, place, euros}`, `bike_repaired {euros}`. `vehicle_entered` also gives `bike`.
- **Mission format additions**: `repeat` (again once per game day), `first_reward`, `again` (other texts and steps from the
  second time), reward `euros_per` with step field `tally`, step fields `gift`, `take` and event `at`. Chain `fishing`:
  `fishing_01` (giver `happy_garden_owner`, repeatable) and `fishing_02` (gives the `spade`). 94 missions in total at that time, 99 since version 0.6.
- **Skills data**: `core/data/skills.json` has `hint`, `perk`, `perks` and `unlocks` per skill. Actions `skills` (L), `scope` (Z or
  mouse wheel while aiming), `bike_bell` (B). The crate at Roy's opens a menu (pellets, scope: 75 euros, 40 for Roy, flag
  `scope_bought`). After `rats_01` the cans stay at Roy's as a practice range.
- **Paint**: colours are saved in `GameState.extra["paint"]`. A vehicle takes paint through `set_paint_color` and
  `get_paint_color`, or a material named `paint`. Roy's corner is point `garage_roy`.
- **Water**: `game/fishing/data/water.json` is written by `game/fishing/tools/export_water.py`. Run it again when the map changes.
- **Start options**: `--give=fishing_rod,corn:5`, `--skill=fishing:5`, `--train=<treadmill|bike|bench|bag>`.

## Training with Willem, the phone and the night (version 0.6)
The owner's overviews in Dutch are `docs/STORYLINE.md` (every mission and side quest) and `docs/PHONE_MISSIONS.md` (calls and messages).
- **Date**: the game starts on 1 January 2027 (`start_year`, `start_month`, `start_day` in the day and night settings).
  `DayNight.get_date()`, `get_date_text()`, `get_weekday()`, and the `_at(day)` variants. The clock shows "1 januari 2027 - 14:20".
- **Parts**: `core/game_parts.gd` (`GameParts`, node `Parts`) creates every script in `PARTS` that exists and calls `setup(parts)`.
  It hands out player, camera, hud, homes, people, missions, economy, police, traffic, streamer, vehicles and `phone`.
  `buddy/buddy.gd` does the same for the three parts of Willem. A new system goes in one of these lists, not in `main.gd`.
- **Training with Willem** (`buddy/willem_buddy.gd`, numbers in `buddy/data/willem_buddy.tres`): talk to `jurn` between 06:00 and
  10:00 and he asks to train. He then waits at spot `buddy` of both gyms (`PeopleManager.set_place`, `clear_place`), and gym xp
  counts 1.3 times that day. After 5 trainings he says "Maat" (flag `willem_mate`) and sends the hero to the bike shop, home
  `blom` at `door_blom` (Zevenhuizerstraat 101). Arriving with the own bike within 30 m makes it electric (flag `bike_electric`).
  Events `willem_invited`, `willem_trained`, `willem_mate`, `bike_made_electric`. Not available when the hero is Jurn.
- **Electric bike**: `Bicycle.is_electric`, group Electric in `bicycle.tres`: 25 km/h pedalling, 36 sprinting, half the effort.
  `BikeOwner.make_electric()`. Start option `--ebike`.
- **Talk hooks**: `Missions.talk_handlers` is a list of `func(person) -> bool`, asked before a normal talk. `Missions.say_lines(lines, then)`.
- **Phone** (`phone/phone.gd`, action `phone`: P, or share button or touchpad): the game goes on, the hero stands still because the
  phone takes the key bindings of every game action. Escape or P closes, B or Backspace goes back. It refuses while paused, in a
  dialogue, down or arrested, and for every callable in `Phone.blockers`. `Phone.notify(title, text, app)` shows a banner top right.
  Numbers in `phone/data/phone.tres`. An app is a `PhoneApp` script listed in `Phone.APPS`.
- **Phone state** (`PhoneState`, saved in `GameState.extra["phone"]`): `receive(contact, text, tag)`, `send`, `get_thread`,
  `get_unread`, `has_message(tag)`, `call_person`, `has_app`, `install_app`, `set_waypoint`, `clear_waypoint`.
  Events `phone_message`, `phone_sent`, `phone_called`, `phone_app_installed`, `phone_waypoint`.
- **Apps**: `messages` (threads, quick answers from `phone/data/small_talk.json`), `contacts` (calling; `PhoneCalls.handlers`
  are asked first, else small talk), `map`, `missions` (read only: running mission, offers per group, progress, waypoint buttons;
  other quests can add themselves through `MissionsApp.quest_sources`), and after the chess game `rick_doors` and `rick_police`.
- **Map and navigation** (`navigation/`): a waypoint is set in the map app and lives in PhoneState. `Navigation` searches a route
  over the lane graph, draws it on the minimap and the phone map, shows the distance, reroutes off the line and clears the
  waypoint within 9 m. Walkers and cyclists ignore one-way streets. Numbers in `navigation/data/navigation.tres`.
  A shop appears on the map by itself; kinds and extra places are in `navigation/data/places.json`. `BlipStore` is the one
  store of blips, id `waypoint` is taken.
- **Calls in missions**: step `call` (table below). `if_hero` on any step gives other fields when that hero plays; it is required
  on a call to a playable person. A mission can start with a message: `"start": {..., "message": {"from", "text",
  "from_if_hero", "text_if_hero"}}`. `Missions.get_wanted_call()`, `answer_call(person)`. Flag `call_explained`.
- **Chess with Rick** (`chess/`, numbers and lines in `chess/data/rick_chess.json`): after half of all missions Rick sends a
  message and a blip `rick_chess` sits on his door. Talking to him opens the board (the tree is paused). Winning installs app
  `rick`, sets flag `rick_chess_won` and pays 25 euros. Losing lets the hero try again at once, against a weaker Rick, over 4
  levels. Events `chess_won {opponent, first}`, `chess_played {opponent, result}`. When the hero is Rick, Esmee plays.
- **Opening hours** (`nightshop/`, numbers in `nightshop/data/night_shops.tres`): field `"hours": [open, close]` in a shop file,
  close below open means after midnight, `[0, 24]` never closes; without the field the kind decides. Homes never close. While a
  mission runs every place is open, and a place with a one-time mission to start stays open. `HomeManager.set_door_closed`,
  `door_tried`, `set_door_sign`, `set_light`. `enter()` always works, so `--home=` works at night.
- **Night shops**: with app `rick` a closed door opens with the phone. The alarm counts 30 s (26 in big shops) and is stopped
  in app `rick_doors` with a timing game. Loot at the counter: 60% of the till, then 2 to 4 goods, once per shop per night.
  The alarm going off is crime `burglary`. A quiet break-in is that crime only when Robert or a resident sees it.
  Saved in `GameState.extra["night_shops"]`, a night runs from noon to noon.
  Events `night_shop_opened`, `alarm_started`, `alarm_stopped`, `alarm_triggered`, `shop_burgled {shop, euros, items}`.
- **Police additions**: crime `burglary` (heat 2.0, always seen). `Police.lower_wanted(level, reason)`, never below 1.
  Events `police_crime`, `police_responding`, `police_spotted`, `police_lost_sight`, `police_searching`, `police_standing`,
  `police_arrest`, `police_lowered`, `police_cleared`, all with `x` and `z` where a place applies.
- **Scanner and hack** (`police/police_scanner.gd`, app `rick_police`): radio lines from `police/scanner_lines.json` on the HUD
  and in a log, Robert on the minimap while nobody is wanted. From 2 stars the hack opens: a dot runs around rings, a press in
  the opening opens a lock. Winning lowers the level to 1. Cooldown 120 s after a win, 40 s after a failure. Numbers in
  PoliceData groups Scanner and Hack. Event `police_hack {won}`.
- **Salmon evenings** (`kenn/`, numbers and lines in `kenn/salmon_evenings.json`): after `story_06` Kenn sends invitations to
  smoke salmon in his back garden (point `kenn_garden`). After 5 good evenings flag `kenn_buys_fish` makes him a fish buyer
  in `missions/fish_prices.json`. Events `salmon_smoked`, `kenn_buys_fish`. When the hero is Kenn, Alesha hosts and no buyer is added.
- **Fuel stations** (`economy/data/fuel_stations.json`, `economy/fuel_stations.gd`): `peut` (in the main scene, red diesel),
  `esso` (manned, shop `esso`, open 6 to 23, Bunschoterstraat 40) and `tankpunt` (unmanned, pay terminal, Bunschoterstraat 9).
  Each has its own prices and look. Points `esso_pump`, `tankpunt_pump`, `door_esso`.
- **Smoking** (`smoking/`, numbers in `smoking/data/smoking.json`): good `cigarettes` (pack of 20, 11 euros) at Peut and Esso.
  Action `smoke` (K). Refused indoors, while driving, running, in a dialogue or near a child. Costs a little health, a
  cough and short breath after too many. Event `smoked {}`, state in `GameState.extra["smoking"]`.
- **Action menu** (`ui/action_wheel.gd`, entries and sizes in `ui/data/action_wheel.json`): action `action_menu` (F, d-pad down) opens a
  round menu. Hold, point and let go chooses at once; a tap leaves it open for a click or accept. An entry has `id`, `action`,
  `label` and `when` (`any`, `foot`, `vehicle`, `motor`, `bike`); choosing sends that input action, so the owning system decides
  what happens. A new action for the hero gets an entry here instead of a line in the help list. `ActionWheel.blockers`
  keeps it away. E stays "use what is in front of you". Start option `--wheel`.
- **Start options**: `--ebike`, `--phone`, `--phone=<app>`, `--phone=notice`, `--waypoint=x,z` (add `,map` to open the map),
  `--scanner-demo=<2|3>`.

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
`smink_bik`, `kenn`, `vastenburg`, `rats`, `fishing` and `phone` (5 missions, `phone_01`..`phone_05`, in `phone.json`).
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
| `call` | `person`, `lines`, `meet` | the hero calls that person through Contacten on the phone. `lines` is the call, `meet` a point where the friend then waits |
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
