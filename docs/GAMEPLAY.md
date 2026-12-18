# Gameplay contract

Shared rules for money, missions, people, homes, farm and fuel. All Dutch game text in mission and people data is plain
Dutch in the JSON files. Texts in code and scenes use keys in `game/i18n/nl.po`.

## Tone and real people
The friends of the owner are in the game at the owner's request. They are real people, two of them small children.
- Always friendly and funny, never mean. Invent no private facts: nothing about health, debts, crime, drink, drugs,
  relationships, religion, work or looks beyond what is written here. Jokes are about the farm, the village, the weather.
- Exception at the owner's request, for exactly these scenes: Jorrit's LSD evening (`jorrit_night_01`, see "Jorrit") and
  the drinking evenings with Jorben (see "Jorben"). Warm and funny, never sad, sick, hurt or humiliating, no instructions
  about real drug use, and the children are never there.
- Hanna (preschooler) and Hugo (baby) are always at home near their parents and only have sweet, harmless scenes: a lost
  cuddly toy, cookies, looking at cows. Never in a vehicle, in danger, hurt, scared or alone. Never mention their age.
- Friends, story people and children cannot be hit, shot or run over. They step aside.
- Exception at the owner's request: the pistol ("Glock") that the fictional Harry trades for the kept LSD-zegel (see
  "Harry en de Glock"). It may hit residents (fictional people without names) only, cartoonish like a punch: they fall
  over, get up and run off. No blood, no dying, nobody stays down. Everybody else still blocks the shot.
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
The player is one of the eight playable friends; in mission data the player is the role `boone` (`who`: `boone`).
The farmer is Boer Henk (`henk`, fictional, `people/data/boone.json`), never playable. Fictional people use other ids, in their own file in `people/data/`.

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
  The pistol (`pistol`, "Glock") is the one exception: it also hits residents, see "Harry en de Glock".
- **Saving**: in every home at the point "Opslaan", and after every mission.

## Shops, police and time (version 0.4)
- **Real names at the owner's request**, as plain text without logos or house styles: cafetaria 't Toetje (`toetje`, Kraailandhof,
  point `door_toetje`), AH (`ah`, Kraailandhof, `door_ah`), Aldi (the existing `supermarket`, below Wouter, `supermarket_door`),
  Nettorama (`nettorama`, Hamseweg, `door_nettorama`). No house numbers on screen. Staff are fictional and have no names, except Ali and Michel, the barman of De Faam.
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
- **Scooter**: `story_toetje` (story mission 3) gives Ali's broken scooter (flag `scooter_wreck`). The chain `scooter`
  repairs it and its last mission sets flag `scooter`: from then on a working scooter stands at the hero's home. See "Scooter van Ali".
- **Safe**: every home has one. Items and money can be put in and taken out, saved in `GameState.extra["safe"]`.
- **Story order**: 30 missions, each requires the one before: `story_01`, `story_bike`, `story_toetje`, `rats_01`,
  `story_02` to `story_08`, `story_letter`, `story_09`, `story_yusuf`, `story_10`, `story_11`, `story_12`, `story_permit`,
  `story_13`, `story_14`, `story_wind`, `story_15`, `story_16`, `story_17`, `story_council`, `story_18`, `story_19`,
  `story_20`, `story_fest1`, `story_fest2`. The epilogue `henk_kiplekker` (chain `henk`) comes after `story_fest2`.
  The table with givers is in `docs/STORY_V2_BUILD.md`.
  The chain `rats` only holds `rats_02`. A step may have `"give": {"pellets": 50}` (items lent for the step) and `vehicle`
  accepts `scooter` or any vehicle type id.
- **Pellets**: a tin of 50 costs 12 euros at the crate in Roy's hall (`ammo_crate` in `homes.json`), 6 when Roy is the hero.
- **Safe**: field `safe` in `homes.json`; the key of the farm is `farm`.
- **Shops**: optional fields `till`, `apron`, `staff` (a person id instead of a fictional cashier) and `group` on a good.
  Event `shop_robbed` (`shop`, `euros`). The old food (bread, cheese, coffee, sausage roll) keeps its fixed effect from
  the `food` list in `prices.json`. Ali is in `people/data/toetje.json`.
