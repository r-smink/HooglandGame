# Projectprompt voor Claude Code: "Hoogland City" (open-world game in GTA-stijl)

> Gebruik: zet dit bestand in de root van een lege projectmap als `SPEC.md` en zet de plattegrond in `reference/plattegrond.png`. Start Claude Code in die map en geef als eerste opdracht: "Lees SPEC.md volledig, maak een plan in plan mode en begin daarna met Milestone 0."

---

## 1. Rol en doel

Jij bent een senior game developer en technisch lead. Je bouwt samen met mij een **Windows-game (.exe)** in de stijl van GTA: een **third-person open-world game met free roam, auto's, voetgangers, politie, voorwerpen en missies**. Het spel speelt zich af in **Hoogland**, een dorp/wijk in de gemeente **Amersfoort**, provincie **Utrecht**, Nederland.

- Centrum van de wereld: **latitude 52.1872, longitude 5.3762**
- De wereld moet herkenbaar zijn voor mensen uit Hoogland: echte straten, de echte ligging van wegen, water, polder, wijken en landmarks, gebaseerd op echte kaartdata.
- **Primaire gamemodus is free roam.** Alles draait om rondrijden, rondlopen, auto's stelen/instappen, chaos veroorzaken, politie ontwijken en de wereld verkennen. Missies zijn secundair en komen bovenop een werkende sandbox.
- Werktitel: **"Hoogland City"** (makkelijk aan te passen via één config-waarde).

Realistische scope: dit is geen GTA 6 met honderden ontwikkelaars. Het doel is een **speelbare, stabiele, leuke vertical slice** die stap voor stap groeit. Kies altijd voor "werkt en voelt goed" boven "veel features half af".

---

## 2. Werkwijze (verplicht voor jou als Claude Code)

1. **Lees eerst dit hele document.** Maak daarna in plan mode een technisch plan en een mappenstructuur. Leg aannames vast in `docs/DECISIONS.md`.
2. Maak een **`CLAUDE.md`** in de root met: projectdoel in 5 regels, tech stack, build/run/test-commando's, codeconventies en de huidige milestone. Houd dit bestand actueel.
3. Werk **milestone voor milestone** (zie sectie 20). Begin pas aan de volgende milestone als alle acceptatiecriteria van de huidige gehaald zijn.
4. Initialiseer **git**. Commit na elk afgerond onderdeel met een duidelijke commit message. Gebruik `.gitignore` voor Godot (`.godot/`, exports, cache) en Python (`__pycache__`, `.venv`).
5. **Verifieer je eigen werk**: draai de headless tests, start het project headless om parse-errors te vinden (`godot --headless --quit` of `--check-only` per script) en los alle errors en warnings op voordat je een milestone afsluit.
6. Houd een **`docs/PROGRESS.md`** bij: wat is af, wat niet, bekende bugs, volgende stap.
7. Vraag mij alleen iets als een keuze echt niet terug te draaien is of als je iets nodig hebt dat jij niet kunt maken (bijvoorbeeld 3D-modellen kopen). Neem anders zelf de meest logische beslissing en noteer die in `DECISIONS.md`.
8. Schrijf **code, bestandsnamen en comments in het Engels**. UI-teksten in het spel zijn **Nederlands** (met een i18n-structuur zodat Engels later kan).
9. Gebruik **geen em-dashes of en-dashes** in teksten, comments of UI. Gebruik altijd een gewoon streepje `-`.

---

## 3. Tech stack

- **Engine: Godot 4.x (laatste stabiele versie), GDScript.**
  Reden: alle scènes en scripts zijn tekstbestanden (`.tscn`, `.tres`, `.gd`), dus jij kunt alles zelf schrijven, lezen en debuggen zonder editor-klikwerk. Godot exporteert naar Windows `.exe`. Gebruik **Jolt Physics** als physics engine als die in de gekozen versie beschikbaar is (stabieler voor voertuigen en veel rigid bodies).
- **Kaartpipeline: Python 3.11+** in `tools/mapgen/` met o.a. `requests`, `shapely`, `pyproj`, `numpy`, `trimesh` (of eigen mesh-export), `Pillow`. Afhankelijkheden in `tools/mapgen/requirements.txt`.
- **Build:** een script `tools/build_windows.ps1` (en `.sh`-variant) dat de Windows export maakt met een `export_presets.cfg`.
- **Tests:** GUT (Godot Unit Test) of gdUnit4 voor GDScript, `pytest` voor de kaartpipeline.
- **Doel-hardware:** midrange gaming laptop/pc (bijv. GTX 1660 / RTX 3050, 16 GB RAM). Doel: **60 fps op 1080p** op medium settings.

