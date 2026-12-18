# Hoogland City - nieuwe verhaallijn (ontwerp v2)

Dit is het ontwerp voor de aangepaste verhaallijn. Het is nog **niet gebouwd**: `STORYLINE.md` beschrijft wat nu in het
spel zit en wordt gegenereerd uit `game/missions/data/`. Zodra deze versie gebouwd is, draaien we `storyline.py`
opnieuw en vervalt dit document.

## 0. Wat verandert er, in het kort

| Onderwerp | Nu | Nieuw |
|---|---|---|
| Het feest | Hooglandse Boerendag, een dag, op de feestwei bij de boerderij | **Dorpsfeest Hoogland**: een heel weekend feesten en drinken in een grote feesttent op het veld bij Park Schothorst-Noord |
| De held | Boone, of een van de acht vrienden | **Alleen de acht vrienden** zijn speelbaar. Boone heet nu **Boer Henk** en is geen speler meer |
| Boer Henk | - | Woont op de boerderij aan de Droevendalsesteeg en geeft de speler opdrachten. Alles wat "Boone zelf" deed, doet de speler nu voor Henk |
| De scooter | Ali geeft een werkende scooter | Ali geeft een **kapotte 180cc scooter** die in de tuin van de speler komt te staan. 5 onderdelen ontbreken en hij moet nog worden afgesteld |
| De tegenstander | Diederik van projectontwikkelaar Grijpstaal Vastgoed wil elf distributiehallen | **Gladde Diederik is gemeenteraadslid van Amersfoort** en wil in Hoogland-West een islamitische begraafplaats en windmolens plaatsen |
| Hoofddoel | Hoogland-West redden | **Hoogland-West behouden en zorgen dat het Dorpsfeest Hoogland doorgaat** |
| Slot | Op de Boerendag het Dorpsbriefje voorlezen | Missie op de voorlaatste plek: **avond 1 beveiliging** met Willem en Robert. De laatste missie: **avond 2 feesten en drinken** |
| Aantal verhaalmissies | 23 | 30 |

## 1. Het feestterrein

- Plek: het veld bij Park Schothorst-Noord, 52.182791 N, 5.385838 O. In spelcoördinaten ongeveer **x = 658, z = 490**
  (omgerekend vanaf de oorsprong 52.1872 / 5.3762, nog controleren met de mapgen).
- Uiterlijk (zie `reference/feesttent.jpg`):
  - een grote paarse circustent met vier punten en vlaggetjes op de toppen, in het midden van het veld
  - een kleinere tent met gekleurde banen (rood, geel, blauw), en een witte tent als bar of overkapping
  - een toegangspoort met rood-wit geblokte palen en een rood spandoek boven de ingang
  - rijen picknicktafels en partytentjes in rood, blauw en wit, verspreid over het gras
  - foodtrucks, cateringwagens en containers langs de rand, een parasol in geel en blauw
  - dranghekken en blauwe hekwerkdoeken rondom, een tweede poort als uitgang
  - bomen rondom, grasveld dat aan de randen nog groen is en in het midden geel en platgelopen
- Geen echte merknamen op de wagens (huisregel). Wel verzonnen namen zoals "Feestverhuur Hoogland" of "Catering 't Toetje".
- Het terrein staat er pas na de missie *De avond ervoor* (zie hoofdstuk 5). Daarvoor is het een gewoon grasveld.

## 2. Boer Henk en de speelbare helden

- Boone verdwijnt uit het scherm voor het kiezen van een held. Bij een nieuw spel kies je een van de acht vrienden:
  Jorrit, Wouter, Rick, Jurn, Colin, Roy, Kenn of Mitch. Je woont op je eigen adres.
