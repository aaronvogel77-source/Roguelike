# Arcana – Warum es nicht fesselt, und wie wir es umbauen

Stand 15.12., v0.58.0. Grundlage: Spieldaten (`data/*.json`), Bot-Messungen, GAME_DESIGN.md und Vergleiche mit Balatro, Slay the Spire, Hades, Vampire Survivors, Super Auto Pets, Teamfight Tactics, Backpack Battles und The Binding of Isaac.

Wichtig: Wir übernehmen **Prinzipien**, keine Inhalte. Arcana bleibt ein eigenes Spiel mit eigener Welt (Tarot, Familien, Krypta) und eigenen Regeln.

---

## 1. Kurzfassung

Arcana hat viele gute Teile: eine Run-Struktur mit Antes und Bossen, Shop, Fusion, Helden, Pakte, Endlos und schöne PixelLab-Grafik. Was fehlt, ist das, was Balatro süchtig macht:

1. **Die Dinge, die man findet, verändern Regeln nicht, sie erhöhen nur Zahlen.** Fast jedes Relikt heißt „+X % für Familie Y“. Zahlen-Boni spürt man nicht, Regelbrüche schon.
2. **Jede Familie ist ein eigener Silo.** Stäbe brennen, Schwerter bluten, Kelche heilen, Münzen geben Schild. Die beste Strategie ist fast immer „alles von einer Familie“, und die ist nach wenigen Runs bekannt.
3. **Seltene Figuren sind nur größere Zahlen.** Die Asse und fast alle Fusionsformen benutzen dieselben Fähigkeiten wie die Grundfiguren, nur mit mehr Angriff und Leben. Darum gibt es keinen Wow-Moment.
4. **Der Kampf hat keinen Höhepunkt.** Man sieht 15–25 Züge zu, am Ende steht Sieg oder Niederlage. In Balatro zählt man mit: Die Zahl explodiert, und man sieht genau, welcher Joker das bewirkt hat.
5. **Es gibt zu wenig, das man entdecken kann.** 20 Grundfiguren, 30 Relikte und 12 Tarot sind schnell gesehen. Es gibt keine geheimen Rezepte, keine Sammlung mit Lücken und keine Freischaltung durch Aufgaben.
6. **Ausprobieren kostet zu viel.** Durch die knappe Wirtschaft (Gold −25 %, teures Neuwürfeln) spielt man auf Nummer sicher, statt zu experimentieren.

---

## 2. Was Balatro richtig macht

| Prinzip | Wie es in Balatro wirkt | Stand in Arcana |
|---|---|---|
| **Regelbrecher statt Zahlen** | Viele Joker ändern, *wie* man spielt (Karte zählt doppelt, alle Karten zählen als Gesicht, kopiert den Nachbarn). | Fast nur „+%“-Werte. Die 8 Regelbrecher-Relikte (v0.53) sind der richtige Weg, aber zu wenige und zu selten. |
| **Drei Rechenstufen sichtbar** | +Chips, +Mult, ×Mult. Die Reihenfolge der Joker zählt. Ein ×Mult ganz rechts ist ein Ereignis. | Die Formel ist intern vorhanden (Angriff × Faktoren), aber unsichtbar. Man sieht nur „-13“. |
| **Die Zahl explodiert vor deinen Augen** | Punkte zählen hoch, der Ton steigt, die Flammen werden größer. Rekordhand = Glücksmoment. | Es gibt kein Gesamtergebnis und keine Wertung, nur Sieg oder Niederlage. |
| **Viele Joker mit klarer Idee** | Rund 150 Joker, jeder mit einer Idee in einem Satz. Man will sie alle sehen. | 20 Grundfiguren mit 4 Statusarten. Die Ideen wiederholen sich. |
| **Seltenheit = Persönlichkeit** | Häufige Joker: einfache Zahlen. Seltene: Motoren, die wachsen. Legendäre: verändern den ganzen Run. | Seltenheit = mehr Werte. |
| **Wachsende Joker** | Joker, die mit jeder Runde stärker werden. Man fiebert mit dem Zähler mit und hängt am Joker. | Wenige wachsende Relikte (Knochenzähler usw.), am Ende gedeckelt. Figuren wachsen nicht. |
| **Planeten und Tarot = Richtung** | Man levelt *eine* Handart über den Run hoch, das ist eine Strategie-Entscheidung. | Tarot gibt einer Figur +%. Daraus wird keine Richtung. |
| **Bosse kontern Builds** | Jeder Boss schwächt eine Spielweise. Man muss breit genug bauen oder Glück haben. | Es gibt Boss-Regeln, die aber selten einen bestimmten Build treffen. |
| **Freies Kaufen und Verkaufen** | Verkaufen bringt Geld, man probiert viel aus. Der Zins belohnt Sparen. Spannung zwischen Sparen und Ausprobieren. | Zins vorhanden; Ausprobieren ist zu teuer. |
| **Entdecken und Freischalten** | Sammlung mit Lücken. Joker werden durch Aufgaben frei, Decks und Einsätze ändern die Regeln. | Die Krypta schaltet Skins und Upgrades frei, aber wenig neue Spielinhalte. |
| **Kurze, dichte Entscheidungen** | Jede Hand ist eine Entscheidung (spielen oder abwerfen). Viele Entscheidungen pro Minute. | Der Kampf läuft passiv ab. Entscheidungen gibt es nur im Shop. |