- **Scooter**: `vehicle_entered` has `vehicle: scooter`; the working scooter is saved in `GameState.extra["scooter"]`. The broken one is not a vehicle.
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
  except Ali and Michel (De Faam). Nobody is described by origin, and nobody talks with an accent.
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
At a new game the player chooses one of the eight friends with `"playable": true` in the people data: `jorrit`, `rick`,
`wouter`, `jurn`, `kenn`, `colin`, `roy` and `mitch`. Boone is not a choice any more. The hero lives at their own address:
start, saving and waking up happen there. The farm at the Droevendalsesteeg belongs to Boer Henk (`henk`), the nephew of
ome Teun; it keeps its safe (`farm`) and its save point, both now inside the farmhouse, which the hero may use.
- When nobody chose (tests, automated runs, no `--hero`), the hero is `Cast.DEFAULT_HERO` = `jorrit`. A saved game whose
  hero is `boone` (or that has no hero) goes on as `jorrit` with its progress: `GameState` migrates it on load.
- Mission data does not change. `boone` is the role of the player, `jorrit` is the role of the giver at the Sportlaan.
  The word "Boone" in a text from the data is the hero; write the farmer literally as "Henk".
- Henk stands on the farm, a few meters from `farm_yard`, and can be talked to and be `start.person` of missions.
- Henk plays the own role of the hero as a visitor, outside next to the front door of the hero, but only while a mission
  needs that role (one that can start with it, or the running mission has it in it). Henk is one man: he is never in the
  world at the farm and at the door at the same time. At the door he says his `visit_chatter` lines.
- A mission with a field `own` is done by the giver without Henk.
- `Cast.get_actor(role)` gives who is seen and named. `Cast.swap_names(text, hero_names)` swaps names inside texts:
  "Boone" becomes the hero, the names of the hero become "Henk", and "Henk" stays Henk.
- A mission with both names of the hero in one line gives Henk the nickname Henkie.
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

## Story outline (30 missions, chain `story`)
Boer Henk (`henk`), the fictional nephew of ome Teun, takes over the run-down farm at the Droevendalsesteeg. He can do
everything except ask for help, so Teun asks the hero, one of the eight friends, to help him. Diederik (`st_diederik`), a
fictional member of the Amersfoort city council, wants his plan "Groen en Rust in West" on Hoogland-West: wind turbines
and an Islamic cemetery, decided over everybody's heads, and he tries to stop the Dorpsfeest Hoogland because the old
Dorpsbriefje keeps West farmland only as long as the village holds its festival every year. Nobody in the game is against
a cemetery or against Muslims: Yusuf (`yusuf`, fictional chairman of a mosque association in Nieuwland) was never asked
either and becomes an ally. The ending finds a dignified place for the cemetery together with him, beside an existing
cemetery, and puts the turbines by the industrial area. The festival is a weekend in a big tent on the field by Park
Schothorst-Noord (points `fest_*`).
- Chapter 1 (1-4, `story_01` to `rats_01`): Teun's bench and letter, Gerard's bike, Ali's deliveries (reward: the broken
  scooter, flag `scooter_wreck`), Roy's rats.
- Chapter 2 (5-9, `story_02` to `story_06`): bringing Henk the keys, the yard, fuel, milking and mowing, the orange posts
  of "Plan West, kavel 7". Farm money goes to the hero ("Jij doet het werk, jij krijgt de centen").
- Chapter 3 (10-15): Diederik's model at the cooperative, the rumour flyers, the search for the Dorpsbriefje (only a
  photocopy, `story_letter`), lights and pallets, coffee with Yusuf and Bep (`story_yusuf`), red diesel (`story_10` sets
  flag `red_diesel`).
- Chapter 4 (16-23): the war council, the harvest, the festival permit (`story_permit`, the desk at point
  `story_city_hall`), painting signs, signatures, the wind measurement with Mitch (`story_wind`), the forgotten river, and
  Floris (`floris`), the city hall intern who turned the signs.
