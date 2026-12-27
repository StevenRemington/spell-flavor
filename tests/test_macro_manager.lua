local T = ...
local ns = T.load_addon()
local MacroManager = ns.MacroManager

local function CreateMockMacroAPI(opts)
    opts = opts or {}
    local maxAccount = opts.maxAccount or 120
    local maxChar = opts.maxChar or 18
    local inCombat = opts.inCombat or false
    local accountMacros = {}
    local charMacros = {}
    local pickedUp = nil

    local api = {
        accountMacros = accountMacros,
        charMacros = charMacros,
        getPickedUp = function() return pickedUp end,
        setCombat = function(val) inCombat = val end,
    }

    function api.InCombatLockdown()
        return inCombat
    end

    function api.GetMaxMacros()
        return maxAccount, maxChar
    end

    function api.GetNumMacros()
        return #accountMacros, #charMacros
    end

    function api.GetMacroInfo(index)
        if index >= 1 and index <= #accountMacros then
            local m = accountMacros[index]
            return m.name, m.icon, m.body
        elseif index > maxAccount and index <= maxAccount + #charMacros then
            local m = charMacros[index - maxAccount]
            return m.name, m.icon, m.body
        end
        return nil
    end

    function api.CreateMacro(name, icon, body, perCharacter)
        if perCharacter then
            if #charMacros >= maxChar then return nil end
            charMacros[#charMacros + 1] = { name = name, icon = icon, body = body }
            return maxAccount + #charMacros
        else
            if #accountMacros >= maxAccount then return nil end
            accountMacros[#accountMacros + 1] = { name = name, icon = icon, body = body }
            return #accountMacros
        end
    end

    function api.EditMacro(index, name, icon, body)
        local target
        if index >= 1 and index <= #accountMacros then
            target = accountMacros[index]
        elseif index > maxAccount and index <= maxAccount + #charMacros then
            target = charMacros[index - maxAccount]
        end
        if not target then return nil end
        target.name = name or target.name
        target.icon = icon or target.icon
        target.body = body or target.body
        return index
    end

    function api.DeleteMacro(index)
        if index >= 1 and index <= #accountMacros then
            table.remove(accountMacros, index)
        elseif index > maxAccount and index <= maxAccount + #charMacros then
            table.remove(charMacros, index - maxAccount)
        end
    end

    function api.PickupMacro(index)
        pickedUp = index
    end

    return api
end

T.test("SanitizeMacroName enforces 16-char limit and defaults nicely", function()
    T.assert_eq(MacroManager.DefaultMacroName("Fireball"), "SF: Fireball")
    local longName = MacroManager.DefaultMacroName("Power Word: Fortitude")
    T.assert_true(#longName <= 16, "Default macro name must be <= 16 bytes")
    T.assert_eq(longName, "SF: Power Word:")
    T.assert_eq(MacroManager.SanitizeMacroName("  Custom\nName  ", "Fireball"), "Custom Name")
end)

T.test("BuildMacroBody places /sf before /cast so readiness checks work accurately", function()
    local entry = {
        key = "fireball",
        spellName = "Fireball",
        macro = { name = "SF: Fireball", perCharacter = true, castLine = "/cast Fireball" },
    }
    local body, len, valid, err = MacroManager.BuildMacroBody(entry)
    T.assert_true(valid)
    T.assert_eq(err, nil)
    T.assert_eq(body, "#showtooltip\n/sf fireball\n/cast Fireball")
    T.assert_eq(len, #body)
end)

T.test("BuildMacroBody rejects bodies exceeding 255 characters", function()
    local entry = {
        key = "long_spell",
        spellName = "Long Spell",
        macro = {
            name = "SF: Long",
            perCharacter = true,
            castLine = "/cast " .. string.rep("x", 250),
        },
    }
    local _, len, valid, err = MacroManager.BuildMacroBody(entry)
    T.assert_false(valid)
    T.assert_true(len > 255)
    T.assert_true(err ~= nil)
end)

T.test("SaveMacro creates, syncs, updates, picks up, and deletes in correct scope", function()
    local api = CreateMockMacroAPI()
    local entry = {
        key = "fireball",
        spellName = "Fireball",
        macro = { name = "SF: Fireball", perCharacter = true, castLine = "/cast Fireball" },
    }

    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "NOT_CREATED")

    local ok, action, idx = MacroManager.SaveMacro(entry, api)
    T.assert_true(ok)
    T.assert_eq(action, "created")
    T.assert_eq(idx, 121)
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "SYNCED")

    entry.macro.castLine = "/cast [@mouseover,harm,nodead][] Fireball"
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "OUT_OF_SYNC")

    local okUpd, actionUpd, idxUpd = MacroManager.SaveMacro(entry, api)
    T.assert_true(okUpd)
    T.assert_eq(actionUpd, "updated")
    T.assert_eq(idxUpd, 121)
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "SYNCED")

    local okPick = MacroManager.PickupLinkedMacro(entry, api)
    T.assert_true(okPick)
    T.assert_eq(api.getPickedUp(), 121)

    local okDel = MacroManager.DeleteLinkedMacro(entry, api)
    T.assert_true(okDel)
    T.assert_eq(#api.charMacros, 0)
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "NOT_CREATED")
end)

