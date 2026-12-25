# AGENTS.md — SpellFlavor Contributor & Agent Guide

This document defines the architecture, WoW runtime invariants, testing workflow, and release rules for **SpellFlavor**. Read this before making changes.

---

## 1. Project Overview

**SpellFlavor** is a zero-dependency World of Warcraft addon that lets players author spell macros with randomized flavor phrases, custom trigger probabilities, dynamic placeholders, anti-spam cooldowns, quiet zone filters, account-wide presets, and `SF1:` import/export strings.

- **Repository**: `https://github.com/StevenRemington/spell-flavor`
- **CurseForge Project ID**: `1902233`
- **License**: MIT (`LICENSE`)
- **Supported Game Versions** (single multi-version codebase):
  - WoW Forever (`_forever_`, Interface `16001`)
  - Retail / Mainline (`120200`, `120107`, `120105`, `120100`)
  - Mists of Pandaria Classic (`50504`)
  - TBC Anniversary (`20506`)
  - Classic Era / Hardcore / SoD (`11509`, `11508`)

---

## 2. Repository Layout & Load Order

```text
spell-flavor/
├── SpellFlavor/                 # Addon folder packaged as SpellFlavor/ inside WoW AddOns/
│   ├── SpellFlavor.toc          # Manifest (Interface list, SavedVariables, exact load order)
│   ├── Compat.lua               # 1. Retail / Forever / Classic API abstraction layer
│   ├── Engine.lua               # 2. Pure runtime logic (keys, sanitization, RNG, shuffle bag, tokens, zones)
│   ├── MacroManager.lua         # 3. Macro builder, Create/Edit/Delete/Pickup, SyncAll, conflict protection
│   ├── Serializer.lua           # 4. Pure-Lua Base64 & SF1: import/export serialization
│   ├── SpellBook.lua            # 5. Spellbook search wrapper over Compat.GetPlayerSpellbookSpells
│   ├── Core.lua                 # 6. Bootstrap, SavedVariables migration, presets, slash commands, events
│   ├── MinimapButton.lua        # 7. Zero-dependency draggable round/square minimap button
│   ├── SpellPicker.lua          # 8. Searchable spellbook browser & manual spell entry popup
│   └── UI.lua                   # 9. Two-pane editor & modals (Quiet Zones, Bulk Add, Presets, Import/Export)
├── tests/                       # Standalone unit test suite (runs outside WoW)
│   ├── run_tests.lua            # Minimal test harness mimicking WoW's (addonName, ns) chunk loading
│   ├── test_engine.lua          # Engine, sanitization, tokens, channels, shuffle bag, cooldown tests
│   ├── test_macro_manager.lua   # Macro formatting, collisions, conflict protection, SyncAll tests
│   ├── test_serializer.lua      # Base64, SF1: roundtrip, injection rejection, presets, Core DB tests
│   └── test_compat.lua          # Compat.IsSpellReady tests with mocked WoW globals
├── scripts/
│   ├── build_zip.ps1            # Builds a local CurseForge-ready .release/SpellFlavor-<ver>.zip
│   └── generate_logo.py         # Pure-Python SDF generator for assets/logo.png (512x512)
├── assets/logo.png              # CurseForge project icon (ignored in addon zip)
├── docs/                        # Player documentation (USER_GUIDE.md, README.md)
├── .github/workflows/
│   ├── ci.yml                   # Runs luac5.1 -p and lua5.1 tests/run_tests.lua on push/PR
│   └── release.yml              # Runs Lua 5.1 tests, then BigWigsMods/packager@v2 on v* tags
├── .pkgmeta                     # CurseForge / BigWigsMods packager config
├── SPEC.md                      # Technical specification
├── CHANGELOG.md                 # Release notes (used as manual changelog on CurseForge/GitHub)
└── README.md
```

**Important**: Every new top-level non-addon file or folder added to the repository **must** also be added to `.pkgmeta` under `ignore:` so it is excluded from CurseForge release zips.

---

## 3. Hard WoW Engine & Compliance Constraints

Never violate these rules:

### 3.1 Lua 5.1 Compatibility
- World of Warcraft runs **Lua 5.1**. Do **not** use Lua 5.2+ syntax or stdlib features (`goto`, `//`, bitwise operators `& | ~ << >>`, `table.unpack`, `_ENV`).
- Tests run locally on Lua 5.1 (CI) and Lua 5.5 (Windows Scoop), so stay compatible with both (e.g., `local atan2 = math.atan2 or math.atan`, avoid WoW-only globals like `strtrim`/`wipe` inside pure modules `Engine.lua`, `MacroManager.lua`, `Serializer.lua`).
- Every addon file starts with `local _, ns = ...; ns = ns or {}` (or `local addonName, ns = ...` in `Core.lua`) and returns its module table so `tests/run_tests.lua` can load it via `loadfile`.