## 3. Was andere Roguelites zeigen

- **Hades – Duo-Segen:** Bestimmte Kombinationen von zwei Göttern schalten einen seltenen dritten Segen frei. Diese Kombinationen sind **begehrenswert, selten und man sucht sie gezielt**. Genau das fehlt Arcana.
- **Vampire Survivors – Entwicklungen:** Waffe + passendes Item → verwandelte Superwaffe. Die Rezepte sind am Anfang **versteckt**, das Finden ist ein Fest, danach steht das Rezept in der Sammlung.
- **Slay the Spire – Boss-Relikte:** Sehr starke Relikte mit einem echten Nachteil („keine Heilung mehr“, „ein Energiepunkt mehr, aber Flüche“). Jede Wahl ist eine Weichenstellung für den Run. Dazu Karten entfernen: Man **formt** sein Deck.
- **Teamfight Tactics – Merkmale mit Stufen:** Jede Figur hat 2–3 Merkmale. Bei 2/4/6 Figuren mit demselben Merkmal kommt ein neuer Effekt dazu. Figuren gehören **mehreren** Gruppen an, so entstehen Kreuz-Builds. Dazu **Augments**: Regel-Karten zur Wahl an festen Punkten.
- **Super Auto Pets – Ketten-Auslöser:** Einfache Tiere, die sich gegenseitig auslösen („wenn ein Freund vor mir stirbt“). Die Reihenfolge ist das Rätsel.
- **Backpack Battles – Nachbarschaft:** Gegenstände wirken auf ihre Nachbarn. Die Anordnung ist ein eigenes Puzzle, und Rezepte verwandeln Gegenstände.
- **Binding of Isaac – Verwandlungen:** Drei Items einer Gruppe verwandeln die Figur sichtbar. Synergien sind **sichtbar** auf dem Charakter.

## 4. Die Diagnose im Detail (mit Zahlen)

1. **Gleichförmige Figuren:** Von 49 Figuren sind 30 legendär (Asse und Fusionsformen); fast alle haben denselben Auslöser und Effekt wie eine Grundfigur. Beispiel: Funkenträger, Funkenzorn, Infernoherrin und Sonneninferno setzen alle „nach dem Angriff Brennen“.
2. **Schwache Figuren sind tot:** Bots gewinnen mit dem Funkenträger 0 % von 99 Runs, mit dem Leichenpfänder 0,9 %. Eine Figur ohne Rolle wird nie genommen. In Balatro hat sogar ein schwacher Joker eine Nische.
3. **Relikte sind meist Zahlen:** Rund 20 von 30 Relikten sind „+% Angriff/Leben“ oder „+1 Status“. Die Abgrund-Relikte sind alle reine Prozentwerte.
4. **Keine sichtbare Rechnung:** Der Spieler sieht nicht, *warum* er gewinnt. Ohne Ursache gibt es keine Freude am Kombinieren.
5. **Kampf zu lang für zu wenig Inhalt:** 15–25 Züge mit denselben Treffern. Es gibt keinen Höhepunkt und keine Entscheidung während des Kampfes.
6. **Schwierigkeit verdeckt das Problem:** Härtere Wirtschaft macht das Spiel nicht spannender, nur vorsichtiger. Spannung entsteht durch Möglichkeiten, nicht durch Knappheit.

---

## 5. Umbau-Vorschläge

Geordnet nach Wirkung. Die Säulen A–D sind der Kern, E–J verstärken ihn.

