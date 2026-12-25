# SpellFlavor — World of Warcraft Addon Specification

## 1. Overview

**SpellFlavor** is a lightweight, zero-dependency World of Warcraft addon that helps players author spell macros with randomized flavor text. Players select spells from their spellbook, attach a list of flavor phrases to each spell, configure the percentage chance that a phrase will be spoken, set an anti-spam cooldown, and generate ready-to-use WoW macros directly from the addon UI.

### Target Game Versions
Multi-version support from a single codebase via a compatibility layer (`Compat.lua`):
- **WoW Forever** (`_forever_`, Interface `16001`)
- **Retail** (Mainline)
- **Classic Era / Anniversary** (Vanilla / TBC Anniversary)
- **Classic Progression** (Cataclysm / Mists of Pandaria Classic)

---

## 2. Core Concepts & Runtime Mechanism

### Why Addon-Powered Macros?
World of Warcraft limits macro bodies to **255 characters** and restricts `/say` and `/yell` in the open world to **hardware events** (direct player input such as clicking a macro or pressing a keybind).

To support unlimited phrases of arbitrary length while remaining 100% compliant with WoW's hardware-event rules — and allowing accurate spell-readiness checks *before* the cast starts a cooldown or GCD — SpellFlavor generates compact macros that pair the addon trigger with the spell cast:

```text
#showtooltip
/sf fireball
/cast Fireball
```

When the player presses the macro:
1. WoW invokes `/sf <key>` inside the hardware-event context.
2. SpellFlavor checks global mute, quiet-zone filters, spell readiness (optional), anti-spam cooldown, and probability roll; selects a non-repeating phrase; expands tokens (`%t`, `%f`, `%s`, `%p`); and outputs it to the configured chat channel (`SAY`, `YELL`, `EMOTE`, `PARTY`, `RAID`, or `INSTANCE_CHAT`).
3. WoW casts the spell as normal (`#showtooltip` inspects `/cast` for the live icon and tooltip).

---

## 3. Functional Requirements

### 3.1 Spell Selection & Management
- **Spellbook Browser**: Scan the player's current spellbook and display available active (non-passive) spells with their icons and names, with a live text search/filter bar.
- **Manual Entry Fallback**: Allow adding a spell by typing a name manually (useful for pet spells, items, racials, or spells not currently visible in the spellbook).
- **Per-Character Spell Profiles**: Configured spells are stored per character (since spellbooks are class/spec-specific).
- **Spell List Operations**: Add a spell, enable/disable flavor output for a spell without deleting it, or remove a spell configuration (with an optional prompt to also delete its linked WoW macro).

### 3.2 Flavor Phrase Configuration (Per Spell)
For each configured spell, the user can set:
- **Phrases List**:
  - Unlimited number of flavor phrases per spell.
  - Add, edit, and delete individual phrases.
  - Enforce WoW's **255-byte chat message limit** per phrase, showing a live character counter and validation warning if exceeded.
  - Reject or ignore empty/whitespace-only phrases during rolls.
- **Trigger Chance (%)**:
  - Integer or decimal percentage from `0%` to `100%` (default: `25%`).
  - Adjustable via both a slider and a direct numeric input box.
  - Represents the probability that *any* phrase is spoken on a given macro press. When triggered, one phrase is chosen uniformly at random from the spell's phrase list.
- **Chat Channel**:
  - Selectable per spell:
    - **Say** (`/s` — `SAY`)
    - **Yell** (`/y` — `YELL`)
    - **Emote** (`/e` — `EMOTE`)
- **Anti-Spam Cooldown (Seconds)**:
  - Per-spell minimum delay in seconds before another phrase can be spoken for that spell (default: `10` seconds; `0` disables the cooldown).
  - Prevents chat spam when players repeatedly press a spell button while casting, on the GCD, or out of range.
  - Cooldown timestamp updates only when a phrase is actually spoken (failed probability rolls do not start the anti-spam cooldown).

### 3.3 Macro Authoring & Management
- **One-Click Macro Generation & Sync**:
  - Create or update a dedicated WoW macro for each configured spell.
  - Generated macro format:
    ```text
    #showtooltip
    /cast <Spell Name>
    /sf <key>
    ```
  - Optional editable **Cast Line** (default: `/cast <Spell Name>`) so power users can customize macro conditionals (e.g., `/cast [@mouseover,harm,nodead][] Polymorph`) or Classic spell ranks (e.g., `/cast Frostbolt(Rank 1)`) while keeping `#showtooltip` and `/sf <key>` managed by the addon.