### 3.2 Hardware Events & Macro Execution Order
- Open-world `/say` and `/yell` require a **hardware event**. Never trigger public chat from background events (`UNIT_SPELLCAST_SUCCEEDED`, `COMBAT_LOG_EVENT_UNFILTERED`) or `C_Timer`.
- Generated macros **must** place `/sf <key>` **before** the cast line:
  ```text
  #showtooltip
  /sf fireball
  /cast Fireball
  ```
  Putting `/sf` first allows `Compat.IsSpellReady` to evaluate cooldown/GCD, usability, range, and casting state *before* `/cast` starts a cooldown or GCD, while `#showtooltip` still resolves the spell from `/cast`.

### 3.3 Combat Lockdown & Blizzard ToS Compliance
- **Always** guard `CreateMacro`, `EditMacro`, `DeleteMacro`, and `PickupMacro` with `Compat.InCombatLockdown()`.
- **Never** call protected/automation APIs (`CastSpellByName`, `CastSpellByID`, `RunScript`, `loadstring`, `SendAddonMessage`, `C_Timer` chat loops).
- Keep all code 100% free, unobfuscated, and ad-free per Blizzard's UI Add-On Development Policy.

### 3.4 Security & Safety Invariants
- **Chat sanitization**: `Engine.SanitizeChatText` (called by both `Engine.ValidatePhrase` and `Compat.SendChatMessage`) strips ASCII control chars (`\0–\31`, `\127`) and WoW UI escape codes (`|c`, `|r`, `|H`, `|T`, `|A`, `|K`, `|n`) in a multi-pass loop (stripping color codes *before* unwrapping hyperlinks) to prevent malformed-escape server disconnects.
- **Import injection defense**: `Serializer.SanitizeImportedCastLine` rejects newlines, control characters, and any command not starting with `/cast `, `/use `, or `/castsequence `. Never allow imported `SF1:` strings to inject `/run`, `/script`, `/gquit`, or multi-line commands. `MacroManager.BuildMacroBody` also strips `\r`/`\n` as defense-in-depth.
- **Non-SpellFlavor macro protection**: `MacroManager.IsSpellFlavorMacro(body)` checks for `/sf ` or `/spellflavor `. `SaveMacro`, `DeleteLinkedMacro`, and `PickupLinkedMacro` must refuse to modify, delete, or pick up non-SpellFlavor macros (`status == "CONFLICT"`).
- **WoW byte limits & UTF-8**:
  - Macro names: max **16 bytes**, truncated via `Engine.TruncateUTF8`, deduplicated via `MacroManager.GenerateUniqueMacroName`.
  - Macro bodies & chat messages: max **255 bytes**, truncated via `Engine.TruncateUTF8`.
  - Macro slots: Character (`18`, indices `MAX_ACCOUNT_MACROS + 1 .. +18`), Account (`120`, indices `1..120`).
- **Finite numbers**: `Engine.ClampChance` (`0..100`) and `Engine.ClampCooldown` (`0..3600`) must reject `NaN` and `±math.huge` so SavedVariables can never be corrupted with `inf`.

### 3.5 Multi-Version Compatibility (`Compat.lua`)
- Isolate all expansion-divergent APIs in `Compat.lua` using **runtime feature detection** (never hardcode expansion checks):
  - Spell info: `C_Spell.GetSpellInfo` → `GetSpellInfo`
  - Spellbook: `C_SpellBook.GetNumSpellBookSkillLines` → `GetNumSpellTabs` (expand flyouts, skip passives/guild/off-spec, deduplicate Classic ranks by name)
  - Readiness: wrap calls in `pcall` and guard Retail 12.x secret values via `issecretvalue`; pass `spellName` (not stale `spellID`) so Classic `IsSpellInRange` receives a string and multi-rank/talent overrides check the active spell; skip `"target"` range checks whenever `castLine` contains any `@<unit>` other than `@target` (or `target=`); honor `SPELL_QUEUE_GRACE` (`0.2s`) on `endTimeMS` and check `isEnabled == false` / `enabled == 0` for paused cooldowns.
  - Chat: `C_ChatInfo.SendChatMessage` → `SendChatMessage`
  - Settings: `Settings.RegisterCanvasLayoutCategory` → `InterfaceOptions_AddCategory`
- **UI templates**: Use only universal templates (`BackdropTemplateMixin`, `UIPanelButtonTemplate`, `InputBoxTemplate`, `UICheckButtonTemplate`, `UIPanelScrollFrameTemplate`, `UIPanelCloseButton`, custom `Slider`, custom toggle buttons). Avoid Retail-only or deprecated templates (`OptionsSliderTemplate`, `UIDropDownMenuTemplate`, `WowStyle1DropdownTemplate`, `MinimalSliderWithSteppersTemplate`).

---

## 4. Architecture & UI Invariants

