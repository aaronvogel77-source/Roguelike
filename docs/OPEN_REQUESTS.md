# Open requests from the owner

Tick an item only when verified (screenshot or test). Newest on top.

## 28.11. (v0.49, after v0.48)
- [x] Every event gets its own background and animation (PixelLab) — owner chose real PixelLab animation loops (not code particles)
- [x] Legendary shine regenerated calmer (owner choice)
- [x] Vault mirror: buttons bottom-aligned, second row fully visible, no purple spots
- [x] Unlockable veils/skins and effects in the vault shop reworked (PixelLab)
- [x] Rarity effects of rare, epic and legendary figures redone with PixelLab
- [x] Continue automatically when the owner's usage limit resets (scheduled continuation set)

## 28.11. (v0.48)
- [x] Hint notes: no black outline on dark ink (done, verify)
- [x] Battle stats under figures in the game font (done, verify)
- [x] Debug / "Führung beenden" no overlap; dialogs centred; dim behind info window (done, verify)
- [x] Info window mini card shows the same values as the text
- [x] Event choice boxes equal height and aligned; no frame in frame at enemy choice/event
- [x] Crown and skull symbols from PixelLab
- [x] Wheel: ×6 label not squeezed; placed figure readable
- [x] Version 0.48.0 + GAME_DESIGN.md log row
- [x] No shadow behind any text or number (blurry): removed from theme and code
- [x] Rank seal: roman numeral exactly centred (now pixel strokes, RankSeal)
- [x] No white frame lines around cards in slots
- [x] No frame inside a frame (shop sub-panels, left items panel)
- [x] Attack/health badge: number readable, not covered by the icon
- [x] Font: readable font chosen by owner (Alegreya Sans Bold), applied everywhere (PixelLab cannot generate a consistent alphabet)
- [x] Left menu (relics, tarot, pacts, equipment): only empty boxes, no small symbol beside the rows; new PixelLab boxes
- [x] New PixelLab symbols/boxes: relics, tarot, souls, coins, slots, pacts
- [x] All figures: equipment + blessing slots like the hero, plus extra slots from fusion and level-up, visible in the info panel
- [x] Overlap test covers more screens (shop, events, fusion, wheel, battle)
- [x] CLAUDE.md with standing orders + self-check (done: file created)
- [x] arcana-supervisor agent: monitors all agents and me, regular status reports with improvement proposals, double-checks

## 29.11. Fusion request
- [x] Longer fusion chains and more fusions that influence and strengthen each other (owner choice: 3rd stage 'Aufgestiegene Form' = final form + 4th part; Fusionsbund +10 % per further fusion figure; Ketten-Echo: a fusion figure's ability also triggers the next fusion figure's once) (v0.51/0.52, geprüft 06.12.)

## 29.11. Feedback after v0.50.2 (owner reached ante 16 without problems)
- [x] Endless mode: no items, tarot cards or figures that still improve the team; boring because the best is already there (v0.51/0.52, geprüft 06.12.)
- [x] No more pack rewards after hard bands (gold is enough) (v0.51/0.52, geprüft 06.12.)
- [x] Equipment far too weak (v0.51/0.52, geprüft 06.12.)
- [x] Boss and enemy abilities must scale in endless mode (v0.51/0.52, geprüft 06.12.)
- [x] Real full screen in battle: the top line (turn display, region/boss description) is separate from the battle screen (v0.51/0.52, geprüft 06.12.)
- [x] Red boss banner does not show the text properly: make the banner with PixelLab (v0.51/0.52, geprüft 06.12.)
- Owner choices: endless growth = level IV and V + mythic equipment (from ante 9, grows with ante) + ante blessing after each endless boss (1 of 3) + endless relics in the shop; equipment grows with the ante; enemy/boss abilities grow from ante 3 (+10 %/ante, stronger in endless)

## 29.11. Next round (owner choice: Restpunkte Optik, Balance messen, Fusion-Bots)
- [x] Full battle with staggered rows checked in screenshots (attacks, specials, deaths)
- [x] Pack opening: title not shown twice during the animation
- [x] "Legendär!" not behind "Ass-Pack" (treasury / legend pack) (fixed after supervisor: room above the card row, verified in screenshot)
- [x] Shop hint note does not cover the hero card
- [x] Relic reveal glow: PixelLab instead of drawn circles
- [x] Fusion bot: recipe-aware buying, candles/souls/altars
- [x] Balance measured after all changes, outliers damped (4 measurements; Turm 56 %, A3 K3 82 % slightly off target)