- **Macro Naming & Limits**:
  - Enforce WoW's **16-character macro name limit**.
  - Auto-generate a readable default name (e.g., `SF: Fireball`, truncated safely to 16 chars and deduplicated if needed), while letting the user customize it.
  - Use `?` (`INV_MISC_QUESTIONMARK`) as the macro icon so `#showtooltip` dynamically displays the spell's live icon, cooldown sweep, and tooltip.
- **Macro Storage Scope**:
  - Let the user choose **Character-specific** (default; up to 18 slots) or **Account-wide** (up to 120 slots).
  - Display live slot usage (e.g., `Character Macros: 5 / 18`) and clearly warn if the target tab is full before attempting creation.
- **Drag-to-Action-Bar Widget**:
  - Once created, render the macro's icon in the SpellFlavor UI as a draggable button (`PickupMacro`) so the player can drag it straight onto their action bars without opening Blizzard's `/macro` window.
- **Sync Status Indicator**:
  - Show whether the WoW macro is **Not Created**, **Up to Date**, **Out of Sync** (settings edited since last save), or **Missing** (deleted externally in `/macro`).
- **Combat Lockdown Safety**:
  - WoW forbids creating, editing, or deleting macros during combat (`InCombatLockdown()`). Disable macro mutation buttons with a clear tooltip/message while in combat and re-enable automatically on `PLAYER_REGEN_ENABLED`.

### 3.4 Testing & Slash Commands
- `/sf` or `/spellflavor` — Toggle the main SpellFlavor UI window.
- `/sf <key>` — Runtime trigger invoked by generated macros.
- `/sf test <key>` — Simulate a trigger locally in the player's default chat frame (no public chat sent), showing the rolled value vs. chance and the chosen phrase.
- `/sf help` — Print concise slash command usage to the chat frame.
- **In-UI "Test Phrase" Button**: Lets the user preview a random phrase locally in chat with channel formatting (e.g., `[Say]`, `[Yell]`, `[Emote]`) without broadcasting to nearby players.

---

## 4. Runtime Trigger Algorithm

When `/sf <key>` is invoked:

1. Look up `entry = CharDB.spells[key]`. If not found or `entry.enabled == false`, return silently.
2. Filter/verify `entry.phrases` contains at least one non-empty phrase. If empty, return silently.
3. Check anti-spam cooldown:
   - `now = GetTime()`
   - If `entry.cooldown > 0` and `lastSpoken[key]` exists and `(now - lastSpoken[key]) < entry.cooldown`, return silently.
4. Perform probability roll:
   - If `entry.chance <= 0`, return silently.
   - If `entry.chance < 100`, roll `roll = math.random() * 100`. If `roll >= entry.chance`, return silently.
5. Select phrase:
   - `phrase = validPhrases[math.random(1, #validPhrases)]`
6. Record `lastSpoken[key] = now`.
7. Dispatch chat message via `Compat.SendChatMessage(phrase, entry.channel)`.

> **Safety Rule**: Runtime execution must never raise Lua errors, taint protected frames, or interrupt spellcasting.

---

## 5. User Interface Design

### Main Window (`SpellFlavorFrame`)
A movable, Escape-closable two-pane window styled with standard Blizzard frame templates:

- **Header**: Addon title (`SpellFlavor`), version badge, close button.
- **Left Pane — Configured Spells (~220px wide)**:
  - `+ Add Spell` button at the top (opens the Spellbook Picker popup).
  - Scrollable list of configured spells showing spell icon, spell name, chance badge (e.g., `25%`), and macro sync status dot.
  - Clicking a spell selects it in the right pane.
- **Right Pane — Spell Editor (~440px wide)**:
  - **Spell Header**: Icon, spell name, **Enabled** checkbox, **Delete** button.
  - **Behavior Settings**:
    - **Chance (%)**: Slider (`0`–`100`) + numeric input box.
    - **Channel**: Dropdown (`Say`, `Yell`, `Emote`).
    - **Anti-Spam Cooldown (sec)**: Numeric input box (`0`–`300`).
  - **Flavor Phrases Section**:
    - Scrollable list of phrases, each with inline edit and remove (`×`) button.
    - Input box + `Add Phrase` button (supports pressing `Enter`) with `X / 255` byte counter.
    - `Test Preview` button (outputs a sample locally to chat).
  - **Macro Section**:
    - Macro Name input (max 16 chars) + Scope toggle (`Character` / `Account`) + slot usage readout.
    - Editable Cast Line input (defaults to `/cast <Spell Name>`).
    - Read-only live preview of the full generated macro text + byte count (`X / 255`).
    - Action bar row: `Create Macro` / `Update Macro` button + **Draggable Macro Icon** (drag onto action bar) + sync status label.