- Chapter 5 (24-28): Annie against the electric tractor, speaking at the council (`story_council`), the storm
  (`story_18` sets flag `fest_storm` on its first step), building the festival terrain (`story_19`, flag `fest_built`)
  and the cookie tin under Teun's bench (`story_20`): the original names Diederik's grandfather Klaas, Plan West is dropped.
- Chapter 6 (29-30): `story_fest1`, the hero is a guard with Willem and Robert and drinks nothing; `story_fest2`, the hero
  is a guest, toasts and dances, Henk gives a speech (flag `west_saved`). See "Dorpsfeest".
- When the hero is the friend a step needs, `if_hero` swaps in somebody else: Kenn on the table becomes Mitch (and
  Lusanne takes him home), the second guard Willem becomes Colin, and nobody toasts with himself.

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

## Scooter van Ali
Chain `scooter`, 6 missions in `missions/data/scooter.json`. Code in `scooter/` (`ScooterOwner`, `ScooterWreck`,
`ScooterParts`), texts and parts in `scooter/data/scooter_parts.json`, games in `minigames/games/scooter_*.gd`.
- **Flags**: `scooter_wreck` (reward of `story_toetje`): the broken 180cc scooter stands in the hero's garden.
  `scooter_part_<n>` (n 1 to 5): part fitted. `scooter` (reward of `scooter_06`): the working, tuned scooter
  (`vehicles/data/scooter_tuned.tres`, faster than `scooter.tres`). An old save with only `scooter` keeps the old
  working scooter and never sees the wreck or the chain (`scooter_01` requires flag `scooter_wreck`).
- **The wreck** (`ScooterWreck`) is not a vehicle. E ("Bekijk de scooter") shows the checklist of the five parts, fitted or
  missing, and when all are fitted the hint "Loopt, maar slecht. Iemand die er verstand van heeft moet hem afstellen."
  Every part shows: plug cap, belt cover, carburettor, a new black exhaust instead of the rusty one, the front wheel
  instead of a crate. E on the wreck is off while a mission step plays a game at it.
- **Points**: runtime `hero_scooter` (the spot of the scooter) and `scooter_helper` (beside it), registered by
  `ScooterOwner` with `WorldPoints.register`. points.json holds both at the default hero's garden as a fallback, so the
  mission data can be checked without a running game. `scooter_kraailandhof` (the seller) and `scooter_scrapyard`
  (Radiumweg, Isselt) are fixed.
- **Missions 1 to 5** start with a message from Colin (`start.message`). Steps: `collect` the part, `deliver` it at
  `hero_scooter`, then an event step `minigame_won` with `minigame` at `hero_scooter`. Reward 60 to 90 euros and the part flag.

| Order | Id | Requires | Part (item) | Where | Game |
|---|---|---|---|---|---|
| 1 | `scooter_01` | `story_02`, flag `scooter_wreck` | `scooter_plug` | Colin at home (`door_vanleeuwen`) | `scooter_plug` |
| 2 | `scooter_02` | `story_06` | `scooter_belt` | seller's door on the Kraailandhof | `scooter_belt` |
| 3 | `scooter_03` | `story_10` | `scooter_carb` | scrapyard in Isselt | `scooter_carb` |
| 4 | `scooter_04` | `story_13` | `scooter_exhaust` | Roy's shed on De Bik (talk to Roy first) | `scooter_exhaust` |
| 5 | `scooter_05` | `story_14` | `scooter_tyre` | Colin at home | `scooter_tyre` |
| 6 | `scooter_06` | `story_16` | none | the helper comes to `scooter_helper` | `scooter_tune` |

- **Mission 6** has no message. It starts at `hero_scooter` (marker at the scooter, listed in the Missions app), and
  `ScooterParts` is a `PhoneCalls` handler: calling the helper in Contacten while it can be played starts it and answers the
  call at once. Steps: `call` (meet `scooter_helper`), `talk` with the helper, the tuning game. Reward 100 euros and flag `scooter`.