### Separation of Concerns
- **Pure/injectable logic** (`Engine.lua`, `MacroManager.lua`, `Serializer.lua`): Accept injectable functions/APIs (`nowFn`, `randomFn`, `sendFn`, `readyFn`, `contextFn`, `unitNameFn`, `api`) so all edge cases are deterministically unit-tested outside WoW.
- **No cooldown/bag burn on failed send**: `Engine.EvaluateTrigger` uses deferred shuffle-bag commit (`PickPhrase(..., true)`) and only updates `cooldownState` and commits the bag pop if `sendFn` does not return `false`.
- **Group channel routing**: In `Engine.ResolveChannel`, check `context.inInstanceGroup` *before* `context.inRaid` for `PARTY`, `RAID`, and `INSTANCE_CHAT` so LFR and Battlegrounds route to `INSTANCE_CHAT`.

### SavedVariables Schema (`schemaVersion = 2`)
- `SpellFlavorDB` (account-wide): `schemaVersion`, `muted`, `defaults`, `quietZones` (`raid`, `dungeon`, `pvp`, `city`, `stealthed`), `minimap` (`show`, `angle`), `presets`, `windowPosition`.
- `SpellFlavorCharDB` (per-character): `schemaVersion`, `spells[key]`.
- `Core:InitDB()` must remain backward-compatible with older schemas and prune any corrupted non-table entries in `SpellFlavorCharDB.spells`.

### UI Safety Rules (`UI.lua`, `SpellPicker.lua`, `MinimapButton.lua`)
- **Prevent focus-loss data corruption**: Always call `UI:FlushFocusedEditBox()` before switching `selectedKey`, deleting a phrase/spell, opening modals, syncing macros, or hiding the frame (`OnHide`). Stamp `eb.boundKey = entry.key` on editor `EditBox`es and reject mismatched keys in `Commit*` handlers.
- **Escape reverts, never commits**: Every `EditBox` `OnEscapePressed` handler must restore the saved value under `self.suppressSync = true` before calling `eb:ClearFocus()`.
- **Spell-scoped modals**: Close `bulkModal` and `presetsModal` in `SelectSpell`, `OnSpellDeleted`, and `OnHide` so an open modal can never mutate the wrong spell.
- **Avoid unnecessary macro scans**: Use `UI:UpdateSelectedSpellRowSummary()` (O(1)) when updating chance slider values or adding/editing/deleting phrases instead of calling `UI:RefreshSpellList()` (which scans all WoW macro slots).
- **Minimap shape**: `MinimapButton:UpdatePosition()` respects `_G.GetMinimapShape` using exact ray-to-perimeter projection for square quadrants and guards `OnClick` against post-drag firing.

---

## 5. Development, Testing & Verification

### Run Unit Tests & Syntax Checks
Run both before **every commit**:

```powershell
# Run full unit test suite (32+ tests)
lua tests/run_tests.lua

# Verify Lua syntax on every addon file
foreach ($f in Get-ChildItem SpellFlavor\*.lua) { luac -p $f.FullName }
```

On Linux/CI (exact WoW Lua 5.1):
```bash
for f in SpellFlavor/*.lua; do luac5.1 -p "$f"; done
lua5.1 tests/run_tests.lua
```

### Adding Tests
- Add tests for pure logic in `tests/test_engine.lua`, `tests/test_macro_manager.lua`, `tests/test_serializer.lua`, or `tests/test_compat.lua`.
- If adding a new test file, register it in the `suites` table in `tests/run_tests.lua`.
- If adding a new core `.lua` module, register it in both `SpellFlavor/SpellFlavor.toc` and `T.load_addon()` in `tests/run_tests.lua`.

### Local In-Game Testing
Link `SpellFlavor/` into WoW's `AddOns/` folder via a directory junction (no Admin required on Windows):
```powershell
New-Item -ItemType Junction `
  -Path "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\SpellFlavor" `
  -Target "D:\Projects\spell-flavor\SpellFlavor"
```
- Edits to existing `.lua` files load immediately in-game via `/reload`.
- Adding or renaming files in `SpellFlavor.toc` requires a full WoW client restart.

---

## 6. Git & Release Workflow

### Commit Hygiene
- Work on `main` (or feature branches merged to `main`) with small, atomic, logical commits.
- Keep `lua tests/run_tests.lua` and `luac -p` green on every commit.
- Never commit `.release/` or local `.zip` archives.

### Publishing a New Release (GitHub + CurseForge)
1. Update version in **both** `SpellFlavor/SpellFlavor.toc` (`## Version:`) and `SpellFlavor/Core.lua` (`ns.version`).
2. Add release notes at the top of `CHANGELOG.md`.
3. Run `lua tests/run_tests.lua` and `luac -p SpellFlavor/*.lua` (optionally test local packaging with `.\scripts\build_zip.ps1`).
4. Commit and push to `main`.
5. Tag and push to trigger `.github/workflows/release.yml`:
   ```powershell
   git tag -a vX.Y.Z -m "Release vX.Y.Z"
   git push origin vX.Y.Z
   ```
   The workflow runs Lua 5.1 tests, packages `SpellFlavor/` via `BigWigsMods/packager@v2` using `.pkgmeta`, creates a GitHub Release (`GITHUB_API_TOKEN`), and uploads to CurseForge project `1902233` (`CF_API_TOKEN` from secret `CF_API_KEY`).
