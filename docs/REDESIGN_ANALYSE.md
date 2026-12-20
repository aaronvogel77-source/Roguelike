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

---

## 7. Die vier Kombinationswege genau erklärt

Alle Beispiele gehen vom gewählten **Salven-Kampf** aus:
- Jeder Zug addiert jede Figur von links nach rechts ihren Beitrag zur Salve: **Kraft** (+), **Faktor** (+) oder **×Faktor**.
- Am Ende gilt: **Schaden = Kraft × Faktor**. Er trifft den vordersten Gegner, und die Gegner schlagen zurück.
- Die Namen der Beispielfiguren sind Platzhalter.

### 7.1 Zweites Merkmal (Klassen mit Stufen)

**Idee:** Jede Figur trägt zwei Etiketten, ihre **Familie** (Münzen, Stäbe, Kelche, Schwerter) und eine **Klasse**, zum Beispiel:

| Klasse | Thema der Stufen-Boni |
|---|---|
| Ritter | stehen vorne, schützen |
| Hexe | Status-Effekte (Brennen, Fluch …) |
| Untoter | Tod und Wiederkehr |
| Händler | Gold, Zins, Verkauf |
| Bestie | wächst im Kampf |
| Heiliger | Heilung, Schild |
| Dieb | Gold stehlen, Gegner schwächen |
| Gelehrter | Tarot und Fähigkeiten verstärken |

**Wie es wirkt:** Oben im Planungsbildschirm siehst du die Klassen deines Teams mit Zählern. Ab 2, 4 oder 6 Figuren einer Klasse leuchtet eine **neue Regel** auf, keine Prozent-Zahl.

*Beispiel Untote:*
- **2 Untote:** Die erste gefallene Figur steht mit 1 Leben wieder auf.
- **4 Untote:** Jede gefallene Figur gibt der Salve dieses Zugs ×1,5.
- **6 Untote:** Gefallene Figuren kämpfen als Geister weiter (halbe Kraft).

**Warum es fesselt:**
- Ein „Brennender Untoter“ zählt für Stäbe **und** für Untote. Darum gibt es nicht mehr nur 4 Builds, sondern viele Mischungen (4 Familien × 8 Klassen).
- Im Shop fragst du dich bei jeder Figur: Passt sie zu meiner Familie, zu meiner Klasse, oder lohnt sich ein Wechsel?

**Aufwand:**
- Pro Figur nur ein zusätzliches Etikett.
- 8 Klassen × 3 Stufen = 24 Regeln.
- Grafik: 8 Klassen-Symbole (PixelLab).

### 7.2 Versteckte Verwandlungen

**Idee:** Eine bestimmte Figur verwandelt sich mit einem bestimmten **Gegenstand** (Relikt oder Ausrüstung) in eine **neue Figur mit neuer Regel und eigener Grafik**. Sie ersetzt die heutige Fusion, die nur Werte erhöht.

*Beispiel:*
- **Funkenträger** (Stäbe/Hexe): „Nach dem Angriff: Ziel Brennen 2.“
- \+ Relikt **Ewige Glut**
- → verwandelt sich nach dem nächsten Kampf in den **Glutpropheten**: „Brennen auf Gegnern zählt in jeder Salve als ×Faktor (1 Brennen = ×1,1).“
- Die Werte bleiben, und das Relikt bleibt auch erhalten.

**Wie man sie findet:**
- Am Anfang kennt niemand die Rezepte.
- Besitzt du eine der beiden Zutaten, glimmt die Figur im Shop leicht, und in der Sammlung erscheint ein **Schatten mit Rätsel-Hinweis** („Eine Flamme, die nie erlischt …“).
- Nach der ersten Verwandlung steht das Rezept für immer in der Sammlung.

**Warum es fesselt:**
- Jeder Run kann eine neue Entdeckung bringen.
- Du baust **gezielt** auf eine Verwandlung hin, weil du weißt, wie stark sie ist.
- Das ist der seltene, begehrenswerte Weg, der heute fehlt.

