# Story v2 - build contract

The design (Dutch, for the owner) is `docs/STORYLINE_V2.md`. This file is the shared contract for building it in five
parallel work packages. Read `CLAUDE.md` and `docs/GAMEPLAY.md` first. When this file and the design disagree, this
file wins for ids and file ownership, the design wins for story and tone.

## Decisions that hold for everybody

- **Boer Henk is Boone renamed.** Same model (`characters/boone.tscn`, `model: "boone"`). He is never playable.
- **Mission data keeps the role id `boone` for the player**, and the text token "Boone" in data keeps meaning the player
  (Cast swaps it for the hero's name, which now always happens). Write the farmer literally as "Henk" in texts.
- The farmer is the person **`henk`** (people data, owned by package A). He stands on the farm yard by day
  (`farm_yard`) and is the giver of every mission that had "Boone zelf" or "Briefje van ome Teun" as giver.
- When a mission needs somebody to stand in for the hero's own role (what Boone the visitor did before), **Henk** does it.
  `Cast.BOONE_NAME` becomes "Henk", the nickname "Henkie".
- The hero is always one of the eight playable friends. When nobody chose (tests, automated runs), the hero is
  `Cast.DEFAULT_HERO` = `jorrit`.
- The festival is **Dorpsfeest Hoogland**, on the field by Park Schothorst-Noord, about x 658, z 490.
  The word "Boerendag" disappears everywhere.
- Diederik (`st_diederik`) is a member of the Amersfoort city council, not of a company. His family name Grijpstaal
  stays in data only (never on screen). His plan: wind turbines and an Islamic cemetery on Hoogland-West.
- **Tone for the cemetery plot**: nobody in the game is against a cemetery or against Muslims. The problem is Diederik
  deciding over everybody's heads and using the plan to stop the Dorpsfeest. Yusuf (`yusuf`, fictional, chairman of a
  fictional mosque association in Nieuwland) is an ally. The ending finds a dignified place for the cemetery together.
  No jokes about religion, food rules or origin. Yusuf is calm, dry, likes good coffee.
- Kenn is a real person (see the tone rules in GAMEPLAY.md). The owner asked for "dronken Kenn die op tafels danst":
  keep it warm and funny. He is cheerful, sings, wants to stay. Never sick, hurt, falling or embarrassed beyond a laugh.
- No em dashes or en dashes anywhere. Static typing. Gameplay numbers in data files. Code in English, game text in Dutch.

## Ids

### Story chain (`story`, 30 missions, in this `order`)
| order | id | title | giver | note |
|---|---|---|---|---|
| 1 | `story_01` | Een bankje en een brief | `st_teun` | |
| 2 | `story_bike` | Vier wielen, geen fiets | `gerard` | |
| 3 | `story_toetje` | Warm bezorgd | `ali` | reward flag `scooter_wreck` (not `scooter`) |
| 4 | `rats_01` | Ratten achter het huis | `roy` | |
| 5 | `story_02` | De lange weg naar huis | `st_teun` | |
| 6 | `story_03` | Grote schoonmaak | `henk` | |
| 7 | `story_04` | Dorst | `henk` | |
| 8 | `story_05` | Bertha, Bertha en Bertha | `henk` | |
| 9 | `story_06` | Oranje paaltjes | `henk` | |
| 10 | `story_07` | Een plan met een strik | `st_sjaan` | |
| 11 | `story_08` | Het gerucht van Hoogland | `st_bep` | |
| 12 | `story_letter` | Het briefje van vroeger | `st_bep` | new |
| 13 | `story_09` | Lampjes voor de regen | `st_bep` | |
| 14 | `story_yusuf` | Koffie met Yusuf | `yusuf` | new |
| 15 | `story_10` | Rood goud | `henk` | |
| 16 | `story_11` | Hooi voor elkaar | `jorrit` | |
| 17 | `story_12` | Goud op stelen | `st_sjaan` | |
| 18 | `story_permit` | Een vergunning in drievoud | `st_bep` | new |
| 19 | `story_13` | Een schuur vol kwasten | `rick` | |
| 20 | `story_14` | Duizend krabbels | `st_bep` | |
| 21 | `story_wind` | Wind uit de verkeerde hoek | `mitch` | new |
| 22 | `story_15` | De vergeten rivier | `jurn` | |
| 23 | `story_16` | De verkeerde kant op | `michelle` | 75% point for the scooter |
| 24 | `story_17` | Annie tegen de toekomst | `kenn` | |
| 25 | `story_council` | Inspreken | `st_bep` | new |
| 26 | `story_18` | Tegenwind | `st_sjaan` | reward flag `fest_storm` is set at its START by step flags, see festival |
| 27 | `story_19` | De avond ervoor | `alesha` | reward flag `fest_built` |
| 28 | `story_20` | De koektrommel | `st_teun` | |
| 29 | `story_fest1` | Avond 1: Hesje aan | `robert` | festival, see below |
| 30 | `story_fest2` | Avond 2: Proost op West | `henk` | reward flag `west_saved` |