- **Colin as hero**: Roy is the helper (`helper_if_hero` in the parts file): messages, the call, the talk and the comments of
  the tuning game. Missions 1 and 5 have an `own` version with Roy (part from Roy's shed); in mission 4 Roy sends the hero to
  his own garage (`door_vanleeuwen`). **Roy as hero**: Michelle tells him the exhaust is in his own shed.
- **Games** (params in the mission step, all take `seed`; logic has public methods for tests):
  `scooter_plug` (timing bar on a dial; the red part after the green is too tight and loses at once; `tight`),
  `scooter_belt` (arrow keys in order; `keys`, `seconds`, `misses`), `scooter_carb` (hose colour to the right port; `hoses`,
  `seconds`, `penalty`), `scooter_exhaust` (bolts crosswise, the opposite one next; `rounds`, `misses`), `scooter_tyre`
  (E pumps, space is done, between `low` and `high`, `burst` pops; `start`, `stroke`, `leak`), `scooter_tune` (left and
  right turn the screw, keep the needle in a drifting green band for `hold` seconds within `seconds`; `helper`, `band`,
  `drift`, `turn_speed`, `wobble`).

## Dorpsfeest
The festival terrain and the two festival nights (`festival/`, numbers, places and lines in `festival/data/festival.json`).
- **Terrain** (`festival/festival_grounds.gd`, part `festival/festival.gd`): on the open grass of the park Vliegerveld by
  Park Schothorst-Noord, around `fest_field` (646, 491). Fenced area x 608 to 684, z 456 to 548. Built from boxes, cones
  and MultiMeshes (one draw call per colour for plain boxes), only while the player is within 150 m, removed at 180 m.
  Three looks by flag: nothing before `fest_storm`; with `fest_storm` the blown-down tent, broken poles, fallen fences
  and planks; with `fest_built` the whole festival. Colliders are boxes on the layer PROPS.
- **Layout** (x east, z south of `fest_field`): entrance gate with red and white chequered towers and a red banner in the
  north fence (`fest_gate`), exit gate in the west fence (`fest_exit`, the cargo bike of Alesha waits outside), the purple
  tent with four peaks and flags (x -18 to 18, z 5 to 23, door in the north, `fest_tent` just inside), the stage at the
  back of the tent (`fest_stage` in front of it), the striped tent in the west, the white bar tent in the north east
  (`fest_bar` at the counter; the beer tap is 6 m further north so its E never meets a mission game), 24 picnic tables
  in four rows between gate and tent (`fest_tables` beside the table where Kenn dances), party tents, three food trucks
  and two containers along the south fence (`fest_back_fence` behind the tent). Sign texts are fictional and in the data.
- **Bar**: E at the tap buys a beer (3 euros) and sends `drank`. No more when `Drunk.is_cut_off()`.
- **Night 1** (`story_fest1`): at the start the clock goes to 20:00 unless it is between 19:00 and 02:00. People from
  `people.story_fest1` take their places (`PeopleManager.set_place`); `"dance"` puts somebody on the table, `"follow"`
  makes him walk along with the hero. The hero wears a yellow vest (`FestivalVest`, boxes on the chest bone, sized from
  the torso mesh). Any `drank` with alcohol fails the mission with `FEST_DRANK_ON_DUTY`. Each `calm_down` step shows its
  people (`incidents` in the data). The step with `"escort": <person>` makes that person follow the hero over the path
  the hero walked, wobbling, and now and then turning back to the tables; within `keep_close` meters he stays on course,
  further than `wait_distance` he waits. At the point `at` of the step the festival sends
  `EventBus.game_event("kenn_escorted", {"person": id})` and the taxi person takes him to the cargo bike.
- **Night 2** (`story_fest2`): the same, with all friends but the hero at the friends' table, and dancing allowed.
  Passing out fails a mission in `Missions`; for this mission the festival then finishes it anyway (reward, flags,
  `mission_finished`). After `mission_finished` of `story_fest2` the clock skips to sunrise and short credits roll
  (`FestivalCredits`), with a line of Henk after passing out.
- **Stand-ins** (`stand_ins`): Kenn as hero: Mitch dances and Lusanne takes him home. Jurn as hero: Colin is the guard.
- **Games**: `wristbands` (visitors one by one, A or left lets through, D or right stops; inside may a purple band, 18+,
  no own drink; `visitors`, `mistakes`, Robert warns before the last allowed mistake), `calm_down` (`case`: `beer`,
  `pole`, `fence`, `signs`; three parts with three choices, a wrong one raises the tension, `tension` wrong ones lose;
  texts in `festival/data/calm_down.json`), `dance` (four lanes, A S W D or arrows; `notes`, `bpm`, `window`, `misses`,
  `win_share`). All take `seed` and have public methods (`decide`, `choose`, `press`, `advance`) for tests.
- **Events**: `kenn_escorted {person}`. The festival bar sends `drank {item, alcohol, shop: "dorpsfeest"}`.

## Jorrit
Jorrit's "blauw hartje" and his evening in the back garden (`jorrit/`, numbers in `jorrit/jorrit_evening.json`).
- **Blauw hartje**: outside missions, a call or a message to Jorrit gets "Sorry, staat een blauw hartje in mijn agenda."
  or a variant, `chance` 0.8 (4 of 5 times), also instead of his voicemail. Data in `phone/data/small_talk.json`
  (`blue_heart.jorrit`: `chance`, `calls`, `voicemail`, `messages`). `PhoneCalls.has_blue_heart(person, is_mission_running)`
  rolls `PhoneCalls.blue_heart_random` (a test gives it a seed). Handlers (call steps of a mission) are asked first, and
  while any mission runs he never says no. Nobody calls himself, so the hero Jorrit never meets it.
- **Mission** `jorrit_night_01` "Blauw hartje", chain `jorrit_night`, `missions/data/jorrit_night.json`. Requires
  `story_06`, offered only from 20:00 to 02:00: `JorritEvening` (part `res://jorrit/jorrit_evening.gd`) takes it off its
  chain outside those hours and when the hero is Jorrit. `--mission=jorrit_night_01` starts it at any hour. Start: a
  message of Rosan (she never mentions drugs) and the door of `rodel`. Steps: go to `jorrit_garden`; talk with Jorrit, who
  lies on his belly in the grass and marvels at it; `work` at `jorrit_stove` (put out the fire); talk: he gives two
  LSD-zegels and the hero takes one; event `minigame_won` `trip_hole` at `jorrit_garden` (gift `lsd_tab` 1). 100 euros.
  After it a message says the other zegel can go in the safe.
- **Garden**: points `jorrit_garden` (lawn, yaw of the house) and `jorrit_stove`, about 14 m behind the door of `rodel`.
  While the mission is offered or runs, `PeopleManager.set_place` puts Jorrit on the lawn (the visual is laid on its belly)
  and Hanna and Hugo in their rooms inside (`home_rodel_kids_room`, `home_rodel_bedroom`): never in the garden or at the
  door. The stove (`JorritStove`) has a light and a few flames until the work step is done, then it smokes a while.
- **Item** `lsd_tab` ("LSD-zegel", key `ITEM_LSD_TAB`): no price, cannot be bought or eaten, can be stored in any safe.
- **Game** `trip_hole`: a slow colourful spiral (`TripSwirl`, no flashing, still with reduced motion) and one letter at a
  time from letters without a game action (C I J M N O U X Y), read as raw key events. A hit climbs a step out, a wrong
  or slow letter slips a step back and pulls deeper. params `hits` (12), `misses` (5), `seconds` (2.2), `fastest` (1.3),
  `speed_up`, `letters`, `seed`; public `press_key(keycode)` and `simulate(delta)`. It opens by itself when its step
  starts; after a loss E at the garden tries again.

## Jorben
Jorben (`jorben`, nickname Norbert, `people/data/jorben.json`) is a real friend of the owner from Brabant: cheerful,
loud and warm, with a little Brabant in his Dutch ("houdoe", "gezellig", "ge" and "gij"), never mocked. His home in
Brabant is not on the map (`at` is a point that does not exist), so he is only in Hoogland while a visit is open or
runs. He is never playable, so nobody stands in for him; in his missions only he and the hero speak.
- **Chain `jorben`**, `missions/data/jorben.json`, four visits. Each starts with his message ("Ik kom eraan uit
  Brabant, zuipen? ..."), then his car is parked near the bar and he waits beside it. Talking to him starts the visit.
  Steps: go into the bar (`home_entered`), drink glasses with him, a talk about "de band met Brabant", walk out with
  him (`goto` his spot outside), say goodbye at his car, and watch him drive off (an event step that ends when the car
  is gone). `"pass_out": "finish"`: passing out in the bar still counts as the visit.

| Visit | Opens after | Gone when finished first | Bar | Glasses | Reward |
|---|---|---|---|---|---|
| `jorben_01` | `rats_01` | `story_02` | Cafe de Noot | 3 | 50 |
| `jorben_02` | `story_06` | `story_07` | De Faam | 4 | 60 |
| `jorben_03` | `story_09` | `story_yusuf` | De Kolk | 4 | 75 |
| `jorben_04` | `story_10` | `story_11` | Cafe de Noot | 5 | 100 |

- **Part** `jorben/jorben_visits.gd` (`JorbenVisits`), numbers, points, messages and lines in `jorben/jorben_visits.json`,
  the car in `jorben/jorben_car.gd` (`JorbenCar`, a mesh of a traffic car type with a collider while parked).
- **Drinking**: the step is `{"type": "event", "event": "minigame_won", "match": {"game": "jorben_glass"}, "count": n}`.
  Every `drank` with alcohol in the bar of the visit (`shop` is the bar id) makes the part send that event, so other
  bars and drinks without alcohol do not count. A hero who is cut off (`Drunk.is_cut_off()`) gets the rest drunk by
  Jorben, the step is then done. A hero who cannot pay the glasses that are left (at the cheapest drink with alcohol
  of the bar, at the price of the evening, at least `treat_euros`) gets topped up by Jorben at the start of the step,
  and again when a glass gets too dear halfway, so the evening never gets stuck.
- **Menno's tab**: while a visit runs, everything in its bar costs `price_factor` (2) times as much
  (`PriceList.set_shop_factor`, set when the visit starts, back to 1 when it ends, fails or the part leaves the tree;
  not saved). Nobody says why while drinking. On the way out (lines of the `goto` step) the barman tells the hero he
  paid for Menno all evening: Menno is a regular nobody ever sees who "schrijft alles op de rekening van de vrienden
  van Jorben". Jorben laughs about it. In De Faam the barman is **Michel** (`michel`, fictional, `people/data/faam.json`,
  `staff` of the shop `faam`, with his own robbery and refusal lines); in De Noot and De Kolk an unnamed "De barman"
  tells the same joke in his own words.
- **Where Jorben is**: `"jorben_at"` on a step moves him (`PeopleManager.set_place`) to the table in the bar or back to
  his spot outside, but only when the hero is on the same side of the door, so he never vanishes in view.
- **The drive**: at the drive step he gets in (the driver shows), and the car drives from its spot onto the nearest
  lane in its direction and along the lanes towards the point `jorben_<bar>_away` (about 130 m, a slow start and a
  drunken wobble, no collisions while driving, a time limit). When it is gone the part sends `minigame_won`
  `{"game": "jorben_drive"}`. Without lanes it drives a straight line. Nobody gets hurt, Robert does not come.
- **The missed-visit rule** is worked out from the finished missions only, so it holds after loading any save: a visit
  is missed when its closing story mission is finished and the visit is not. The part then takes it out of the chain
  (the next visit can follow), sets flag `jorben_missed` and Jorben sends a sad but funny message (once per visit, tag
  `jorben_missed_<id>`; several missed at once after loading an old save give one message, the others are noted in
  `GameState.extra["jorben_visits"]`).
- **The trailer**: all four visits finished and no `jorben_missed` sets flag `jorben_trailer` and Jorben sends a message
  that his trailer stands at the hero's home (tag `jorben_trailer`). The trailer itself is package "Aanhanger".
- **Points** (after `door_esso`): `jorben_<bar>` (where he waits), `jorben_<bar>_car` (the car, on or beside the lane)
  and `jorben_<bar>_away` (end of the drive, on a lane) for `noot`, `faam`, `kolk`.

## Aanhanger
The open trailer of Jorben (`trailer/`, part `trailer/trailer_owner.gd`, numbers in `trailer/data/trailer.tres`, a
`TrailerData`). Flag `jorben_trailer` (set by the Jorben visits) makes it appear.
- **Look**: a flat wooden bed on two wheels with mudguards, low rails, a folded ramp at the back, an A-shaped drawbar
  with a coupling head on a stand. Boxes and cylinders only, two collision boxes on the layer VEHICLES.
- **At home**: on the first free spot of `home_spots` (start space of the hero's home, turned like the scooter), never
  within `spot_margin` of the car, any scooter spot or any bike spot. Message `TRAILER_ARRIVED` when the flag is set.
  Blip `Trailer` on the map, hidden while the player drives the car that pulls it.
- **Hitching**: a car (any `RaycastVehicle` with `type_id` car, also a taken traffic car) or the tractor with its tow
  ball (just behind the middle of its rear) within `hitch_reach` of the coupling head, standing nearly still and
  pointing away from the trailer. E from the driver's seat hitches without stepping out (the trailer takes the key
  before the player); on foot E at the coupling head hitches a parked car. E at the coupling head on foot unhitches.
- **Towing** is a kinematic follower, not a joint: every physics step the axle is pulled after the tow ball at the
  length of the drawbar (a pivot at the ball), the bend is limited to `max_bend_degrees`, the wheels stand on the
  ground found by two rays. Only a small drag (`drag_per_speed`) acts on the car, so the trailer can never flip, lift
  or shake it. Reversing is simplified: the trailer is pushed straight and slowly turns after the car. When the car is
  put somewhere else (travel, reset) the trailer jumps straight behind it.
- **Loading**: every scooter (own, tuned, delivery), the bike and the broken scooter (`ScooterWreck`). Two slots: two
  scooters, or a scooter and the bike. E behind the bed loads the nearest thing beside the trailer (within
  `load_reach`); E while riding a scooter or the bike next to it puts it on at once. A thing on the bed leaves the
  physics (`process_mode` disabled) and is put on its slot every step, after its owner has run. E beside a slot
  unloads it onto the ground beside the trailer (or behind it). Owned or stolen does not matter. When its owner moves
  it away (the bring-home zone, falling out of the world, the end of the delivery), it is no longer on the trailer.
- **Saving**: `GameState.extra["trailer"]` = `{position, yaw, hitched, vehicle (node name), cargo: [{kind, name,
  slot}]}`. After loading, the car is hitched again and the things are put back on the bed as soon as their owners
  have put them down. **What stands on the trailer is always kept**, also when its owner does not save it: the delivery
  scooter of 't Toetje stays after its mission while it is on the bed (not lost, not forgotten, not taken at the end of
  the mission) and is made again after loading (`ScooterOwner.restore_delivery`); once unloaded after the mission it is
  forgotten as before. The broken scooter saves its place (`GameState.extra["scooter_wreck_place"]`), so it comes back
  on the trailer, or where it was unloaded. A hitched traffic car is not saved: the trailer stops waiting for it after
  `rehitch_seconds`. Things on a bed are in the group `Trailer.CARGO_GROUP` (`Trailer.is_cargo`).