**Aufwand:**
- Je Verwandlung eine neue Figur (Regel + PixelLab-Grafik).
- Start mit 12–16 Verwandlungen, später mehr.

### 7.3 Duo-Relikte

**Idee:** Es gibt eine eigene, seltene Relikt-Gruppe. Ein Duo-Relikt kann **nur erscheinen, wenn du zwei bestimmte Gruppen im Team hast**, zum Beispiel mindestens 2 Stäbe-Figuren **und** 2 Kelch-Figuren.

*Beispiele:*
- **Stäbe + Kelche → „Läuterndes Feuer“:** Jede Heilung setzt gleich viel Brennen auf den vordersten Gegner.
- **Schwerter + Münzen → „Blutzoll“:** Jede Blutung, die ein Gegner erleidet, gibt dir 1 Gold (höchstens 5 je Kampf).
- **Untote + Heilige → „Zwielicht-Messe“:** Wiederkehrende Figuren kommen mit vollem Leben zurück.

**Wie es wirkt:**
- Erfüllst du eine Bedingung, leuchtet im Shop ein besonderes **Duo-Pack**, oder in der Schatzkammer liegt ein Duo-Relikt zur Wahl.
- In der Sammlung siehst du alle Duo-Paare als Raster mit Lücken.

**Warum es fesselt:**
- Es belohnt **Mischungen** statt reiner Familien-Teams.
- Man jagt gezielt nach fehlenden Feldern im Raster.

**Aufwand:**
- 6 Familien-Paare plus ausgewählte Klassen-Paare, also anfangs etwa 12 Duo-Relikte.
- Je Duo-Relikt ein Symbol (PixelLab).

### 7.4 Boss-Relikte mit Preis

**Idee:** Nach jedem Boss wählst du 1 von 3 **sehr starken** Relikten, die **jedes einen echten Nachteil** haben. Statt eines Relikts kannst du auch Gold oder Seelen nehmen. Das ersetzt die heutige Schatzkammer.

*Beispiele:*
- **Krone des Tyrannen:** Die Salve ×2, aber du hast einen Teamplatz weniger.
- **Verfluchter Geldsack:** +50 % Gold aus jeder Quelle, aber kein Neuwürfeln mehr.
- **Schwarzer Spiegel:** Jede Fähigkeit wirkt doppelt, aber deine Figuren starten mit halbem Leben.

**Warum es fesselt:**
- Jede Wahl ist eine **Weichenstellung**: Der Run fühlt sich danach anders an.
- Die Nachteile zwingen dich, umzubauen und neue Kombinationen zu finden.

**Aufwand:**
- Anfangs 12–15 Boss-Relikte, wenig Grafik.
- Die Abgrund-Relikte vom Endlos-Modus können in dieses System aufgehen.

### 7.5 Wie die vier zusammenspielen

| Weg | Wann im Run | Gefühl |
|---|---|---|
| Zweites Merkmal | jeder Shop | Grundgerüst: Welche Richtung baue ich? |
| Verwandlung | jederzeit, selten | Entdeckung, Wow-Moment |
| Duo-Relikt | wenn die Mischung steht | Belohnung für mutige Mischungen |
| Boss-Relikt | nach jedem Boss (alle 3 Kämpfe) | große Weichenstellung |

Alle vier zusammen ergeben den Kreislauf „Ich baue eine Richtung → finde etwas Seltenes → verändere meine Richtung“. Genau dieser Kreislauf macht Balatro fesselnd. Man kann sie aber auch einzeln oder nacheinander einbauen.

---

## 8. Prototyp-Entwurf: Salven-Kampf mit 4 Klassen und 16 Figuren

Ziel: schnell spielbar testen, ob Kombinieren jetzt Spaß macht. Das heutige Spiel bleibt daneben unverändert spielbar.

### 8.1 Wo man ihn spielt
- Im Hauptmenü gibt es einen neuen Eintrag **„Salven-Prototyp“**.
- Run-Ablauf wie heute: Antes, Shop, Packs, Bosse, Helden.
- Im Shop erscheinen **nur die 16 neuen Figuren**.
- Relikte, Tarot und Ausrüstung bleiben vorerst wie heute.

