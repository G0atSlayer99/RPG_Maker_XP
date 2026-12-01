Attributes for RPG Maker XP
===========================

An "Attributes" panel that docks next to the Database window and adds settings the
Database doesn't have:

  Actors     Name, Class, Level / Max level (up to 100) / EXP per level-up,
             HP, SP, Str, Mg, Crtr, CrtD, Spd, Luck, Def, Res, Move:
             a value at level 1 and a value at the max level
  Enemies    Max level; every stat, EXP and Gold per level ("Level shown" picks the
             level, the right column is the max level value, the same for every
             level); levels without their own value grow evenly; "Auto fill"
             fills Lv 2 to max level - 1 evenly (asks first). Size, Crit Rate /
             Crit Damage. In battle and on the map: "Soldat Lvl. 5".
  Weapons    crit bonus while equipped
  Armors     crit bonus while equipped
  States     crit bonus while the state is active
  Skills     critical hits (can crit, extra rate / damage)
             range in tiles            (FE Tactics)
             targeting: default / single target / area of effect
               area: radius (1 = 3x3), shape (square, diamond, cross), friendly fire
  System     defaults, max crit damage, Status screen labels, game script install

Crit Rate   = chance of a critical hit, 0 - 100 %
Crit Damage = extra damage of a critical hit in %   (100 % = double damage)

Actors page
-----------
An actor that was never edited shows its Database values (name, class, levels,
MaxHP/MaxSP/STR/INT/AGI/DEX at level 1 and at the final level, clamped to the
ranges below) and keeps using the Database in the game. The first edit stores all
values; "Reset to defaults" removes them again.

  HP   1 - 10000  -> MaxHP (the game caps MaxHP at 9999)
  SP   1 - 1000   -> MaxSP
  Str  1 - 100    -> STR        Mg   1 - 100 -> INT
  Spd  1 - 100    -> AGI        Luck 1 - 100 -> DEX
  Def  1 - 100    -> added to PDEF
  Res  1 - 100    -> added to MDEF
  Crtr 0 - 100 %  -> Crit Rate  CrtD (100 % = x2) -> Crit Damage
  Move 1 - 25     -> FE Tactics move points
  Level, Max level (1 - 100), EXP / level-up (every level-up needs the same EXP)

Level 1 value <= max level value, Level <= Max level: the field you change wins.

Level-Up-Chancen (Classes tab)
------------------------------
With the Classes tab open, a 720x583 window "Level-Up-Chancen" docks to the right
of the Database. At the top: "Charaktere" (every actor) or "Begleiter" (every pet).
Per character / Begleiter and stat (KP, SP, Str, Mg, Spd, Luck, Def, Res; Begleiter
also Int = Intelligenz):
  +1 Chance  p1 (0 - 100 %)   +2 Chance  p2 (0 - 100 %)   p1 + p2 <= 100
On every level-up the game rolls once per stat, r = rand(100):
  r < p2 -> +2,  r < p2 + p1 -> +1,  otherwise +0
Stat = level 1 value + all gains, capped by the max level value and by
HP 10000 / SP 1000 / others 100 (RPG Maker XP still shows at most 9999 HP/SP).
Rows over 100 % turn red and are not saved. "Zurücksetzen" = defaults:
KP 60/30, SP 50/10, Str 45/10, Mg 20/0, Spd 40/5, Luck 30/5, Def 40/10, Res 20/0, Int 20/0.
Until v2.6 the chances were per class. The first time this editor opens a project,
every character gets the chances of actor 1's class (done once). Characters without
own chances (old data) still use their class's.
Only actors edited on the Actors page grow this way; Crtr, CrtD and Move stay at
their level 1 value. Actors starting above level 1 get their earlier level-ups
rolled at the start. Gains are kept in the save file and on level-downs.

Pets – Begleiter ("Pets…" button at the top of the panel)
---------------------------------------------------------
RPG Maker's Database can't get a new tab, so the Begleiter database is its own window:
list on the left (New / Delete), on the right: Name, Max level (100 EXP per level-up),
map and battle graphic, Level 1 / Max level values of HP, SP, Str, Mg, Crtr, CrtD, Spd,
Luck, Def, Res, Move and Intelligenz (no effect yet), the "Level-up chances…" button,
and "Skills to learn" (level + skill, like the Classes tab).
Graphics: Graphics/PetWalk (map sheet, 4 x 4 frames like Characters) and
Graphics/PetBattlers (battle picture). RPG Maker's Import Manager doesn't know these
folders: copy the PNG files in with Explorer ("Open graphics folders"), then "Reload lists".
2x files for Hires mode go to Hires/Graphics/PetWalk and Hires/Graphics/PetBattlers.
System page: "All Begleiter available (test)" makes every Begleiter usable in the game.

Begleiter in events: open the event command "Script..." – a small "Begleiter" window
appears next to it. Add (Begleiter + level) or Remove (Keep = remembered / Forget =
starts fresh next time), then "Insert into Script" adds the line, e.g.
  Pets.add(1, 5)          Pets.remove(1, :keep)          Pets.remove(1, :forget)
(needs the "Pets" game script; conditional branch: Script  Pets.owned?(1)).


1. Start the editor together with RPG Maker XP (once)
------------------------------------------------------
Steam > Library > RPG Maker XP > right-click > Properties > General > Launch Options:

  "E:\SteamLibrary\steamapps\common\RPGXP\Attributes\AttributesEditor.exe" %command%

(If you used the earlier "Crit Stats" version, replace its launch option with this one.)
Starting RPG Maker XP from Steam now also starts the editor, which waits in the tray
(red "A" icon) and closes when RPG Maker XP closes.


2. Install the game scripts (once per project)
----------------------------------------------
a) Attributes: close RPG Maker XP, right-click the tray icon >
   "Install / update game script...". It adds "Attributes" above "Main"
   (replacing an old "Crit Stats" entry) and keeps a backup
   (Data\Scripts.rxdata.<date>.bak).
   While RPG Maker XP is open, use "Copy game script to clipboard" instead and paste it
   into the Script Editor (F11): right-click "Main" > Insert, name it "Attributes".
b) FE Tactics: replace the old "FE Tactics" script with the updated FE_Tactics.rb.


3. Use it
---------
Open the Database (F9). The panel follows the selected tab and entry and hides when
the Database closes. Changes are saved immediately to Data\Attributes.rxdata
(Cancel in the Database does not undo them). Old crit values from
Data\CritConfig.rxdata are taken over automatically.

FE Tactics, area-of-effect skills: after choosing the skill, move the cursor to any
tile inside the red/green range; the orange area shows what gets hit, the forecast
shows "Units hit". C casts, B goes back. Enemies use the same skills and avoid
hitting their own units with friendly fire.

Script calls (Event > Script...):
  $game_actors[1].crit_rate_plus   += 5    permanent +5 % crit rate
  $game_actors[1].crit_damage_plus += 25   permanent +25 % crit damage
  Attributes.get("skills", 7, "range_max") any value set in the panel (nil if not set)
  Attributes.actor_stat(1, "hp")           [level 1 value, max level value] (nil if not edited)
  $game_actors[1].attr_growth              gains so far, e.g. {"str"=>4}
  $game_actors[1].last_growth              gains of the last level-up


Files
-----
  AttributesEditor.exe  the editor (needs only .NET Framework 4, built into Windows)
  Attributes.rb         the game script (also built into the .exe)
  src\, build.bat       source code; run build.bat to rebuild the .exe