---

## 4. De wereld: Hoogland op basis van echte kaartdata

### 4.1 Gebied
Gebruik als bounding box (verifieer en verruim waar nodig zodat alles hieronder erin valt):

- **Zuid 52.168, West 5.340, Noord 52.205, Oost 5.410**

Het gebied moet in elk geval bevatten (zie `reference/plattegrond.png`):

- **Hoogland** (dorpskern en woonwijken ten oosten van de Bunschoterstraat)
- **Hoogland-West** en de polder met boerderijen en lintbebouwing
- **Zeldert** (noordwest)
- **Nieuwland** (noordoost, met woonwijk, sportvelden en Waterdreef)
- **Schothorst-Noord** en **Schothorst-Zuid** (zuidoost) en **Landgoed Schothorst**
- **Coelhorst** (natuurgebied/park in het zuidwesten, met Melksteeg)
- **Vliegerveld** (groengebied ten zuidoosten van Hoogland)
- **RWZI Amersfoort** (waterzuivering, zuiden) en het bedrijventerrein ten zuidoosten daarvan
- De rivier **de Eem** (zuidwest, met dijk/fietspad) en de **Malewetering** (dwars door het gebied)
- De spoorlijn in het zuidwesten en een stukje **A1** in het noordoosten (als rand van de wereld)

### 4.2 Hoofdwegen (moeten exact kloppen qua ligging)
- **Bunschoterstraat / N199** (de grote noord-zuidas, ook zuidelijk richting Amersfoort)
- **Rondweg Noord**
- **Hamseweg**, **Zevenhuizerstraat**, **Bieshaarlaan**, **Waterdreef**
- Alle overige straten, fietspaden, landwegen en rotondes uit OpenStreetMap

### 4.3 Databronnen
1. **OpenStreetMap via de Overpass API** (primair): wegen (`highway=*` incl. `cycleway`, `footway`, `service`), gebouwen (`building=*`, met `building:levels` en `height` waar aanwezig), water (`natural=water`, `waterway=*`), landgebruik (`landuse`, `leisure`, `natural`), bomen (`natural=tree`, `tree_row`), straatverlichting, verkeerslichten (`highway=traffic_signals`), rotondes (`junction=roundabout`), bushaltes, parkeerplaatsen, sportvelden, kerken, scholen, winkels (alleen als categorie, zie sectie 17).
2. **3D BAG (3dbag.nl)**: echte gebouwhoogtes en dakvormen in Nederland. Gebruik dit om gebouwhoogtes te verbeteren waar OSM geen hoogte heeft. Als de download/API niet bereikbaar is, val terug op `building:levels * 3 m` of een default per gebouwtype (woning 8-9 m met schuin dak, schuur 6 m, flat 12-15 m).
3. **AHN (Actueel Hoogtebestand Nederland)**: optioneel voor subtiele hoogteverschillen (dijken langs de Eem, taluds van de N199). Hoogland is vlak; dijken en taluds zijn belangrijker dan algemeen terrein.

Cache alle ruwe downloads in `tools/mapgen/cache/` zodat de pipeline offline opnieuw kan draaien. Als jij zelf geen netwerktoegang hebt tot deze bronnen, schrijf dan de downloadscripts en vraag mij om ze te draaien.

### 4.4 Projectie en schaal
- Projecteer naar **RD New (EPSG:28992)**: meters, Nederlands stelsel, ideaal voor dit gebied.
- Zet de oorsprong (0,0,0) van de game-wereld op het centrumpunt 52.1872 / 5.3762. 1 Godot-eenheid = 1 meter.
- De wereld mag **1:1 schaal** zijn. Als blijkt dat de polder te leeg/saai rijdt, maak dan een config-optie om polderafstanden te comprimeren, maar houd de dorpskern 1:1.

### 4.5 Mapgen-pipeline (`tools/mapgen/`)
Bouw een herhaalbare pipeline: `python -m mapgen build --bbox ... --out ../../game/world/generated/`