### 8.2 Die Salve (ersetzt „vorderste gegen vorderste“)
Jeder Zug läuft so ab:
1. Brennen und Blutung ticken, Zugbeginn-Fähigkeiten lösen aus (wie heute).
2. **Deine Salve:** Sie beginnt bei *Kraft 0 × Faktor 1*. Von **hinten nach vorne** tritt jede lebende Figur hervor:
   - Sie legt ihren **Angriff als Kraft** dazu.
   - Ihre Salven-Fähigkeit wirkt: +Kraft, +Faktor oder ×Faktor.
   - Auf dem Bildschirm zählt die Rechnung sichtbar mit, mit steigendem Ton.
3. Die vorderste Figur feuert: **Schaden = Kraft × Faktor**. Er trifft den vordersten Gegner, der **Überschuss trifft den nächsten**.
4. Die Gegner feuern gleichzeitig ihre eigene Salve nach denselben Regeln auf deine vorderste Figur. Schild fängt ab.
5. Ein Kampf dauert etwa 3–8 Züge statt 15–25. Das Gegnerleben wird dafür neu abgestimmt und mit Bots gemessen.

**Folgen:**
- **Reihenfolge zählt:** ×Faktor-Figuren gehören nach vorne, damit sie möglichst viel Kraft vervielfachen. +Kraft-Figuren gehören nach hinten.
- **Vorne steht der Schildträger:** Er wird getroffen und feuert.

### 8.3 Vier Klassen (zweites Merkmal)
Jede Figur hat eine **Familie** und eine **Klasse**. Ab 2 bzw. 4 verschiedenen Figuren einer Klasse wird die Stufen-Regel aktiv:

| Klasse | 2 Figuren | 4 Figuren |
|---|---|---|
| **Ritter** | Die vorderste Figur startet mit Schild = 25 % ihres Lebens. | Jeder Treffer auf einen Ritter gibt der nächsten Salve +0,5 Faktor. |
| **Hexe** | Alle Status-Effekte deines Teams +1. | Jeder Status-Stapel auf dem vordersten Gegner: Salve +0,1 Faktor. |
| **Untoter** | Die erste gefallene Figur steht mit 1 Leben wieder auf. | Jede gefallene Figur: alle weiteren Salven ×1,25 (stapelt). |
| **Händler** | +2 Gold nach jedem Sieg. | Salve +1 Faktor je 10 Gold, das du besitzt (höchstens +5). |

### 8.4 Die 16 Figuren (4 Familien × 4 Klassen)
Seltenheit: Gewöhnlich = einfache Zahl, Selten = Bedingung, Episch = wächst, Legendär = Regelbruch.

| Familie | Ritter | Hexe | Untoter | Händler |
|---|---|---|---|---|
| **Münzen** | **Münzknappe** (gewöhnlich): Kampfbeginn Schild 5. Salve: +1 Kraft je 3 eigene Schildpunkte. | **Goldhexe** (selten): Salve +0,2 Faktor je Münz-Figur im Team. | **Grabräuber** (episch): Stirbt irgendeine Figur: +1 Gold und dauerhaft +1 Angriff (Zähler auf der Karte). | **Wucherer** (legendär): Salve ×(1 + Gold ÷ 50). Dein Gold wird zum ×Faktor. |
| **Stäbe** | **Fackelritter** (gewöhnlich): Steht er vorne, setzt die Salve Brennen 3 auf das Ziel. | **Glutweberin** (selten): Salve ×(1 + 0,05 je Brennen auf dem vordersten Gegner). | **Aschengeist** (selten): Stirbt er: alle Gegner Brennen 4, er kehrt einmal mit 1 Leben zurück. | **Funkenkrämer** (gewöhnlich): Jeder Gegner, der brennend stirbt: +1 Gold. |
| **Kelche** | **Kelchwächter** (gewöhnlich): Zugbeginn: Die vorderste Figur heilt 3, Überheilung wird Schild. | **Fluchschenkin** (selten): Nach deiner Salve: Die nächste Gegner-Salve hat −0,5 Faktor (Fluch). | **Ertrunkene Braut** (episch): Stirbt ein Verbündeter, erhält sie dauerhaft die Hälfte seines Angriffs. | **Weinhändler** (gewöhnlich): Nach dem Sieg +1 Gold je Figur mit vollem Leben. |
| **Schwerter** | **Klingenritter** (gewöhnlich): Salve +1 Kraft je Blutung auf dem vordersten Gegner. | **Blutleserin** (selten): Nach deiner Salve: alle Gegner +2 Blutung. | **Henker** (episch): Tötet deine Salve einen Gegner, ist die nächste Salve ×1,5 (stapelt im Kampf). | **Spiegelhändler** (legendär): Kopiert die Fähigkeit der Figur direkt hinter ihm. |