Existing ids that keep their place keep their id, so old saves keep most progress. Requirements that pointed at a story
id keep pointing at the same id (friends, sides, phone). The epilogue is chain `henk`, one mission `henk_kiplekker`
("Kiplekker"), requires `story_fest2`, in `missions/data/henk.json`.

### Scooter chain (`scooter`, 6 missions, `missions/data/scooter.json`)
| order | id | requires | part item |
|---|---|---|---|
| 1 | `scooter_01` | `story_02`, flag `scooter_wreck` | `scooter_plug` (bougie en kabel) |
| 2 | `scooter_02` | `story_06` | `scooter_belt` (aandrijfriem) |
| 3 | `scooter_03` | `story_10` | `scooter_carb` (carburateur) |
| 4 | `scooter_04` | `story_13` | `scooter_exhaust` (uitlaat) |
| 5 | `scooter_05` | `story_14` | `scooter_tyre` (voorband) |
| 6 | `scooter_06` | `story_16` | none: the hero calls Colin, tuning game, reward flag `scooter` (working scooter) |

Missions in total after the change: 99 - 23 + 30 + 6 + 1 = **113** (story 30, scooter 6, henk 1, rest unchanged).

### Flags
`scooter_wreck` (broken scooter at home), `scooter` (working scooter, as before), `scooter_part_<n>` for n 1 to 5
(part fitted), `fest_storm` (blown-down tent on the field), `fest_built` (festival terrain up), `west_saved` (end).