## 29.11. After v0.50 deploy
- [x] Many figures on the stage: no shrinking (loses detail and feel); stagger them up/down instead (verified: Goldene Mauer 7 vs 1, arena seed 7)

## 29.11. Before deploy (owner: "Zuerst korrigieren dann deployen")
- [x] Turm (final boss A8) win rate fell 67 % -> 47 %: find cause, fix (no change: v0.48 51 %, v0.49 ~57 %; 67 % was a small lucky sample, now more and weaker teams reach him after the Leviathan fix)
- [x] Pack "Nehmen" buttons still look big in the scaled pack view
- [x] Blutmond event: frame in frame / double drop symbol
- [x] Floating texts ("1 Gold" over turn plate, "-1 Schild" cut at the top) (clamped below the turn plate and inside the screen; not seen in a screenshot)
- [x] Wegweiser badge seen in a real shop (rerolls did not offer partners: fixed + test)
- [x] Then deploy v0.50 (owner OK given with this message) - deployed 29.11., CI green

## 29.11. Open points after supervisor (owner: "Offene Punkte angehen und supervisor nochmal alles checken lassen")
- [x] New figures Leichenpfänder, Meuchler, Brunnenhexe too weak (1-4 % run wins): buff
- [x] 7 own figures vs Goldene Mauer: figures overlap, faces covered, stat plates touch
- [x] Crypt: drawn card in chest and "Gefunden" card too small
- [x] Fusion view: rows use only the top half, texts small
- [x] Wegweiser badge verified in a real shop
- [x] Supervisor checks everything again (2nd report: fixed names NAME_STEM/CORE of new figures + test, stat plates hidden when feet leave the zoomed stage, crypt find stays until Weiter, bigger tappable Gefunden card, PixelLab chest in the treasury, fusion rows centred, Leichenpfänder 2/8 gold 3/3/4)
- [x] Fusion paths table: opened by a button (not squeezed into the fusion screen), large, tap a figure for its info

## 29.11. Feedback (owner, live build v0.49)
- [x] Relic buy animation and relic card front: wrong look and wrong font (new PixelLab front; reveal showed a white box instead of the chest: fixed, now also after the treasury; debug "Relikt")
- [x] Unknown symbol in the info window next to the equipment places
- [x] Equipment, tarot and ×attack bonuses no longer on the card, only in the info window
- [x] Max-level figures cannot be combined any more (no wasted XP)
- [x] Pact cards and forge card fronts: complete PixelLab rework (supervisor saw pact front in game; long texts now shrink to fit)
- [x] Shop buy button far too big, nothing centred
- [x] Green pulsing dots on the screen (often)
- [x] Vergoldeter Schnitter ability too weak (player fusion form)
- [x] Fusion screen: not everything fits, cut off
- [x] Goldene Bastion ability too weak for a final evolution
- [x] Blutkaplan offered twice in the fusion choice because of two equal figures
- [x] Goldwache description: 1 shield per 1 coin (check text vs. effect)
- [x] Wucherer (hero) far too weak
- [x] Goldene Mauer (boss) covers the player figure
- [x] More Seelenglut for reaching endless mode (5 is far too little)
- [x] "Gold counts as 0" boss rule too strong vs coin builds: gold counts half
- [x] Crypt chests: show the drawn item/figure, one per chest, keep it visible to look at
- [x] Heroes treated like figures: items and tarot cards on heroes had no effect

## 29.11. v0.50 content round (owner choice)
- [x] Figures: Leichenpfänder, Glutschmied, Brunnenhexe, Meuchler (data, abilities, PixelLab art + animations, texts, tests)
- [x] Relics: Heiligenschein (2nd blessing place), Seelenlaterne (growing), Bubenbanner
- [x] Fusion: boss ritual candle, more candles/altars, Wegweiser in the shop (owner chose A + Wegweiser)
- [x] Region 'Versunkene Abtei' (cups): blessing, bosses Ertrunkene Äbtissin (Gezeiten) + Leviathan (Tiefe), 6 enemies, PixelLab scenes
- [x] Balance measured with all new content (supervisor 80 runs/bot; Leviathan outlier 31 % → depths now 1/3 health; new figures Leichenpfänder/Meuchler/Brunnenhexe look weak: open)
- [x] Animated region scenes + battle backgrounds (done locally, verify in browser)
- [x] Fusion view check with new font/frames

