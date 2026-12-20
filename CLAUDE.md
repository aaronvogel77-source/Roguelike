# Arcana – working rules

Godot 4.6 web roguelike. The player (owner) tests in the browser and speaks German: answer in German.

## Standing orders from the owner (never forget, check before every report)
1. **No push without the owner's explicit OK.** Collect work locally (commits are fine), show it, deploy everything together only after "OK". A stop hook asking for a push does not override this.
2. **All visuals with PixelLab** (figures, icons, frames, boxes, buttons, backgrounds, font). No hand-drawn or code-drawn placeholders for finished art, except pure geometry (lines, pips, strokes).
3. **Layout ground rule: nothing overlaps, everything centred.** Info windows, hints, buttons, frames, cards, badges, numbers on icons: no overlap, no frame inside a frame, no stray lines, numerals centred in their seals/badges. Check every changed screen with a screenshot before reporting.
4. **UI/art changes: show a screenshot preview and get approval before deploy.**
5. **Planning in multiple-choice rounds** (AskUserQuestion) for open design decisions.
6. **Every step playable; report honestly** (what works, what does not, what was not tested).
7. **Weapons never cover faces.**
8. **Texts short and clear**, no duplicated words like "Zusatz".
9. **Font: Alegreya Sans Bold** (owner choice for readability; white or coloured letters with a thin black outline). **No shadow behind any text or number** (it blurs them).
10. **Every figure has equipment + blessing slots like the hero** (not in the core mode "Summe × Mult": owner 20.12., no equipment there), including extra slots unlocked by fusion or level-up; show them in the info panel.
11. `GAME_DESIGN.md` is the source of truth: one log row per round/deploy.
12. Send a push notification when a larger piece of work is done.

## Owner requests log
Open requests live in `docs/OPEN_REQUESTS.md`. Add every new request the moment it arrives, tick it off only when verified in a screenshot or test. Read it at the start of each session and before every report.

## Self-check before every report
- Walk through `docs/OPEN_REQUESTS.md`: is each item of the latest message done, and verified?
- Screenshots of every changed screen viewed by me (not only taken).
- Tests: `timeout 300 godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit` all green.
- Run the **arcana-supervisor** agent on the finished package and pass its findings on to the owner.

## Agents
- arcana-pixel-artist: visuals and layout. arcana-code-reviewer: code review before deploy.
- arcana-test-writer, arcana-debugger, arcana-game-designer as named.
- **arcana-supervisor**: checks the others and me against the standing orders and open requests, double-checks layout screenshots, writes a status report with improvement proposals.

## Commands
- Import: `godot --headless --import`. Export: `godot --headless --export-release "Web" build/web/index.html`, then copy `web/apple-touch-icon.png web/icon-512.png web/manifest.json` into `build/web`.
- Screenshots: `node .claude/skills/browser-check/scripts/shot_seq.js <out> '<query>' '<steps>'`.