T.test("SyncAllMacros creates missing, updates stale, skips synced, and reports slot errors", function()
    local api = CreateMockMacroAPI({ maxChar = 2 })
    local e1 = {
        key = "fireball",
        spellName = "Fireball",
        macro = { name = "SF: Fireball", perCharacter = true, castLine = "/cast Fireball" },
    }
    local e2 = {
        key = "frostbolt",
        spellName = "Frostbolt",
        macro = { name = "SF: Frostbolt", perCharacter = true, castLine = "/cast Frostbolt" },
    }
    local e3 = {
        key = "blink",
        spellName = "Blink",
        macro = { name = "SF: Blink", perCharacter = true, castLine = "/cast Blink" },
    }

    -- Pre-create e1 with an outdated v1 SpellFlavor body
    api.CreateMacro("SF: Fireball", "INV_MISC_QUESTIONMARK", "#showtooltip\n/cast Fireball\n/sf fireball", true)

    local ok, summary = MacroManager.SyncAllMacros({ e1, e2, e3 }, api)
    T.assert_true(ok)
    T.assert_eq(summary.updated, 1)
    T.assert_eq(summary.created, 1)
    T.assert_eq(summary.alreadySynced, 0)
    T.assert_eq(#summary.failed, 1)
    T.assert_eq(summary.failed[1].spellName, "Blink")

    -- Re-syncing e1 & e2 reports both already synced
    local ok2, summary2 = MacroManager.SyncAllMacros({ e1, e2 }, api)
    T.assert_true(ok2)
    T.assert_eq(summary2.alreadySynced, 2)
    T.assert_eq(summary2.created, 0)
    T.assert_eq(summary2.updated, 0)

    -- Blocked in combat
    api.setCombat(true)
    local okCombat, sumCombat = MacroManager.SyncAllMacros({ e1 }, api)
    T.assert_false(okCombat)
    T.assert_true(sumCombat.error ~= nil)
end)

T.test("GenerateUniqueMacroName prevents prefix collisions like Power Word spells", function()
    local existing = {}
    local pwf = ns.Engine.CreateSpellEntry({ spellName = "Power Word: Fortitude" }, existing)
    existing[pwf.key] = pwf
    local pws = ns.Engine.CreateSpellEntry({ spellName = "Power Word: Shield" }, existing)
    existing[pws.key] = pws
    local pwb = ns.Engine.CreateSpellEntry({ spellName = "Power Word: Barrier" }, existing)

    T.assert_true(pwf.macro.name ~= pws.macro.name, "Fortitude and Shield must get distinct macro names")
    T.assert_true(pws.macro.name ~= pwb.macro.name, "Shield and Barrier must get distinct macro names")
    T.assert_true(#pwf.macro.name <= 16 and #pws.macro.name <= 16 and #pwb.macro.name <= 16)
end)

T.test("SaveMacro, DeleteLinkedMacro, and SyncAllMacros protect unrelated macros and flag duplicates", function()
    local api = CreateMockMacroAPI()
    -- Player's unrelated custom macro
    api.CreateMacro("Fireball", "INV_MISC_QUESTIONMARK", "#showtooltip\n/cast Fireball", true)

    local entry = {
        key = "fireball",
        spellName = "Fireball",
        macro = { name = "Fireball", perCharacter = true, castLine = "/cast Fireball" },
    }

    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "CONFLICT")
    local okSave, errSave = MacroManager.SaveMacro(entry, api)
    T.assert_false(okSave)
    T.assert_true(errSave:find("not managed by SpellFlavor") ~= nil)

    local okDel, errDel = MacroManager.DeleteLinkedMacro(entry, api)
    T.assert_false(okDel)
    T.assert_true(errDel:find("Refusing to delete") ~= nil)
    T.assert_eq(#api.charMacros, 1)

    local okPick, errPick = MacroManager.PickupLinkedMacro(entry, api)
    T.assert_false(okPick)
    T.assert_true(errPick:find("not managed by SpellFlavor") ~= nil)
    T.assert_eq(api.getPickedUp(), nil)

    -- Imported empty or colliding preferred macroName still deduplicates cleanly
    local existingSpells = { fireball = { macro = { name = "SF: Fireball" } } }
    local dup1 = ns.Engine.CreateSpellEntry({ spellName = "Fireball", macroName = "" }, existingSpells)
    T.assert_true(dup1.macro.name ~= "SF: Fireball", "Empty macroName must not bypass uniqueness")
    local dup2 = ns.Engine.CreateSpellEntry({ spellName = "Fireball", macroName = "SF: Fireball" }, existingSpells)
    T.assert_true(dup2.macro.name ~= "SF: Fireball", "Colliding imported macroName must deduplicate")

    -- Duplicate macro names across two SpellFlavor entries fail cleanly in SyncAllMacros
    local d1 = { key = "a", spellName = "Spell A", macro = { name = "SF: Shared", perCharacter = true, castLine = "/cast Spell A" } }
    local d2 = { key = "b", spellName = "Spell B", macro = { name = "SF: Shared", perCharacter = true, castLine = "/cast Spell B" } }
    local okSync, summary = MacroManager.SyncAllMacros({ d1, d2 }, api)
    T.assert_true(okSync)
    T.assert_eq(summary.created, 1)
    T.assert_eq(#summary.failed, 1)
    T.assert_true(summary.failed[1].reason:find("Duplicate") ~= nil)
end)

T.test("ApplyMouseoverToCastLine and BuildMacroBody wrap simple, sequence, and conditional macros cleanly", function()
    -- Simple /cast across all 4 modes
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast Flash Heal", "help"),
        "/cast [@mouseover,help,nodead][] Flash Heal"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast Mind Blast", "harm"),
        "/cast [@mouseover,harm,nodead][] Mind Blast"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast Penance", "any"),
        "/cast [@mouseover,exists,nodead][] Penance"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast Resurrection", "dead"),
        "/cast [@mouseover,help,dead][] Resurrection"
    )

    -- Disabled mode returns line untouched
    T.assert_eq(MacroManager.ApplyMouseoverToCastLine("/cast Flash Heal", false), "/cast Flash Heal")

    -- Idempotent: existing @mouseover / target=mouseover is never double-wrapped
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast [@mouseover,help,dead][] Resurrection", "help"),
        "/cast [@mouseover,help,dead][] Resurrection"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast [target=mouseover,harm] Mind Blast", "harm"),
        "/cast [target=mouseover,harm] Mind Blast"
    )

    -- /castsequence with reset= and /use
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/castsequence reset=combat Shadow Word: Pain, Mind Flay", "harm"),
        "/castsequence [@mouseover,harm,nodead][] reset=combat Shadow Word: Pain, Mind Flay"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/use Heavy Runecloth Bandage", "help"),
        "/use [@mouseover,help,nodead][] Heavy Runecloth Bandage"
    )

    -- Multi-clause and modifier macros preserve modifiers and explicit @focus targets
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast [mod:shift] Greater Heal; Flash Heal", "help"),
        "/cast [@mouseover,help,nodead,mod:shift][mod:shift] Greater Heal; [@mouseover,help,nodead][] Flash Heal"
    )
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast [@focus,harm,nodead] Silence; Silence", "harm"),
        "/cast [@focus,harm,nodead] Silence; [@mouseover,harm,nodead][] Silence"
    )

    -- BuildMacroBody applies entry.macro.mouseover automatically
    local entry = {
        key = "flash_heal",
        spellName = "Flash Heal",
        macro = { name = "SF: Flash Heal", perCharacter = true, castLine = "/cast Flash Heal", mouseover = "help" },
    }
    local body, _, valid = MacroManager.BuildMacroBody(entry)
    T.assert_true(valid)
    T.assert_eq(body, "#showtooltip\n/sf flash_heal\n/cast [@mouseover,help,nodead][] Flash Heal")

    -- Spaced consecutive bracket groups and control chars in macro names
    T.assert_eq(
        MacroManager.ApplyMouseoverToCastLine("/cast [mod:shift] [mod:ctrl] Flash Heal", "help"),
        "/cast [@mouseover,help,nodead,mod:shift][mod:shift][@mouseover,help,nodead,mod:ctrl][mod:ctrl] Flash Heal"
    )
    T.assert_eq(MacroManager.SanitizeMacroName("SF:\0\7Test\127", "Spell"), "SF:Test")
end)