### Spellbook Picker Popup
- Search box to filter spells by name.
- Scrollable grid/list of known active spells with icon and name.
- Indicates spells already configured in SpellFlavor.
- Footer option: `"Or add custom spell name"` input + `Add` button for edge cases (pet spells, unlearned/macro-only spells).

### Entry Points
- Slash commands (`/sf`, `/spellflavor`).
- Blizzard AddOn Compartment button (on Retail/supported clients) and optional Settings panel entry linking to the main window.

---

## 6. Data Model & SavedVariables

SavedVariables declared in the `.toc`:
- `SpellFlavorDB` — Account-wide settings (UI window position, global defaults, schema version).
- `SpellFlavorCharDB` — Character-specific spell configurations.

### Schema (`schemaVersion = 1`)

```lua
SpellFlavorDB = {
  schemaVersion = 1,
  defaults = {
    chance = 25,
    channel = "SAY",
    cooldown = 10,
    perCharacterMacro = true,
  },
  windowPosition = {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = 0,
  },
}

SpellFlavorCharDB = {
  schemaVersion = 1,
  nextId = 2,
  spells = {
    ["fireball"] = {
      key = "fireball",             -- Stable slash-command token (lowercase alphanumeric + underscores)
      spellName = "Fireball",       -- Display / default cast name
      spellID = 133,                -- Optional WoW spellID (nil for custom entries)
      icon = 135812,                -- FileID or texture path
      enabled = true,
      chance = 25,                  -- 0..100
      channel = "SAY",              -- "SAY" | "YELL" | "EMOTE"
      cooldown = 10,                -- Seconds (>= 0)
      phrases = {
        "Feel the burn!",
        "Catch!",
        "Too hot to handle!",
      },
      macro = {
        name = "SF: Fireball",      -- Max 16 chars
        perCharacter = true,        -- true = Character tab, false = Account tab
        castLine = "/cast Fireball",
      },
    },
  },
}
```

### Key Generation Rules
- Keys are normalized to short ASCII tokens (`[a-z0-9_]+`, e.g., `frostbolt`, `power_word_shield`), keeping `/sf <key>` compact and avoiding whitespace/punctuation issues in slash command parsing.
- If a collision occurs (e.g., two custom configs for the same spell), append a numeric suffix (`fireball_2`).

---

## 7. Multi-Version Compatibility (`Compat.lua`)

All version-divergent WoW APIs are isolated behind `SpellFlavor.Compat`:

| Capability | Retail (Mainline) | Classic Era / Anniversary / Progression |
| --- | --- | --- |
| **Spellbook Iteration** | `C_SpellBook.GetNumSpellBookSkillLines`, `GetSpellBookSkillLineInfo`, `GetSpellBookItemInfo` | `GetNumSpellTabs`, `GetSpellTabInfo`, `GetSpellBookItemName`, `GetSpellBookItemInfo` |
| **Spell Metadata** | `C_Spell.GetSpellInfo(idOrName)` | `GetSpellInfo(idOrName)` |
| **Chat Dispatch** | `C_ChatInfo.SendChatMessage` (with fallback to `SendChatMessage`) | `SendChatMessage` |
| **Macro API** | `GetNumMacros`, `GetMacroInfo`, `CreateMacro`, `EditMacro`, `DeleteMacro`, `PickupMacro` | Same (shared across versions) |
| **Frame Backdrops** | `BackdropTemplateMixin` | `BackdropTemplateMixin` |
| **TOC Interface** | Multi-interface `## Interface:` header (or flavor-specific `.toc` files) covering current Retail, Classic Era, TBC Anniversary, and Classic Progression |

---

## 8. Project & Module Architecture

```text
SpellFlavor/
├── SpellFlavor.toc         # Addon manifest (multi-version Interface list, SavedVariables, load order)
├── Compat.lua              # Retail / Classic API abstraction layer
├── Engine.lua              # Pure runtime logic: key normalization, RNG roll, cooldowns, phrase selection
├── MacroManager.lua        # Macro text builder, Create/Edit/Delete/Sync wrappers, combat & slot guards
├── SpellBook.lua           # Spellbook scanner, deduplication, and search filtering
├── Core.lua                # Addon bootstrap, SavedVariables migration, slash command routing
├── UI.lua                  # Main two-pane window, spell editor, phrase list, draggable macro button
├── SpellPicker.lua         # Spellbook browser popup & custom spell entry dialog
tests/
├── run_tests.lua           # Standalone Lua test runner (mocks WoW globals)
├── test_engine.lua         # Unit tests for RNG bounds, cooldown timing, edge cases
└── test_macro_manager.lua  # Unit tests for macro formatting, 16-char names, 255-char caps, sync checks
```