## Boerderij van Henk (`homes/farm_plan.gd`)
- The farmhouse is the entry `farm` in `homes.json`: a home like the others (interior 300 m above the real place, the
  door is an Interactable zone, door point `door_farm`, yaw -35, facing the yard), but it belongs to no hero, is not a
  shop and never closes (no `hours`, `OpeningHours` treats it as a home).
- Layout, meters from the front door (-Z into the house): a hall in the middle (boot rack, the notebook to save and the
  safe on the right wall, Emmer the bucket with its name plate under the leak, the back door to the stable), the farm
  kitchen on the left (big table, enamel stove, worktop, window to the yard) and a small living room on the right (the
  worn armchair, a cupboard with the radio). The name plate text is `texts.bucket` in `homes.json`.
- Spots: `home_farm_entrance`, `_hall`, `_kitchen`, `_table` (Henk in the evening), `_living`.
- The safe keeps the key `farm` (`Safe.FARM` = `HomeManager.FARM`), so old saves keep what lies in it. The old notebook
  and safe outside on the yard are gone.
- Henk: the field `evening` in his people data (`{"at": "home_farm_table", "hours": [19, 6]}`) puts him at the kitchen
  table from 19:00 to 06:00, by day he stands on the yard. The people manager switches him only when the player does
  not see him (60 m), so he never vanishes in view. A place from `set_place()` (a mission step) still goes first. He
  stays one body: at the yard, in the kitchen or (as stand-in) at the door of the hero. Talking to him starts his
  missions wherever he is; the map shows the door of the farmhouse while he is inside.

