# Arcana – Rückblick: Fehler, Lehren und Startbefehl für das nächste Spiel

Zeitraum 16.11.–20.12.2026 · v0.1 bis v0.62 · 193 Zeilen im Design-Log · über 420 Tests · 162 erledigte Wünsche.
Ergebnis: technisch solide, viel Inhalt, schöne Grafik – aber das Spiel macht keinen Spaß. Das ist der wichtigste Befund.

---

## 1. Was schiefgelaufen ist

### A. Der Spaß wurde zu spät geprüft (größter Fehler)
- Ziel war am 16.11. ausdrücklich „Balatro-artige Synergien“. Gebaut wurde ein Auto-Battler mit Angriff + Leben, Status, Fusion, Ausrüstung, Pakten, Seelen, Ereignissen, Krypta, Endlos-Modus.
- Die Frage „Macht das Spaß?“ kam erst am 04.12. („so süchtig wie Balatro“), am 15.12. und am 20.12. – nach ~55 Versionen. Da war der Kern schon unter Inhalt begraben.
- Es gab nie einen 15-Minuten-Papier- oder Mini-Prototyp, der nur die Kernschleife testet.

### B. Inhalt und Politur vor dem Kern
- Wochenlang Grafik (PixelLab-Figuren, Rahmen, Notch, Packs, Kulissen), Layout und Texte an einem Spiel, dessen Kern nicht trug.
- Jede neue Mechanik (Fusion, Pakte, Seelen, Ereignisse, Klassen …) wurde einzeln sinnvoll entworfen, aber nie gegen die eine Kernfrage geprüft: „Macht sie die Kernrechnung spannender?“ → „100 Fähigkeiten, die nicht zum Mittelpunkt zählen“ (Owner 20.12.).

### C. Entscheidungen auf Papier statt am Spiel
- Hunderte Multiple-Choice-Runden. Gut für Klarheit, aber der Besitzer musste über Werte und Systeme entscheiden, die er nie gespielt hatte. Ich habe die Optionen vorformuliert – damit habe ich die Richtung stärker gelenkt als gewollt.
- Antworten wie „andere Vorschläge“ oder „alles genauer ausführen“ zeigten, dass die Fragen zu abstrakt waren.

### D. Messen statt Fühlen
- Bots, Ablation, Duell-Matrix, Siegquoten: sehr gut für Balance, aber sie messen Gewinnrate, nicht Spaß, Spannung oder „Wow“.
- Gute Bot-Zahlen haben falsche Sicherheit gegeben.

### E. Prüfen auf Regeltreue statt auf Ergebnis
- Der Supervisor hat Regeln (Layout, Texte, Push) gut geprüft, aber nicht die Frage „Stimmt, was der Besitzer meinte?“. Beispiel v0.61: Karten zeigten weiter Leben/Angriff, Helden alte Fähigkeiten – trotzdem als fertig gemeldet.
- Wünsche wurden in `OPEN_REQUESTS.md` teils abgehakt, bevor jeder Bildschirm geprüft war (v0.62: Stufe-Fenster vergessen).

### F. Umbau auf altem Code
- Salven-Prototyp und Kern wurden als Modus in das alte Spiel gebaut. Folge: altes Zeug sickerte durch (alte Helden-Werte, alte Plaketten, alte Texte, Ausrüstungsregeln), viele `if salvo`-Weichen, doppelte Systeme.

### G. Meine (Claude) Fehler im Detail
- Abweichungen von deiner Wahl selbst entschieden und nur im Bericht erwähnt (Lebenskurve ×2,5 → ×2,25; Familien-Boni Kelche/Schwerter geändert).
- Missverständnis bei der Kernrechnung (Grund-Mult 1 → 10 × 4 statt 10 × 3).
- Berichte zu lang, zu technisch, „fertig“ zu früh gesagt.
- Zu viel auf einmal gebaut statt kleiner spielbarer Schritte.

### H. Unsere gemeinsamen Prozessfehler
- Die Vision „wie Balatro“ wurde nie in einem Satz als Kernschleife festgeschrieben (z. B. „Summe × Mult, jede Karte erhöht eins davon, Gegnerleben wächst“).
- Umfang wuchs ständig (Hobby, 10 Std./Woche, aber Inhalt wie ein kommerzielles Spiel).
- Viele Wünsche kamen mitten in laufende Arbeit; das hat Pakete vermischt.
- Technik-Reibung: Stop-Hook verlangte ständig Push gegen die No-Push-Regel; jede neue Cloud-Sitzung musste Godot neu installieren.

---

## 2. Was gut geklappt hat (behalten!)

- **Feste Regeln in `CLAUDE.md`** (kein Push ohne OK, Screenshot vor Deploy, Font, keine Überlappung) – wurden eingehalten.
- **`docs/OPEN_REQUESTS.md`** als Wunschliste mit Haken und **`GAME_DESIGN.md`** als Log: nichts ging verloren.
- **Deterministische Simulation + Seed in der Adresse** (`?seed=7`): jeder Fehler nachspielbar.
- **GUT-Tests** (400+), **Bots** für Balance, **Screenshot-Pipeline** im echten Browser.
- **Deploy per Link** (GitHub Pages): Testen am Handy in Minuten.
- **PixelLab** für einheitliche Grafik; Pixel-Art-Skill mit Review-Schleife.
- **Multiple-Choice-Runden** für klare, kurze Entscheidungen.
- **Supervisor-Agent** findet viele Layout- und Logikfehler, bevor du sie siehst.
- **Ehrliche Berichte** mit „geprüft / nicht geprüft“.

---

## 3. Verbesserungsvorschläge

