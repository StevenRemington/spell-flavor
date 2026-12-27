# SpellFlavor User Guide

**SpellFlavor** helps you author World of Warcraft spell macros that randomly speak flavor phrases without running into WoW's 255-character macro cap.

---

## 1. Opening SpellFlavor

Open the main window in any of three ways:
- Type `/sf` or `/spellflavor` in chat.
- **Left-click** the SpellFlavor cauldron/book button on your **Minimap** (drag it around the edge of round or square minimaps to reposition it).
- Open **Game Menu → Options → AddOns → SpellFlavor → Open SpellFlavor** (or click the Blizzard AddOn Compartment icon).

---

## 2. Adding Spells

1. Click **`+ Add Spell`** at the top of the left sidebar.
2. Search or scroll your character's spellbook and click any spell to add it.
3. For pet spells, racials, items, or spells not currently in your spellbook, type the name in the bottom **manual entry** box and click **Add**.

Spells already configured show a green **Added** badge; clicking one jumps directly to its editor.

---

## 3. Writing Flavor Phrases

### Single & Bulk Entry
- Type a phrase into the input box below the phrase list and press **Enter** (or click **Add**). Each phrase can be up to **255 bytes** (WoW's chat message limit).
- Click **`Bulk Add`** to paste many phrases at once (one phrase per line).
- Click directly inside any existing phrase to edit it inline (**Enter** saves; **Escape** cancels). Click **`x`** to remove a phrase.

### Dynamic Placeholders
Use these tokens anywhere inside a phrase (case-insensitive):

| Token | Replaced With | Fallback When Unavailable |
| --- | --- | --- |
| `%t` | Current target's name *(or matching mouseover target on Mouseover Cast spells)* | `someone` |
| `%m` | Current mouseover unit's name | `someone` |
| `%f` | Current focus's name | `someone` |
| `%s` | Configured spell's name | `a spell` |
| `%p` | Your character's name | `I` |

*Example*: `Burn, %t! Taste my %s!`

### Testing Locally
- Click **`Test Preview`** to print a random phrase locally to your chat frame (nobody else sees it).
- **Shift-Click `Test Preview`** (or run `/sf test <key>`) to simulate a full probability roll against your configured `%` chance.

---

## 4. Trigger Behavior & Anti-Spam

- **Chance (`0–100%`)**: Probability that *any* phrase is spoken when the macro triggers.
- **Cooldown (`0–3600 sec`)**: Per-spell anti-spam timer. Starts only when a phrase is actually spoken (missed probability rolls do not start the cooldown).
- **Channel**:
  - **Say**, **Yell**, **Emote**: Always speak in the chosen channel.
  - **Party**, **Raid**, **Instance**: Automatically route to `INSTANCE_CHAT` inside LFR, Dungeon Finder, or Battlegrounds, and stay silent while solo unless **Fallback to Say** is checked.
- **Require Ready** *(recommended ON)*: Checks that the spell is off cooldown/GCD, usable (mana/resources), in target range (skipped automatically for `@mouseover`, `@focus`, `@player`, `@boss`, etc.), and that you aren't mid-cast (with a 0.2s spell-queue grace window).
  - *Tip*: Uncheck **Require Ready** on off-GCD interrupts or defensives (like Counterspell, Kick, or Ice Block) if you want them to speak while interrupting your own cast.
- **No Repeat** *(recommended ON)*: Shuffle-bag mode — cycles through every phrase in your list before reshuffling and avoids back-to-back repeats.

---

## 5. Global Mute & Quiet Zones

- **Global Mute**: Click **`Mute All`** in the header, **right-click the Minimap button**, or type `/sf mute` (`/sf unmute`) to silence all phrases immediately.
- **Quiet Zones**: Click **`Quiet Zones`** in the header to auto-silence phrases in:
  - Raids
  - Dungeons
  - PvP (Battlegrounds & Arenas)
  - Cities / Rested areas
  - While Stealthed *(enabled by default)*
- You can also toggle the **Minimap Button** visibility here (or via `/sf minimap`).

---

## 6. Authoring & Syncing Macros

SpellFlavor generates compact macros in this format:

```text
#showtooltip
/sf fireball
/cast Fireball
```

- **Name**: Up to 16 characters. SpellFlavor auto-generates unique names (preventing collisions like `Power Word: Shield` vs. `Power Word: Fortitude`) and refuses to overwrite or delete unrelated non-SpellFlavor macros (`Name Conflict`).
- **Scope**: Choose **Character** (18 slots) or **Account** (120 slots), with live slot usage displayed beside the toggle.
- **Mouseover Cast**: Check **`Mouseover Cast`** to automatically wrap your macro's cast line with `@mouseover` conditionals (falling back to your normal target with `[]`) — because WoW's built-in Mouseover Cast setting does not apply to macros. SpellFlavor auto-detects the spell's target type when enabled, and you can switch modes anytime:
  - **Help**: `[@mouseover,help,nodead][]` — Living allies (heals, shields, buffs)
  - **Harm**: `[@mouseover,harm,nodead][]` — Living enemies (damage, DoTs, interrupts)
  - **Any**: `[@mouseover,exists,nodead][]` — Any living unit (Penance, Dispel Magic, Holy Shock)
  - **Dead**: `[@mouseover,help,dead][]` — Dead allies (Resurrection, Rebirth, Redemption)
  - You can also set **Default Mouseover Cast (new spells)** or bulk toggle all spells in **Quiet Zones & Options** (or via `/sf mouseover on` / `/sf mouseover off`).
- **Cast**: Defaults to `/cast <Spell Name>`, editable for custom conditionals or Classic spell ranks (e.g., `/cast Frostbolt(Rank 1)`).
- **Create / Update Macro**: Writes the macro in WoW (disabled during combat per Blizzard's combat lockdown rules).
- **Drag to Action Bar**: Once created, drag (or click) the spell icon next to the save button directly onto your action bars.
- **Sync All Macros**: Click **`Sync All Macros`** at the bottom of the left sidebar (or run `/sf sync`) to create/update all out-of-sync macros in one click.

---

## 7. Account-Wide Presets & Sharing (`SF1:`)

### Account-Wide Presets (Cross-Character)
Click **`Presets`** in the spell editor to:
- **Save Preset**: Store the current spell's phrases and settings in your account-wide library.
- **Apply**: Replace the selected spell's settings and phrases with a saved preset.
- **`+Append`**: Append the preset's phrases onto the selected spell while keeping its existing chance, channel, cooldown, and toggles intact.

### Import / Export Strings
Click **`Import/Export`** in the header to:
- **Export Selected** or **Export All** to generate a compact `SF1:...` string you can share in Discord or guild chat.
- Paste any `SF1:...` string and click **Import** (imported cast lines are validated for safety — only single-line `/cast`, `/use`, and `/castsequence` commands are accepted).

---

## 8. Slash Commands Reference

| Command | Action |
| --- | --- |
| `/sf` or `/spellflavor` | Toggle the SpellFlavor window |
| `/sf mute` / `/sf unmute` | Toggle or turn off global mute |
| `/sf sync` | Sync all configured spell macros |
| `/sf mouseover on \| off` | Enable (auto-detecting Help/Harm/Any) or disable Mouseover Cast on all spells |
| `/sf minimap` | Show or hide the minimap button |
| `/sf test <key>` | Simulate a probability roll locally in chat |
| `/sf help` | Print slash command summary |
| `/sf <key>` | Trigger a configured spell's flavor phrase (used inside macros) |

---

## 9. Troubleshooting

- **My macro casts the spell, but never speaks:**
  1. Check if **MUTED** is highlighted in the header or if you're in a checked **Quiet Zone** (such as Stealthed or in a City).
  2. Run **Test Preview** — it will tell you if Global Mute or a Quiet Zone is active.
  3. Make sure you have at least one phrase and **Chance > 0%**.
  4. If using **Party/Raid/Instance** while solo, enable **Fallback to Say** or test in a group.
  5. If you edited an older macro, click **Sync All Macros** so `/sf <key>` runs before `/cast`.
- **Macro buttons are disabled:** WoW blocks macro edits during combat (`InCombatLockdown`); they re-enable automatically when combat ends.
- **"Name Conflict" badge:** A non-SpellFlavor WoW macro already uses that exact name in the selected Character/Account tab. Change the macro **Name** field to resolve it.
