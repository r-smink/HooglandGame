# Telefoonmissies

Overzicht van alle missies die de telefoon gebruiken: missies waarin je een vriend moet bellen voor hulp, en
zijmissies die beginnen met een bericht. De data staat in `game/missions/data/`, de regels in `docs/GAMEPLAY.md`.

- 11 missies hebben een belstap: 6 bestaande missies en 5 nieuwe.
- 13 belstappen in totaal: 8 keer Colin, 3 keer Wouter, 2 keer Roy.
- 5 missies beginnen met een bericht, allemaal in de nieuwe keten `phone`.
- Het spel telde toen 99 missies (was 94). Met verhaal v2 (Boer Henk en het Dorpsfeest Hoogland) zijn het er 113.

Bellen lukt tijdens een belstap altijd: de vriend neemt meteen op, ook 's nachts. Geen voicemail, geen tijdsdruk.
De eerste keer dat een missie om een telefoontje vraagt legt het spel uit hoe bellen werkt.

## Bestaande missies met een belstap

| Id | Titel | Keten | Start | Wie je belt en waarom | Wat de vriend doet | Beloning | Komt vrij |
|---|---|---|---|---|---|---|---|
| `side_14` | De puzzelrit van Harm | `side` (14) | Persoon: Harm, bij de kerk | Colin, als hulplijn bij raadsel twee | Weet het antwoord: de kapel van Coelhorst | 130 euro | Na `story_05` en `side_13` |
| `side_19` | Droog in Zeldert | `side` (19) | Persoon: Nel, in Zeldert | Roy, want de bijgevulde diesel van Bram hoest alleen maar | Legt uit hoe je de motor ontlucht | 115 euro | Na `story_05` en `side_18` |
| `side_21` | Waar is het kasteel? | `side` (21) | Persoon: Nigel, in Vliegerveld | Colin, voor het Engelse woord voor zandkasteel | Vertaalt, en bedenkt het plan: bouw er een en neem koekjes mee | 110 euro | Na `story_05` en `side_20` |
| `side_26` | De schat van schipper Barend | `side` (26) | Persoon: Nel, in Zeldert | Wouter, want hij kent elk stukje oever van de Eem | Vertelt waar de weg ophoudt: zijn eigen visstek | 145 euro | Na `story_12` en `side_25` |
| `kenn_04` | Licht op De Bik | `kenn` (4) | Persoon: Alesha, op De Bik | Colin, want de slingers blijven donker | Weet welk lampje het is: altijd het eerste | 130 euro | Na `story_06` en `kenn_03` |
| `story_11` | Hooi voor elkaar | `story` (16) | Persoon: Jorrit, Sportlaan | Colin, om hem en Cherly te vragen voor de krijgsraad | Zegt ja en komt die avond naar de schuur | 100 euro | Na `story_10` |

In elke missie is de belstap een extra stap midden in het bestaande verhaal. De rest van de missie is gelijk
gebleven, op een paar regels tekst na die op het telefoontje aansluiten. In `kenn_04` is er ook een korte werkstap
bijgekomen (het eerste lampje vastdraaien).

## Nieuwe telefoonmissies

Keten `phone`, bestand `game/missions/data/phone.json`. Ze worden na elkaar gespeeld en beginnen alle vijf met
een bericht op de telefoon.

| Id | Titel | Keten | Start | Wie je belt en waarom | Wat de vriend doet | Beloning | Komt vrij |
|---|---|---|---|---|---|---|---|
| `phone_01` | Het tikkende pakket | `phone` (1) | Bericht van Esmee, daarna persoon: Esmee op De Koop | Colin, want zijn handschrift staat op het pakket en er zit een cijferslot op | Vertelt de code. Het pakket is zijn cadeau voor jouw werk op de boerderij van Henk | 55 euro | Na `story_02` (vroeg) |
| `phone_02` | Boomvlieger | `phone` (2) | Bericht van Rosan, daarna persoon: Rosan op de Sportlaan | Colin, want hij heeft de langste ladder van Hoogland | Komt zelf naar de speeltuin en houdt de ladder vast terwijl jij klimt | 80 euro | Na `story_06` en `phone_01` |
| `phone_03` | Karel ligt op het gras | `phone` (3) | Bericht van Lusanne, daarna persoon: Lusanne op De Koop | Wouter, want de enge vis bij de plas blijkt van hout | Herkent de wisseltrofee van de hengelclub en komt naar beneden om hem aan te nemen | 95 euro | Na `story_09` en `phone_02` (midden) |
| `phone_04` | De vogeltjesdans | `phone` (4) | Bericht van Rick, daarna plek: het maïsveld van Henk | Colin, want de gevonden telefoon komt uit Nieuwland | Weet van wie hij is en wacht je op aan de Waterspin | 110 euro | Na `story_12` en `phone_03` |
| `phone_05` | Bel een vriend | `phone` (5) | Bericht van Kenn, daarna plek: de stoep voor De Noot | Colin, Roy en Wouter: drie quizvragen, drie jokers | Colin weet het Engelse woord voor boerenkool, Roy het aantal takten, Wouter de grootste vis | 150 euro | Na `story_15` en `phone_04` (laat) |