Stappen:
1. **Download** OSM (Overpass), 3D BAG, optioneel AHN -> cache.
2. **Parse en schoonmaken**: dubbele nodes, kapotte polygonen (shapely `make_valid`), wegen splitsen op kruispunten.
3. **Wegennetwerk**: bouw een graaf (nodes = kruispunten, edges = wegsegmenten) met per edge: type, aantal rijstroken, eenrichting, maxsnelheid, fietspad ja/nee. Breedtes per type (bijv. N199 2x2 rijstroken met middenberm, woonstraat 5-6 m, fietspad 2-3 m in rood asfalt, landweg 3-4 m).
4. **Wegmeshes**: genereer wegdek met correcte UV's, stoepranden, wegmarkering (onderbroken/doorgetrokken strepen, haaientanden, zebrapaden), kruispunt-meshes en **rotondes**. Fietspaden krijgen het typisch Nederlandse **rode asfalt**.
5. **Gebouwen**: extrudeer footprints naar hoogte, voeg daken toe (schuine zadeldaken voor rijtjeshuizen en boerderijen, platte daken voor flats en bedrijfspanden). Ramen via texture/trim sheet. Variatie in baksteenkleur. Gebouwen zijn **niet betreedbaar** (behalve later een paar speciale interieurs).
6. **Water**: Eem, Malewetering, sloten in de polder en vijvers als watervlakken met shader. Sloten zijn diep genoeg om in te rijden (klassieke "auto in de sloot"-momenten).
7. **Landgebruik**: grasland/weiland, akkers, parken, sportvelden, bos (Coelhorst, Landgoed Schothorst) met instanced bomen en struiken (MultiMesh).
8. **Straatmeubilair**: lantaarnpalen, verkeersborden, verkeerslichten, bankjes, prullenbakken, fietsenrekken, hekken, bushokjes, ondergrondse containers. Plaats regel-gebaseerd langs wegen.
9. **Navigatiedata**: export van het wegennetwerk als JSON (voor verkeers-AI en GPS), voetpaden/stoepen als netwerk voor voetgangers, en NavigationMesh-regio's per chunk.
10. **Chunking**: knip de wereld in tegels (bijv. 256 x 256 m). Per chunk een `.tscn` met meshes, colliders en LOD-varianten.
11. **Minimap-render**: genereer een 2D-kaartafbeelding (stijl zoals GTA-minimap: donkere achtergrond, grijze wegen, blauw water, groene parken) voor HUD en pauze-kaart.
12. **Validatie**: `pytest`-tests die controleren dat de Bunschoterstraat, Rondweg Noord, Hamseweg en de Eem in de output zitten, dat er geen gaten in het wegennet zijn en dat alle chunks laden.

### 4.6 Herkenbaarheid boven fotorealisme
Visuele stijl: **gestileerd-realistisch** (denk aan een mix van GTA V en een lichte low-poly stijl). Herkenbaarheid komt uit de **juiste plattegrond, wegverloop, typisch Nederlandse elementen** (rijtjeshuizen met baksteen, rode fietspaden, sloten, weilanden met koeien, lantaarnpalen, verkeersdrempels, rotondes, fietsers overal) en een paar **handmatig verbeterde landmarks** (zie sectie 15).

---

## 5. Speler (on foot)

- Third-person character controller (`CharacterBody3D`) met een soepele **follow-camera** (spring arm, collision, muis/controller, zoom-niveaus).
- Lopen, **sprinten** (met stamina), springen, hurken, over lage objecten klimmen (vault), vallen met ragdoll bij grote hoogte of aanrijding.
- **Zwemmen** in de Eem, Malewetering en sloten.
- Interactie-systeem: contextuele prompt ("E - Instappen", "E - Oppakken").
- Health en armor, respawn bij het "ziekenhuis-equivalent" (fictief medisch centrum in Amersfoort-richting) met geldboete, net als GTA.
- Animaties: gebruik gratis/CC0 rigged characters (bijv. Quaternius, Kenney, Mixamo-compatibel als ik dat aanlever). Zet een **AnimationTree** op met blend spaces (idle/walk/run), jump, fall, swim, enter/exit vehicle.
- Ondersteun **toetsenbord + muis en Xbox-controller**, met volledig herdefinieerbare keybindings.

---

## 6. Voertuigen (kernfeature)