## Harry en de Glock
The owner asked for two ways to use the kept LSD-zegel of "Blauw hartje": take it yourself, or trade it with Harry for
a pistol. The player chooses. Harry, the pistol and the residents are fictional.
- **Taking the tab** (`jorrit/tab_trip.gd`, `TabTrip`, a child of the part `JorritEvening`, numbers in
  `jorrit/jorrit_evening.json` section `free_trip`): the action menu has "Zegel nemen" on foot (entry `tab`, action
  `take_tab`, `"needs_item": "lsd_tab"`: only shown while the hero carries one). It takes one tab and opens `trip_hole`
  with `MinigameHost.play`: the same slow spiral, nothing flashes. A win just ends the trip; a loss ends it softer, the
  hero comes to with a faint, fading spiral for `dizzy_seconds`. Refused during any mission, while driving or lying down.
- **Action menu**: an entry may have `needs_item` (shown only while the hero carries at least one). An action that only
  the menu sends needs no key; the menu adds it to the input map.
- **Harry** (`harry`, `people/data/harry.json`): relaxed, sunglasses, says little, dry humour. He lies on his back on a
  striped towel with a cool box at `harry_pool` (1304, 431), "Zwembad Hoogland": the map has no swimming pool in
  Hoogland, so this is the swimming beach (`natural=beach`, `sport=swimming`) on the south shore of the Vijver van
  Emiclaer (52.1834 N, 5.3952 E). `"appears_with": "story_16"`: he is there from story order 23 of 30 on. Part
  `harry/harry_pool.gd` (`HarryPool`), data and lines in `harry/harry.json`.
