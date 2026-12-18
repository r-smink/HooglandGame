# Hoogland City - verhaallijn en sidequests

Dit is het overzicht van alles wat er nu in het spel zit: het verhaal, de missies van de vrienden, de sidequests en wat
je vrij kunt doen zonder missie. De tabellen komen rechtstreeks uit de missiebestanden in `game/missions/data/`
(script: `storyline.py`, zie onderaan), dus de aantallen, volgorde, beloningen en voorwaarden kloppen met het spel.
De hoofdstukken 1 tot en met 5 en 7 beschrijven wat er al langer in zit. Hoofdstuk 6 beschrijft wat in deze versie
nieuw is.

In het kort: **99 missies** in `fishing`, `rodel`, `degraaf`, `smink_koop`, `tolsma`, `vanleeuwen`, `smink_bik`, `kenn`, `vastenburg`, `phone`, `story`, `rats`, `side`. Daarvan zijn er 23 verhaalmissies,
36 vriendenmissies en 40 sidequests.

Hoe missies werken:
- Een keten (chain) speel je in volgorde, een missie tegelijk. De volgende missie van een keten komt pas vrij als de
  vorige klaar is. Ketens lopen wel naast elkaar: je kunt tussen het verhaal door vrienden en sidequests doen.
- Een missie start je bij de gever (praten met E) of bij een gele, blauwe of roze cirkel op straat. Op de kaart en in
  het missielog (Tab) staat wat er nu te doen is. Nieuw: ook de app Missies op de telefoon laat dat zien.
- Er loopt altijd maar een missie tegelijk. Na elke missie wordt het spel opgeslagen.
- De speler is Boone, of een van de acht vrienden die je bij een nieuw spel kiest. Kies je een vriend, dan woon je op
  zijn adres en speelt Boone de rol van bezoeker. In de teksten hieronder staat steeds "Boone" voor de held.
- De id's van de ketens (zoals `smink_koop`) zijn technische namen uit de bestanden. Op het scherm staan alleen
  voornamen, bijnamen en straten.

## 1. De verhaallijn in het kort

**Hoofdstuk 1 - Welkom in Hoogland** (`story_01`, `story_bike`, `story_toetje`, `rats_01`).
Boone komt terug in Hoogland na een dringende brief van zijn ome Teun: "Kom snel. Neem laarzen mee." Teun zit op zijn
vaste bankje in het dorp en heeft een boerderij te vergeven. Voor Boone daar aankomt, leert hij het dorp kennen. Gerard,
die hupt van woede, is zijn heel kleine fiets met zijwieltjes kwijt. Boone volgt een spoor van een slotje,
fietstasjes en een toetertje en ziet dan toevallig Kevin met sleuteltjes uit een achtertuin komen. Niets is bewezen, het
blijft een open einde. Ali van cafetaria 't Toetje zit zonder bezorger: Boone brengt twee bestellingen rond op de scooter
voor de friet koud is, en mag de scooter daarna houden. En Roy heeft ratten bij de schuur: Boone schiet eerst op blikken,
dan op ratten, en krijgt de luchtbuks mee.

**Hoofdstuk 2 - Boer worden** (`story_02` t/m `story_06`).
Boone rijdt met de auto naar de boerderij aan de Droevendalsesteeg in Hoogland-West, met een stop bij Sjaan van de
cooperatie. Het dak lekt, het hek staat alleen nog overeind uit gewoonte en in de gang staat een emmer met een
naambordje: Emmer. Boone ruimt het erf op, tankt bij Peut voor de auto en voor trekker Annie, leert melken (de koeien
heten allemaal Bertha) en maaien, en verdient zijn eerste boerengeld. Dan staan er ineens oranje paaltjes met een strik
in zijn gras: "GV, hal 7, hoek A". Boone gaat bij zijn vrienden langs voor raad.

**Hoofdstuk 3 - Grijpstaal** (`story_07` t/m `story_10`).
De paaltjes zijn van Grijpstaal Vastgoed. De gladde Diederik van Grijpstaal, die Boone steeds "meneer Boom" noemt, wil
Hoogland-West volzetten met elf distributiehallen en doet een bod met een strik erom. In het dorp hangen flyers: "Boer
Boom heeft al getekend". Bep, voorzitter van de dorpsraad, zet het op de agenda als punt 4b: verraad. Boone haalt de
flyers weg en zet het recht. Bep vertelt over het Dorpsbriefje: ooit is afgesproken dat West boerenland blijft zolang
Hoogland een Boerendag houdt. Het origineel is zoek. Dus moet de Hooglandse Boerendag terugkomen. Boone verzamelt
spullen bij vrienden, blijft een regenbui voor en bewijst zich als echte boer. Vanaf dat moment verkoopt Peut hem rode
diesel. Diederik plant intussen zijn inloopavond op precies dezelfde dag als de Boerendag.

**Hoofdstuk 4 - Samen sterk** (`story_11` t/m `story_16`).
Alle vrienden komen naar de boerderij voor een krijgsraad. De strijdkreet wordt "Hooi voor elkaar!". Boone oogst mais en
graan en verkoopt het bij Sjaan, die een voorschot geeft voor de Boerendag. In de schuur schildert de hele groep borden.
Boone haalt in alle wijken handtekeningen op voor de gemeenteraad. Jurn ontdekt dat er op de kaart van Grijpstaal een
hele rivier ontbreekt, en de raad stelt het plan uit. Daarna draait iemand alle borden van de Boerendag om. Het blijkt
stagiair Floris van Grijpstaal te zijn. Boone lost het vriendelijk op: Floris leert melken en schildert mee aan een
nieuw bord. Hij verklapt dat Diederik een foto van een koe in zijn bureaula heeft.

**Hoofdstuk 5 - De Boerendag** (`story_17` t/m `story_20`).
Diederik stelt een sportieve oplossing voor: zijn fluisterstille elektrische tractor tegen Annie. Boone wint de rit en
de inloopavond verhuist naar een andere dag. Een storm blaast de feesttent weg, maar het dorp legt meer geld bij elkaar
dan de tent kostte. De avond ervoor maakt Boone de feestwei klaar. Op de grote dag melkt hij Bertha 7 voor het publiek en
opent hij het feest. Dan eist Diederik het originele Dorpsbriefje. Ome Teun blijkt er al jaren bovenop te zitten: het
ligt in een koektrommel onder de plank van zijn bankje. Boone brengt het op tijd naar het podium en leest het voor.
Onder de namen staat ook Klaas Grijpstaal, melkveehouder: de opa van Diederik. Het plan gaat van tafel, alle elf hallen.
Diederik bouwt samen met Boone nog een hal: een kippenhok, dat van Hanna de naam Kiplekker krijgt. Het verhaal is klaar,
het boerenleven gaat door.