Verteilung: 6 gewöhnlich, 5 selten, 3 episch, 2 legendär.

### 8.5 Grafik
- Vorerst werden die vorhandenen PixelLab-Figuren wiederverwendet: je neue Figur die passendste alte.
- Neu von PixelLab kommen 4 Klassen-Symbole und die Salven-Anzeige (Rahmen, Kraft- und Faktor-Plakette).
- Eigene Figurengrafiken folgen erst, wenn der Prototyp überzeugt.

### 8.6 Was der Prototyp beantworten soll
- Macht das Zuschauen der Salve Spaß, und versteht man, warum man gewinnt?
- Sucht man im Shop gezielt nach Klassen und Kombinationen?
- Fühlen sich die episch und legendär seltenen Figuren wie ein Fund an?

---

## 9. Entwurf Runde 3: Ein Gegner, steigendes Leben, Salven wie Hände

### 9.1 Der Kampf („Prüfung“)
- **Ein Gegner pro Kampf** mit einer Lebenszahl. Pro Ante gibt es drei Kämpfe: Klein, Groß und Boss.
- Du hast **4 Salven**. Jede Salve rechnet von hinten nach vorne Kraft × Faktor (× weitere Faktoren) und zieht den Schaden vom Gegnerleben ab.
- Ist das Leben nach der letzten Salve nicht auf 0, ist der Run verloren. Deine Figuren sterben nie.
- **Jede ungenutzte Salve bringt +1 Gold.**
- **Brennen und Blutung** bleiben als Dauerschaden am Gegner: Sie ticken jeden Zug.
- **Gegnerleben** (Richtwert, wird mit Bots geprüft):

| Ante | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| Klein | 30 | 75 | 190 | 470 | 1 200 | 2 900 | 7 300 | 18 000 |
| Groß | ×1,5 | | | | | | | |
| Boss | ×2 | | | | | | | |

### 9.2 Gegner-Druck (jeder Zug, vor deiner Salve)
Jeder normale Gegner hat einen Druck-Effekt, große Gegner einen stärkeren:

| Druck | Wirkung |
|---|---|
| Lähmung | Eine zufällige Figur trägt diese Salve nichts bei. |
| Schwäche | Faktor −0,5 in dieser Salve. |
| Panzer | Die ersten 10 % des Lebens je Salve werden geblockt. |
| Heilung | Der Gegner heilt 5 % seines Lebens. |
| Dieb | −1 Gold je Zug (höchstens 3 je Kampf). |

### 9.3 Bosse (Regel für den ganzen Kampf, dazu Druck)
- **Familie gesperrt:** Münz- / Stab- / Kelch- / Schwert-Figuren tragen nichts bei (je ein Boss).
- **Rechnung gestört:** Faktor halbiert · vorderste Figur zählt nicht · nur 3 Salven · jede Salve höchstens 25 % des Bosslebens.
- **Reihenfolge-Tricks:** Reihe wird vor jeder Salve gemischt · hinterste Figur ist stumm · Reihe wird umgedreht.
- **Wachsender Boss:** heilt 10 % pro Salve · fällt er unter 50 %, verdoppelt sich sein Restleben einmal.
- **Weitere:** die erste Salve zählt nicht · ×Faktoren wirken nur halb · Gold zählt für Figuren als 0.
- Der Finalboss hat zwei Regeln.

