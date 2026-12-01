# Begleiter (pet companions) – agreed spec

Soulbond, RPG Maker XP (RGSS1) on mkxp-z (Hires mode), project `Desktop\Soulbond\Soulbond_mkxp`.
Model: the dragons in *Bahamut Lagoon* – every squad can have one companion that fights on its own,
controlled only by orders. Agreed with the user on 2026-12-01 (three question rounds).

Names in the game (German): **Begleiter**; orders **Angreifen**, **Bleib in der Nähe**,
**Bleib im Hintergrund**.

---

## 1. Pets database (Attributes editor)

RPG Maker's own Database window can't get a new tab (closed program), so the Pets database lives
in our **Attributes editor**:

- A **"Pets" button** at the top of the Attributes panel (always visible) opens a separate
  **Pets window**: pet list on the left (add / remove / rename, IDs 001, 002 …), the pet's page on
  the right. Works while the Database is open.
- The pet page is like the actor page of the Attributes panel:
  - Name, Max level (≤ 100), EXP per level-up **100** (same rule as everyone else).
  - Attributes with a **Level 1** and a **Max level** value: HP, SP, Str, Mg, Crtr, CrtD, Spd, Luck,
    Def, Res, Move, and the new **Intelligenz** (Begleiter only for now; no effect yet – the user
    defines it later; **remind the user** when the feature is done).
  - **Graphics**: map (walk) graphic and battle graphic, chosen from the new folders (list with a
    preview), with hue.
  - **Skill learning list** like the Classes tab (bottom right): rows "Level – Skill", add / remove;
    skills come from the project's Skills.
- Stored in `Data/Attributes.rxdata`, new section `"pets"` (flat keys like the other sections).

### New graphic folders
- `Graphics/PetWalk/` – map sprites (same sheet layout as Characters: 4 × 4 frames).
- `Graphics/PetBattlers/` – battle sprites (like Battlers).
- Hires: `Hires/Graphics/PetWalk/…`, `Hires/Graphics/PetBattlers/…` (2× files, Hires guide rules).
- RPG Maker's Import Manager doesn't know these folders: copy PNGs in with Explorer.

## 2. Level-up chances (Klassen-Wachstum window)

- Chances are set **per character** and **per Begleiter** – no longer per class.
- The window gets a switch at the top: **Charaktere** | **Begleiter**; the list below shows all
  actors resp. all pets; the right side is the existing chance editor.
- **The class list is removed.** One-time migration: Sascha's current chances (his class's values)
  are copied to every character.
- Game: every level-up rolls with the character's / Begleiter's own chances.

## 3. Owning Begleiter (events)

- The party owns only Begleiter that joined through an event. Script calls:
  - `Pets.add(id, level)` – joins at that level (new stats if it was forgotten / never owned).
  - `Pets.remove(id, :keep)` – leaves; level, stats, EXP, skills are remembered for next time.
  - `Pets.remove(id, :forget)` – leaves; next time it starts fresh (new first level, new stats).
- **Event helper**: when RPG Maker's event command dialog **"Script…"** is open, a small
  "Begleiter" window appears next to it (from the Attributes editor): Add / Remove, Begleiter,
  level (add) or keep / forget (remove), **Insert** types the line into the Script box.
- Test setting (Attributes editor, System page): "All Begleiter available (test)".

## 4. Menu

- Left menu entry **"Begleiter"**: list of the Begleiter the party owns (walk sprite, name, level,
  KP). Choosing one, then choosing a group row on the right (Gruppen) assigns it to that squad.
  One Begleiter per squad, a Begleiter in one squad at a time; choosing a squad that has one
  swaps; there is a way to unassign.
- The group row's paw slot shows the assigned Begleiter (walk sprite, name + "Lvl. X").

## 5. FE tactics map

- **Turn order**: Player phase → **Begleiter phase** → Enemy phase.
- A Begleiter is its **own unit on its own tile** (size 1). At the map start it stands next to its
  squad.
- **Unit command window** (after moving: Attack, Magic, Item, …): new entry **"Begleiter"** (only
  if the squad has a Begleiter on the map). It opens the order list
  *Angreifen / Bleib in der Nähe / Bleib im Hintergrund*. While it is open the Begleiter's tile is
  highlighted and a small window shows its KP (and SP). Choosing an order (or cancelling) returns
  to the command window; it doesn't use up the squad's action.
- Default order: **Angreifen** (when the player never chose one).
- **Begleiter phase** (automatic, the player watches; camera follows):
  - *Angreifen*: picks the reachable enemy squad where it does the most damage (prefers weakened
    squads and ones close to its own squad), moves and attacks; uses map spells from its skills
    when they are better than a normal attack.
  - *Bleib in der Nähe*: stays within a few tiles of its squad; may use map spells and attack
    enemies next to its squad.
  - *Bleib im Hintergrund*: moves away from enemies, never starts a fight.
- **Fights**: a Begleiter always fights **alone** against the enemy squad; the player only watches
  (no commands). In the battle screen it stands in the **middle party slot** (where Luca stands now).
  It acts by AI (attacks / skills).
- **Enemies** may attack Begleiter; enemy AI prefers squads and Begleiter that are **not hiding**.
- **KP 0**: out for the rest of this map. After the **player's victory** it is back with **1 KP**.
  Between fights KP / SP stay as they are.
- EXP: a Begleiter gets EXP from the enemies it defeats (100 EXP per level), levels up with its own
  chances and learns skills from its list.

## 6. Battle screen

- Begleiter battles: the Begleiter alone on the party side, middle slot position, KP plate,
  battle graphic from `Graphics/PetBattlers`, enemies as usual; no command window, AI actions.

---

## Phases (each one tested and installed, committed when the user agrees)

1. Editor: Pets window (list, page, graphics, skill list), Intelligenz; growth window per
   character / Begleiter, class list removed + migration; game reads per-character chances.
2. Game core: Pets data (Game_Pet: level, EXP, stats, skills, KP/SP), `Pets.add/remove`, save
   files; menu "Begleiter" list + assigning to squads, paw slot shows it.
3. Event helper window next to RPG Maker's "Script…" dialog.
4. FE map: Begleiter units, "Begleiter" command + order list (highlight, KP window), Begleiter
   phase with AI, enemy AI preferences, KO / victory rules.
5. Battle screen: solo Begleiter battles (middle slot, AI, watch only), EXP / level-ups.
6. Remind the user to define **Intelligenz**.