- **Boer Henk** is de neef van ome Teun en neemt diens boerderij aan de Droevendalsesteeg over. Hij is een NPC met een
  vaste plek op het erf (overdag) en in de keuken van de boerderij ('s avonds). Hij is eerlijk, een beetje koppig en
  kan alles behalve om hulp vragen.
- Alle missies waar nu "Boone zelf" of "Briefje van ome Teun" als gever staat, krijgen **Boer Henk** als gever.
- Boerenwerk (melken, maaien, oogsten, tanken voor Annie) doet de speler voor Henk. De opbrengst gaat naar de speler:
  "Jij doet het werk, jij krijgt de centen. Ik heb de koeien al."
- Teksten met "Boone" worden "Henk" als het over de boer gaat, of de naam van de held als het over de speler gaat.
- De vervanging van een vriend die zelf de held is werkt al voor belstappen. Nieuwe vervangingen staan in hoofdstuk 7.

## 3. De scooter van Ali (nieuwe keten `scooter`)

**Start.** Na *Warm bezorgd* (`story_toetje`) zegt Ali: "Je hebt hem verdiend. Hij doet het alleen niet." Ali zet een
oude 180cc scooter in de tuin van de speler. Op de scooter staat een interactiepunt met een checklist van de 5
onderdelen. Zonder alle onderdelen start hij niet.

**De 5 onderdelen.** Colin (Kale) stuurt tijdens het verhaal berichten als hij een onderdeel heeft gevonden. Elk bericht
start een korte missie: onderdeel ophalen, terug naar de tuin, monteren met een minigame.

| Nr | Onderdeel | Bericht van Colin na | Waar ophalen | Montage-minigame |
|---|---|---|---|---|
| 1 | Bougie en kabel | `story_02` *De lange weg naar huis* | Bij Colin, Waterschorpioen | Draai de bougie vast: stop een draaiende pijl in het groene vak. Te vast is stuk, te los is opnieuw |
| 2 | Aandrijfriem | `story_06` *Oranje paaltjes* | Bij een verkoper op de Kraailandhof ("Ik zet hem bij de deur, niet aanbellen") | Leg de riem om de poelies: druk de toetsen in de goede volgorde voor de riem terugschiet |
| 3 | Carburateur | `story_10` *Rood goud* | Bij de sloperij op het industrieterrein in Isselt | Sluit de slangetjes aan: verbind gekleurde uiteinden met de goede aansluiting, met een timer |
| 4 | Uitlaat | `story_14` *Een schuur vol kwasten* | Bij Roy op De Bik ("Die lag nog in de schuur, niet vragen waarom") | Draai vier bouten kruislings vast in de goede volgorde |
| 5 | Voorband | `story_19` *Duizend krabbels* | Bij Colin, en hij is al opgepompt | Pomp de band op: houd de druk tussen twee streepjes, niet te veel |

- Elk onderdeel is een eigen missie (`scooter_01` t/m `scooter_05`), los van het verhaal, dus je kunt hem ook later doen.
  Het bericht van Colin komt wel op het genoemde moment.
- Na elke montage verandert de scooter zichtbaar: bougiekapje, riemdeksel, carburateur, nieuwe uitlaat, voorwiel.

**Afstellen (75% van het verhaal).** Pas als alle 5 onderdelen gemonteerd zijn en het verhaal bij missie 23 van de 30
is (`story_23` *De verkeerde kant op* klaar), komt er een missie vrij die je zelf moet starten: **bel Colin** via
Contacten. Colin stuurt hier geen bericht, de speler moet zelf het idee krijgen. De scooter heeft een hint op zijn
checklist: "Loopt, maar slecht. Iemand die er verstand van heeft moet hem afstellen."

- `scooter_06` *Laat Kale maar komen*: bel Colin, wacht bij de scooter tot hij er is (hij komt op de fiets), en stel
  samen af. Minigame afstellen: draai aan het stelschroefje en houd de naald van de toerenteller in het groene gebied
  terwijl het groene gebied langzaam verschuift. Colin geeft commentaar ("Hoor je dat? Zo klinkt een tevreden scooter").
- Beloning: de 180cc scooter rijdt, sneller dan de oude scooter. Hij staat voortaan in je tuin en is over te spuiten
  zoals elk voertuig.
- Is Colin de held, dan neemt **Roy** zijn rol over (berichten, ophalen en afstellen). Is Roy ook de vindplaats van
  onderdeel 4, dan komt dat onderdeel bij Colin vandaan, bij zijn eigen garage.

## 4. Diederik en het plan voor West

**Wie.** Diederik Grijpstaal, gemeenteraadslid van Amersfoort. Glad pak, glimlach, noemt de speler steeds bij de
verkeerde naam. Wil scoren met een groot plan "Groen en Rust in West": een rij windmolens en een islamitische
begraafplaats op het boerenland van Hoogland-West. De paaltjes in het gras van Henk zijn van de gemeente: "Plan West,
kavel 7".

**Toon (belangrijk).** De speler is nergens tegen een begraafplaats of tegen moslims. Het probleem is dat Diederik
alles over de hoofden van het dorp en van de moslimgemeenschap heen beslist, het op het land van boeren wil zetten en
het Dorpsfeest wil laten stoppen (want zonder Dorpsfeest geldt het Dorpsbriefje niet meer). In het verhaal is de
moslimgemeenschap een **bondgenoot**: ook zij zijn nooit gevraagd en willen geen begraafplaats die als breekijzer
tegen een dorpsfeest wordt gebruikt. Samen zoeken ze een betere plek. Zo blijft het een grappig dorpsverhaal over
bestuur en buren, zonder dat een groep de slechterik wordt.

**De nieuwe figuur.** Yusuf (verzonnen), voorzitter van een verzonnen moskeevereniging in Nieuwland. Rustig, droog,
houdt van goede koffie en heeft een hekel aan vergaderingen die te laat beginnen. Hij en Bep worden halverwege het
verhaal onverwachte vrienden.

**Het Dorpsbriefje.** Ooit is afgesproken dat Hoogland-West boerenland blijft zolang Hoogland elk jaar zijn Dorpsfeest
houdt. Diederik weet dat. Daarom probeert hij het feest te laten stoppen: geen vergunning, een inloopavond in hetzelfde
weekend, en twijfel over het origineel.

**De oplossing.** De begraafplaats krijgt samen met Yusuf een waardige plek naast een bestaande begraafplaats, de
windmolens komen langs het industrieterrein bij de snelweg. Diederik moet het plan voor West intrekken als het originele
Dorpsbriefje opduikt, met daaronder de naam van zijn eigen opa: Klaas Grijpstaal, melkveehouder.

## 5. De verhaalmissies in volgorde

30 verhaalmissies in zes hoofdstukken. De kolom "Was" geeft de missie uit de huidige versie die we aanpassen.
"Nieuw" is een nieuwe missie. Stappen gebruiken de bestaande soorten (praten, verzamelen, bezorgen, klussen, rijden,
race, bellen, betalen, melken, maaien, oogsten, tanken), behalve waar een nieuw spelletje genoemd staat.

### Hoofdstuk 1 - Welkom in Hoogland

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 1 | Een bankje en een brief | `story_01` | Ome Teun | Ome Teun zit op zijn bankje. Zijn neef Henk neemt de boerderij over en "kan alles, behalve om hulp vragen". Breng Henk de sleutels en een brief. |
| 2 | Vier wielen, geen fiets | `story_bike` | Gerard | Ongewijzigd: de fiets van Gerard, het spoor en Kevin. |
| 3 | Warm bezorgd | `story_toetje` | Ali | Bezorg twee bestellingen op de bezorgscooter van Ali. Beloning: de kapotte 180cc scooter in je tuin (zie hoofdstuk 3). |
| 4 | Ratten achter het huis | `rats_01` | Roy | Ongewijzigd: blikken, ratten, luchtbuks. |

### Hoofdstuk 2 - Boer Henk

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 5 | De lange weg naar huis | `story_02` | Ome Teun | Rij met de auto naar de boerderij aan de Droevendalsesteeg, met een stop bij Sjaan. Maak kennis met Henk en Emmer. Daarna stuurt Colin zijn eerste bericht over de scooter. |
| 6 | Grote schoonmaak | `story_03` | Boer Henk | Maak het erf toonbaar. Henk wijst, jij veegt. |
| 7 | Dorst | `story_04` | Boer Henk | Tank bij Peut voor de auto en voor trekker Annie. |
| 8 | Bertha, Bertha en Bertha | `story_05` | Boer Henk | Henk leert je melken en maaien. Je verdient je eerste boerengeld. |
| 9 | Oranje paaltjes | `story_06` | Boer Henk | Paaltjes in het gras: "Gemeente Amersfoort, Plan West, kavel 7". Vraag je vrienden om raad. |

### Hoofdstuk 3 - De gladde Diederik

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 10 | Een plan met een strik | `story_07` | Sjaan | Diederik, raadslid van Amersfoort, komt met een maquette naar de cooperatie: windmolens en een begraafplaats op West. "En dat feest in het park, daar is helaas geen vergunning meer voor. Veiligheid." |
| 11 | Het gerucht van Hoogland | `story_08` | Bep | In het dorp hangen flyers: "Boer Henk verkoopt aan de gemeente". Haal ze weg en zet het recht. Bep zet het op de agenda als punt 4b: verraad. |
| 12 | Het briefje van vroeger | nieuw | Bep | Bep vertelt over het Dorpsbriefje. Zoek in het archief van de kerk, bij Harm en bij Kees naar het origineel. Je vindt alleen een fotokopie met een koffievlek. Dat telt niet voor de gemeente. |
| 13 | Lampjes voor de regen | `story_09` | Bep | Het Dorpsfeest moet doorgaan. Verzamel spullen bij vrienden en blijf de bui voor. |
| 14 | Koffie met Yusuf | nieuw | Yusuf | Yusuf leest in de krant over "zijn" begraafplaats en is net zo verbaasd als jij. Breng hem en Bep bij elkaar met koffie en worstenbroodjes van 't Toetje (en een vegetarisch broodje). Samen besluiten ze: een goede plek, maar niet zo. |
| 15 | Rood goud | `story_10` | Boer Henk | Voor de oogst is veel diesel nodig. Bewijs dat je een echte boer bent. Peut: "Als Henk zegt dat je bij hem hoort, krijg je rood." Daarna Colin met onderdeel 3. |

### Hoofdstuk 4 - Samen sterk

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 16 | Hooi voor elkaar | `story_11` | Jorrit | Krijgsraad op de boerderij met alle vrienden, Henk en Yusuf. Bel Colin. Strijdkreet: "Hooi voor elkaar!" |
| 17 | Goud op stelen | `story_12` | Sjaan | Oogst mais en graan en verkoop het bij Sjaan. Sjaan geeft een voorschot voor het Dorpsfeest. |
| 18 | Een vergunning in drievoud | nieuw | Bep | Vraag de vergunning voor het Dorpsfeest aan. Haal een EHBO-ploeg, twee verkeersregelaars en een offerte voor de tent op en lever alles in bij het stadhuis voor het loket sluit. Diederik zet hem "in behandeling". |
| 19 | Een schuur vol kwasten | `story_13` | Rick | Schilderavond in de schuur: borden voor het Dorpsfeest. Daarna Colin met onderdeel 4. |
| 20 | Duizend krabbels | `story_14` | Bep | Haal handtekeningen op in alle wijken, ook in Nieuwland met Yusuf. Daarna Colin met onderdeel 5. |
| 21 | Wind uit de verkeerde hoek | nieuw | Mitch | Het weerstation van Mitch zegt dat het op West minder waait dan Diederik beweert. Zet meetpalen op drie plekken, lees ze uit, en laat Evert vertellen dat er ganzen over trekken. Bewijs: de molens horen bij de snelweg. |
| 22 | De vergeten rivier | `story_15` | Jurn | Op de kaart van de gemeente ontbreekt een hele rivier. |
| 23 | De verkeerde kant op | `story_16` | Michelle | Iemand draait alle borden van het Dorpsfeest om. Het is Floris, stagiair bij de gemeente. Los het vriendelijk op. Hij verklapt dat Diederik een foto van een koe in zijn bureaula heeft. **Hierna kan de scooter worden afgesteld (75%).** |

### Hoofdstuk 5 - De raad beslist

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 24 | Annie tegen de toekomst | `story_17` | Kenn | Diederik plant zijn inloopavond "Groen en Rust in West" in het weekend van het Dorpsfeest. Hij daagt uit: zijn fluisterstille elektrische tractor tegen Annie. Win, en de inloopavond verhuist. |
| 25 | Inspreken | nieuw | Bep | Gemeenteraad van Amersfoort. Breng de handtekeningen, de windmeting, de rivierkaart en het plan van Yusuf en Bep op tijd naar het stadhuis, en spreek in (praten met keuzes, drie minuten op de klok). De raad stelt Plan West uit. Diederik: "Zonder origineel briefje is dat feest van jullie geen afspraak, maar een gewoonte." |
| 26 | Tegenwind | `story_18` | Sjaan | Een storm blaast de feesttent om op het veld bij Park Schothorst-Noord. Ruim op en regel een nieuwe tent. Het dorp legt meer geld bij elkaar dan de tent kost. |
| 27 | De avond ervoor | `story_19` | Alesha | Bouw het feestterrein op: de paarse tent, de toegangspoort, de picknicktafels, de foodtrucks en de dranghekken. Met de trekker de hooibalen erheen. |
| 28 | De koektrommel | nieuw (uit `story_20`) | Ome Teun | Diederik eist voor het feest begint het originele Dorpsbriefje. Ome Teun blijkt er al jaren bovenop te zitten: het ligt in een koektrommel onder de plank van zijn bankje. Race ermee naar het stadhuis. Onder de namen staat Klaas Grijpstaal, melkveehouder: de opa van Diederik. Plan West gaat van tafel, de vergunning komt rond, en Yusuf krijgt samen met de gemeente een betere plek voor de begraafplaats. |

### Hoofdstuk 6 - Dorpsfeest Hoogland

| Nr | Titel | Was | Gever | Wat je doet |
|---|---|---|---|---|
| 29 | Avond 1: Hesje aan | nieuw | Robert | Jij, Willem en Robert zijn de beveiliging op avond 1. Zie hieronder. |
| 30 | Avond 2: Proost op West | nieuw | Boer Henk | De laatste missie: feesten en drinken. Zie hieronder. Vlag `west_saved`, het verhaal is klaar. |

**Missie 29 - Avond 1: Hesje aan.** Een avondmissie, ongeveer 20:00 tot 01:00 speltijd. Je krijgt een geel hesje
(kledingstuk dat zichtbaar is op je held) en drinkt deze avond niets: een glas alcohol laat de missie mislukken
("Robert ruikt het"). Robert staat bij de poort, Willem loopt rond.

1. Briefing bij de poort door Robert. Willem: "Rustig blijven, vriendelijk blijven, en als het moet: tillen."
2. Polsbandjes controleren bij de poort: een paar bezoekers tegelijk, de speler kiest doorlaten of tegenhouden (bandje,
   leeftijd, meegenomen drank). Te vaak fout geeft een waarschuwing van Robert.
3. Opstootjes oplossen. Ze verschijnen als rode stippen op de minimap, een voor een, met een tijd waarin je er moet
   zijn. Elk opstootje is een gesprek met keuzes, de verkeerde keuze laat het erger worden:
   - twee mannen ruzien over een omgestoten biertje: een rondje van de zaak regelen bij de bar maakt het goed
   - iemand klimt in de paal van de tent: Willem houdt de ladder, jij praat hem naar beneden
   - een groep probeert over het hek aan de achterkant te klimmen: terugsturen naar de poort
   - twee buren uit Nieuwland en Hoogland hebben ruzie over wie het mooiste wijkbord heeft: laat ze samen op de foto
4. Dronken Kenn danst op de tafels. Praat hem van de tafel en begeleid hem naar buiten: een nieuw spelletje waarin je
   Kenn aan de arm meeneemt naar de uitgang. Hij zwalkt, wil terug naar de tafel en roept naar iedereen. Houd hem op
   koers door de goede kant op te sturen. Buiten zet Alesha hem in de taxi (bakfiets).
5. Om 01:00 sluit de tent. Robert: "Rustig avondje. Dat zeg ik nooit."

Mislukken: te veel opstootjes uit de hand, alcohol gedronken, of Kenn valt van de tafel. Geen geweld van de speler:
slaan levert zoals altijd sterren op en laat de missie mislukken.

**Missie 30 - Avond 2: Proost op West.** De speler is gast. Alle vrienden, Boer Henk, ome Teun, Bep, Yusuf, Sjaan, Ali
en zelfs Diederik (in een geleend boerenoverhemd) zijn er.

1. Trek je feestkleding aan thuis, ga met vrienden naar het feest (lopen, fiets of de afgestelde scooter, niet de auto).
2. Haal een rondje bij de bar en breng het naar de tafel van de vrienden (bezorgen zonder te morsen).
3. Proosten met de vrienden, een voor een. Elk een korte terugblik op hun deel van het verhaal.
4. Boer Henk houdt een speech op het podium en bedankt de speler. Ome Teun leest het Dorpsbriefje nog een keer voor.
5. Dans in de tent (kleine ritme-minigame, mag ook mislukken). Kenn danst weer op de tafel, en deze keer mag het.
6. Aftiteling over het feestterrein bij zonsopkomst.

Drinken gebruikt het bestaande drinksysteem. De missie mislukt niet als je te veel drinkt: bij negen glazen word je
thuis wakker en speelt de aftiteling alsnog, met een extra regel van Henk ("Je hebt het verdiend. Water staat op het
aanrecht.").

**Na het verhaal.** De kippenhok-scene (Diederik bouwt samen met Henk en de speler een kippenhok, Hanna noemt het
Kiplekker) wordt een korte sidequest die na missie 30 vrijkomt.

## 6. Vervalt

- De naam Grijpstaal Vastgoed (Diederik werkt nu voor de gemeenteraad; de achternaam Grijpstaal blijft).
- De elf distributiehallen en "GV, hal 7, hoek A".
- De feestwei bij de boerderij als feestterrein. Op het erf blijft alleen het boerenwerk.
- Boone als speelbare held en als bezoeker in het huis van een vriend.

## 7. Vervangers als een vriend zelf de held is

| Rol | Normaal | Als die vriend de held is |
|---|---|---|
| Scooterhulp (berichten, afstellen) | Colin | Roy |
| Beveiliger op avond 1 | Willem (Jurn) | Colin |
| Dronken op de tafel | Kenn | Mitch |
| Kenn naar de taxi | Alesha | Lusanne |
| Krijgsraad bellen | Colin | Roy (bestaat al) |

## 8. Wat er technisch bij komt (voor het bouwen)

- Missiebestanden: `story_a.json`, `story_b.json` en `story_toetje.json` aanpassen, nieuwe missies toevoegen,
  `scooter.json` voor de keten `scooter`. Alle teksten via `game/i18n/nl.po`.
- Heldenkeuze zonder Boone. Boer Henk als NPC in `game/people/data/` (huidige `boone.json` wordt `henk.json`).
- Teksten met "Boone" en "Boerendag" overal aanpassen (nu 51 scripts met "boone" en 4 bestanden met "boerendag").
- Nieuwe spelletjes: 5 montage-varianten, afstellen, polsbandjes controleren, iemand begeleiden, dansen.
- Nieuwe plek: feestterrein bij Park Schothorst-Noord, in twee standen (leeg veld en opgebouwd).
- Nieuwe NPC's: Yusuf, Floris (bestaat al in tekst), feestgangers, Kevin en Gerard als bezoekers op het feest.
- Geel hesje als kledingstuk.
- Nieuwe stapsoorten: `minigame` (met een naam van het spelletje) en `escort` (iemand begeleiden).
- Geen echte merken op de tent en de wagens. `CREDITS.md` aanvullen voor nieuwe assets.

## 9. Besloten

- Boer Henk is Boone met een andere naam: hetzelfde model.
- De regel over Diederik in hoofdstuk 3 was af, er hoort niets meer bij.
- Oude saves: nog niet besloten. Het bouwcontract (`STORY_V2_BUILD.md`) houdt ze zo goed mogelijk werkend.