### 9.4 Die 16 Figuren neu: nur Kraft + Regel
| Familie | Ritter (Position, Kraft) | Hexe (Status) | Untoter (Wachstum) | Händler (Gold) |
|---|---|---|---|---|
| **Münzen** | **Münzknappe** (gew.) Kraft 3: +1 Kraft je 5 Gold (bis +10) | **Goldhexe** (selten) Kraft 1: +0,3 Faktor je Münz-Figur | **Grabräuber** (episch) Kraft 2: nach jedem Sieg dauerhaft +2 Kraft (Zähler) | **Wucherer** (legendär) Kraft 0: Salve ×(1 + Gold ÷ 40) |
| **Stäbe** | **Fackelritter** (gew.) Kraft 3: Steht er vorne: Gegner Brennen +3 | **Glutweberin** (selten) Kraft 1: ×(1 + 0,05 je Brennen am Gegner) | **Aschengeist** (selten) Kraft 2: jede Salve dieses Kampfes +3 Kraft mehr | **Funkenkrämer** (gew.) Kraft 2: Brennt der Gegner: +1 Gold je Salve (bis 3) |
| **Kelche** | **Kelchwächter** (gew.) Kraft 2: +Kraft der Figur hinter ihm (halb) | **Fluchschenkin** (selten) Kraft 1: Gegner nimmt je Salve ×0,1 mehr Schaden (bis ×2) | **Ertrunkene Braut** (episch) Kraft 2: je verkaufte Figur dauerhaft ×0,1 mehr (Zähler) | **Weinhändler** (gew.) Kraft 2: nach dem Sieg +1 Gold je ungenutzte Salve |
| **Schwerter** | **Klingenritter** (gew.) Kraft 4: ganz hinten +5 Kraft | **Blutleserin** (selten) Kraft 1: nach der Salve Gegner Blutung +3 | **Henker** (episch) Kraft 3: jede Salve dieses Kampfes ×0,25 mehr (×1 → ×1,75) | **Spiegelhändler** (legendär) Kraft 0: kopiert die Regel der Figur hinter ihm |

Stufe II und III: Kraft +2 je Stufe, die Werte der Regel steigen.

### 9.5 Klassen neu
| Klasse | 2 Figuren | 4 Figuren |
|---|---|---|
| **Ritter** | vorderste Figur +5 Kraft | Kraft aller Ritter ×2 |
| **Hexe** | alle Status-Effekte +1 | je Status-Stapel am Gegner +0,1 Faktor |
| **Untoter** | ab der 2. Salve +1 Faktor | jede Salve ×1,25 mehr als die vorige |
| **Händler** | +2 Gold nach jedem Sieg | +1 Faktor je 10 Gold (bis +5) |

### 9.6 Anzeige
- Oben: Gegner mit **großem Lebensbalken** und Zahl, darunter „Salve 2 / 4“ und der Druck-Effekt.
- Die Rechnung zählt wie bisher hoch, dann sinkt der Balken.
- Gegnerwahl: kein Risiko-Weg mehr. Jeder Kampf zeigt den Gegner, sein Leben und seinen Druck bzw. seine Boss-Regel.

### 9.7 Stand nach dem Bau (15.12.)
- **Familien-Boni** (Runde 4): Münzen +1 Kraft je 10 Gold je Münz-Figur · Stäbe Salve ×(1 + 0,15 je Stab-Figur) · Kelche Gegner −6 % Leben je Kelch-Figur (höchstens −30 %) · Schwerter Hinrichtung unter 4 % je Schwert-Figur (höchstens 20 %).
- **Lebenskurve:** 12 × 2,25 je Ante (Klein ×1, Groß ×1,5, Boss ×2). Mit 30 × 2,5 gewann kein Bot. Mit 15 × 2,2 gewann der beste Bot 20 %, scheiterte aber erst spät, während schwächere Bots oft schon in Ante 1 fielen.
- **Relikte, Pakte, Tarot** haben im Salven-Modus eigene Texte und Wirkungen auf Kraft / Faktor / ×Faktor. Lebens- und Schutzwerte von Tarot und Ausrüstung werden zu Faktor (z. B. +30 % Leben → +0,3 Faktor).