### Separation of Concerns
- `Engine.lua` and `MacroManager.lua` depend on injected/wrapped WoW APIs (clock, RNG, chat, macro functions) so core logic can be thoroughly unit-tested outside the WoW client.
- `UI.lua` and `SpellPicker.lua` contain no business logic—they delegate all state mutations, validation, and macro operations to `Core`, `Engine`, and `MacroManager`.

---

## 9. Edge Cases & Constraints

1. **In Combat**: Macro creation/editing/deletion is blocked by Blizzard (`InCombatLockdown()`). UI disables macro write actions with an inline `"Unavailable in combat"` indicator.
2. **Macro Slot Limits**: Character tab maxes at 18 slots; Account tab maxes at 120 slots. Before `CreateMacro`, check `GetNumMacros()` and show a clear error if full.
3. **255-Character Macro Cap**: Because the macro only contains `#showtooltip`, the cast line, and `/sf <key>`, normal macros are ~35–50 characters. If a user writes an unusually long custom cast line that pushes total macro body > 255 bytes, block saving and display the exact byte count.
4. **Macro Renamed/Deleted Outside Addon**: Detect missing macros via `GetMacroIndexByName(name) == 0` and surface `"Not Created / Missing"` so the user can recreate it with one click.
5. **Empty Phrase List or 0% Chance**: Never error; runtime exits silently. UI shows a subtle hint (`"Add at least one phrase"` / `"Chance is 0% — phrases will not trigger"`).
6. **Duplicate Spellbook Ranks (Classic)**: Classic spellbooks can list multiple ranks of the same spell; the Spellbook scanner deduplicates by spell name so each spell appears once in the picker (casting without a rank casts max rank by default, and users can optionally add `(Rank X)` in the editable cast line).

---

## 10. Implementation Milestones

1. **Milestone 1 — Core Engine & Tests**: Scaffold addon directory, `.toc`, `Compat.lua`, `Engine.lua`, `MacroManager.lua`, `Core.lua`, and local unit tests. Verify slash commands and macro generation logic.
2. **Milestone 2 — Spellbook & Configuration UI**: Implement `SpellBook.lua`, `SpellPicker.lua`, and `UI.lua` (two-pane editor, phrase manager, live macro preview, draggable macro icon).
3. **Milestone 3 — Polish & Multi-Version Verification**: Add saved window position, combat-lockdown state listeners, AddOn Compartment entry, README with installation instructions, and test across Retail & Classic clients.

---

## 11. v2 Features (Implemented)

- **Spell readiness check** (`requireReady`): Checks spell cooldown, usability, range (when applicable), and active casting/channeling before rolling.
- **No-repeat shuffle bag** (`noRepeat`): Exhausts all phrases before reshuffling and avoids back-to-back repeats across reshuffles.
- **Global Mute (`/sf mute`)**: Account-wide quick mute toggle in the main UI header, slash command, and Minimap right-click.
- **Quiet Zone / Context Filters**: Auto-suppress phrases in Raids, Dungeons, PvP (BGs/Arenas), Cities/Rested areas, or while Stealthed.
- **Dynamic Placeholders**: `%t` (target name), `%f` (focus name), `%s` (spell name), `%p` (player name) with safe fallbacks.
- **Group Chat Channels**: `PARTY`, `RAID`, and `INSTANCE_CHAT` with safe group-state resolution (prevents "You are not in a raid/party" errors when solo).
- **Bulk Phrase Import**: Multi-line paste dialog to add many phrases at once.
- **Sync All Macros**: One-click batch sync for all missing or out-of-sync macros.
- **Draggable Minimap Button**: Zero-dependency minimap ring button with saved angle, toggleable visibility, left-click open, and right-click mute.
- **Cross-Character Presets & Import/Export**: Account-wide preset library (`SpellFlavorDB.presets`) plus copy-paste `SF1:...` shareable strings for individual spells or full profiles.

## 12. Future Enhancements (Out of Scope)

- Global cross-spell anti-spam cooldown.
- Per-phrase channel overrides and per-phrase weights.
- In-place macro rename tracking, multi-line macro templates, and Classic spell rank picker.
