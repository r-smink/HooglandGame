# Progress

## M0 - Setup: done (2026-12-17)
- Godot 4.8 project with Jolt, strict warnings, named physics layers, Dutch translations
- GUT and pytest suites, one command for all checks
- Windows export with automatic smoke test (`.ps1` and `.sh`)
- Map pipeline skeleton with tested RD New projection

## M1 - Greybox: done, approved by the user (2026-12-17)
- Player: walk, sprint with stamina, jump, follow camera with zoom, keyboard, mouse and controller bindings
- Car: raycast vehicle with suspension, grip, handbrake slide, air control, chase camera
- Enter and exit with prompt, exit picks a free side
- Test level: roads, blocks, hill, stunt jump, speed bumps, crates, drift square
- F3 overlay, benchmark and screenshot options

Measured in the automated tests: 0-100 km/h in 5.8 s, top speed 156 km/h, 100-0 km/h in 34 m.
Measured with the release exe on a GTX 960 at 1080p without vsync: about 180 fps average, 142 fps slowest 1 percent.

Not tested: a physical controller, and mouse look in the running game.

## M2 - Map pipeline: built, recognition waits for the user's test (2026-12-17)
- 340 chunks from OpenStreetMap and 3D BAG: all streets, about 33,700 buildings, water and green
- Minimap, street and district name on screen, teleport menu (F1) with 12 places

## M3 - World visuals: partly built (2026-12-17)
- Sidewalks, cycle paths, road markings, 1,380 street name posts, trees, lamps, street furniture, roofs and facades
- Streaming of chunks around the player
- Boone as the player character, with idle, walk, run, jump and landing

Measured with the release exe on a GTX 960 at 1080p while driving from all 12 places: 164 to 220 fps average, 133 to 185 fps slowest 1 percent.

## Gameplay: built, waits for the user's test (2026-12-17)
- 84 missions: story (20), side missions (32), friends (32). Red diesel unlocks halfway through the story
- 35 people, 7 homes and a supermarket that can be entered, two of the homes in three-storey blocks
- Money, fuel, pump, shops, food and an automatic save
- Farm: milking, mowing, harvesting, selling, 5 fields that can be worked, 71 herds, tractor
- Coat of arms as icon, splash and on the title card

Tested: a robot finishes all 84 missions in the real main scene (`test_playthrough.gd`). It jumps to the goals and fakes
the farm work, shopping and fuel, so driving, race times and difficulty are not tested.

Frame rate is not settled: several places showed freezes (slowest 1 percent 7 to 16 fps on a GTX 960), measured while another
copy of the game used about 80 percent of the graphics card. Measure again with nothing else running.

## Life in the village, version 0.3.0: built, waits for the user's test (2026-12-17)
- Choice of hero (Boone and 8 friends). The hero lives at their own address, Boone visits with the missions of the hero
- Mission "Vier wielen, geen fiets" (story_bike), household Vastenburg with 4 missions, 2 missions with the air rifle
- Traffic, parked cars that can be stolen, residents on the street that can be greeted or punched
- Health and stamina, waking up at home, save points in every home, installer of one exe

Measured with the release exe on a GTX 960 at 1080p, again with an older copy of the game running: 114 to 129 fps average outside,
45 to 64 fps slowest 1 percent. Inside a home 71 fps average and 8 fps slowest 1 percent. Not measured without the other copy.

Not tested: races, a controller, the feel of aiming, sounds, refuelling a stolen car, a mission in a stolen car.

## Shops, police and time, version 0.4.0: built, waits for the user's test (2026-12-18)
- Story order: Teun, the bike, the scooter of Ali (new), the rats at Roy. The air rifle comes after the rats, pellets from Roy
- Four shops that can be entered, with food for health and stamina, and a till that can be robbed
- Police officer Robert with a wanted level, chases, fines and a lift home
- Traffic lights that traffic obeys, a safe in every home, day and night with a clock, street lamps and headlights

Tested: 443 GUT tests and 97 pytest tests pass, the robot finishes all 92 missions. Screenshots of day, night and all shops viewed.
Frame rate with two older copies of the game and an agent using the graphics card: 47 to 67 fps average, slowest 1 percent 7 fps.
Not measured on a free machine.

