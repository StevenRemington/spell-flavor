# SpellFlavor

A lightweight, zero-dependency World of Warcraft addon that helps you author spell macros with randomized flavor phrases, configurable trigger probability, and anti-spam cooldowns.

Supports **WoW Forever (`_forever_`)**, **Retail**, **Classic Era / Anniversary**, and **Classic Progression** from a single codebase.

## Features

- **Spellbook Picker**: Browse and filter active spells directly from your character's spellbook, or enter custom spell names manually.
- **Unlimited Flavor Phrases**: Add, edit, and remove as many flavor phrases per spell as you like (without hitting WoW's 255-character macro limit).
- **Configurable Trigger Chance (`0–100%`)**: Set the exact percentage chance that any phrase is spoken when you cast the spell.
- **Chat Channel Selection**: Output phrases to **Say (`/s`)**, **Yell (`/y`)**, or **Emote (`/e`)**.
- **Anti-Spam Cooldown**: Per-spell cooldown (in seconds) prevents chat spam when mashing spell buttons.
- **One-Click Macro Authoring**:
  - Generates clean `#showtooltip` macros with an editable cast line (supporting conditionals like `[@mouseover,harm,nodead][]` and Classic spell ranks).
  - Supports both **Character-specific** (18 slots) and **Account-wide** (120 slots) macros with live slot counters.
  - Includes a **draggable macro icon** directly inside the addon UI so you can drop macros straight onto your action bars.
  - Automatically guards against combat lockdown (`InCombatLockdown()`).
- **Local Test Preview**: Test phrases and simulate percentage rolls locally in your chat frame without broadcasting to nearby players.

## Installation

Copy (or symlink) the `SpellFlavor/` folder into your World of Warcraft `AddOns` directory:

- **WoW Forever**: `_forever_\Interface\AddOns\SpellFlavor`
- **Retail**: `_retail_\Interface\AddOns\SpellFlavor`
- **Classic Era / Anniversary**: `_classic_era_\Interface\AddOns\SpellFlavor` or `_anniversary_\Interface\AddOns\SpellFlavor`
- **Classic Progression (MoP Classic)**: `_classic_\Interface\AddOns\SpellFlavor`

Make sure `SpellFlavor.toc` sits directly inside `...\Interface\AddOns\SpellFlavor\SpellFlavor.toc`.

## Usage

1. In-game, open the editor with `/sf` or `/spellflavor` (or via the AddOn Compartment / Interface → AddOns → SpellFlavor).
2. Click **`+ Add Spell`** to pick a spell from your spellbook.
3. Add one or more flavor phrases, adjust **Trigger Chance (%)**, **Channel**, and **Cooldown (sec)**.
4. Click **`Create Macro`** (or **`Update Macro`** after editing the cast line or macro name).
5. Drag the macro icon from the SpellFlavor window directly onto your action bar.

### Slash Commands

| Command | Description |
| --- | --- |
| `/sf` or `/spellflavor` | Open or close the SpellFlavor window |
| `/sf <key>` | Trigger a configured spell's flavor phrase (invoked by generated macros) |
| `/sf test <key>` | Simulate a probability roll locally in chat |
| `/sf help` | Print command help |

## Development & Tests

Core runtime and macro-authoring logic (`Engine.lua`, `MacroManager.lua`) is isolated from WoW UI code so it can be unit-tested outside the game client with any Lua 5.1 / LuaJIT / Lua 5.4 interpreter:

```bash
lua tests/run_tests.lua
```

See [SPEC.md](SPEC.md) for the full design specification and module layout.
