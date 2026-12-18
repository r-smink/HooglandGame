# Round 2 - build contract (Jorrit, Jorben, the trailer)

Second round on top of story v2 (`docs/STORY_V2_BUILD.md`, read it: its rules on Godot runs, shared files and style hold
here too). Three packages work in parallel: F, G and H. Only edit files you own.

## The owner's wishes (Dutch, verbatim summary)
1. When you call or message Jorrit outside a mission, he answers 4 out of 5 times that he cannot, because he has a
   blue heart in his agenda ("een blauw hartje in zijn agenda").
2. One mission: look in at Jorrit's home in the evening. In his back garden he lies on his belly on the grass during an
   LSD trip. He asks you to put out the fire in an outdoor stove. Then he gives you 2 LSD tabs ("LSD-zegels"). You take
   one at once and land in a "triphole": quickly press random keys shown on screen to get out. You keep the other one
   (it goes in your storage: the safe).
3. NPC Jorben, nickname Norbert, from Brabant, visits 4 times during the story. Each time he asks you to go drinking.
   If you go, you drink with him in one of the bars of Hoogland (Cafe de Noot, De Faam, De Kolk). That keeps up the bond
   with Brabant. Afterwards Jorben always gets into his car drunk and drives home. Doing all 4 gives you Jorben's
   trailer (aanhanger), with which you can transport things, stolen or not, such as scooters. The side quest ends at
   50% of the story. Skipping one visit means no trailer.

## Decisions
- Jorrit and Jorben are real friends of the owner; the owner asked for these scenes. This is an explicit exception to
  the "nothing about drink or drugs" tone rule, for exactly these scenes. Keep them warm and funny, never sad, sick,
  hurt or humiliating, no instructions about real drug use. Package F records the exception in GAMEPLAY.md
  ("Tone and real people").
- Hanna and Hugo (Jorrit's children) are never present in the garden scene: it plays late in the evening and they are
  not placed in the garden (or anywhere visible) while that mission runs.
- Jorrit's "blauw hartje" never blocks a mission: a call step or a mission message to or from Jorrit works as always.
  It only replaces his small talk and voicemail outside missions, at random 4 of 5 times (seeded per call so tests can
  force it).
- Mission count after this round: 113 + 1 (F) + 4 (G) = **118**. The lead updates the count assertions in
  `test_missions.gd` and `test_phone_missions.gd`; F and G do not edit those totals (add your own tests instead).
- Story order numbers (from `STORY_V2_BUILD.md`): 30 story missions; 50% is order 15 (`story_10`).

## Ids
- F: chain `jorrit_night`, one mission `jorrit_night_01` ("Blauw hartje"), file `missions/data/jorrit_night.json`.
  Requires `story_06` (friends open) and is offered only between 20:00 and 02:00 (or start option). Item `lsd_tab`
  (Dutch name "LSD-zegel"), storable in the safe like any item. Minigame `trip_hole` in `minigames/games/trip_hole.gd`.
  Events from the trip: `minigame_won {game: "trip_hole"}` through the host. Point `jorrit_garden` (and
  `jorrit_stove`) inserted in points.json after the `"door_ah"` line.
- G: person `jorben` (name "Jorben", nickname "Norbert", fictional home in Brabant, not on the map), file
  `people/data/jorben.json`. Chain `jorben`, missions `jorben_01` to `jorben_04`, file `missions/data/jorben.json`.
  Each visit opens after a story mission and is missed for good when the NEXT story mission after it is finished
  without the visit done: visits open after `rats_01` (order 4), `story_06` (9), `story_09` (13) and `story_10` (15).
  A missed visit sets flag `jorben_missed`. Doing all four without a miss sets flag `jorben_trailer`. Points with prefix
  `jorben_` after the `"door_esso"` line.
- H: the trailer. Flag `jorben_trailer` gives it; it stands at the hero's home (next to the scooter spots). Code in new
  folder `game/trailer/`, part `res://trailer/trailer_owner.gd`.

## Packages and ownership
| Package | Owns |
|---|---|
| F Jorrit | Jorrit's reply rule (find the right place: `phone/phone_calls.gd`, the messages app quick answers and `phone/data/small_talk.json`; you own those three for this round), `missions/data/jorrit_night.json`, new folder `game/jorrit/` (part `res://jorrit/jorrit_evening.gd`: garden scene, Jorrit lying on his belly, the stove with fire, keeping the children away, the trip overlay), `minigames/games/trip_hole.gd`, item `lsd_tab` (in the item list where other items live, e.g. `economy/data/prices.json`; you own only the lines you add), tests `test_jorrit*.gd`, GAMEPLAY.md: the tone exception line and a new section "Jorrit" at the end |
| G Jorben | `people/data/jorben.json`, `missions/data/jorben.json`, new folder `game/jorben/` (part `res://jorben/jorben_visits.gd`: arrival by car, the missed-visit rule, the drinking evening in a bar, Jorben driving off drunk in his car), tests `test_jorben*.gd`, GAMEPLAY.md section "Jorben" at the end |
| H Trailer | `game/trailer/` (part `res://trailer/trailer_owner.gd`), vehicle data for the trailer in `vehicles/data/trailer.tres`, tests `test_trailer*.gd`, GAMEPLAY.md section "Aanhanger" at the end. Read `vehicles/raycast_vehicle.gd`, `vehicles/scooter.gd`, `scooter/scooter_owner.gd`, `bike/`, `traffic/` |

`core/game_parts.gd` already lists the three parts. Shared files: same rules as round 1 (append to nl.po, insert after
your anchor in points.json, only your own GAMEPLAY section). Never commit. Run Godot only through the lock helper:
call it with `&` from PowerShell so `-Select a,b` becomes a list, e.g.
`& C:\Users\rick\AppData\Local\Temp\claude\s\835874975747\scratchpad\godot_locked.ps1 -Select test_jorben,test_missions`.

## Trailer behaviour (H)
- Stands at the hero's home after flag `jorben_trailer`, saved like the scooter (position, what is loaded).
- Hitch: back a car (or the tractor) up to it and press E near the hitch; unhitch with E. It follows with simple,
  stable physics (a hinge or a towed body), never flips the car, and works on a keyboard. Mind 60 fps.
- Load: a scooter (Ali's, the delivery scooter, any scooter), the bike, and the scooter wreck: bring it next to the
  trailer and press E "Op de aanhanger"; it is fixed on the trailer and moves with it. Unload with E. It does not care
  whether the thing is "stolen". Loading a vehicle that someone else owns is fine; police rules stay as they are.
- A blip on the map, a prompt text via nl.po keys, numbers in data.

## Report
Concise: files changed, how it works, test results with numbers, what the lead must change in files you do not own,
open issues.
