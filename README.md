# SpellFlavor

A lightweight, zero-dependency World of Warcraft addon that helps you author spell macros with randomized flavor phrases, configurable trigger probability, quiet zone filters, presets, and anti-spam cooldowns.

Supports **WoW Forever (`_forever_`)**, **Retail**, **Classic Era / Anniversary**, and **Classic Progression** from a single codebase.

## Features

- **Spellbook Picker**: Browse and filter active spells directly from your character's spellbook, or enter custom spell names manually.
- **Unlimited Flavor Phrases & Bulk Add**: Add, edit, and remove unlimited phrases per spell (without hitting WoW's 255-character macro limit), or paste many phrases at once with **Bulk Add**.
- **First-Class Mouseover Cast**: Toggle per-spell or bulk Mouseover Cast (`Help`, `Harm`, `Any`, `Dead`) with automatic target-kind detection, plus `/sf mouseover on | off`.
- **Configurable Trigger Chance (`0–100%`) & No-Repeat Shuffle Bag**: Set the exact chance any phrase is spoken, and cycle through every phrase before repeating.
- **Chat Channels**: **Say (`/s`)**, **Yell (`/y`)**, **Emote (`/e`)**, **Party (`/p`)**, **Raid (`/ra`)**, and **Instance (`/i`)** with automatic group-channel routing and optional solo fallback to `/say`.
- **Smart Anti-Spam & Readiness Check**:
  - Per-spell anti-spam cooldown (seconds).
  - Optional **Require Ready** check (verifies the spell is off cooldown, usable, in range, and you aren't already casting before speaking).
  - **Global Mute** (`/sf mute`, header button, or right-click the minimap button).
  - **Quiet Zones**: Automatically silence phrases in Raids, Dungeons, PvP (BGs & Arenas), Cities/Rested areas, or while Stealthed.
- **One-Click Macro Authoring & Sync All**:
  - Generates clean `#showtooltip` macros (`/sf <key>` + editable `/cast` line).
  - Supports **Character-specific** (18 slots) and **Account-wide** (120 slots) macros with live slot counters.
  - **Sync All Macros** updates every missing or out-of-sync macro in one click.
  - **Draggable macro icon** drops macros directly onto your action bars.
  - Guards safely against `InCombatLockdown()`.
- **Minimap Button, Account-Wide Presets & Import/Export**:
  - Draggable zero-dependency minimap button (left-click open, right-click mute).
  - Save/load reusable phrase presets across all your characters.
  - Share single spells or full profiles via compact `SF1:...` copy-paste strings.

## Installation

Copy (or junction/symlink) the `SpellFlavor/` folder into your World of Warcraft `AddOns` directory:

- **WoW Forever**: `_forever_\Interface\AddOns\SpellFlavor`
- **Retail**: `_retail_\Interface\AddOns\SpellFlavor`
- **Classic Era / Anniversary**: `_classic_era_\Interface\AddOns\SpellFlavor` or `_anniversary_\Interface\AddOns\SpellFlavor`
- **Classic Progression (MoP Classic)**: `_classic_\Interface\AddOns\SpellFlavor`

Make sure `SpellFlavor.toc` sits directly inside `...\Interface\AddOns\SpellFlavor\SpellFlavor.toc`.

## Usage

1. In-game, open the editor with `/sf`, `/spellflavor`, or by clicking the **Minimap button**.
2. Click **`+ Add Spell`** to pick a spell from your spellbook.
3. Add flavor phrases (individually or via **`Bulk Add`**), set **Chance (%)**, **Cooldown**, **Channel**, and behavior toggles.
4. Click **`Create Macro`** (or **`Sync All Macros`**) and drag the macro icon directly onto your action bar.

### Slash Commands

| Command | Description |
| --- | --- |
| `/sf` or `/spellflavor` | Open or close the SpellFlavor window |
| `/sf mute` / `/sf unmute` | Toggle or set global mute |
| `/sf sync` | Sync all configured spell macros |
| `/sf mouseover on \| off` | Enable or disable Mouseover Cast on targeted spells |
| `/sf minimap` | Show or hide the minimap button |
| `/sf test <key>` | Simulate a probability roll locally in chat |
| `/sf <key>` | Trigger a configured spell's flavor phrase (invoked by generated macros) |

## Development, Testing & Packaging

Core runtime, macro management, and serialization logic (`Engine.lua`, `MacroManager.lua`, `Serializer.lua`) is isolated from WoW UI code so it can be unit-tested outside the game client:

```bash
lua tests/run_tests.lua
```

To build a clean CurseForge-ready `.zip` locally (output to `.release/SpellFlavor-<version>.zip`):

```powershell
.\scripts\build_zip.ps1
```

For automated GitHub → CurseForge releases, set `## X-Curse-Project-ID` in [SpellFlavor.toc](SpellFlavor/SpellFlavor.toc), add your `CF_API_KEY` secret in GitHub repository settings, and push a version tag (`git tag v2.0.0 && git push origin v2.0.0`).

See the **[User Guide](docs/USER_GUIDE.md)** for a full walkthrough, [SPEC.md](SPEC.md) for technical design, and [CHANGELOG.md](CHANGELOG.md) for release notes.

## License

[MIT](LICENSE) © 2026 Steven Remington