Not tested by a person: the siren and all other sounds, an arrest on the scooter, a robbery followed by a chase, races.

## Going out, sport and fishing, version 0.5.0: built, waits for the user's test (2026-12-18)
- Two gyms with four training games and a fitness level that makes stamina last longer.
- Three bars with alcohol: blurred and swaying screen, wobbly walking, drifting steering, lights out at 9 glasses.
- Kebab and a turning spit at 't Toetje, cafetaria De Hamse, restaurant Happy Garden up a stair.
- Fishing at every water with bait rules and a fishing level; a repeatable carp mission; a spade mission; digging worms; fish sale.
- Levels screen (L), shooting level, scope at Roy's from level 5.
- Respray at two car garages and, after half of all missions, free at Roy's. Unseen it ends the wanted level.
- A bike at home that breaks in steps; Willem repairs it.
- 118 buildings have a look taken from street photos (Zevenhuizerstraat 74, Hamseweg 26, Sportlaan 5, Kerklaan 5, De Bik 8).
- The hero choice shows the nickname first with the name small below.
- Not played by hand: all of the above. No sound in the gyms and for drinking. Boone's arms hang while digging.

## Training with Willem, the phone and the night, version 0.6.0: built, waits for the user's test (2026-12-18)
- The date starts on 1 January 2027.
- Willem asks to train between 06:00 and 10:00, waits in the gym and makes training 1.3 times faster. After 5 times the bike shop at the Zevenhuizerstraat makes the bike electric.
- A phone (P) with messages, contacts and calling, a map with navigation to a waypoint, and a missions app.
- 99 missions: 5 new ones that start with a message, and 13 calls to a friend in 11 missions (Colin 8, Wouter 3, Roy 2). Overviews for the owner: `docs/STORYLINE.md` and `docs/PHONE_MISSIONS.md`.
- Chess against Rick after half of the missions. Winning gives his apps: shops at night with an alarm to switch off, the police radio, and a hack that lowers the wanted level to 1 star.
- Shops have opening hours and a board at the door.
- Kenn invites for smoked salmon; after 5 good evenings he buys fish.
- Cigarettes at Peut and at a second, manned station; a third, unmanned station without a shop.
- A round action menu (F): eating, air rifle, phone, smoking, missions, levels, camera and help; in a vehicle also refuelling, setting upright and the bell.
- Not played by hand: all of the above. The numbers (alarm time, hack, chess strength, salmon) are first guesses.
- Known gaps: at night the cashier is hidden but still has a collider, and a robbery with the air rifle still works in a dark shop. A controller needs a share button or touchpad for the phone and cannot reach the buttons under the map. Chess has no sound. The service lanes of the two new stations are not known to traffic or navigation.

## Next
Feedback from the user on the map, then finish M3.

## Known issues and limits
- Cut fields and milked cows are not saved. The trailer has no collision.
- People inside homes only appear near the player.
- Traffic ignores traffic lights and has no engine sound.
- A hero in an old save who can no longer be chosen becomes Boone.
- After changing mission positions run `python -m mapgen.lanes` in `tools/mapgen`, so that no parked car stands there.
- Key bindings can be changed in code only, the settings screen comes in M7.
- Crouching, vaulting, swimming and ragdoll are not built yet.
- GUT prints a wrong "GUT 0.0.0 is now available" line. Harmless.
- Bridges, viaducts and tunnels are flat, at street level.
- Water can be walked through.
- Trees, houses and props have few variations. Traffic lights are always red, street lamps give no light.
- The minimap colors roads by surface, so asphalt side streets look like main roads.
- The wanted level is not saved. At level 3 traffic does not pull over.
- At night the view through the windows of a home still shows a sunny garden.
- The village centre has no traffic lights, as in reality: the nearest is 760 m from the origin.
- `test_places.gd` failed once in three runs on the engine warning "Jolt Physics job system exceeded the maximum number of jobs". Cause unknown. Not seen in 12 runs of the exe.
