# Changelog

All notable changes to **SpellFlavor** are documented in this file.

## [2.0.0] - 2026-12-24

### Added
- **Multi-version support** for WoW Forever (`1.60.1`, Interface `16001`), Retail, MoP Classic, TBC Anniversary, and Classic Era.
- **Spellbook picker** with live search, flyout expansion, rank deduplication, and manual spell entry fallback.
- **Per-spell macro authoring** (`#showtooltip`, `/sf <key>`, editable `/cast` line), Character (18) vs. Account (120) slot counters, conflict detection against non-SpellFlavor macros, unique 16-byte macro naming, **Sync All Macros**, and a **draggable macro icon**.
- **Flavor phrase management**: unlimited phrases, inline editing, **Bulk Add** multi-line paste, 255-byte validation, and chat escape sanitization.
- **Smart triggering & anti-spam**:
  - Configurable trigger chance (`0–100%`) and per-spell anti-spam cooldown (`0–3600s`).
  - **Require Ready** spell readiness check (cooldown/GCD, usability, target-aware range, spell-queue grace window, and paused cooldowns).
  - **No-Repeat** shuffle bag.
  - **Global Mute** (`/sf mute`, header button, and minimap right-click).
  - **Quiet Zones** (Raids, Dungeons, PvP/Arenas, Cities/Rested areas, and Stealthed).
- **Dynamic placeholders**: `%t` (target), `%f` (focus), `%s` (spell), and `%p` (player).
- **Chat channels**: Say, Yell, Emote, Party, Raid, and Instance with safe LFR/BG routing and optional solo fallback to `/say`.
- **Draggable Minimap button** supporting both round and square minimaps.
- **Account-wide Presets** (Apply or `+Append` phrases across characters) and safe **`SF1:` Import/Export** strings.