---

## 10. Neuer Kern „Summe × Mult“ (Entwurf 20.12.)

**Grundsatz:** Alles im Spiel tut genau eines von fünf Dingen:
- **+Summe**
- **+Mult**
- **×Mult**
- **wachsen** (eines davon wird mit der Zeit größer)
- **Gold**

Was nicht in diese Rechnung passt, fliegt raus.

### 10.1 Ablauf
- **Run:** 8 Antes zu je drei Kämpfen: Klein, Groß, Boss. Jeder Kampf hat einen Gegner mit einer Lebenszahl. Die Lebenszahl steigt stark.
- **Kampf:** 4 Salven. Jede Salve rechnet die Reihe von hinten nach vorne:
  - Die Salve startet bei **Summe 0 × Mult 1**.
  - Jede Figur legt ihre Summe dazu, dann wirkt ihre Regel.
  - Danach wirken die Relikte, links nach rechts.
  - Das Ergebnis Summe × Mult ist der Schaden.
  - Ist der Gegner nach 4 Salven nicht besiegt, ist der Run vorbei.
- **Zählen wie Balatro:**
  - Links stehen zwei große Kästen: blau **Summe**, rot **Mult**.
  - Jede Figur leuchtet auf, über ihr erscheint „+4“ (blau), „+3 Mult“ (rot) oder „×1,5“ (rot, größer). Die Kästen zählen mit, und der Ton steigt.
  - Am Ende fliegt das Ergebnis in den Lebensbalken.
- **Gegner:**
  - Kleine und große Gegner haben nur Leben, keinen Druck mehr.
  - Bosse haben genau eine Regel (siehe 10.6).
- **Gold:**
  - Nach jedem Sieg: Grundgold, dazu +1 je ungenutzte Salve.
  - Zinsen wie bisher.
- **Shop:**
  - 3 Figuren, 2 Angebote (Relikt oder Arkana-Karte), Neuwürfeln.
  - Figuren lassen sich verkaufen.
  - Gleiche Figuren verschmelzen zu Stufe II und III: Summe und Regelwerte ×1,5 je Stufe.
- **Nach jedem Boss:** 1 von 3 Relikten wählen.

### 10.2 Figuren (20 = 4 Familien × 5)
| | Gewöhnlich | Gewöhnlich | Selten | Episch (wächst) | Legendär |
|---|---|---|---|---|---|
| **Münzen** (Gold) | Münzknecht: Summe 4, +1 Summe je 5 Gold | Goldwaage: Summe 2, +2 Mult | Zinshexe: +1 Mult je 10 Gold | Grabräuber: nach jedem Sieg dauerhaft +1 Mult | Wucherer: ×(1 + Gold ÷ 50) |
| **Stäbe** (Mult) | Funkenträger: Summe 3, +3 Mult | Fackelritter: Summe 5, vorne +4 Mult | Glutweberin: +1 Mult je Stab-Figur | Aschengeist: +2 Mult je Salve dieses Kampfes | Phönix: ×1,5, in der letzten Salve ×3 |
| **Kelche** (Summe) | Altardiener: Summe 8 | Kelchwächter: Summe 3, + Summe der Figur hinter ihm | Quellnymphe: +3 Summe je Kelch-Figur | Ertrunkene Braut: je verkaufte Figur dauerhaft +5 Summe | Gral: Summe ×2 |
| **Schwerter** (×Mult) | Klingenlehrling: Summe 4, ×1,1 | Klingenritter: Summe 6, ganz hinten +6 Summe | Blutleserin: ×(1 + 0,1 je Schwert-Figur) | Henker: ×(1 + 0,25 je frühere Salve) | Richter: × Zahl der Familien in der Reihe |