### 6.1 Rijden
- Gebruik `VehicleBody3D` (of een eigen raycast-vehicle als dat beter rijdt). Rijgedrag: **arcade, GTA-achtig**: makkelijk te besturen, leuk driften met handrem, niet te realistisch.
- Per voertuig een **data-resource** (`.tres`) met: massa, motorkracht, topsnelheid, grip, ophanging, remkracht, schadegevoeligheid, aantal stoelen, radio ja/nee.
- **Instappen** (deur open-animatie, of simpel teleport + fade in de eerste versie), **uitstappen**, **auto stelen** (bestuurder eruit trekken; bestuurder vlucht of wordt boos), uit een rijdende auto springen.
- **Camera**: third-person chase cam met snelheidsgevoelige FOV, optioneel first-person/bumper cam.
- **Schade**: visuele schade (deuken via vertex-deformatie of losse onderdelen), rook bij veel schade, brand en explosie bij totale schade. Ruiten breken.
- **Auto in de sloot**: water laat de motor afslaan en de auto langzaam zinken.

### 6.2 Voertuigtypes (allemaal **fictieve merken en modellen**, zie sectie 17)
- Compacte hatchback (de klassieke Nederlandse "boodschappenauto")
- Middenklasse stationwagen
- Elektrische auto (stil, snelle acceleratie)
- SUV
- Bestelbus (bezorgdienst-stijl)
- Sportauto (zeldzaam, beloning)
- **Tractor** en een **trekker met aanhanger** (polder!), langzaam maar duwt alles weg
- **Scooter/brommer** en **fiets** (fietsen moet echt goed voelen, het is Nederland)
- Stadsbus (rijdt een vaste lijn langs bushaltes)
- **Politieauto**, ambulance, brandweerwagen
- Vuilniswagen

