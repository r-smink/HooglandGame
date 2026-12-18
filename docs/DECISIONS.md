# Decisions

| # | Decision | Reason |
|---|---|---|
| 1 | Godot 4.8, pinned in `tools/setup_godot.ps1` | Latest stable. GUT 9.7.1 officially supports 4.7, our suite runs fine on 4.8. Fallback is 4.7.2. |
| 2 | Godot lives in `tools/godot/` in self-contained mode, outside git | Reproducible, no system install. |
| 3 | Custom raycast vehicle on `RigidBody3D`, not `VehicleBody3D` | Control over arcade handling and drift, reusable for bikes and tractors. |
| 4 | Generated chunks become binary `.scn`, not `.tscn` (deviates from SPEC 4.5) | Text meshes are too large and slow to load. Handmade scenes stay `.tscn`. |
| 5 | Python writes neutral data, a headless Godot script bakes it into chunks | Keeps the pipeline testable without Godot. |
| 6 | RD New with origin 52.1872 / 5.3762, +X east, -Z north, 256 m chunks | The area is about 4.8 x 4.1 km, so single precision is enough. |
| 7 | Autoloads appear in the milestone that needs them | No empty stubs. |
| 8 | GDScript warnings are errors in our own code | Godot does not reliably print warnings in headless runs. |
| 9 | Windows build is an `.exe` with a separate `.pck` | The world data will be large. Both files must stay together. |
| 10 | Dutch text through `.po` files with keys | English can be added as one extra file. |
| 11 | Game title is set once in `application/config/name` | The spec asks for one config value. The exe file name is separate. |
| 12 | Steering range shrinks with speed, with extra range only for counter steering | Stable at speed and slides stay catchable. |
| 13 | Entering a car is instant, without door animation | Allowed by SPEC 6.1 for the first version. |
| 14 | OpenStreetMap comes from the Geofabrik Utrecht extract, not Overpass (deviates from SPEC 4) | Overpass was down. The extract is cached and the cut-out of the area is in git, so builds are repeatable. |
| 15 | Buildings come from 3D BAG tiles | Real roof shapes and heights. |
| 16 | The ground is flat, bridges and tunnels are at street level | First version. Height differences come later. |
| 17 | The generated world is not in git, `tools/build_world.ps1` makes it | About 75 MB that can be regenerated. |
| 18 | M2 and a large part of M3 were built together | Asked for by the user: all streets, signs and the character at once. |
| 19 | The teleport menu (F1) is in every build | Makes testing the map easy. Limit it to debug builds before a release. |
| 20 | Missions, farm, economy, homes and people were built before M3 was closed | Asked for by the user. |
| 21 | Friends of the user are in the game with first name, nickname and home, and the pump is called Peut, without logo (deviates from "no real brands or persons") | Asked for by the user. Tone rules are in `docs/GAMEPLAY.md`. Names and homes are in `people/data/friends.json`, `homes/homes.json`, the mission files and `world/points.json`. Ask the friends before sharing the game. |
| 22 | Mission and people texts are plain Dutch in JSON, not translation keys | 84 missions are easier to write and read this way. The interface still uses keys. |
| 23 | Interiors are built 300 m above the real house | Real multi-storey homes without loading another scene. The minimap stays right. |
| 24 | De Bik 2C is placed at 1C | 2C is not in the address register (BAG). Change `door_kenn` in `world/points.json`. |
| 25 | The game drops to 15 fps while its window is not used | Keeps the graphics card free for other programs. |
| 26 | The start screens say "GTA Hoogland" as plain text, the project is still called Hoogland City | Asked for by the user. GTA is a trademark of somebody else: change `GAME_TITLE` in `i18n/nl.po` before publishing the game. The project name also sets the folder of the saved games. |
| 29 | Four shops carry their real names (AH, Aldi, Nettorama, 't Toetje) as plain text | Asked for by the user, against the rule of no real brands. No logos or house styles. Remove the names before the game is made public. |
| 30 | Ali and police officer Robert are real people in the game | Asked for by the user. Always friendly and capable, Robert cannot be hurt. Ask their permission. |
| 31 | A robbery is aiming at the till, nobody can be shot | Keeps the tone light. The air rifle only fires at rats and cans. |
| 32 | The scooter stands on four hidden wheels and never falls | Stable and fun on a keyboard. What you see has two wheels and leans. |
| 33 | Building looks may come from street photos (Mapillary, CC-BY-SA) as reference only | No photo is part of the game. Google Street View is not used: its terms forbid making content from it. |
| 34 | Building looks live in `tools/mapgen/data/building_looks.json`, keyed by BAG id; without an entry the year-based pick stays | Shop fronts get a plain band without text. The owner's own street view screenshots in `reference/` are reference only and are not in git or in the game. |
| 35 | Real business names of version 0.5 (two gyms, three bars, a cafetaria, a restaurant, two car garages) are shown as plain text at the owner's request | Deviation from "no real brands". No logos. They must go before the game is published. "Spa" became "Bronwater". |
| 36 | The gym above the building market stands at Hamseweg 2A | Number 2 is not in the address register. |
| 37 | Alcohol is played for laughs and has a price: refused from 8 glasses, lights out at 9, drunk driving is a crime | Keeps the tone light without rewarding it. |
| 38 | The air rifle sways a little at level 1, and cans stay at Roy's as a practice range | A level must change something, and level 5 must be reachable. |
| 39 | The spade comes from a fictional gardener at the allotments, the restaurant owner is fictional and shown as "Eigenaar" | No friend or real person is needed for these missions. |
| 28 | The installer is our own C# program, built with the compiler that is part of Windows | No download or install needed. It is not signed, so Windows SmartScreen warns. |
| 27 | Only fictional residents can be punched, never friends or children, and the air rifle only works on rats and cans | Friends are real people. |
| 40 | The game starts on 1 January 2027 instead of "day 1" | Asked for by the user. |
| 41 | Willem trains with the hero only when the hero is not Jurn himself; "came by bike" means the own bike within 30 m of the shop door | Willem is the nickname of Jurn. A radius is simpler than tracking the whole ride. |
| 42 | The bike shop is a place to enter but not a shop with a counter; it carries its real name as plain text | Only Willem works there. The name was asked for by the user, no logo. |
| 43 | Rick's app opens closed shops, plays the police radio and lowers the wanted level; Kenn invites for beer and smoked salmon; the hero can smoke | Asked for by the user, against the rule that friends get no invented facts about crime or drink. It stays light: no violence, an alarm that can go wrong, and smoking costs health. |
| 44 | "Esso" is the real name of the manned station as plain text with neutral colours; the unmanned one has the made-up name "Tankpunt" | Asked for by the user. No logo. The name must go before the game is published. |
| 45 | When the hero is the friend who must be called, another friend helps (`if_hero`); Esmee plays chess when the hero is Rick, Alesha hosts when the hero is Kenn | Nobody can call or visit themselves. |
| 46 | The phone does not pause the game; it takes the key bindings of the game actions while it is out | Messages and the alarm must go on. No change to the player was needed. |
| 47 | The chess board pauses the tree and the computer thinks spread over frames, without a thread | Same as the shop menus; no thread problems. |
| 48 | While a mission runs every shop is open, and an unseen break-in is no crime | A mission may never become impossible. The police rules stay "seen or not". |
| 49 | The item name of cigarettes is in `prices.json`, like the other goods, not in `nl.po` | Follows the existing goods. |
| 50 | The navigation HUD uses canvas layer 2; a car facing the wrong way in a one-way street still gets a route | It must sit above the minimap, and no route is worse than a strange one. |
| 51 | The action menu opens with F, not with E, and the old keys keep working | E is used by nearly every system for what is in front of the hero, also held down for work. The help list only shows the main keys now; the controller eats through the menu. |
| 52 | Players start `HooglandLauncher.exe`; it installs a newer GitHub release first and otherwise starts the installed game within seconds | The game must always start the latest released version. Releases, not `main`, are what players get; offline or a failed update still starts the game. |
| 53 | Only what stands on Jorben's trailer is saved; a hitched traffic car is not | Asked for by the user. |
| 54 | Harry lies on the swim beach of the Vijver van Emiclaer as "Zwembad Hoogland" | The map data has no swimming pool in Hoogland. |
| 55 | The Glock never hurts anyone: street residents fall over and get up, everyone else blocks the shot; every shot is a crime | Keeps the cartoon tone of the air rifle. |