**Familien-Bonus** (wächst mit der Zahl der Figuren einer Familie):
- Münzen: +1 Summe je 10 Gold je Münz-Figur.
- Stäbe: +1 Mult je Stab-Figur.
- Kelche: +4 Summe je Kelch-Figur.
- Schwerter: ×(1 + 0,05 je Schwert-Figur).

### 10.3 Relikte (20, wie Joker)
| Art | Relikte |
|---|---|
| +Summe | **Kriegskasse** +20 Summe · **Ahnenbuch** +3 Summe je Figur · **Leerer Thron** +15 Summe je freiem Platz |
| +Mult | **Glutkern** +4 Mult · **Kronjuwel** +2 Mult je Relikt · **Reinheit** +6 Mult, wenn alle Figuren eine Familie sind |
| ×Mult | **Narrenmaske** ×2, aber eine Salve weniger · **Echoglocke** erste Salve ×3 · **Blutsiegel** ×1,5 ab 3 Schwert-Figuren · **Spiegel** kopiert das Relikt links daneben |
| Wachsen | **Knochenzähler** +1 Mult je besiegtem Boss · **Geizbeutel** +2 Summe je Zinsgold · **Seelenlaterne** ×0,1 mehr je Sieg |
| Gold | **Bettlerschale** +3 Gold nach jedem Sieg · **Zinsuhr** Zinsgrenze +5 |
| Regel | **Zweite Lanze** die 2. Figur zählt doppelt · **Vorhut** die vorderste Figur zählt doppelt · **Zwielicht** Stab+Schwert und Münze+Kelch zählen als eine Familie · **Dämmeruhr** +1 Salve · **Leere** +1 Platz in der Reihe |

### 10.4 Arkana-Karten (8, einmalig)
- **Vier Familien-Karten** heben die Stufe einer Familie um 1 (wie Planeten in Balatro):
  - Stern: Kelche +3 Summe je Figur
  - Sonne: Stäbe +1 Mult je Figur
  - Mond: Schwerter ×+0,05 je Figur
  - Rad: Münzen +1 Summe je 5 Gold
- **Magier:** eine Figur +1 Stufe.
- **Gehängter:** Verkaufe eine Figur für den doppelten Preis.
- **Welt:** +1 Platz in der Reihe.
- **Turm:** Zerstöre eine Figur und erhalte ein zufälliges Relikt.

### 10.5 Helden = Start-Regel (8)
| Held | Regel |
|---|---|
| Novize | +1 Mult in jeder Salve |
| Sammlerin | Start mit 10 Gold, Zinsgrenze +5 |
| Feuerprophet | Stab-Familie startet auf Stufe 2; Gegner +10 % Leben |
| Ritterin | vorderste Figur zählt doppelt, aber nur 5 Plätze |
| Spieler | jede Salve zufällig ×1 bis ×2 |
| Alchemist | Arkana-Karten kosten 1 Gold weniger, Start mit 1 Arkana |
| Asket | ×1,5 Mult, aber höchstens 3 Figuren |
| Henkerin | 3 Salven, dafür ×2 Mult |

### 10.6 Boss-Regeln (10)
- Eine Familie trägt nichts bei (vier Bosse, je eine Familie).
- Mult halbiert.
- Die vorderste Figur zählt nicht.
- Nur 3 Salven.
- Jede Salve höchstens 25 % seines Lebens.
- Heilt 10 % nach jeder Salve.
- Summe halbiert.

### 10.7 Was wegfällt (im neuen Modus)
- Ausrüstung, Pakte, Seelen, Fusion, Ereignisse, Glücksrad, Schatzkammer, Talente.
- Gegner-Druck, Brennen und Blutung als Zustände, Klassen.
- Die 16 Salven-Figuren von v0.60. Ihre Grafiken werden für die 20 neuen Figuren weiterverwendet.