### Säule A – Figuren werden „Joker“: Eine Regel je Figur
- Jede Figur bekommt **eine eigene Idee in einem Satz**, keine Zahlenvariante einer anderen.
- Ziel: **60–80 Figuren** im Pool, aber nicht alle sofort frei (siehe Säule F).
- Die Fähigkeiten verteilen sich auf **Verben**, die quer zu den Familien liegen:
  - **Kopieren:** „Kopiert die Fähigkeit des rechten Nachbarn.“
  - **Wiederholen:** „Löst die Fähigkeit der Figur vor ihr ein zweites Mal aus.“
  - **Umwandeln:** „Dein Schild zählt auch als Angriff.“ / „Brennen auf Gegnern wird zu Blutung.“
  - **Wachsen:** „+1 Angriff dauerhaft, jedes Mal wenn eine Figur verkauft wird.“ (sichtbarer Zähler)
  - **Bedingt:** „×2 Angriff, wenn sie die einzige Kelch-Figur ist.“
  - **Wirtschaft:** „Verkaufswert +2 je Sieg.“ / „Zins zählt bis 50 Gold.“
  - **Position:** „Wirkt nur ganz hinten: alle vor ihr +1 Angriff je Zug.“
  - **Opfer:** „Frisst beim Kampfbeginn den linken Nachbarn und erhält seine Werte.“
- **Seltenheit = Art der Idee:**

  | Seltenheit | Art der Idee | Beispiel |
  |---|---|---|
  | Gewöhnlich | einfache Zahl oder Status | „+2 Brennen nach dem Angriff“ |
  | Selten | Bedingung oder Kombination | „Gegen brennende Gegner ×1,5“ |
  | Episch | Motor (wächst oder löst andere aus) | „Jede Blutung, die das Team setzt, gibt ihr +1 Angriff dauerhaft“ |
  | Legendär | Regelbruch, der den Run lenkt | „Alle Status-Effekte deines Teams wirken doppelt, sie selbst greift nie an“ |

### Säule B – Der Kampf bekommt eine sichtbare Wertung
Drei Wege, vom kleinsten zum größten Umbau:

1. **Wertungs-Leiste über dem Kampf (klein):**
   - Jeder Treffer zeigt seine Rechnung: Grundangriff + Boni, dann × Faktoren, mit den Symbolen der Quellen, die kurz aufleuchten.
   - Ein Gesamtzähler „Schaden in diesem Kampf“ läuft mit. Rekorde werden gefeiert.
2. **Salven statt Duell (mittel):**
   - Jeder Zug ist eine **Salve**: Alle Figuren tragen von links nach rechts zum Treffer bei (+Angriff, +Faktor, ×Faktor), dann schlägt der Gesamtwert auf die Gegner.
   - Die Reihenfolge wird zur Strategie, und jede Salve ist ein kleiner Höhepunkt.
   - Gegner schlagen zurück. Leben und Schild bleiben wichtig.
3. **Aktive Kampfrunde (groß):**
   - Vor jeder Salve wählt der Spieler aus 1–2 Möglichkeiten, z. B. eine Figur „aufladen“ oder eine Tarot-Karte spielen.
   - Mehr Entscheidungen, aber kein Auto-Battler mehr. Das wäre der größte Umbau.

### Säule C – Kreuz-Synergien statt Familien-Silos
- **Zweites Merkmal je Figur** (Stand: Klasse fehlt), z. B. *Ritter, Hexe, Untoter, Händler, Bestie, Heiliger, Dieb, Gelehrter*.
- **Stufen-Boni** bei 2/4/6 Figuren eines Merkmals, die **Regeln** freischalten, keine Prozente. Beispiel: „Untote 3: Die erste gefallene Figur steht als Skelett wieder auf.“
- Die Familien bleiben, aber jede Figur zählt zu zwei Gruppen. So entstehen viele **Kreuz-Builds** (Brennende Untote, Händler-Ritter …).

### Säule D – Begehrenswerte, seltene Kombinationswege
- **Verwandlungen (Vampire-Survivors-Prinzip):** Figur X + bestimmtes Relikt oder Ausrüstung → **verwandelte Figur** mit völlig neuer Regel und eigener PixelLab-Grafik.
  - Die Rezepte sind **versteckt**. Ein Hinweis-Schatten erscheint in der Sammlung, sobald man eine der Zutaten besitzt.
  - Ersetzt die heutigen Fusionsformen, die nur Werte erhöhen.