Mensen uit het verhaal en waar ze staan (verzonnen, behalve Ali van 't Toetje):
- Gerard: Kerklaan, Hoogland
- Kevin: Kastanjelaan, Hoogland
- Ome Teun: Kerklaan, Hoogland
- Diederik: Wolframkade, Isselt
- Sjaan: Coelhorsterweg, Hoogland-West
- Bep: Oude Kerklaan, Hoogland
- Ali: 't Toetje, Kraailandhof

## 2. Verhaalmissies in volgorde

Keten `story`, 23 missies. Alleen de eerste missie van elk blok heeft een harde voorwaarde, daarna volgt
de keten vanzelf de volgorde. De kolom "Speelt vrij" noemt vlaggen, spullen, nieuwe systemen en de missies die erdoor
opengaan.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `story_01` | Een bankje en een brief | Boone zelf | dorpscentrum | Zoek ome Teun op in het dorp. Hij heeft een boerderij te vergeven. (praten, verzamelen, bezorgen) | 75 euro | Gerard verschijnt in het dorp; opent `story_bike` |
| 2 | `story_bike` | Vier wielen, geen fiets | Gerard | Kerklaan, Hoogland | De fiets van Gerard is gestolen. Hij is woedend, en jij bent de eerste die hij tegenkomt. (verzamelen, klussen, praten) | 80 euro | vlag `kevin_seen`: Kevin verschijnt; opent `story_toetje` |
| 3 | `story_toetje` | Warm bezorgd | Ali | 't Toetje, Kraailandhof | Ali van 't Toetje zit zonder bezorger. Breng twee bestellingen rond op zijn scooter, voor de friet koud is. (klussen, praten) | 120 euro (tijdslimiet 8:00) | vlag `scooter`: de scooter staat voortaan bij je huis; opent `rats_01` |
| 4 | `rats_01` | Ratten achter het huis | Roy (Ed) | De Bik | Roy heeft ratten bij de schuur en een luchtbuks die nog nooit iets geraakt heeft. (verzamelen, blikken schieten, ratten schieten, praten) | 90 euro + 1 luchtbuks, 50 kogeltjes | de luchtbuks is van jou; kogeltjes te koop in de kist bij Roy; de blikken blijven staan als schietbaan; opent `story_02`, `rats_02` |
| 5 | `story_02` | De lange weg naar huis | Ome Teun | Kerklaan, Hoogland | Rij met de auto naar de boerderij aan de Droevendalsesteeg, met een stop bij Sjaan. (rijden met de auto, praten) | 75 euro | opent `story_03`, `fishing_01`, `phone_01`, `side_01` t/m `side_07` |
| 6 | `story_03` | Grote schoonmaak | Briefje van ome Teun | de boerderij, Droevendalsesteeg | Maak het erf van de boerderij weer toonbaar. (klussen, verzamelen, bezorgen) | 90 euro | opent `story_04` |
| 7 | `story_04` | Dorst | Boone zelf | Droevendalsesteeg, Hoogland-West | De trekker staat droog en de auto lust ook wel wat. Ga tanken bij Peut. (rijden met de auto, tanken) | 110 euro | opent `story_05` |
| 8 | `story_05` | Bertha, Bertha en Bertha | Boone zelf | Droevendalsesteeg, Hoogland-West | Melk de koeien, maai gras met Annie en verdien je eerste echte boerengeld. (melken, verkopen, rijden met de trekker, maaien, praten) | 110 euro | opent `story_06`, `side_08` t/m `side_15`, `side_17` t/m `side_24` |
| 9 | `story_06` | Oranje paaltjes | Boone zelf | Droevendalsesteeg, Hoogland-West | Iemand heeft paaltjes in jouw gras gezet. Vraag je vrienden om raad. (verzamelen, op bezoek, praten, bezorgen) | 130 euro | opent `story_07`, `rodel_01`, `degraaf_01`, `smink_koop_01`, `tolsma_01`, `vanleeuwen_01`, `smink_bik_01`, `kenn_01`, `vastenburg_01`, `phone_02`, `rats_02` |
| 10 | `story_07` | Een bod met een strik | Sjaan | Coelhorsterweg, Hoogland-West | Maak kennis met Diederik van Grijpstaal en zijn maquette. (praten, op bezoek, klussen) | 150 euro | opent `story_08` |
| 11 | `story_08` | Het gerucht van Hoogland | Bep | Oude Kerklaan, Hoogland | Het dorp denkt dat jij getekend hebt. Haal de flyers weg en zet het recht. (verzamelen, boodschappen, bezorgen, op bezoek, praten, klussen) | 160 euro | opent `story_09`, `side_16` |
| 12 | `story_09` | Lampjes voor de regen | Bep | Oude Kerklaan, Hoogland | De Boerendag moet terugkomen. Verzamel spullen bij vrienden en blijf de bui voor. (op bezoek, praten, verzamelen, race met de auto, bezorgen) | 180 euro | opent `story_10`, `phone_03` |
| 13 | `story_10` | Rood goud | Ome Teun | Kerklaan, Hoogland | Voor de oogst is veel diesel nodig. Bewijs dat je een echte boer bent en tank rood bij Peut. (melken, verkopen, maaien, praten, rijden met de trekker, tanken) | 300 euro | vlag `red_diesel`: Peut verkoopt rode diesel voor de trekker; opent `story_11` |
| 14 | `story_11` | Hooi voor elkaar | Jorrit (Duitser) | Sportlaan | Roep alle vrienden bij elkaar voor een krijgsraad op de boerderij. (boodschappen, bezorgen, praten, bellen met Colin, klussen) | 100 euro | opent `story_12` |
| 15 | `story_12` | Goud op stelen | Sjaan | Coelhorsterweg, Hoogland-West | Oogst maïs en graan met Annie en verkoop het bij Sjaan. (rijden met de trekker, oogsten, verkopen, praten) | 150 euro | opent `story_13`, `smink_koop_04`, `tolsma_04`, `kenn_05`, `vastenburg_04`, `phone_04`, `side_25` t/m `side_32` |
| 16 | `story_13` | Een schuur vol kwasten | Rick (Pagga) | De Koop | Haal eten en tafels voor de schilderavond in de schuur. (boodschappen, praten, verzamelen, bezorgen, klussen) | 125 euro | opent `story_14` |
| 17 | `story_14` | Duizend krabbels | Bep | Oude Kerklaan, Hoogland | Haal de handtekeningen op in alle wijken en breng ze op tijd bij Bep. (verzamelen, praten, race met de auto, bezorgen) | 175 euro | opent `story_15` |
| 18 | `story_15` | De vergeten rivier | Jurn (Willem) | Zuivelhof | Bewijs dat er op de kaart van Grijpstaal een hele rivier ontbreekt. (praten, klussen, verzamelen) | 175 euro | opent `story_16`, `phone_05` |
| 19 | `story_16` | De verkeerde kant op | Michelle | De Bik | Iemand draait alle borden van de Boerendag om. Zoek uit wie, en los het vriendelijk op. (klussen, verzamelen, melken) | 125 euro | opent `story_17` |
| 20 | `story_17` | Annie tegen de toekomst | Kenn (Mark) | De Bik | Versla met Annie de tijd van de fluisterstille tractor van Grijpstaal. (rijden met de trekker, tanken, race met de trekker, klussen) | 200 euro | opent `story_18` |
| 21 | `story_18` | Tegenwind | Sjaan | Coelhorsterweg, Hoogland-West | De storm heeft het feestterrein omgegooid. Ruim op en regel een nieuwe tent. (verzamelen, klussen, betalen, praten) | 250 euro | opent `story_19` |
| 22 | `story_19` | De avond ervoor | Alesha | De Bik | Maak de feestwei klaar voor de Hooglandse Boerendag. (boodschappen, praten, rijden met de trekker, verzamelen, bezorgen, klussen) | 150 euro | opent `story_20` |
| 23 | `story_20` | De Hooglandse Boerendag | Bertha 7 | Droevendalsesteeg, Hoogland-West | De grote dag. Vind het Dorpsbriefje en red Hoogland-West. (melken, klussen, praten, race met de auto) | 750 euro | vlag `west_saved`: het verhaal is klaar (de vlag doet verder nog niets) |

Belangrijke momenten:
- Na `story_toetje`: de scooter staat bij je huis.
- Na `rats_01`: je hebt de luchtbuks. Kogeltjes koop je in de kist in de gang bij Roy.
- Na `story_02`: de sidequests in het dorp, het vissen en de eerste telefoonmissie gaan open.
- Na `story_06`: alle acht huishoudens geven hun eerste missie, en `rats_02` komt vrij.
- Na `story_10`: rode diesel voor de trekker bij Peut.
- Na `story_12`: de laatste sidequests en de slotmissies van vier huishoudens.
- Na de helft van alle missies (50 van de 99): de gratis spuithoek naast het huis van Roy.

## 3. Vriendenmissies per huishouden

36 missies in acht ketens. Elke keten begint na `story_06` (Oranje paaltjes). De slotmissie van vier
huishoudens wacht op de oogst (`story_12`). De gever staat thuis: op de kaart zie je een roze stip bij de voordeur.
Hanna en Hugo zijn altijd thuis bij hun ouders en hebben alleen lieve, veilige scenes.

### Jorrit en Rosan - Sportlaan (keten `rodel`)
Wie: Jorrit (Duitser), Rosan, Hanna, Hugo. Waar: Sportlaan. Missies: 5.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `rodel_01` | Zes uur is zes uur | Jorrit (Duitser) | Sportlaan | Jorrit barbecuet stipt op tijd, maar de braadworst ligt nog in het centrum. (boodschappen, verzamelen, rijden met de auto, race met de auto, bezorgen, klussen) | 60 euro | opent `rodel_02` |
| 2 | `rodel_02` | Koekjes met vier poten | Rosan | Sportlaan | Hanna wil iets zoets. Het moet wel op een koe lijken. (verzamelen, melken, bezorgen, klussen, praten) | 70 euro + 2 koekjes | opent `rodel_03` |
| 3 | `rodel_03` | Recht is recht | Jorrit (Duitser) | Sportlaan | Jorrit wil weten of Boone een kaarsrechte baan kan maaien. (verzamelen, rijden met de trekker, maaien, klussen, bezorgen, praten) | 80 euro | opent `rodel_04` |
| 4 | `rodel_04` | Waar is Loetje? | Rosan | Sportlaan | Hugo mist zijn knuffelkoe. Boone gaat op zoek in de buurt. (klussen, verzamelen, bezorgen, praten) | 80 euro | opent `rodel_05` |
| 5 | `rodel_05` | Een koe op de Sportlaan | Jorrit (Duitser) | Sportlaan | Hanna en Hugo willen elke dag een koe zien. Boone bouwt er een. (verzamelen, melken, klussen, rijden met de trekker, tanken, bezorgen, praten) | 200 euro + 3 koekjes | - |

### Wouter - Hamseweg (keten `degraaf`)
Wie: Wouter (Vis). Waar: Hamseweg (boven de supermarkt). Missies: 4.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `degraaf_01` | Vis aan de haak | Wouter (Vis) | Hamseweg (boven de supermarkt) | Wouter leent Boone zijn hengel. In de vijver zit iets groots. (verzamelen, klussen, bezorgen) | 80 euro | opent `degraaf_02` |
| 2 | `degraaf_02` | Vis wil vis | Wouter (Vis) | Hamseweg (boven de supermarkt) | Wouter heeft zin in fish and chips, maar het moet nog knapperig zijn. (betalen, verzamelen, rijden met de auto, race met de auto, bezorgen) | 90 euro | opent `degraaf_03` |
| 3 | `degraaf_03` | Trap op met koffie | Wouter (Vis) | Hamseweg (boven de supermarkt) | Wouter wedt dat koffie van Peut nooit warm op de tweede verdieping aankomt. (boodschappen, bezorgen) | 75 euro (tijdslimiet 7:00) | opent `degraaf_04` |
| 4 | `degraaf_04` | Het Groot Hooglands Viskampioenschap | Wouter (Vis) | Hamseweg (boven de supermarkt) | Vijver, bootje, hapjes en een strenge jury. Wie vangt de grootste? (rijden met de trekker, verzamelen, bezorgen, klussen, boodschappen, praten) | 200 euro | - |

### Rick en Esmee - De Koop (keten `smink_koop`)
Wie: Rick (Pagga), Esmee. Waar: De Koop. Missies: 4.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `smink_koop_01` | Kaas van De Koop | Esmee | De Koop | Esmee wil zelf kaas maken met melk van Boones koeien. (melken, bezorgen, klussen, verzamelen, praten) | 80 euro + 1 kaas | opent `smink_koop_02` |
| 2 | `smink_koop_02` | De Ronde van Pagga | Rick (Pagga) | De Koop | Rick heeft een ronde door Hoogland uitgezet. Durft Boone het aan? (rijden met de auto, race met de auto, praten) | 120 euro | opent `smink_koop_03` |
| 3 | `smink_koop_03` | Het geheim van groene vingers | Esmee | De Koop | Esmee wil De Koop laten bloeien. Boones koeien helpen mee. (verzamelen, boodschappen, bezorgen, klussen, praten) | 90 euro | opent `smink_koop_04` |
| 4 | `smink_koop_04` | Feest op De Koop | Rick (Pagga) | De Koop | Rick en Esmee geven een buurtfeest met hooibanken en verse maïs. (oogsten, maaien, rijden met de trekker, bezorgen, klussen, verzamelen, praten) | 200 euro + 2 kaas | - |

### Jurn - Zuivelhof (keten `tolsma`)
Wie: Jurn (Willem). Waar: Zuivelhof. Missies: 4.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `tolsma_01` | De koning heeft trek | Jurn (Willem) | Zuivelhof | Jurns voorraadkast is leeg en zijn troon staat op de tweede verdieping. (boodschappen, bezorgen) | 60 euro | opent `tolsma_02` |
| 2 | `tolsma_02` | Oranje boven, oranje onder | Jurn (Willem) | Zuivelhof | De wind heeft Jurns oranje vlaggetjes door de hele buurt geblazen. (verzamelen, klussen, bezorgen) | 70 euro | opent `tolsma_03` |
| 3 | `tolsma_03` | De gouden tractor | Jurn (Willem) | Zuivelhof | Jurn wil een rijtoer door het dorp. De koets is een tractor. (rijden met de trekker, boodschappen, bezorgen, klussen, race met de trekker, praten) | 150 euro | opent `tolsma_04` |
| 4 | `tolsma_04` | De kroon van graan | Jurn (Willem) | Zuivelhof | Elke koning heeft een kroon nodig. Die van Jurn groeit op het land. (oogsten, klussen, verzamelen, boodschappen, bezorgen, praten) | 200 euro + 1 koekjes | - |

### Colin en Cherly - Waterschorpioen (keten `vanleeuwen`)
Wie: Colin (Kale), Cherly. Waar: Waterschorpioen (Nieuwland). Missies: 5.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `vanleeuwen_01` | Kale uit Nieuwland | Colin (Kale) | Waterschorpioen (Nieuwland) | Een Engelse bestelbon zorgt voor een berg boerenkool in de straat van Colin. (verzamelen, bezorgen, praten) | 80 euro | opent `vanleeuwen_02` |
| 2 | `vanleeuwen_02` | Rondweg of N199 | Cherly | Waterschorpioen (Nieuwland) | Cherly zweert bij de Rondweg Noord, Colin bij de N199. Boone rijdt ze allebei. (rijden met de auto, race met de auto, boodschappen, bezorgen) | 120 euro | opent `vanleeuwen_03` |
| 3 | `vanleeuwen_03` | Pannenkoeken van ver | Colin (Kale) | Waterschorpioen (Nieuwland) | Colin wil pannenkoeken met melk die nog weet hoe de koe heet. (melken, verzamelen, bezorgen, klussen, praten) | 130 euro + 1 koekjes | opent `vanleeuwen_04` |
| 4 | `vanleeuwen_04` | De waterdierentuin | Cherly | Waterschorpioen (Nieuwland) | Cherly maakt een speurtocht langs straten die naar waterdiertjes heten. (verzamelen, klussen, race te voet, bezorgen, praten) | 100 euro | opent `vanleeuwen_05` |
| 5 | `vanleeuwen_05` | Nieuwland gaat naar de boer | Colin (Kale) | Waterschorpioen (Nieuwland) | Colin en Cherly nemen hun buurt mee voor een picknick op de boerderij. (boodschappen, maaien, verzamelen, bezorgen, klussen, rijden met de auto, praten) | 200 euro + 2 koffie | - |

### Roy en Michelle - De Bik (keten `smink_bik`)
Wie: Roy (Ed), Michelle. Waar: De Bik. Missies: 5.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `smink_bik_01` | Getekend: Roy | Roy (Ed) | De Bik | Pakketbezorger Bas zoekt ene Ed. Roy zet voor alle namen een handtekening. (verzamelen, bezorgen, klussen, praten) | 75 euro | opent `smink_bik_02` |
| 2 | `smink_bik_02` | Boodschappen in raadsels | Michelle | De Bik | Michelle schrijft haar boodschappenlijst in raadsels, want gewoon is ook maar gewoon. (boodschappen, bezorgen, praten) | 95 euro | opent `smink_bik_03` |
| 3 | `smink_bik_03` | Past dat? | Roy (Ed) | De Bik | Roy wil weten of een tractor de bocht op De Bik haalt. Puur uit interesse. (rijden met de trekker, tanken, praten) | 130 euro | opent `smink_bik_04` |
| 4 | `smink_bik_04` | Bloemen voor de bocht | Michelle | De Bik | Michelle wil bloemen in de straat en Alesha kiest de plekken. (boodschappen, praten, bezorgen, verzamelen, klussen) | 120 euro | opent `smink_bik_05` |
| 5 | `smink_bik_05` | De Grote Prijs van De Bik | Roy (Ed) | De Bik | Hooibalen, een startstreep en een tractor: Roy heeft eindelijk een plan voor zijn kennis. (maaien, verzamelen, rijden met de trekker, bezorgen, praten, race met de trekker) | 200 euro + 1 kaas | - |

### Kenn en Alesha - De Bik (keten `kenn`)
Wie: Kenn (Mark), Alesha. Waar: De Bik. Missies: 5.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `kenn_01` | Bedankt, Mark! | Kenn (Mark) | De Bik | Het dorp hangt vol bedankbriefjes voor Mark. Kenn zou graag ook eens bedankt worden. (verzamelen, klussen, bezorgen, praten) | 80 euro | opent `kenn_02` |
| 2 | `kenn_02` | Soep van de hele straat | Alesha | De Bik | Alesha maakt soep waar iedereen iets aan toevoegt, behalve vis. (praten, verzamelen, boodschappen, bezorgen, klussen) | 100 euro + 1 brood | opent `kenn_03` |
| 3 | `kenn_03` | De melkronde van Mark | Kenn (Mark) | De Bik | Kenn bedenkt een ouderwetse melkronde. Boone mag het werk doen. (melken, bezorgen, praten) | 140 euro | opent `kenn_04` |
| 4 | `kenn_04` | Licht op De Bik | Alesha | De Bik | Alesha wil lampjes in de straat. Daar horen een aggregaat en een jerrycan van de Peut bij. (verzamelen, boodschappen, bezorgen, klussen, bellen met Colin, praten) | 130 euro | opent `kenn_05` |
| 5 | `kenn_05` | Straatfeest op De Bik | Kenn (Mark) | De Bik | Maïs, hooibalen en buren: De Bik viert feest, en iedereen leert eindelijk hoe Kenn heet. (oogsten, verzamelen, bezorgen, klussen, boodschappen, praten) | 200 euro + 2 koekjes, 1 kaas | - |

### Mitch en Lusanne - De Koop (keten `vastenburg`)
Wie: Mitch (Miettch), Lusanne. Waar: De Koop. Missies: 4.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Speelt vrij |
|---|---|---|---|---|---|---|---|
| 1 | `vastenburg_01` | Weerstation De Koop | Mitch (Miettch) | De Koop | Mitch vertrouwt de weerapp niet meer en bouwt zelf een weerstation voor de deur. (verzamelen, bezorgen, klussen, melken, praten) | 80 euro | opent `vastenburg_02` |
| 2 | `vastenburg_02` | De langste ontbijttafel | Lusanne | De Koop | Lusanne wil met de hele straat ontbijten, aan één lange tafel. (melken, boodschappen, bezorgen, verzamelen, klussen, praten) | 110 euro + 1 koekjes | opent `vastenburg_03` |
| 3 | `vastenburg_03` | Een ligbed van de wei | Mitch (Miettch) | De Koop | Mitch heeft iets uitgevonden: een ligbed van hooi. Het moet alleen nog gemaakt worden. (maaien, verzamelen, rijden met de trekker, bezorgen, klussen, praten) | 140 euro | opent `vastenburg_04` |
| 4 | `vastenburg_04` | De deftigste vogelverschrikker | Lusanne | De Koop | Lusanne vindt dat de maïs van Boone een bewaker met stijl verdient. (oogsten, praten, verzamelen, bezorgen, klussen) | 200 euro + 2 koffie | - |

## 4. Sidequests

40 missies in vier ketens. De kolom "Eerst nodig" noemt de vorige missie van de keten (ketens speel je in
volgorde) en de verhaalmissie die klaar moet zijn.

### Klusjes in het dorp en de polder (keten `side`, 32 missies)
`side_01` t/m `side_16` spelen in het dorp en de wijken, `side_17` t/m `side_32` in de polder en aan de randen. Omdat de
keten in volgorde loopt, krijg je steeds een nieuwe klus als de vorige klaar is. Let op: `side_16` wacht op `story_08`.
De klusjes `side_17` t/m `side_24` vragen zelf alleen `story_05`, maar komen daardoor in de praktijk pas na `story_08`.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Eerst nodig | Speelt vrij |
|---|---|---|---|---|---|---|---|---|
| 1 | `side_01` | Broodjes op de stoep | Bertus | Kloosterlaan, Hoogland | De bakfiets van bakker Bertus heeft een lekke band. Boone brengt de broodjes rond. (verzamelen, bezorgen, praten) | 40 euro | `story_02` | opent `side_02` |
| 2 | `side_02` | De klok loopt achter | Harm | Engweg, Hoogland | De kerkklok loopt zeven minuten achter. Dat moet voor twaalven goed staan. (klussen, praten) | 35 euro (tijdslimiet 9:00) | `side_01`, `story_02` | opent `side_03` |
| 3 | `side_03` | Minoes is zoek | Riet | Kerklaan, Hoogland | De kat van Riet is al sinds gisteravond weg. Er is maar een ding dat helpt: kaas. (verzamelen, boodschappen, bezorgen, klussen, praten) | 45 euro | `side_02`, `story_02` | opent `side_04` |
| 4 | `side_04` | Rondje Hoogland | Gijs | Schothorsterlaan, Schothorst-Noord | Gijs beweert dat niemand de oude rondetijd van zijn opa haalt. (rijden met de auto, race met de auto, klussen) | 60 euro | `side_03`, `story_02` | opent `side_05` |
| 5 | `side_05` | Kantine in nood | Truus | Engweg, Hoogland | Straks is het rust en de kantine heeft geen saucijzenbroodje meer. (boodschappen, bezorgen, klussen, praten) | 65 euro | `side_04`, `story_02` | opent `side_06` |
| 6 | `side_06` | Post uit 1987 | Kees | Breelandhof, Hoogland | Kees vindt achter zijn kast een stapel kaarten die nooit zijn bezorgd. (verzamelen, bezorgen, praten) | 60 euro | `side_05`, `story_02` | opent `side_07` |
| 7 | `side_07` | Riets tuin | Riet | Kerklaan, Hoogland | Riet wil de mooiste tuin van de straat, maar haar tuin werkt nog niet mee. (klussen, boodschappen, bezorgen) | 65 euro | `side_06`, `story_02` | opent `side_08` |
| 8 | `side_08` | Melk voor groep vier | Juf Anneke | Acacialaan, Hoogland | De klas van juf Anneke denkt dat melk uit een pak groeit. Dat kan beter. (melken, bezorgen, klussen, praten) | 80 euro | `side_07`, `story_05` | opent `side_09` |
| 9 | `side_09` | De kabouteropstand | Riet | Kerklaan, Hoogland | De tuinkabouters van Hoogland zijn verdwenen en duiken op de gekste plekken op. (verzamelen, praten, klussen, bezorgen) | 85 euro | `side_08`, `story_05` | opent `side_10` |
| 10 | `side_10` | Soep op wielen | Samira | Zeldertsedreef, Nieuwland | Samira kookt soep voor het buurtfeest in Schothorst. Hij moet heet aankomen. (verzamelen, rijden met de auto, race met de auto, bezorgen, praten) | 90 euro | `side_09`, `story_05` | opent `side_11` |
| 11 | `side_11` | Het schoolfeest | Juf Anneke | Acacialaan, Hoogland | Juf Anneke heeft een springkussen besteld, maar niemand die het oppompt. (betalen, verzamelen, boodschappen, bezorgen, klussen) | 95 euro | `side_10`, `story_05` | opent `side_12` |
| 12 | `side_12` | Tribune van hooi | Truus | Engweg, Hoogland | De voetbalclub speelt een derby en heeft geen tribune. Wel een boer. (maaien, rijden met de trekker, bezorgen, klussen, praten) | 120 euro | `side_11`, `story_05` | opent `side_13` |
| 13 | `side_13` | Proefrit naar Zeldert | Gijs | Schothorsterlaan, Schothorst-Noord | Gijs heeft aan je auto gesleuteld en wil weten of die het op de grote weg volhoudt. (boodschappen, bezorgen, klussen, rijden met de auto, race met de auto) | 110 euro | `side_12`, `story_05` | opent `side_14` |
| 14 | `side_14` | De puzzelrit van Harm | Harm | Engweg, Hoogland | Harm heeft zijn jaarlijkse puzzelrit uitgezet. Boone test of de raadsels te doen zijn. (rijden met de auto, verzamelen, bellen met Colin, bezorgen) | 130 euro | `side_13`, `story_05` | opent `side_15` |
| 15 | `side_15` | De trekkerproef | Jurylid Toos | Coelhorsterweg, Hoogland-West | In Hoogland-West is de jaarlijkse trekkerproef. Meedoen kost geld, winnen levert eer op. (melken, verkopen, betalen, rijden met de trekker, race met de trekker, klussen) | 140 euro | `side_14`, `story_05` | opent `side_16` |
| 16 | `side_16` | Braderie in het dorp | Samira | Zeldertsedreef, Nieuwland | Het is braderie op de Engweg. Samira en Boone delen een kraam en dat is gezellig krap. (verzamelen, boodschappen, praten, betalen, bezorgen, klussen, race te voet) | 150 euro | `side_15`, `story_08` | opent `side_17` |
| 17 | `side_17` | De kartonnen flitspaal | Klaas | Monseigneur van de Weteringstraat, Hoogland-West | Klaas vindt dat er te hard wordt gereden op de Oudeweg en bouwt zijn eigen flitspaal. (klussen, rijden met de trekker, race met de trekker, praten) | 90 euro | `side_16`, `story_05` | opent `side_18` |
| 18 | `side_18` | Vogels tellen met Evert | Evert | Coelhorsterweg, Hoogland-West | Evert telt de vogels van Coelhorst, maar er staat er een tussen die er niet hoort. (klussen, verzamelen, bezorgen, praten) | 95 euro | `side_17`, `story_05` | opent `side_19` |
| 19 | `side_19` | Droog in Zeldert | Nel | Zeldertseweg, Hoogland-West | Een loonwerker staat met een lege tank achter op de Zeldertseweg. Boone haalt een jerrycan diesel. (boodschappen, tanken, bezorgen, klussen, bellen met Roy, praten) | 115 euro | `side_18`, `story_05` | opent `side_20` |
| 20 | `side_20` | De melkronde | Loubna | Zeldertsedreef, Nieuwland | De stadsboerderij in Nieuwland zit zonder melk. Boone rijdt een ouderwetse melkronde. (melken, bezorgen, verzamelen) | 120 euro | `side_19`, `story_05` | opent `side_21` |
| 21 | `side_21` | Waar is het kasteel? | Nigel | Bedekte Weg, Kattenbroek | Nigel uit Engeland zoekt al de hele dag een kasteel in Vliegerveld. Het staat toch echt op zijn kaart. (verzamelen, bezorgen, praten, bellen met Colin, boodschappen, klussen) | 110 euro | `side_20`, `story_05` | opent `side_22` |
| 22 | `side_22` | Hooi voor zes geiten | Loubna | Zeldertsedreef, Nieuwland | De geiten van de stadsboerderij hebben al hun hooi op, en ook het naambordje. (maaien, rijden met de trekker, bezorgen, klussen, verzamelen) | 135 euro | `side_21`, `story_05` | opent `side_23` |
| 23 | `side_23` | Badeendenalarm | Wim | Neonweg | In de waterzuivering drijven ineens badeendjes en een van de pompen zit vast. (klussen, verzamelen, betalen, bezorgen) | 140 euro | `side_22`, `story_05` | opent `side_24` |
| 24 | `side_24` | De kaaskeuring | Tonia | Coelhorsterweg, Hoogland-West | Tonia wil de kaaskeuring van Zeldert winnen, maar haar melk is op en Klaas doet ook mee. (melken, bezorgen, klussen, verzamelen, praten) | 145 euro + 1 kaas | `side_23`, `story_05` | opent `side_25` |
| 25 | `side_25` | Popcorn voor de polder | Joop | Weerhorsterweg, Hoogland-West | Joop wil een schuurbioscoop met zelfgemaakte popcorn. Van jouw mais. (oogsten, bezorgen, klussen, praten, boodschappen) | 140 euro | `side_24`, `story_12` | opent `side_26` |
| 26 | `side_26` | De schat van schipper Barend | Nel | Zeldertseweg, Hoogland-West | In een oud boek uit de boekenkast van Zeldert zit een schatkaart van de Eem. (verzamelen, praten, klussen, bellen met Wouter, bezorgen) | 145 euro | `side_25`, `story_12` | opent `side_27` |
| 27 | `side_27` | Nacht van de schuur | Joop | Weerhorsterweg, Hoogland-West | Joop geeft een schuurfeest, maar de schuur is nog donker en er woont een uil. (praten, betalen, verzamelen, boodschappen, bezorgen, klussen) | 150 euro | `side_26`, `story_12` | opent `side_28` |
| 28 | `side_28` | De graancirkel | Wandelaar Fenna | Weerhorsterweg, Hoogland-West | In jouw graan ligt ineens een grote cirkel. Wandelaar Fenna weet het zeker: ruimtewezens. (verzamelen, praten, bezorgen, oogsten, verkopen) | 145 euro | `side_27`, `story_12` | opent `side_29` |
| 29 | `side_29` | Koffie voor de nachtploeg | Dirk | Nijverheidsweg-Noord, Isselt | De koffieautomaat op het industrieterrein is stuk en de nachtploeg wordt sloom. (boodschappen, rijden met de auto, race met de auto, bezorgen, praten, klussen) | 150 euro | `side_28`, `story_12` | opent `side_30` |
| 30 | `side_30` | De Grote Polderprijs | Klaas | Monseigneur van de Weteringstraat, Hoogland-West | Klaas daagt Boone uit: met de tractor het grote rondje Hoogland-West, op tijd. (tanken, klussen, rijden met de trekker, race met de trekker) | 150 euro + 1 worstenbroodje | `side_29`, `story_12` | opent `side_31` |
| 31 | `side_31` | De Grote Wijkenrally | Dirk | Nijverheidsweg-Noord, Isselt | Dirk organiseert een rally door alle wijken, met drie etappes en een heel klein bekertje. (betalen, klussen, rijden met de auto, race met de auto) | 150 euro + 1 koffie | `side_30`, `story_12` | opent `side_32` |
| 32 | `side_32` | Het Grote Polderbal | Joop | Weerhorsterweg, Hoogland-West | De hele polder viert feest in de schuur van Joop. Alleen weet de polder dat nog niet. (verzamelen, bezorgen, praten, betalen, melken, oogsten, rijden met de trekker, race met de trekker, klussen) | 150 euro + 2 kaas, 2 koekjes | `side_31`, `story_12` | - |

De gevers van deze klusjes (verzonnen) en waar ze staan:
- Riet: Kerklaan, Hoogland
- Bertus: Kloosterlaan, Hoogland
- Truus: Engweg, Hoogland
- Harm: Engweg, Hoogland
- Juf Anneke: Acacialaan, Hoogland
- Kees: Breelandhof, Hoogland
- Samira: Zeldertsedreef, Nieuwland
- Gijs: Schothorsterlaan, Schothorst-Noord
- Klaas: Monseigneur van de Weteringstraat, Hoogland-West
- Evert: Coelhorsterweg, Hoogland-West
- Tonia: Coelhorsterweg, Hoogland-West
- Nel: Zeldertseweg, Hoogland-West
- Wim: Neonweg
- Dirk: Nijverheidsweg-Noord, Isselt
- Loubna: Zeldertsedreef, Nieuwland
- Nigel: Bedekte Weg, Kattenbroek
- Joop: Weerhorsterweg, Hoogland-West

### Ratten (keten `rats`, 1 missie)
De eerste rattenmissie (`rats_01`) hoort bij het verhaal. Het vervolg staat los.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Eerst nodig | Speelt vrij |
|---|---|---|---|---|---|---|---|---|
| 1 | `rats_02` | Graan met pootjes | Boone zelf | het erf, Droevendalsesteeg | Op het erf ritselt het graan. Dat hoort graan niet te doen. (ratten schieten, klussen) | 75 euro | `rats_01`, `story_06` | - |

### Vissen (keten `fishing`, 2 missies)
`fishing_01` kun je elke speldag opnieuw doen. De eerste keer krijg je de hengel en 12 mais, vanaf de tweede keer
betaalt de eigenaar per kilo karper.

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Eerst nodig | Speelt vrij |
|---|---|---|---|---|---|---|---|---|
| 1 | `fishing_01` | Vers van de plas | Eigenaar | Happy Garden, Hamseweg | De eigenaar van Happy Garden wil verse karper op de kaart. Hij heeft een hengel over en jij hebt tijd. (vissen, praten) | eerste keer 60 euro, daarna 15 euro + 5 euro per kilo | `story_02` | je krijgt een hengel en 12 mais; elke speldag opnieuw te doen; vlag `fishing` (doet verder nog niets); opent `fishing_02` |
| 2 | `fishing_02` | Schop erin | Tuinder Bertus | Schothorsterlaan, Schothorst-Noord | Op de volkstuin aan de Schothorsterlaan zit tuinder Bertus met een composthoop die om moet en een rug die nee zegt. (verzamelen, klussen) | 40 euro + 1 schep | `fishing_01` | met de schop steek je zelf wormen |

### Telefoonmissies (keten `phone`, 5 missies) - nieuw
Nieuw in deze versie. Elke missie begint met een bericht op je telefoon en heeft een stap waarin je een vriend belt
(zie hoofdstuk 6).

| Nr | Id | Titel | Gever | Waar | Wat je doet | Beloning | Eerst nodig | Speelt vrij |
|---|---|---|---|---|---|---|---|---|
| 1 | `phone_01` | Het tikkende pakket | Esmee (stuurt eerst een bericht) | De Koop | Op De Koop staat een pakket voor Boone. Het tikt, er zit een slotje op en niemand durft het open te maken. (verzamelen, bellen met Colin, klussen) | 55 euro | `story_02` | opent `phone_02` |
| 2 | `phone_02` | Boomvlieger | Rosan (stuurt eerst een bericht) | Sportlaan | De vlieger van Hanna hangt hoog in een boom bij de speeltuin. Daar is een lange ladder voor nodig, en een vriend die er een heeft. (bellen met Colin, praten, klussen, verzamelen, bezorgen) | 80 euro | `phone_01`, `story_06` | opent `phone_03` |
| 3 | `phone_03` | Karel ligt op het gras | Lusanne (stuurt eerst een bericht) | De Koop | Bij de plas op De Koop ligt een vis van een meter op het gras. Hij beweegt niet, en dat vindt Lusanne juist het enge. (bellen met Wouter, verzamelen, praten) | 95 euro | `phone_02`, `story_09` | opent `phone_04` |
| 4 | `phone_04` | De vogeltjesdans | Boone zelf (na een bericht van Rick) | Coelhorsterweg, Hoogland-West | Midden in de maïs gaat al een uur een telefoon af. Van wie is hij, en hoe komt hij daar? (verzamelen, bellen met Colin, praten) | 110 euro | `phone_03`, `story_12` | opent `phone_05` |
| 5 | `phone_05` | Bel een vriend | Quizmaster Henk (na een bericht van Kenn) | Hamseweg, Hoogland | Dorpsquiz bij De Noot. Team De Bertha's mist iemand die alles weet, of iemand die weet wie hij moet bellen. (bellen met Colin, bellen met Roy, bellen met Wouter, klussen) | 150 euro | `phone_04`, `story_15` | - |

## 5. Vrije activiteiten zonder missie

**Boerenwerk.** Op de boerderij aan de Droevendalsesteeg. Koeien melken in de wei en de melk verkopen bij de melktank op
het erf (0,60 euro per liter, ongeveer 25 liter per koe, een koe is na 5 minuten weer vol). Gras maaien met trekker
Annie en als hooi verkopen bij Sjaan van de cooperatie aan de Coelhorsterweg (0,12 euro per m2). Mais (0,18 euro per
kilo) en graan (0,24 euro per kilo) oogsten en ook bij Sjaan verkopen. Gemaaide velden en gemolken koeien worden nog
niet opgeslagen.

**Tanken.** Bij Peut aan de Zevenhuizerstraat: benzine 2,09, diesel 1,79 en rode diesel 1,09 euro per liter. Rode
diesel is alleen voor de trekker en pas na `story_10`. Met een lege tank strand je niet: de motor loopt dan stapvoets.
Een jerrycan is te koop in de winkels.

**Winkels en eten.** Aldi (Hamseweg, onder het huis van Wouter), AH (Kraailandhof), Nettorama (Hamseweg), cafetaria
't Toetje van Ali (Kraailandhof), cafetaria De Hamse (Hamseweg) en restaurant Happy Garden (Hamseweg, een trap op).
Eten en drinken gebruik je met G en geeft gezondheid en uithoudingsvermogen. Een kassa kan een keer per speldag worden
overvallen door de luchtbuks op de kassamedewerker te richten. Er wordt niemand geraakt, en Robert komt eraan.

**Cafes en drinken.** Cafe de Noot (Hamseweg), De Faam (Hamseweg) en De Kolk (Zevenhuizerstraat). Bier, wijn en
jenever drink je aan de bar. Elk glas maakt het beeld waziger en het lopen wiebeliger, het sturen gaat zwalken en bij
negen glazen gaat het licht uit. Dronken rijden is strafbaar als iemand het ziet. Fris, koffie en eten zijn er ook.

**Sportscholen en fitness.** Altis (Schothorsterlaan) en de gym aan de Hamseweg (boven de bouwmarkt). Vier
trainingsspelletjes: loopband, fiets, bankdrukken en bokszak. Trainen geeft fitness-ervaring, en elk niveau laat je
uithoudingsvermogen langer meegaan. Je kunt een beperkt aantal keren per dag trainen.

**Vissen en wormen steken.** Vissen kan aan elk water, met de hengel uit `fishing_01`. Wormen vangen brasem, mais en
brood vangen karper of voorn, en een voorn als levend aas vangt snoek vanaf visniveau 5. Mais en brood koop je in de
supermarkt. Wormen steek je zelf met de schop (uit `fishing_02`) op gras. Vis verkoop je per kilo aan de eigenaar van
Happy Garden: karper 4, brasem 2,50, voorn 3 en snoek 9 euro per kilo.

**Schietbaan met de luchtbuks.** Na `rats_01` blijven de blikken bij Roy aan De Bik staan als oefenbaan. De luchtbuks
werkt alleen op blikken en ratten, nooit op mensen of andere dieren. Een blik met 50 kogeltjes kost 12 euro in de kist
in de gang bij Roy. Raak schieten geeft schietervaring. Vanaf schietniveau 5 verkoopt Roy een vizier voor 75 euro.

**Fiets en reparatie.** Bij je huis staat vanaf het begin een fiets. Die gebruikt geen brandstof maar
uithoudingsvermogen, met de sprinttoets ga je hard en met B bel je. Onderdelen gaan in stappen stuk: spatbord, wiel,
band en ketting. Willem (de bijnaam van Jurn) repareert de fiets bij de fietshoek naast zijn deur aan het Zuivelhof,
voor een prijs per onderdeel, en haalt hem tegen betaling op. Speel je als Jurn, dan repareer je zelf en gratis.

**Scooter.** De beloning van `story_toetje`. Hij staat daarna bij je huis.

**Garages en overspuiten.** Autobedrijf Van Lunsen en Autobedrijf Piet Smink, allebei aan de Zevenhuizerstraat, spuiten
het voertuig waar je in rijdt in een andere kleur: fiets 25, scooter 60, auto 150 en trekker 220 euro. Ziet niemand het,
dan is je wanted level meteen weg. Na de helft van alle missies mag je gratis zelf spuiten in de spuithoek naast het
huis van Roy.

**Politie en wanted level.** Robert is de enige agent: eerlijk, kalm en droog. Te hard of door rood rijden, een auto
meenemen, iemand slaan, doorrijden na een aanrijding en een overval leveren sterren op (hoogstens drie), maar alleen als
Robert of een bewoner het ziet. Robert houdt je vriendelijk aan: een praatje, een boete (40, 120 of 300 euro) en een
lift naar je voordeur. Een lopende missie mislukt dan. Uit het zicht blijven laat de sterren weer zakken.

**Kluis.** In elk huis en op de boerderij staat een kluis voor geld en spullen. Wat je voor een lopende missie nodig
hebt, kun je er niet in leggen.

**Opslaan.** In elk huis bij het punt "Opslaan", op de boerderij, en vanzelf na elke missie. Zonder gezondheid word je
thuis wakker.

**Vaardigheden.** Het scherm Niveaus (L) toont fitness, schieten en vissen, elk van niveau 1 tot 10. Fitness groeit in
de sportschool, schieten met rake schoten, vissen met elke vangst.

**Verder vrij rondlopen.** Dag en nacht met een klok (een speldag duurt 48 minuten), verkeer dat de wegen volgt,
geparkeerde auto's die je kunt meenemen, bewoners op de stoep die je kunt groeten, en twaalf plekken in het
teleportmenu (F1).

## 6. Nieuw in deze versie

Alles hieronder is **nieuw**. Het is beschreven aan de hand van wat er op dit moment in de bestanden staat. Waar een
onderdeel nog niet af is, staat er "in aanbouw". Niets hiervan is al door een mens gespeeld.

**Nieuw: trainen met Willem (en de elektrische fiets).** Tussen 06:00 en 10:00 uur vraagt Willem (Jurn) je mee naar de
sportschool. Samen trainen gaat 1,3 keer zo snel als alleen. Na 5 trainingen noemt hij je Maat en stuurt hij je naar
fietsenwinkel Blom Hoogland aan de Zevenhuizerstraat. Kom je daar op je fiets en zet je hem bij de deur, dan bouwt
Willem hem gratis om tot elektrische fiets: rustig trappen gaat dan ongeveer 25 km per uur, sprinten 36, en het kost de
helft van de moeite. Wat kapot was, maakt hij meteen. Kom je zonder fiets, dan zegt hij alleen dat je op de fiets had
moeten komen. Let op: volgens de nieuwe openingstijden gaan de sportscholen pas om 07:00 uur open. Of dat botst met
trainen om 06:00 uur is nog niet getest.

**Nieuw: de telefoon.** Met P (of de deelknop of het touchpad van de controller) pak je de telefoon. Terug gaat met
Esc of Backspace. Er staan vier apps op:
- Berichten: gesprekken met je vrienden als tekstballonnen. Je schrijft terug met kant-en-klare berichtjes en de vriend
  antwoordt een paar tellen later. Missies kunnen met een bericht beginnen, en een nieuw bericht geeft een melding
  boven in beeld.
- Contacten: je vrienden met hun straat, een knop om te schrijven en een knop om te bellen. De kinderen hebben geen
  telefoon. Wie belt buiten een missie om krijgt een kort praatje of de voicemail.
- Kaart: de kaart van het dorp, schuiven en zoomen, een waypoint zetten op een plek of op een plaats uit de lijst, en
  de route aan of uit zetten. De navigatie zoekt de weg over de straten, toont hem op de minimap en op de kaart, telt
  de afstand af en zet een lichtbaken op de plek. Bij aankomst verdwijnt het waypoint vanzelf.
- Missies: de lopende missie met titel, samenvatting, gever, de stappen als afvinklijst (gedaan, nu bezig, en de rest
  nog verborgen als "..."), de tijd die over is, de beloning en de knop "Zet waypoint". Daaronder wat er nu te doen is,
  gegroepeerd in verhaal, klusjes en vrienden, elk met gever, straat, afstand en een waypointknop. Onderaan de
  voortgang: klaar en totaal per keten, het totaal, en het hoofdstuk van het verhaal. Vanaf de telefoon kun je geen
  missie starten of stoppen.

**Nieuw: missies waarin je een vriend belt.** Er is een nieuw soort stap: bellen. De missie wacht dan tot je in
Contacten de juiste vriend belt. De eerste keer legt het spel uit hoe dat gaat. Meestal is het Colin (Kale). Speel je
zelf als die vriend, dan bel je iemand anders. Er zijn nu 13 belstappen:
- `kenn_04` (Licht op De Bik): De slingers blijven donker. Bel Colin, die weet alles van lampjes (als Colin de held is: Rick)
- `phone_01` (Het tikkende pakket): Er zit een cijferslot op en het handschrift is van Colin. Bel hem (als Colin de held is: Jorrit)
- `phone_02` (Boomvlieger): Veel te hoog. Bel Colin, die heeft de langste ladder van Hoogland en omstreken (als Colin de held is: Kenn)
- `phone_03` (Karel ligt op het gras): Hij is van hout. Bel Wouter, die weet alles van vis (als Wouter de held is: Alesha)
- `phone_04` (De vogeltjesdans): Op het hoesje staat een waterjuffer. Dat is Nieuwland. Bel Colin, die kent daar iedereen (als Colin de held is: Cherly)
- `phone_05` (Bel een vriend): Vraag 1: hoe heet boerenkool in het Engels? Bel Colin (als Colin de held is: Cherly)
- `phone_05` (Bel een vriend): Vraag 2: hoeveel takten heeft een tweetaktmotor? Bel Roy (als Roy de held is: Michelle)
- `phone_05` (Bel een vriend): Vraag 3: wat is de grootste zoetwatervis van Nederland? Bel Wouter (als Wouter de held is: Jurn)
- `side_14` (De puzzelrit van Harm): Raadsel twee is te moeilijk. Bel Colin als hulplijn (als Colin de held is: Jorrit)
- `side_19` (Droog in Zeldert): De motor hoest alleen maar. Bel Roy, die weet alles van motoren (als Roy de held is: Kenn)
- `side_21` (Waar is het kasteel?): Bel Colin: wat is 'zandkasteel' in het Engels? (als Colin de held is: Cherly)
- `side_26` (De schat van schipper Barend): Waar houdt de weg op? Bel Wouter, die kent elk stukje oever (als Wouter de held is: Esmee)
- `story_11` (Hooi voor elkaar): Bel Colin en vraag hem en Cherly voor de krijgsraad (als Colin de held is: Roy)

De vijf telefoonmissies zelf (keten `phone`) staan in hoofdstuk 4.

**Nieuw: schaken met Rick (sidequest halverwege).** Als de helft van alle missies klaar is, stuurt Rick (Pagga) een
bericht: kom langs op De Koop, ik heb iets voor je telefoon, maar eerst een potje schaken. Op de kaart staat dan een
stip op zijn deur. Je speelt met wit op een echt schaakbord tegen de computer, je mag een paar zetten terugnemen en Rick
geeft commentaar. Verlies je, speel je remise of geef je op, dan mag je meteen opnieuw en speelt hij elke keer wat
zwakker. Win je, dan krijg je 25 euro en zet hij zijn apps op je telefoon. Daarna wil hij altijd nog een potje voor de
lol. Speel je zelf als Rick, dan heeft Esmee het bord en de apps. Dit is geen missie uit de missiebestanden: het telt
niet mee in de 99 en staat (nog) niet in de app Missies.

**Nieuw: de apps van Rick en winkels in de nacht.** Winkels, cafes en sportscholen hebben nu openingstijden:
supermarkten en winkels 08:00 tot 21:00, cafetaria's 11:00 tot 22:00, het restaurant 12:00 tot 22:00, cafes 15:00 tot
02:00, sportscholen 07:00 tot 22:00 en de fietsenwinkel 09:00 tot 18:00. Wie bij sluitingstijd binnen is, wordt naar
buiten gebracht. Tijdens een lopende missie is alles open. Met de apps van Rick kun je:
- een dichte deur openmaken met de telefoon. Dan telt het alarm af (ongeveer een halve minuut) tot je het in de app
  uitzet: stop een lopend streepje een paar keer in het groene vak. Een misser kost tijd. Lukt het niet, dan gaat de
  sirene en komt Robert. Supermarkten en Happy Garden hebben een beter slot.
- meeluisteren met de portofoon van Robert: wat hij en de meldkamer zeggen komt als regels in beeld en in een logboek,
  en Robert staat op de minimap.
- het politiesysteem hacken: een stip draait rond een ring en je drukt als hij in de opening staat. Alle sloten open
  voor het spoor compleet is, en je wanted level zakt van 2 of 3 sterren naar 1 ster. Daarna moet je even wachten voor
  een nieuwe poging.

**Nieuw: zalm roken bij Kenn.** Na `story_06` stuurt Kenn (Mark) af en toe 's middags een bericht: kom vanavond zalm
roken in de achtertuin aan De Bik, er staat een biertje koud. De uitnodiging geldt voor die avond, tussen 17:00 en
23:00 uur. Het roken is een klein spel van ongeveer 50 seconden: houd het vuur op de goede warmte, let op windvlagen en
keer de zalm op tijd. Daarna drinken jullie een biertje, eet je de vis (goed voor gezondheid en uithoudingsvermogen) en
zegt Kenn wat hij ervan vindt. Na 5 goede avonden koopt Kenn de vis die je vangt, tegen zijn eigen prijzen: karper
3,50, brasem 4, voorn 4,50 en snoek 7,50 euro per kilo. Speel je zelf als Kenn, dan vraagt Alesha je in jullie eigen
tuin en komt er geen nieuwe koper bij. Ook dit is geen missie uit de missiebestanden.

**Nieuw: sigaretten.** Een pakje van 20 kost 11 euro bij Peut en in de winkel van het nieuwe tankstation aan de Bunschoterstraat.
Roken maakt even rustig: stilstaand komt je uithoudingsvermogen sneller terug. Het is ook ongezond: elke sigaret kost
een beetje gezondheid, en een paar achter elkaar geven een hoest en maken sprinten een tijd zwaarder. Binnen wordt niet
gerookt.

**Nieuw: twee tankstations erbij.** Naast Peut aan de Zevenhuizerstraat zijn er nu het bemande tankstation "Esso" met winkel
aan de Bunschoterstraat (benzine 2,15 en diesel 1,85 euro per liter, winkel open van 06:00 tot 23:00) en het onbemande Tankpunt
met een betaalzuil en zonder winkel (benzine 1,99 en diesel 1,69). Rode diesel is er alleen bij Peut.

**Nieuw: de datum.** Het spel begint op 1 januari 2027. De klok toont nu ook de datum, en die loopt met de speldagen
mee.

## 7. Totalen en afhankelijkheden

| Groep | Keten | Missies | Totale beloning in euro |
|---|---|---|---|
| Verhaal | `story` | 23 | 3870 |
| Vrienden | `rodel` | 5 | 490 |
| Vrienden | `degraaf` | 4 | 445 |
| Vrienden | `smink_koop` | 4 | 490 |
| Vrienden | `tolsma` | 4 | 480 |
| Vrienden | `vanleeuwen` | 5 | 630 |
| Vrienden | `smink_bik` | 5 | 620 |
| Vrienden | `kenn` | 5 | 650 |
| Vrienden | `vastenburg` | 4 | 530 |
| Sidequests | `fishing` | 2 | 100 |
| Sidequests | `phone` | 5 | 490 |
| Sidequests | `rats` | 1 | 75 |
| Sidequests | `side` | 32 | 3500 |
| **Totaal** | 13 ketens | **99** | **12370** |

De kolom met euro's telt de vaste beloning per missie een keer (bij `fishing_01` de eerste keer), zonder spullen en
zonder wat je onderweg verdient met melk, hooi en oogst.

Wat opent wat (naast de vaste volgorde binnen elke keten):

- `rats_01` (Ratten achter het huis) opent: `rats_02`
- `story_02` (De lange weg naar huis) opent: `fishing_01`, `phone_01`, `side_01` t/m `side_07`
- `story_05` (Bertha, Bertha en Bertha) opent: `side_08` t/m `side_15`, `side_17` t/m `side_24`
- `story_06` (Oranje paaltjes) opent: `rodel_01`, `degraaf_01`, `smink_koop_01`, `tolsma_01`, `vanleeuwen_01`, `smink_bik_01`, `kenn_01`, `vastenburg_01`, `phone_02`, `rats_02`
- `story_08` (Het gerucht van Hoogland) opent: `side_16`
- `story_09` (Lampjes voor de regen) opent: `phone_03`
- `story_12` (Goud op stelen) opent: `smink_koop_04`, `tolsma_04`, `kenn_05`, `vastenburg_04`, `phone_04`, `side_25` t/m `side_32`
- `story_15` (De vergeten rivier) opent: `phone_05`
- `fishing_01` (Vers van de plas) opent: `fishing_02`

Als schets:

```
story_01 > story_bike > story_toetje > rats_01 > story_02 > ... > story_20
                                          |         |
                                          |         +-- side_01 (daarna side_02 ... side_07 op volgorde)
                                          |         +-- fishing_01 > fishing_02
                                          |         +-- phone_01 (daarna phone_02 na story_06, phone_03 na story_09,
                                          |                       phone_04 na story_12, phone_05 na story_15)
                                          |
                                          +-- rats_02 (ook story_06 nodig)

story_05 --- side_08 t/m side_15 (elk pas als de vorige klus klaar is)
             side_17 t/m side_24 vragen ook alleen story_05, maar wachten in de keten op side_16
story_06 --- de eerste missie van alle acht huishoudens, en rats_02
story_08 --- side_16
story_12 --- side_25 t/m side_32, en de slotmissies smink_koop_04, tolsma_04, kenn_05, vastenburg_04
```

Dit overzicht is gemaakt met `storyline.py` en `storyline_template.md` (hulpscripts buiten de repo). Verandert er iets
in `game/missions/data/` of `game/people/data/`, draai het script dan opnieuw.