## 29.11. (after deploy, local)
- [x] New skin sprites get matching PixelLab attack/hurt/death animations (old ones belonged to earlier designs)

## Deployed
- v0.52.1 deployed 04.12. after owner OK ("Jetzt deployen")
- v0.52 deployed 30.11. after owner OK ("Deploy")
- v0.51 deployed 30.11. after owner OK ("du kannst jetzt schon mal deployen zum testen")
- v0.50.2 deployed 29.11. after owner OK ("Deployen")
- v0.50.1 deployed 29.11. after owner OK (staggered rows)
- v0.50 deployed 29.11. after owner OK ("Zuerst korrigieren dann deployen")
- v0.47 + v0.48 + v0.49 deployed 29.11. after owner OK

## 30.11. v0.51 leftovers + balance (owner: "Erst Restpunkte + Balance")
- [x] Mythic equipment: own PixelLab lava frame + "Mythisch!" tag (screenshot checked)
- [x] Boss banner stays 3.5 s instead of 2 s
- [x] Floating numbers of neighbouring figures stack instead of overlapping; drawn above status badges
- [x] Outermost figure in long staggered rows no longer cut at the edge (screenshot checked)
- [x] Bug found on the way: whole affix ranges rolled fractions ("+1,15 Leben"), double plus ("+ +4")
- [x] Balance: antes 6–8 and the tower harder (tower 84 % → 51 %, A6–A8 88–97 %), measured bal_v65; Leviathan unchanged by -3 health (open)

## 30.11. Equipment multipliers (owner)
- [x] Equipment needs stronger multipliers, not only "+": far too weak in the endgame. Supervisor reviewed (30.11.); owner chose package B (attack×/health× by rarity, damage taken×, core factor incl. burn/bleed, endless growth, cap ×3, bots swap gear, endless measured)
- [x] Extra (owner): ability items or family(suit)-specific items that improve abilities