- **Duo-Relikte (Hades-Prinzip):**
  - Hat man Figuren zweier bestimmter Merkmale oder Familien, kann im Shop ein **Duo-Relikt** erscheinen, das es nur mit genau dieser Kombination gibt.
  - Beispiel: Stäbe + Kelche → „Brennende Heilung: Heilung setzt Brennen auf den vordersten Gegner.“
- **Boss-Relikte mit Preis (Slay-the-Spire-Prinzip):**
  - Nach jedem Boss gibt es 3 sehr starke Relikte mit echtem Nachteil. Zur Wahl stehen auch Seelen oder Gold.
  - Beispiel: „×2 Angriff für alle, aber kein Neuwürfeln mehr.“
- **Legendäre Figuren** gibt es nur über besondere Quellen (Boss-Truhe, Ereignis, Abgrund), mit sichtbarem Lichteffekt im Shop.

### Säule E – Wachstum, das man verfolgt
- Wachsende Figuren und Relikte bekommen einen **großen Zähler auf der Karte**. Er steigt mit Sound und Animation.
- Kein fester Deckel, sondern **abnehmender Zuwachs**, damit Endlos spannend bleibt.
- „Lieblingsfigur des Runs“: Am Run-Ende zeigt eine Statistik, welche Figur wie viel beigetragen hat.

### Säule F – Entdecken und Sammeln
- **Sammlung (Grimoire) mit Lücken:** unbekannte Figuren und Relikte als Silhouette, mit Hinweis.
- **Freischalten durch Aufgaben statt Seelenglut:** „Gewinne mit 4 brennenden Figuren“ → schaltet den „Aschekönig“ frei. Jeder Run hat ein Ziel über den Sieg hinaus.
- **Start-Decks oder Helden mit Regelvarianten:** „Nur 2 Plätze, aber jede Figur ×2“, „Shop zeigt nur Seltene, aber doppelter Preis“.
- **Tägliche Seeds und Herausforderungen.**

### Säule G – Ausprobieren belohnen
- Mehr Gold im Umlauf, **Verkaufen bringt mehr** (wachsender Verkaufswert), günstigeres Neuwürfeln am Anfang jedes Shops.
- **Tags oder Gutscheine beim Überspringen** eines Kampfs (Risiko gegen Belohnung).
- **Shop-Vorschau**: Eine Figur kann man für 1 Gold „reservieren“.

### Säule H – Bosse und Gegner, die Builds herausfordern
- Jeder Boss hat eine Regel, die eine Spielweise trifft („Brennen heilt mich“, „Die erste Figur zählt nicht“, „Status-Effekte halbiert“).
- Der Boss ist **vor** dem Ante sichtbar, man kann sich vorbereiten.

### Säule I – Kürzere Kämpfe, mehr Höhepunkte
- Ziel: 5–10 Züge statt 15–25, dafür jeder Zug bedeutender.
- Große Treffer mit Zeitlupe, Bildschirm-Wackeln und steigendem Ton.

### Säule J – Tarot als Richtung
- Tarot-Karten werden zu **Richtungsentscheidungen** wie die Planeten in Balatro: „Alle Brennen-Effekte +1 Stufe (für den Rest des Runs)“.
- Es gibt eine Stufen-Tafel je Status oder Merkmal, die man über den Run hochlevelt.

---

## 6. Vorschlag für die Reihenfolge

Jeder Schritt bleibt spielbar und wird einzeln deployt:

1. **Prototyp „Sichtbare Rechnung“** (Säule B1 + I): Wertungsleiste und kürzere Kämpfe. So spürt man schnell, ob das Kombinieren Spaß macht.
2. **Figuren-Neuentwurf, Welle 1** (Säule A + C): 24 Figuren mit Regel-Ideen und zweitem Merkmal, mit Stufen-Boni. Der Game-Designer legt sie vor, du wählst aus.
3. **Verwandlungen und Duo-Relikte** (Säule D): ersetzen die heutigen Fusionsformen.
4. **Sammlung und Freischalten** (Säule F).
5. **Wirtschaft und Bosse nachziehen** (Säulen G + H), mit Bots messen.
6. **Welle 2 und 3 der Figuren**: auf 60–80 Figuren erweitern.

Risiken:
- Großer Inhaltsumfang, vor allem PixelLab-Grafik für neue Figuren und Verwandlungen.
- Balance neu messen; die Bots müssen neue Regeln verstehen.
- Spielstände von heute werden nach dem Umbau ungültig.
