# Hires guide – Soulbond (mkxp-z)

The game still *thinks* in 640×480, with 32 px tiles. mkxp-z draws it at 1280×960, and draws every graphic that has a **2× file** at full detail. Text is sharp automatically. The scripts, the RMXP editor, the map and all layouts stay exactly as they are.

## How it works

- `mkxp.json`: `"enableHires": true`, `"textureScalingFactor": 2.0`, `"framebufferScalingFactor": 2.0`.
- For every graphic `Graphics/<Type>/<name>.png` mkxp-z looks for `Hires/Graphics/<Type>/<name>.png`.
  - If it exists, mkxp-z draws that one, at the same on-screen size, with twice the detail.
  - If not, it scales the normal file up (as before).
- The **normal file stays the master for size**. The game, the scripts and the RMXP editor only see the normal file.

## The rules

1. **A 2× file is exactly twice the normal file.**
   - Same name, same folder, but under `Hires\`, saved as PNG.
   - Example: `Graphics\Characters\001-Fighter01.png` is 128×192, so `Hires\Graphics\Characters\001-Fighter01.png` must be 256×384.
2. **Only draw the 2× file. Never draw the normal file by hand.**
   - After drawing, double-click **`Tools\Hires_Make.bat`**. It creates or updates the normal file (half size, clean edges) and checks everything.
   - Old normal files it replaces are backed up in `Tools\hires_backup\<time>\`.
   - It never touches a normal file that is newer than its 2× file.
3. **Every full-screen picture (640×480) MUST have a 2× file.**
   - Examples: title, game over, `StatusBook`, any future full-screen UI picture.
   - Reason: mkxp-z bug. Without a 2× file, a full-screen picture loaded during a screen change can come out empty. Seen on the status screen when it is opened from the menu.
   - Those that exist now already have one.
4. **To start redrawing an existing graphic**, open a terminal in the project folder and create a pixel-exact 2× starting point:
   ```
   python Tools\hires_tool.py template Graphics\Characters\001-Fighter01.png
   ```
   - This also works for RTP graphics.
   - JPG files (RTP titles and game overs): open them in your image editor, scale to 200 %, and save as PNG under `Hires\`.
5. **New graphics:** draw them at 2× under `Hires\Graphics\...` and run `Hires_Make.bat`. The normal file appears in `Graphics\...` and you can pick it in the RMXP editor as usual.
6. **Keep the frame layout of each graphic type** (see the sizes below), only doubled.
   - The engine and the scripts cut frames from the normal file.
   - Example: a walk sheet is still 4×4 frames, so with 64×96 frames in the 2× file it is 256×384.
7. **UI decoration that should be sharp belongs in image files.**
   - Text drawn by scripts is already sharp.
   - Shapes the scripts draw pixel by pixel (seals, brackets, rounded corners) stay at 640×480 detail.
   - For new UI work, draw such pieces as pictures with a 2× file.
8. **Keep this mkxp-z version.**
   - Hires mode comes from a pre-release build (`mkxp-z.windows.cross.x86_64.PR364-5d5521e.zip`, kept in the project folder).
   - Only update after testing with the checklist below.

## Sizes per graphic type

| Type | Normal (RMXP) | 2× file | Notes |
|---|---|---|---|
| Walk sprites (Characters) | sheet 4×4 frames, usually 32×48 per frame (128×192) | 64×96 per frame (256×384) | bigger characters: any frame size, sheet = 4 × frame |
| Battlers | any size | exactly 2× | see "Battlers" below |
| Tilesets | 256 × (32·rows) | 512 × (64·rows) | 32 px tiles become 64 px tiles |
| Autotiles | 96×128 (animated: 384×128) | 192×256 (768×256) | |
| Animations | 192×192 cells, 5 per row (960 wide) | 384×384 cells, 1920 wide | the animation editor keeps using the normal file |
| Icons | 24×24 | 48×48 | |
| Battlebacks | 640×320 | 1280×640 | |
| Titles, Gameovers, full-screen Pictures | 640×480 | 1280×960 | **required** (rule 3) |
| Windowskins | 192×128 | 384×256 | without a 2× file the window background shows lines |
| Fogs, Panoramas | any | exactly 2× | not tested yet |

### Battlers

The battle screen draws all battlers at `BATTLER_ZOOM = 0.7` (Battle UI script).
- **Now:** a 2× battler file is shown at 0.7 × 2 = 1.4 screen pixels per normal pixel. It looks sharp and detailed, but about 30 % of the 2× detail is not used.
  - Example: `049-Soldier01` is 118×200 normal (236×400 2×) and shows as 166×280 screen px.
- **Later, once most battlers are redrawn:** set `BATTLER_ZOOM = 1.0` and make each normal file the size it should appear in 640×480 terms (e.g. 83×140). The 2× file (166×280) is then shown pixel for pixel.
  - Old and new battlers can't be mixed at one zoom, so do this switch in one go, or ask me for a per-battler zoom.

## Switch back to the old picture

Remove the three Hires lines from `mkxp.json`, or restore the backup `mkxp.json.20261130-003350.bak`. The game is then rendered at 640×480 again; no script changes are needed. The `Hires` folder can stay; it is ignored.

## Test checklist (after any engine or graphics change)

- [ ] Title screen: picture sharp, window without lines, New Game / Continue.
- [ ] Map: walking, events, message box text, map change.
- [ ] Menu (Gruppen): book, cursor, group rows, scrolling with many characters.
- [ ] Status from the menu: **paper background present** (rule 3), face, bars, L/R to switch characters, B back to the menu.
- [ ] FE squad battle on the battle map: move, attack, info window.
- [ ] Battle screen: single-target Angreifen (window beside the enemy), area skill (middle column, I/II/III seals, gold brackets), an enemy dies (gap stays), a party member falls and is revived.
- [ ] EXP panel and level-up screen after a battle.
- [ ] Save, then load the save (Continue).
- [ ] Game over screen.
- [ ] Fullscreen (Alt+Enter): integer scaling, no blur.

## Graphics in use now and their 2× sizes

Generated from the database (actors, enemies, maps, tilesets, skills, items, animations, system). "(template exists)" means a pixel-exact 2× starting file is already in `Hires\`, ready to be redrawn.

### Characters (18)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Fighter01 | 128x192 | **256x384** | actor Sascha |
| 006-Fighter06 | 128x192 | **256x384** | map 1 event |
| 010-Lancer02 | 128x192 | **256x384** | actor Luca |
| 012-Lancer04 | 128x192 | **256x384** | actor 6 |
| 016-Thief01 | 128x192 | **256x384** | actor Pascal |
| 017-Thief02 | 128x192 | **256x384** | map 1 event |
| 019-Thief04 | 128x192 | **256x384** | actor Dorothy |
| 020-Hunter01 | 128x192 | **256x384** | actor 1 |
| 021-Hunter02 | 128x192 | **256x384** | actor 2 |
| 022-Hunter03 | 128x192 | **256x384** | actor Estelle |
| 023-Gunner01 | 128x192 | **256x384** | actor Felix |
| 024-Gunner02 | 128x192 | **256x384** | actor 7 |
| 035-Mage03 | 128x192 | **256x384** | actor 3 |
| 054-Undead04 | 320x384 | **640x768** | actor 5 |
| 073-Bird03 | 384x384 | **768x768** | actor Dragoon |
| 107-Civilian07 | 128x192 | **256x384** | actor 4 |
| 25704736-26ff-4a22-af19-bbd4fdcfa675 | 128x192 | **256x384** | actor Hilda |
| 5885e058-39c5-437b-a495-08366c54dd96 | 128x192 | **256x384** | actor Gloria |

### Battlers (19)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Fighter01 | 111x170 | **222x340** | actor Sascha |
| 010-Lancer02 | 120x200 | **240x400** | actor Luca |
| 016-Thief01 | 128x180 | **256x360** | actor Pascal |
| 019-Thief04 | 120x165 | **240x330** | actor Dorothy |
| 020-Hunter01 | 112x170 | **224x340** | enemy Hitler |
| 022-Hunter03 | 109x170 | **218x340** | actor Estelle |
| 023-Gunner01 | 131x215 | **262x430** | actor Felix; actor 6 |
| 029-Cleric05 | 112x170 | **224x340** | actor Gloria |
| 036-Mage04 | 145x190 | **290x380** | actor 1 |
| 038-Mage06 | 118x155 | **236x310** | actor Hilda |
| 040-Mage08 | 105x180 | **210x360** | actor 4 |
| 049-Soldier01 | 118x200 | **236x400** | enemy Soldat |
| 050-Soldier02 | 170x200 | **340x400** | enemy Admiral |
| 051-Undead01 | 82x128 | **164x256** | actor 7 |
| 060-Aquatic02 | 141x192 | **282x384** | actor 2 |
| 064-Beast02 | 128x192 | **256x384** | actor 5 |
| 068-Goblin02 | 133x198 | **266x396** | actor 3 |
| 073-Bird03 | 364x256 | **728x512** | actor Dragoon |
| 5885e058-39c5-437b-a495-08366c54dd96 | 128x192 | **256x384** | enemy Trump |

### Tilesets (1)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Grassland01 | 256x576 | **512x1152** | tileset Gralssland |

### Autotiles (7)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-G_Water01 | 384x128 | **768x256** | tileset Gralssland |
| 002-G_Shadow01 | 96x128 | **192x256** | tileset Gralssland |
| 003-G_Ground01 | 96x128 | **192x256** | tileset Gralssland |
| 007-G_Undulation01 | 96x128 | **192x256** | tileset Gralssland |
| 008-G_Undulation02 | 96x128 | **192x256** | tileset Gralssland |
| 040-Ground01 | 96x128 | **192x256** | tileset Gralssland |
| 041-Grass01 | 96x128 | **192x256** | tileset Gralssland |

### Battlebacks (1)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Grassland01 | 640x320 | **1280x640** | tileset Gralssland |

### Animations (24)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Action01 | 960x384 | **1920x768** | animation Cast Magic; animation Special Move |
| 003-Attack01 | 960x384 | **1920x768** | animation Mace; animation Rod |
| 006-Weapon01 | 960x768 | **1920x1536** | animation Sword-skill 1; animation Sword-skill 2; animation Sword-skill 3 +2 |
| 007-Weapon02 | 960x960 | **1920x1920** | animation Spear-skill 1; animation Spear-skill 2; animation Spear-skill 3 +2 |
| 008-Weapon03 | 960x768 | **1920x1536** | animation Axe-skill 1; animation Axe-skill 2; animation Axe-skill 3 +2 |
| 009-Weapon04 | 960x960 | **1920x1920** | animation Knife-skill 1; animation Knife-skill 2; animation Knife-skill 3 +2 |
| 010-Weapon05 | 960x576 | **1920x1152** | animation Bow-skill 1; animation Bow-skill 4; animation Bow |
| 011-Weapon06 | 960x576 | **1920x1152** | animation Gun-skill 1; animation Gun-skill 2; animation Gun-skill 3 +2 |
| 012-Heal01 | 960x192 | **1920x384** | animation HP Recovery 1; animation HP Recovery 2; animation HP Recovery 3 |
| 014-Heal03 | 960x384 | **1920x768** | animation Remedy 2; animation Raise 2 |
| 015-Fire01 | 960x384 | **1920x768** | animation Fire 2; animation Fire 3 |
| 016-Ice01 | 957x960 | **1914x1920** | animation Ice 1; animation Ice 2; animation Ice 3 |
| 017-Thunder01 | 960x384 | **1920x768** | animation Thunder 1; animation Thunder 2; animation Thunder 3 |
| 018-Water01 | 960x576 | **1920x1152** | animation Water 1; animation Water 2; animation Water 3 |
| 019-Earth01 | 960x384 | **1920x768** | animation Earth 1; animation Earth 2; animation Earth 3 |
| 020-Wind01 | 960x576 | **1920x1152** | animation Wind 1; animation Wind 2; animation Wind 3 |
| 021-Light01 | 960x576 | **1920x1152** | animation Light 1; animation Light 2; animation Light 3 |
| 022-Darkness01 | 960x576 | **1920x1152** | animation Darkness 1; animation Darkness 2; animation Darkness 3 |
| 023-Burst01 | 960x384 | **1920x768** | animation Non-elemental 1; animation Non-elemental 2 |
| 024-Support01 | 959x384 | **1918x768** | animation Venom; animation Dazzle |
| 025-Support02 | 960x384 | **1920x768** | animation Confuse; animation Sleep; animation Paralyze |
| 026-Support03 | 960x192 | **1920x384** | animation Weaken; animation Clumsy; animation Delay +1 |
| 027-Support04 | 960x576 | **1920x1152** | animation Sharp; animation Barrier; animation Resist +1 |
| 030-Explosion01 | 960x384 | **1920x768** | animation Explosion 2 |

### Icons (37)

All 24x24 -> **48x48**: 001-Weapon01, 002-Weapon02, 003-Weapon03, 004-Weapon04, 005-Weapon05, 006-Weapon06, 007-Weapon07, 008-Weapon08, 009-Shield01, 010-Head01, 011-Head02, 013-Body01, 014-Body02, 015-Body03, 016-Accessory01, 021-Potion01, 022-Potion02, 023-Potion03, 024-Potion04, 025-Herb01, 026-Herb02, 029-Key01, 032-Item01, 033-Item02, 035-Item04, 037-Item06, 038-Item07, 039-Item08, 040-Item09, 041-Item10, 042-Item11, 044-Skill01, 045-Skill02, 046-Skill03, 047-Skill04, 048-Skill05, 050-Skill07

### Pictures (3)

| File | Now | 2x file | Used by |
|---|---|---|---|
| StatusBook | 640x480 | **1280x960** (template exists) | status screen |
| StatusBookIcons | 90x18 | **180x36** (template exists) | status screen |
| StatusBook_Accessory | 16x16 | **32x32** (template exists) | status screen |

### Windowskins (1)

| File | Now | 2x file | Used by |
|---|---|---|---|
| Paper01 | 192x128 | **384x256** (template exists) | system |

### Titles (1)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Title01 | 640x480 | **1280x960** (template exists) | system |

### Gameovers (1)

| File | Now | 2x file | Used by |
|---|---|---|---|
| 001-Gameover01 | 640x480 | **1280x960** (template exists) | system |