- **Mission** `harry_01` "Ruilhandel", chain `harry`, `missions/data/harry.json`: requires `story_16`, and `HarryPool`
  keeps it on its chain only while the hero carries an `lsd_tab` (like the hours of Jorrit's evening). One talk step
  with `"take": {"lsd_tab": 1}`; reward items `pistol` 1 and `pistol_ammo` 15, no euros. Without a tab (taken, or in a
  safe) Harry only says something dry. After the trade, talking to him opens his bag (`HarryShop`): a box of
  `box_size` rounds for `box_price` euros (`airgun/data/pistol.tres`).
- **Pistol** (`AirGun`, numbers in `airgun/data/pistol.tres`, a `PistolData`): items `pistol` ("Glock") and
  `pistol_ammo` ("Kogels"). `switch_weapon` goes rifle, pistol, empty hands, skipping what is not carried; a new pistol
  is in the hands at once. Aim, camera and sway as the rifle, both hands on the grip (`AirGunPose.apply_pistol`), its
  own reload, range and walking speed. It hits cans and rats (`rat_shot`, as with the rifle). A resident in the line
  gets `Resident.take_shot(from, strength)`: knocked over like by a hard punch, then he always runs off. Any other body
  on the layers CHARACTERS or VEHICLES, and farm animals, block the shot as for the rifle (the crosshair shows the stop
  sign, nothing is fired). Every fired shot sends `crime_committed(&"shooting", ...)` at the shooter (and at the
  resident that is hit); heat 1.5 in `PoliceData.heat`, it counts only when Robert or a resident sees it. Residents
  within `startle_distance` walk or run away. Without rounds it clicks and can still be aimed. A bang made in code and
  a short muzzle flash (one light without shadows and a small glowing ball).