### 6.3 Extra's
- **Radio** met een paar fictieve zenders (placeholder-muziek die rechtenvrij is, plus gegenereerde DJ-tekstjes als tekst/TTS-placeholder).
- Toeteren, koplampen (automatisch 's nachts), richtingaanwijzers bij AI.
- **Parkeren en spawns**: geparkeerde auto's op parkeervakken uit OSM en langs woonstraten. Een eigen garage voor de speler waar opgeslagen auto's bewaard blijven.

---

## 7. Verkeers-AI

- AI-auto's volgen het **wegennetwerk uit de mapgen** (lane graph met rijstroken en richtingen).
- Gedrag: rijbaan houden, afstand houden, remmen voor obstakels/speler, **verkeerslichten** respecteren, **rotondes** correct nemen, **voorrang van rechts** op gelijkwaardige kruispunten, uitwijken, toeteren bij blokkade.
- Reactie op de speler: schrikken, uitwijken, wegrijden bij geweld, achtervolgen/bellen politie (koppeling met wanted-systeem).
- **Fietsers** als aparte AI op fietspaden (veel fietsers in de dorpskern en op Bunschoterstraat-fietspaden).
- **Population density**: spawn/despawn rond de speler (bijv. radius 150-250 m, buiten beeld), dichtheid afhankelijk van tijd van de dag en gebied (dorpskern druk, polder rustig).
- Performance: AI ver weg simpel simuleren (of niet), dichtbij volledige physics. Doel: 40+ actieve voertuigen zonder fps-drop.

---

## 8. Voetgangers (NPC's)

- Lopen over stoepen/voetpaden (navigatienetwerk uit mapgen), steken over bij zebrapaden.
- Variatie in uiterlijk (kleur, kleding, lengte), simpele dagelijkse routines (wandelen, hond uitlaten, bij bushalte wachten, op bankje zitten).
- Reacties: schrikken, wegrennen, terugvechten (sommigen), politie bellen, ragdoll bij aanrijding.
- **Geen echte, bestaande personen** (sectie 17).

---

## 9. Politie en wanted-systeem

- **1 tot 5 sterren**, net als GTA.
  - 1 ster: één politieauto zoekt je.
  - 2-3 sterren: meerdere eenheden, wegversperringen op de N199 en Rondweg Noord.
  - 4-5 sterren: zware inzet, helikopter met zoeklicht.
- Misdrijven verhogen het level (auto stelen gezien, aanrijden, geweld, door rood rijden voor de neus van politie).
- **Zoekgebied** (cirkel op minimap); buiten zicht blijven laat sterren dalen. Spuitwerkplaats (fictief garagebedrijf) om sterren kwijt te raken tegen betaling.
- Politie-AI: achtervolgen, klemrijden (PIT), uitstappen en te voet volgen, arresteren (speler "busted": geld en wapens kwijt, respawn bij politiebureau).

---

## 10. Combat en wapens

- Standaard GTA-achtig niveau, niet extreem gewelddadig: geen gore, geen bloedplassen-overdaad. Optie in de settings om bloed volledig uit te zetten.
- Vuisten, een paar slagwapens (honkbalknuppel, ...), een paar vuurwapens (pistool, SMG, shotgun) via een **wapenwiel**.
- Third-person richten met over-the-shoulder camera, lock-on optioneel voor controller.
- Hitscan voor vuurwapens, impact op physics-objecten en voertuigen.
- Wapens zijn data-driven (`.tres`): schade, vuursnelheid, magazijn, bereik, geluid.

---

## 11. Voorwerpen, props en economie

- **Physics props**: pionnen, vuilnisbakken, bankjes, hekken, kliko's, hooibalen, fietsen in rekken, brievenbussen, lantaarnpalen die omvallen. Gebruik pooling en slaapstand voor rigid bodies.
- **Pickups**: geld, health packs, armor, wapens, munitie, verzamelobjecten.
- **Verzamelobjecten** verspreid over Hoogland (bijv. 50 verstopte "Hooglandse kaasjes" of molen-miniaturen) met een teller in het pauzemenu.
- **Geld**: verdien met missies en activiteiten, besteed aan auto's, kleding (simpel), wapens, spuitwerkplaats, een eigen woning/garage.
- **Inventory**: simpel (wapens, geld, sleutels van eigen voertuigen).

---

## 12. Missies en activiteiten (secundair, na werkende free roam)

### 12.1 Missie-framework
- **Data-driven**: missies in JSON/`.tres` met stappen (ga naar locatie, stap in voertuig, achtervolg, lever af, ontsnap aan politie, verzamel X), triggers, dialoogteksten, beloning, fail-condities.
- Missie-markers op de kaart, start via een trigger-cirkel, cutscene-light (camera-shot + ondertitels).
- Checkpoints, herstart na falen.

### 12.2 Voorbeeldmissies (eerste set, fictieve personages)
1. **"Eerste rit"**: tutorial, haal een auto op in Hoogland-centrum en breng hem naar de garage zonder schade.
2. **"Polderroute"**: lever een busje af in Zeldert binnen tijdslimiet, alleen via landwegen.
3. **"Rondweg Rush"**: ontsnap aan 3 sterren via de Rondweg Noord en verdwijn in Nieuwland.
4. **"De Eemdijk"**: achtervolging op scooters over het dijkpad langs de Eem.
5. **"Tractor Trouble"**: steel een tractor en sleep een aanhanger naar Coelhorst.

### 12.3 Side activities
- Taxi/bezorg-ritjes (bezorg pakketjes of pizza's door de wijk).
- Straatraces met checkpoints (o.a. N199, rondje Vliegerveld).
- **Tractorrace** door de polder.
- **Fietsrace** over fietspaden.
- Stunt-jumps (schansen bij taluds en dijken).

---

## 13. Dag/nacht en weer

- **Dag/nacht-cyclus** (bijv. 1 game-dag = 48 minuten real time, instelbaar), zon/maan, sterrenhemel, straatverlichting en ramen die 's avonds aangaan.
- **Nederlands weer**: zon, bewolkt, **regen** (natte wegen met reflecties, minder grip), **mist** over de polder in de ochtend, harde wind. Weer wisselt geleidelijk.
- Verkeersdichtheid en NPC-gedrag afhankelijk van tijd (spits, rustige nacht).

---

## 14. UI en HUD

- **Minimap** (rond, roteert met de speler) op basis van de gegenereerde kaartrender, met blips voor missies, politie, voertuigen, winkels, verzamelobjecten.
- **Grote kaart** in het pauzemenu met pan/zoom, legenda, en **waypoint zetten** met **GPS-route** (A* over het wegennetwerk, route-lijn op minimap en kaart).
- Wanted-sterren, health/armor, geld, wapen + munitie, snelheidsmeter in voertuigen, radiozender-naam, straatnaam + wijk bij het oversteken van wijkgrenzen (bijv. "Bunschoterstraat - Hoogland").
- **Telefoon** (simpel): contacten (missiegevers), berichten, opslaan, GPS.
- **Hoofdmenu, pauzemenu, settings** (graphics presets, resolutie, fullscreen, vsync, render distance, verkeersdichtheid, audio-volumes, keybindings, controller, taal, bloed aan/uit).
- Laadscherm met tips en een still van Hoogland.

---

## 15. Landmarks (handmatige polish na de procedurele basis)

Maak een systeem waarmee specifieke OSM-gebouwen/locaties vervangen kunnen worden door handgemaakte of verbeterde versies (`game/world/landmarks/` met koppeling op OSM-id). Kandidaten (verifieer in OSM wat er werkelijk staat en kies er 5-8):
- De dorpskern van Hoogland met kerk en winkelcentrum-gebied
- De Bunschoterstraat/N199 met de kruising Rondweg Noord
- Boerderijen en lintbebouwing in Hoogland-West en Zeldert
- Landgoed Schothorst
- De RWZI Amersfoort (herkenbare ronde bezinktanks)
- De Eemdijk en de brug(gen) over de Eem
- Sportvelden in Nieuwland/Hoogland
- Bedrijventerrein in het zuiden (goed voor achtervolgingen en een spuitwerkplaats)

Gebruik voor landmarks **fictieve namen/bordjes** waar het gaat om bedrijven en merken.

---

## 16. Audio

- Motorgeluid per voertuigklasse (pitch op toerental), banden piepen, botsingen, sirenes, toeters.
- Ambient: vogels/koeien in de polder, dorpsgeluiden in de kern, regen en wind.
- 3D-audio met afstandsdemping. Gebruik rechtenvrije of CC0-geluiden (bijv. van freesound.org met CC0-licentie, Kenney audio packs) en documenteer licenties in `CREDITS.md`.

---

## 17. Juridisch en inhoud (verplicht)

- **Geen echte merknamen of logo's**: alle automerken, winkels, supermarkten, tankstations en bedrijven krijgen **fictieve parodie-namen** (GTA-stijl). Straatnamen en plaatsnamen mogen wel echt zijn.
- **Geen echte, herkenbare personen** (geen bekende Amersfoorters, politici of bewoners).
- **OpenStreetMap-attributie**: "Kaartdata © OpenStreetMap-bijdragers, ODbL" in credits en laadscherm. Documenteer alle databronnen en licenties (OSM, 3D BAG, AHN, assets) in `CREDITS.md`.
- Alleen assets met licentie die commercieel/vrij gebruik toestaat (CC0 of vergelijkbaar), tenzij ik andere aanlever.

---

## 18. Opslaan, performance en techniek

### Save/load
- Meerdere save slots (JSON in `user://saves/`): positie, geld, missievoortgang, verzamelobjecten, eigen voertuigen, statistieken, tijd/weer. Autosave na missies.

### Performance
- **World streaming**: chunks rond de speler laden/ontladen in een achtergrondthread (`ResourceLoader.load_threaded_request`).
- **LOD**: Godot visibility ranges/HLOD per chunk, impostors of versimpelde blokken voor verre gebouwen.
- **MultiMesh** voor bomen, gras, lantaarnpalen, hekken.
- **Occlusion culling** in de dorpskern.
- Object pooling voor NPC's, voertuigen, kogels, effecten.
- Een **debug-overlay** (F3): fps, frametime, aantal actieve AI, geladen chunks, draw calls, geheugen.
- Een **debug-menu** (F1): voertuig spawnen, wapens krijgen, teleporteren naar landmarks, tijd/weer zetten, wanted-level zetten, god mode. Alleen in debug builds.

### Architectuur
- Autoloads (singletons) voor: `GameState`, `WorldStreamer`, `TrafficManager`, `PedManager`, `WantedSystem`, `MissionManager`, `SaveSystem`, `AudioManager`, `TimeWeather`, `InputSettings`.
- Communicatie via signals / een eenvoudige event bus, geen spaghetti-referenties.
- Alles wat getallen bevat (voertuigen, wapens, missies, spawn-regels) is **data-driven** en tweakbaar zonder code aan te passen.

---

## 19. Projectstructuur (voorstel, pas aan waar logisch)

```
/SPEC.md
/CLAUDE.md
/CREDITS.md
/docs/ (DECISIONS.md, PROGRESS.md, ARCHITECTURE.md)
/reference/plattegrond.png
/tools/mapgen/ (Python pipeline + tests + cache)
/tools/build_windows.ps1
/game/ (Godot-project, project.godot)
  /autoload/
  /player/
  /vehicles/ (scripts, scenes, data/*.tres)
  /ai/ (traffic, peds, police)
  /weapons/
  /props/
  /missions/ (framework + data)
  /ui/ (hud, minimap, map, phone, menus)
  /world/ (generated/ chunks, landmarks/, materials/, shaders/)
  /audio/
  /assets/ (models, textures, met licentie-info)
  /tests/
```

---

## 20. Milestones en acceptatiecriteria

**M0 - Setup**
- Godot-project, git, `CLAUDE.md`, mappenstructuur, testframework, Windows export preset, build-script.
- Klaar als: een lege scène als `.exe` exporteert en draait, en tests groen zijn.

**M1 - Greybox speler en voertuig**
- Testlevel (plat vlak met blokken en een paar wegen). Third-person speler, camera, sprint/jump, één bestuurbare auto met in/uitstappen.
- Klaar als: rondlopen en rijden goed voelt (arcade), 60+ fps.

**M2 - Kaartpipeline v1**
- Python pipeline downloadt OSM voor de bbox, genereert wegen (vlakke strips), gebouwblokken op juiste hoogte, water en groen, in chunks. Minimap-render.
- Klaar als: ik in Hoogland rondrijd en de Bunschoterstraat, Rondweg Noord, Hamseweg, Malewetering en Eem herken op de juiste plek, en de minimap klopt met `reference/plattegrond.png`.

**M3 - Wereld visueel v2**
- Kruispunten, rotondes, stoepen, rode fietspaden, wegmarkering, daken, gevel-textures, bomen, straatmeubilair, sloten, dijken. World streaming en LOD.
- Klaar als: het herkenbaar Nederlands oogt en stabiel 60 fps draait over de hele kaart.

**M4 - Voertuigen compleet**
- 6+ voertuigtypes incl. fiets, scooter en tractor. Schade, water, radio, carjacking, geparkeerde auto's.

**M5 - Verkeer en voetgangers**
- Verkeers-AI met verkeerslichten, rotondes en voorrang, fietsers, voetgangers met reacties, dynamische spawning.

**M6 - Politie en combat**
- Wanted 1-5 sterren, achtervolgingen, wegversperringen, helikopter, arrestatie, wapenwiel, combat, busted/wasted-flow.

**M7 - HUD, kaart, GPS, menu's, save/load**
- Volledige HUD, grote kaart met waypoints en GPS-route, telefoon, settings, save slots.

**M8 - Dag/nacht en weer, audio-pass**

**M9 - Missies en activiteiten**
- Missie-framework + de 5 voorbeeldmissies + minimaal 3 side activities + verzamelobjecten.

**M10 - Polish en release build**
- Landmarks, bugfixes, performance-pass, credits, installer of zip voor Windows, korte handleiding (`README.md`).

Na elke milestone: update `PROGRESS.md`, maak een commit met tag `m<nummer>`, en geef mij een korte samenvatting met wat ik moet testen en hoe ik het start.

---

## 21. Testen en kwaliteit

- Unit tests voor: GPS-routing, wanted-systeem logica, save/load round-trip, missie-state machine, voertuig-data laden, mapgen-geometrie.
- Een **automatische smoke test**: headless de wereld laden, speler op 10 vaste punten teleporteren (centrum Hoogland, Zeldert, Nieuwland, Schothorst, Coelhorst, RWZI, Eemdijk, Vliegerveld, N199 noord, N199 zuid) en controleren dat chunks laden en er grond onder de speler is.
- Geen GDScript-warnings in de output bij een normale run.
- Bij twijfel over rijgevoel of gameplay: maak het instelbaar en vraag mij om te testen.

---

## 22. Assets

- Je kunt zelf geen goede 3D-modellen tekenen. Gebruik daarom in M1 tot en met M3 **greybox/primitieven en procedurele meshes**, en daarna gratis CC0-packs (bijv. Kenney, Quaternius, Poly Haven voor textures/HDRI's).
- Als ik zelf assets aanlever in `game/assets/incoming/`, integreer die en update `CREDITS.md`.
- Houd een lijst bij in `docs/ASSET_WISHLIST.md` van modellen die de game het meest zouden verbeteren, zodat ik die gericht kan zoeken of kopen.

---

## 23. Eerste opdracht

1. Lees dit document en `reference/plattegrond.png`.
2. Maak in plan mode: architectuuroverzicht, mappenstructuur, risico's (grootste: kaartpipeline en verkeers-AI) en hoe je die afvangt.
3. Voer daarna **M0** en **M1** uit, test, commit, en rapporteer kort wat ik kan starten en testen.