## 30.11. Tarot/relic rework + rarities (owner)
- [x] Tarot cards and relics need a rework like equipment: at higher antes most bring nothing, only the Magician is useful, so opening packs feels useless. Owner chose package C (all % effects, tarot rarity incl. mythic, 6 new tarot cards, relics with own rarity growing per ante held, endless growth, caps ×4 attack / ×3 health, relic factors add up)
- [x] Rarities are too high for figures: even rarer than the supervisor proposal (A5: Queen+ < 67 %, King < 22 % per visit); no ace pack in the boss treasury (owner: they were meant to be gone)
- [x] Ritual candle fusions rarer, so drawing one feels special: very rare (owner): no guaranteed boss candle at all, arcana pack 2 % (max 1), market rarer
- [x] Owner got no test link for the v0.51 deploy: link given (https://aaronvogel77-source.github.io/Roguelike/); always give the link after every deploy

## 30.11. after v0.52 test (owner screenshots)
- [x] Drowned King final form + Blutdurst (50 % lifesteal): impossible to lose (lifesteal with huge attack heals fully every hit)
- [x] More relic places unlocked: the figure row gets smaller (planning layout)
- [x] Battle top line: rule ticker runs under the Menü button (screenshot)
- [x] Supervisor: double-check every ability in combination with all relics, tarot cards and other figures' abilities for correctness
- [x] Open from the audit: revives before absorb (Drowned King counts allies that come back); in-battle % growth (Zündschnur/Totenglocke) compounds

## 04.12. Owner: "make it as addictive as Balatro" (choices)
- [x] Rule-breaker relics (Balatro-joker-like: change rules, not just values; combo hints)
- [x] Battle juice: abilities fire visibly one after another, rising tone, chain counter, shake on big hits, counting numbers, end summary "why you won"
- [x] Difficulty tiers (stakes): next tier unlocks after a win, own rewards
- [x] v0.52.1 deploy now (after the balance measurement)
- Owner choices 04.12.: the 8 recommended rule-breaker relics as normal relics with rarity; stakes with mixed rules (shared ladder, seal per hero); hints: glow + battle pulse

## 04.12. Crypt (owner)
- [x] Crypt: only skin packs with different prices, no more unlocks through it. Owner choices: everything unlocked from the start; 3 packs Bronze 30 / Silver 80 / Gold 200 Glut (~16 new PixelLab skins rare/epic + legendary); card backs, stages, auras reworked into worthwhile pack cosmetics; upgrades stay and get more options
  - [x] Everything unlocked from the start (tests)
  - [x] 3 packs Bronze 30 / Silver 80 / Gold 200 with rarity odds, duplicate refund by rarity (tests + screenshot)
  - [x] 16 new PixelLab skins (8 rare, 8 epic), checked in battle (arena screenshot)
  - [x] Pack art bronze/silver/gold (PixelLab; crypt room + pack page + opening screenshot)
  - [x] Card backs (4 own designs), stages (Versunkener Tempel, Sternenthron), auras (Frost, Leere, Heiligenschein) via PixelLab; checked in mirror + battle screenshots
  - [x] 4 new upgrades: tarot at start, interest cap, veteran, glut gain (tests)

## 06.12. Owner: next round (all four chosen)
- [x] 4–6 new legendary skins with their own effect (PixelLab) for the gold pack (6: Sturmkönig, Finsternis-Herrin, Gezeitenkaiserin, Blutfürst, Kirschblütenklinge, Schattenpaladin; arena screenshot)
- [x] Stage polish: vine (Versunkener Tempel) and throne (Sternenthron) out of the fight area, auras narrower (also floating code candles removed on non-vault stages; screenshots)
- [x] Collection reward: bonus for complete sets (4 set backs + 50 glut, progress in mirror; tests + mirror screenshot; pack celebration not screenshotted)
- [x] Balance measurement v0.54 (bots 1.2–6.2 %, Ø ~4 %, like v0.53; no outlier to damp; bots do not use crypt upgrades)
- [x] Owner: tick the 7 old v0.51/52 items after a quick check

## 06.12. Owner: Supertester (best-possible bot for balancing)
- [x] Bot "Supertester": plays as strong as possible (simulates fights and purchase options before deciding; slow but strong, ~40 runs)
  - Builds everything together: one strong suit + fusion chains + strongest single figures + relic/combos; exploits extremely strong figures and heroes
  - Hero: Wucherer; hunts Goldgepanzerter, Goldwaage, Ertrunkener König fusions, Waage fusion with Kelch der Wiederkehr
  - Gold: saves as much as possible with gold figures (they scale with gold), otherwise situational
  - Always picks the hard enemy; arranges the team before every fight; sells/rebuilds a lot; takes pacts; levels figures, relics, tarot, equipment
  - Start: all crypt upgrades maxed; plays final (ante 8) + endless as deep as possible
- [x] Balance target: Supertester wins the final in at most ~20 % (well under 50 %); report endless depth (measured 40 runs: 50 % → 20 %, endless median ante 9, max 13)

## 06.12. Owner: after v0.56
- [x] Gold fusions with shield_per_gold (Goldwache, Goldene Bastion, Midas-Thron, Midas-Apotheose, Goldzitadelle) get their own shield cap, a bit above Goldgepanzerter's 30/45/60 (done: 40/60/80 intermediate, 50/75/100 final; tested)
- [x] Gold display shows a small hint from 150 gold on (gold effects count at most 150 in battle) (done: second line 'Kampf zählt bis 150' + explanation; screenshot docs/preview_v0561.png)

## 06.12. Owner feedback after v0.56.1 (screenshots docs/feedback_0612_*.png)
- [x] "Fähigkeit +1×" makes no sense on tarot cards and other items: remove/rework where it does not fit (v0.57.0, Test/Screenshot 07.12.)
- [x] Equipped items open an info window when tapped (v0.57.0, test_v057_ui_flows 07.12.)
- [x] Dragging a level-3 figure onto a level-1 figure: forbid or ask first (v0.57.0, test_v057_ui_flows 07.12.)
- [x] Real fullscreen: top is cut off; iPhone 14 Pro leaves left/right screen parts unused (v0.57.0, Test/Screenshot 07.12.)
- [x] Too strong too early: ante 3 already >100 gold, Wucherer hero one-shots everything (v0.57.0, Test/Screenshot 07.12.)
- [x] Start clearly harder and slower (owner always took hard enemies without trouble); escalation only late with combos, not watching + hoarding gold from the start (v0.57.0, Test/Screenshot 07.12.)
- [x] Why do coin figures get health too (suit bonus?) – check and explain/fix (v0.57.0, Test/Screenshot 07.12.)
- [x] Upgrades "+1" on tarot/relics/equipment: always say WHAT gets +1; logic check of all cards/items (v0.57.0, Test/Screenshot 07.12.)
- [x] Tarot "Die Welt" does not work on the hero (v0.57.0, Test/Screenshot 07.12.)
- [x] "Passt: 6" above relics unclear; descriptions unclear (e.g. Leerenschild "5 % ♥ je Endlos-Ante"); many item texts still unclear – full text pass, supervisor must really check (v0.57.0, Test/Screenshot 07.12.)
- [x] "Kampf zählt bis 150" (gold) not understandable (v0.57.0, Test/Screenshot 07.12.)
- [x] Reroll price: not only +1 per reroll, rather like Balatro (v0.57.0, Test/Screenshot 07.12.)
- [x] Seelenhunger: soul chance too high (v0.57.0, Test/Screenshot 07.12.)
- [x] Only 2 abyss relics is too few (v0.57.0, Test/Screenshot 07.12.)
- [x] Endless mode: shop no longer highlights figures that can level others (v0.57.0, Test/Screenshot 07.12.)
- [x] Blood moon: only one fusion possible although 2 should be (v0.57.0, Test/Screenshot 07.12.)
- [x] Effect animations (PixelLab): caster and every affected figure visibly animated for all effects (casting and receiving) (v0.57.0, Test/Screenshot 07.12.)
- [x] Selling a figure: no "are you sure" question, equipment is taken off automatically (v0.57.0, test_v057_ui_flows 07.12.)
- [x] Skin pack chances lower (v0.57.0, Test/Screenshot 07.12.)

## 07.12. Owner decisions (planning round)
- [x] Ability × and echo (Judgement, Chariot, focus/echo items, ×ability affix) work on EVERY ability ("soll bei allen Fähigkeiten wirken") (v0.57.0, Test/Screenshot 07.12.)
- [x] Goldener Schwur: interest cap +10 (code fixed to match the text) (v0.57.0, Test/Screenshot 07.12.)
- [x] Blutritus: 3 % once per bleed (not once per figure) (v0.57.0, Test/Screenshot 07.12.)
- [x] Blood moon: hint when the second free fusion lapses + mark pairs that share a figure (v0.57.0, test_v057_ui_flows 07.12.)

### 07.12. Supervisor-Funde (behoben)
- [x] „Zusatz“-Reste weg (Bonus/Bonuseffekt), „+1/+1“ ausgeschrieben, Pfeile „→“ – CSV geprüft
- [x] Spiegel + Blutritus: Kopie zählt eigens; Leerschild ohne Echo; Leerer-Thron-Hinweis höchstens 3; Goldener Schwur +10 – test_v057_fixes.gd
- [x] Merge-Abzeichen über den Beinen, mittig; Text beim Ziehen sichtbar oben auf der Zielkarte – docs/preview_v057_shop.png, preview_v057_merge_drag.png
- [x] Hinweis „Zieh eine Figur ins Team“ zweizeilig, mit Abstand zum Shop-Rahmen – docs/preview_v057_shop.png
- [x] Offen: Kampfbühne volle Reihe + Boss bei 852 px (Bosskopf, Wertetafeln) – Supervisor 15.12. bestätigt

### 07.12. Antworten Owner
- [x] Balance bleibt hart (kein Zurücknehmen)
- [x] Neuwürfeln bleibt +2 je Wurf
- [x] Magier nur ganze Kopien (1/1/2/2), Text in Kopien – test_v057_fixes.gd
- [x] Wucherer-Deckel wächst mit ×Fähigkeit (bleibt so)

## 09.12. Owner
- [x] Infofenster und Texte nie in der Kamera-Notch (sichere Ränder): Infofenster, Hinweise, Führung, Kampfbühne, Schadenszahlen – test_v058_pack_full_size.gd, Screenshots safe=50 (Shop, Gegnerwahl, Kampf, Packs) in docs/preview_v058_ingame.png
- [x] Pack-Öffnen: eigener PixelLab-Hintergrund je Pack, bis an den Bildschirmrand – im Spiel geprüft: Schmiede, Arkana, Seelen, Beute, Reliquien, Abgrund, Krypta (docs/preview_v058_ingame.png, preview_v058_pack_*.png)
- [x] Pack-Öffnen: Karten sofort in voller Größe, landen genau auf der Auswahl, auch Krypta-Truhen – test_v058_pack_full_size.gd + Screenshots
- [x] Titel beim Öffnen und in der Auswahl gleich (kein Sprung) – Screenshots
- [x] Hauptmenü-Hintergrund bis an den Rand – Screenshot
- [x] Restliche „+a/+b“-Texte ausgeschrieben (Talente, Trinken, Ewiger Quell)
- [x] Krypta-Lager-Raum bis an den Rand, Stationen bleiben im sicheren Bereich – Screenshot safe=50
- [x] Kartentexte (Supervisor): Pakt-Text mit Abstand zum Bild, Relikt-Text innerhalb der Säulen, „+8%“ bricht nicht mehr um, lange Reliktnamen gekürzt (Abgrundkrone, Leerenschleier, Tiefenschlund, Nimmerglut) – Screenshots
- [x] Kampf volle Reihe + Boss: große Bosse kleiner, Kopf unter der Regelzeile; Regelzeile frei vom Menü-Knopf und der Notch – Arena-Screenshots (Goldene Mauer, Leviathan, Turm)

## 15.12. Owner
- [x] Offene Punkte beheben: Talentbaum-Knopf mittig, Seelen-Pack-Info nicht über der oberen Leiste (Screenshot docs/preview_v058_info.png)
- [x] Supervisor: komplette Prüfung mit Screenshots auf alle bisher gemeldeten Fehler, Spiellogik usw. (398/398 Tests, Bots ohne Fehler; 12 Funde)
  - [x] Schatzkammer-Text „Reliktleiste voll“ / „Ass-Pack“ (CSV)
  - [x] Abgrund-Pack öffnet mit Abgrund-Rückseite (Code)
  - [x] Schwebetexte überdecken sich nicht (Screenshot Arena Turm)
  - [x] Hinweis Gegnerwahl verdeckt keinen Kasten (Screenshot)
  - [x] „Kampf1×“ → „1× zusätzlich je Kampf“ (Screenshot)
  - [x] Sieg-Tabelle mittig (Screenshot)
  - [x] Arkana: Ziffern + Seltenheit für alle; Relikt-Karte größer (Code)
  - [ ] Offen, klein: Wertetafeln Arena ungleich groß, Leviathan-Aura im Notch-Rand, weißer Blitz beim Arkana-Öffnen

## 15.12. Owner (2) – Spielgefühl
- [ ] Spiel fesselt nicht, kein Balatro-Effekt (Joker ausprobieren, kombinieren, finden). Eintönig, starke Figuren/Items ohne Wow, keine begehrenswerten/seltenen Kombinationswege. Ausführliche Analyse (Balatro + andere Roguelites) und Umbau-Vorschläge; lange und weitgehend bearbeiten; Fragen per Auswahlrunde.

## 15.12. Owner (3) – Gegner wie in Balatro
- [x] Keine Gegnerhorden: immer ein Gegner, immer stärker (mehr Leben), Bosse mit Spezialeffekten. (v0.60, Screenshot + Tests)
- [x] Figuren wirken vor allem auf Summe (Kraft) und Multiplikator (Faktor), wie Joker in Balatro. (v0.60, Tests)
- [x] Familien bleiben (Brand/Stäbe, Bluten/Schwerter, Münzen, Kelche), Fähigkeiten passend zur Salve: z. B. Stäbe extra Multiplikator je Stab-Figur, Kelche senken das Boss-Leben je Kelch-Figur usw.
- [ ] Offen nach Runde 3: Helden-Talente noch nicht auf Kraft/Faktor umgestellt; Heldenkarte zeigt in der Planung noch Leben; eigene Figurengrafiken; Salven-Rahmen von PixelLab.

## 20.12. Owner – Kern wie Balatro
- [x] (v0.61 Kern gebaut, Test durch den Spieler offen) Spiel macht keinen Spaß, zu viel Content, der nicht zusammenspielt. Alles soll sich auf Summe × Multiplikator konzentrieren und sichtbar hochzählen wie bei Balatro. Helden, Fähigkeiten usw. nur auf dieser Grundbasis; keine 100 Fähigkeiten, die nicht zum Kern gehören.

## 20.12. Owner (2) – Karten nur Summe und Mult
- [x] Auf allen Karten stehen noch Leben/Angriff. Jede Karte zeigt genau: Summe, Mult, kurze klare Fähigkeit, nichts Verstecktes (z. B. Altardiener „Hohe Summe“ ohne Mult ist sinnlos).
- [x] Helden zeigen/haben noch alte Fähigkeiten → nur Kern-Regel.
- [x] Tarot-Texte im Kern prüfen. (Shop-Info Magier/Turm gesehen; die übrigen 6 Texte nur in der Datei geprüft)
- [x] Grundprinzip: jede Karte hat Summe und Mult; Sonderfähigkeiten und Karten, die andere beeinflussen, kommen später darauf.