### Points (`game/world/points.json`)
Festival points, owned by package C, names fixed now so B can use them: `fest_field` (centre), `fest_gate`,
`fest_exit`, `fest_tent`, `fest_bar`, `fest_stage`, `fest_tables`, `fest_back_fence`. Runtime point `hero_scooter`
(registered by package D with `WorldPoints.register`, the spot of the scooter in the hero's garden).
Other new points get a prefix per package: B `story_`, D `scooter_`.

### Minigames (already built, `game/minigames/`)
- A game is `res://minigames/games/<id>.gd`, extends `Minigame`, no scene needed. See `minigame.gd` and the shared
  `games/timing_bar.gd` (params `title`, `hits`, `misses`, `speed`, `zone`, `speed_up`, `seed`).
- `MinigameHost` (a GameParts part) opens a game at a mission step that has `"minigame": "<id>"` and `at`: the player
  presses E there. A win sends `EventBus.game_event("minigame_won", {"game": id})`, a loss `minigame_lost` and may be
  retried. Write the step as an event step:
  `{"type": "event", "event": "minigame_won", "match": {"game": "<id>"}, "minigame": "<id>", "at": "...", "radius": 3, "params": {...}, "text": "..."}`
- Other code opens a game with `MinigameHost.find(self).play(id, params, on_done)`.
- Write games so their logic can be tested without input: a public `press()` or similar, a `seed` param.

### Festival steps (B writes them exactly like this, C makes them work)
`story_fest1`, all at night. C sets the hour to 20:00 when the mission starts and it is not between 19:00 and 02:00.
1. `talk` `robert` (briefing, at the gate).
2. event `minigame_won` game `wristbands`, `minigame: "wristbands"`, at `fest_gate`.
3. to 6. event `minigame_won` game `calm_down`, `minigame: "calm_down"`, with `params: {"case": "beer"}` at `fest_bar`,
   `{"case": "pole"}` at `fest_tent`, `{"case": "fence"}` at `fest_back_fence`, `{"case": "signs"}` at `fest_tables`.
7. `talk` `kenn` (on the table at `fest_tables`; `if_hero` kenn: person `mitch`).
8. event `kenn_escorted`, `"escort": "kenn"`, at `fest_exit` (`if_hero` kenn: `"escort": "mitch"`). C makes the person
   follow the hero wobbling, and sends `EventBus.game_event("kenn_escorted", {"person": id})` when he is at `fest_exit`.
9. `talk` `robert` (closing).
Willem (`jurn`) walks along as second guard; `if_hero` jurn: `colin`. Any glass of alcohol during `story_fest1` fails it
(C, reason key `FEST_DRANK_ON_DUTY`). The hero wears a yellow vest during the mission (C).

`story_fest2`:
1. `goto` `fest_gate`, radius 8.
2. `collect` item `beer_round` at `fest_bar` (label "Rondje"), then `deliver` `beer_round` at `fest_tables`.
3. `talk` steps with `henk`, `st_teun`, `st_bep`, `yusuf` and a toast with the friends (lines of several people in one
   talk step with `henk`). Avoid lines by the hero's own person, or give `if_hero` variants.
4. event `minigame_won` game `dance`, `minigame: "dance"`, at `fest_tent`.
5. `talk` `henk` at the stage (speech). Outro. C shows short credits after `mission_finished` of `story_fest2`.
Drinking is allowed. Passing out does not fail it: C catches `story_fest2` and finishes the story anyway (see design).
During both missions C places the people with `PeopleManager.set_place`: `robert`, `jurn`, `kenn`, `alesha`, `henk`,
`st_teun`, `st_bep`, `yusuf`, `st_diederik`, `ali`, and on night 2 all friends who are not the hero.

## Work packages and file ownership

Only edit files you own. If you need a change in a file you do not own, say so in your report instead.

| Package | Owns |
|---|---|
| A Henk and heroes | `core/cast.gd`, `core/game_state.gd`, `core/launch_options.gd`, `ui/hero_select.*`, `people/` code (`people_manager.gd`, `person*.gd`), `people/data/boone.json` (add `henk`), `player/player.gd`, `characters/build_boone.gd`, `buddy/willem_coach.gd`, `homes/` code where it assumes the hero can be Boone, `vehicles/bicycle.gd` and `vehicles/scooter.gd` only for Boone references, their tests (`test_cast`, `test_hero_select`, `test_boone`, `test_people`, `test_homes`, `test_punch`, `test_bike`, `test_friend_calls`, `test_phone_contacts`, `test_rick_chess`, physics `test_hero`, `test_pass_out`, `test_playthrough`), GAMEPLAY.md section "Choosing a hero" |
| B Story | `missions/data/story_a.json`, `story_b.json`, `story_toetje.json`, `story_bike.json`, `rats.json`, new `henk.json`, `people/data/story.json` (+ `yusuf`, `floris`), `people/data/toetje.json`, `people/data/bike.json`, `test_missions.gd`, `test_mission_run.gd`, new story tests, GAMEPLAY.md sections "Story outline" and "Story order" |
| C Festival | new `game/festival/`, `minigames/games/wristbands.gd`, `calm_down.gd`, `dance.gd`, `fest_*` points, `people/data/police.json` only if Robert needs a festival spot, new tests `test_festival*`, a new GAMEPLAY.md section "Dorpsfeest" at the end |
| D Scooter | `scooter/` (owner, new `scooter_parts.gd`), `missions/data/scooter.json`, `minigames/games/scooter_*.gd`, `vehicles/data` for a 180cc tuning, `scooter_` points, `test_scooter*`, a new GAMEPLAY.md section "Scooter van Ali" at the end |
| E Texts | `missions/data/friends_a.json`, `friends_b.json`, `friends_c.json`, `side_a.json`, `side_b.json`, `phone.json`, `fishing.json`, `kenn/salmon_evenings.json`, `chess/data/*`, `police/scanner_lines.json`, `phone/data/small_talk.json`, existing entries of `i18n/nl.po`, `docs/PHONE_MISSIONS.md`, tests that check those texts |

Shared files, edit them only like this:
- `i18n/nl.po`: add new keys by **appending** at the end with a shell heredoc (`cat >> game/i18n/nl.po <<'EOF'`). Only
  package E changes existing entries.
- `world/points.json`: insert new lines right **after** your anchor line, never rewrite the file. Anchors: B after the
  line with `"centrum"`, C after `"peut_pump"`, D after `"door_toetje"`. Keep it valid JSON.
- `docs/GAMEPLAY.md`: only your own section. If an Edit fails because the file changed, read it again and retry.
- `core/game_parts.gd` already lists `res://festival/festival.gd` and `res://scooter/scooter_parts.gd`. Create those files
  as the parts (`func setup(parts: GameParts) -> void`).
- Never commit. The lead commits after review.

## Running Godot

Several packages run at once. Never call Godot directly and never run `tools/run_tests.ps1`: use the lock helper, which
imports and then runs only the test files you name (by a part of their file name), one Godot at a time:

`powershell -ExecutionPolicy Bypass -File C:\Users\rick\AppData\Local\Temp\claude\s\835874975747\scratchpad\godot_locked.ps1 -Select test_cast,test_hero_select`

Use `-ImportOnly` to check that scripts parse. The generated world is missing on this machine (no Python), so tests
that need `res://world/generated` are pending or fail: that was already so before the work. The 4 failures and 3 pending
of the baseline are `test_fuel_stations` (2), `test_project` (main scene), `test_willem_places` (Jolt warning) and
pending in `test_bike`, `test_salmon_evenings`, `test_shop_blom`. Timing tests (`test_residents`, `test_traffic_*`) may
fail when the machine is busy. Do not "fix" any of those. Everything else must stay green, and the log must stay free of
ERROR and WARNING lines from your code.