1. **Kern zuerst, in einem Satz.** Vor jedem Code: „Der Spieler tut X, um Y zu erreichen, und das fühlt sich Z an.“ Jede spätere Mechanik muss diesen Satz stärken, sonst fliegt sie raus.
2. **Spaß-Prototyp in 1–2 Tagen.** Hässlich, ohne Grafik, nur die Kernschleife, 10 Minuten spielbar. Erst wenn du ihn freiwillig ein zweites Mal spielst, geht es weiter.
3. **Spaß-Tor nach jedem Meilenstein.** Drei Fragen an dich nach dem Spielen: Wolltest du noch eine Runde? Gab es einen Wow-Moment? Hast du etwas bewusst gesucht/kombiniert? Zweimal „nein“ = Stopp und Kern ändern, nicht Inhalt hinzufügen.
4. **Grafik-Sperre.** Keine finale Kunst, kein Layout-Feinschliff, bevor das Spaß-Tor zweimal bestanden ist. Platzhalter sind dann ausdrücklich erlaubt.
5. **Inhalts-Budget.** Startpaket klein (z. B. 15 Karten, 10 Relikte, 3 Bosse). Neues nur, wenn es eine neue Entscheidung schafft.
6. **Entscheidungen am Spiel.** Statt „Option A oder B?“ auf Papier: zwei Varianten per Schalter (`?variant=a|b`) bauen und du spielst beide 5 Minuten.
7. **Keine stillen Abweichungen.** Weicht Claude von deiner Wahl ab, wird vorher gefragt – nie nur im Bericht erwähnt.
8. **Abnahme durch Beispiel.** Jede Regel mit einem Zahlenbeispiel bestätigen lassen („4/+1 und 6/+2 → 10 × 3 = 30?“), bevor sie gebaut wird.
9. **Supervisor prüft die Absicht.** Zusätzlich zur Regeltreue: „Würde der Besitzer beim ersten Blick sagen: genau das wollte ich?“ Jeder Bildschirm, auf dem das Neue vorkommen kann, wird fotografiert.
10. **Neubau statt Modus.** Ein neuer Kern bekommt ein sauberes Projekt/Verzeichnis; altes Material wird bewusst übernommen, nicht mitgeschleppt.
11. **Kurze Berichte.** Max. 10 Zeilen: was neu, was zu testen, was offen, eine Frage.
12. **Umgebung einmal einrichten.** Setup-Skript für Godot + Export-Templates in der Cloud-Umgebung speichern; Stop-Hook an die No-Push-Regel anpassen.
13. **Pakete trennen.** Neue Wünsche während der Arbeit landen in `OPEN_REQUESTS.md` unter „Nächstes Paket“, außer du sagst „sofort“.

---

## 4. Startbefehl für zukünftige Spiele

Zum Kopieren in eine neue Sitzung (Platzhalter in `<…>` ausfüllen):

```
Du bist mein Spieleentwicklungs-Partner. Antworte auf Deutsch, kurz und ehrlich.

SPIELIDEE: <ein Satz, z. B. "Roguelike-Deckbuilder: Karten liefern Summe und Mult, Summe × Mult muss das wachsende Gegnerleben schlagen">
VORBILD UND WAS ICH DARAN LIEBE: <z. B. Balatro: eine einfache Rechnung, die explodiert; Joker, die ich suche und kombiniere>
PLATTFORM/TECHNIK: <z. B. Godot 4.6, Web + Handy, Querformat, GitHub Pages>
ZEIT: <z. B. Hobby, ~10 Std./Woche>

ARBEITSWEISE (feste Regeln):
1. Schreibe zuerst den Kern in EINEM Satz und eine Beispielrechnung auf und lass sie mich bestätigen. Jede spätere Mechanik muss diesen Kern stärken.
2. Baue in 1–2 Tagen einen hässlichen Spaß-Prototyp nur mit der Kernschleife (keine finale Grafik, max. 15 Karten/Einheiten, 3 Gegner). Ich spiele ihn.
3. Nach jedem Meilenstein Spaß-Tor: Frag mich (1) Wolltest du noch eine Runde? (2) Gab es einen Wow-Moment? (3) Hast du etwas gezielt gesucht/kombiniert? Bei zweimal "nein": Kern ändern, KEINEN Inhalt hinzufügen.
4. Finale Grafik (PixelLab), Layout-Feinschliff und Inhaltsausbau erst, wenn das Spaß-Tor zweimal bestanden ist.
5. Offene Entscheidungen als Multiple-Choice-Runde; wenn möglich zwei spielbare Varianten per Schalter statt Papier-Optionen.
6. Weiche nie still von meiner Wahl ab. Frage vorher. Bestätige Regeln mit einem Zahlenbeispiel.
7. Kein Push/Deploy ohne mein ausdrückliches OK. Vor Deploy: Screenshot-Vorschau jedes geänderten Bildschirms.
8. Führe docs/OPEN_REQUESTS.md (Haken erst nach Prüfung im Bild/Test) und GAME_DESIGN.md (eine Logzeile pro Deploy).
9. Deterministische Simulation mit Seed in der Adresse, automatische Tests, Bots nur für Balance – nie als Spaß-Beweis.
10. Ein Supervisor-Agent prüft vor jedem Bericht: Regeln, Screenshots aller betroffenen Bildschirme und "Ist das genau, was der Besitzer meinte?"
11. Berichte max. 10 Zeilen: neu / bitte testen / offen / eine Frage.
12. Richte zuerst die Cloud-Umgebung dauerhaft ein (Setup-Skript für Engine und Export), damit jede Sitzung sofort bauen kann.

Starte mit Schritt 1.
```