## Als je zelf de vriend bent

Wie als Colin, Roy of Wouter speelt kan zichzelf niet bellen. Dan helpt iemand anders, met eigen tekst:

| Missie | Normaal | Als je die vriend zelf bent |
|---|---|---|
| `side_14` | Colin | Jorrit |
| `side_19` | Roy | Kenn |
| `side_21` | Colin | Cherly |
| `side_26` | Wouter | Esmee |
| `kenn_04` | Colin | Rick |
| `story_11` | Colin | Roy (met Michelle) |
| `phone_01` | Colin | Jorrit |
| `phone_02` | Colin | Kenn (hij komt dan ook zelf met de ladder) |
| `phone_03` | Wouter | Alesha (je brengt Karel dan naar De Bik) |
| `phone_04` | Colin | Cherly |
| `phone_05` | Colin, Roy, Wouter | Cherly, Michelle, Jurn |

Hetzelfde geldt voor een bericht: het bericht van Rick (`phone_04`) komt van Esmee als je Rick bent, dat van
Kenn (`phone_05`) van Alesha als je Kenn bent.

## Voor wie missies schrijft

### De stap `call`

```
{"type": "call", "person": "colin", "text": "Bel Colin voor hulp",
 "lines": [{"who": "boone", "text": "..."}, {"who": "colin", "text": "..."}],
 "meet": [-30, 665],
 "if_hero": {"colin": {"person": "jorrit", "text": "Bel Jorrit voor hulp", "lines": [...]}}}
```

- De stap is klaar als de speler die persoon belt met de telefoon (Contacten, Bellen). De `lines` zijn het
  gesprek. Daarna gaat de missie verder. Een telefoontje naar iemand anders is een gewoon praatje en telt niet.
- `person` moet een contact zijn: een volwassene uit `people/data/friends.json`. `lines` is verplicht.
- `text` is het doel op het scherm. Het spel zet er zelf achter hoe je belt.
- `meet` (alleen bij `call`, optioneel): na het gesprek staat de vriend op die plek tot de missie voorbij is.
  Zet er een `talk` stap met dezelfde persoon achter en de vriend is er echt. Niet gebruiken voor `jurn`:
  Willem heeft zijn eigen plekken.
- `if_hero`: wat er anders is voor een bepaalde held. Verplicht bij een `call` naar iemand die gekozen kan
  worden als held, met een andere `person`. Mag op elke stap staan, dus ook op de `talk` stap erna. Alles wat
  je niet noemt blijft gelijk. `type` kan niet veranderen.
- Een missie mag nooit onmogelijk worden: laat een belstap dus niet afhangen van tijd, plaats of geld.

### Beginnen met een bericht

```
"start": {"person": "esmee", "message": {"from": "esmee", "text": "Boone, kom je even?"}}
"start": {"at": "field_maize", "message": {"from": "rick", "from_if_hero": "esmee", "text": "..."}}
```

- Zodra de missie gestart kan worden komt het bericht een keer binnen (tag `mission_<id>`). Daarna begint de
  missie zoals altijd: bij de persoon of op de plek. Het bericht is dus de aankondiging, niet de start zelf.
- `from` is een persoon uit de people data. Kan die persoon de held zijn, dan is `from_if_hero` verplicht
  (iemand anders die dan schrijft), en mag `text_if_hero` een andere tekst geven.
- Niet elke zijmissie hoeft een bericht te hebben. Het werkt het best als de afzender iets ziet of hoort dat
  de speler niet kan weten.

### Code

| Wat | Waar |
|---|---|
| Stap en bericht controleren | `MissionBook.find_mistakes()` in `game/missions/mission_book.gd` |
| Versie voor de held kiezen | `MissionBook.use_own_versions(hero)` |
| Telefoontje beantwoorden | `Missions.answer_call(person)`, `Missions.get_wanted_call()` |
| Koppeling met de telefoon | `game/missions/friend_calls.gd` (deel van `GameParts`, meldt zich bij `PhoneCalls.handlers`) |
| Bericht versturen | `Missions._send_start_message()`, via `PhoneState.receive()` |
| Tests | `game/tests/unit/test_friend_calls.gd`, `game/tests/unit/test_missions.gd` |
