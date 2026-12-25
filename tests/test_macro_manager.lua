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

T.test("BuildMacroBody formats #showtooltip, cast line, and /sf key", function()
    local entry = {
        key = "fireball",
        spellName = "Fireball",
        macro = { name = "SF: Fireball", perCharacter = true, castLine = "/cast Fireball" },
    }
    local body, len, valid, err = MacroManager.BuildMacroBody(entry)
    T.assert_true(valid)
    T.assert_eq(err, nil)
    T.assert_eq(body, "#showtooltip\n/cast Fireball\n/sf fireball")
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

    -- Edit cast line -> OUT_OF_SYNC until saved again
    entry.macro.castLine = "/cast [@mouseover,harm,nodead][] Fireball"
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "OUT_OF_SYNC")

    local okUpd, actionUpd, idxUpd = MacroManager.SaveMacro(entry, api)
    T.assert_true(okUpd)
    T.assert_eq(actionUpd, "updated")
    T.assert_eq(idxUpd, 121)
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "SYNCED")
    T.assert_eq(#api.charMacros, 1)
    T.assert_eq(#api.accountMacros, 0)

    local okPick = MacroManager.PickupLinkedMacro(entry, api)
    T.assert_true(okPick)
    T.assert_eq(api.getPickedUp(), 121)

    local okDel = MacroManager.DeleteLinkedMacro(entry, api)
    T.assert_true(okDel)
    T.assert_eq(#api.charMacros, 0)
    T.assert_eq(MacroManager.GetSyncStatus(entry, api), "NOT_CREATED")
end)

T.test("SaveMacro and DeleteLinkedMacro respect combat lockdown and full slots", function()
    local api = CreateMockMacroAPI({ maxChar = 1 })
    local e1 = {
        key = "spell_1",
        spellName = "Spell 1",
        macro = { name = "SF: Spell 1", perCharacter = true, castLine = "/cast Spell 1" },
    }
    local e2 = {
        key = "spell_2",
        spellName = "Spell 2",
        macro = { name = "SF: Spell 2", perCharacter = true, castLine = "/cast Spell 2" },
    }

    api.setCombat(true)
    local okCombat, errCombat = MacroManager.SaveMacro(e1, api)
    T.assert_false(okCombat)
    T.assert_true(errCombat:find("combat") ~= nil)

    api.setCombat(false)
    T.assert_true(MacroManager.SaveMacro(e1, api))

    -- Slot cap reached for second character macro
    local okFull, errFull = MacroManager.SaveMacro(e2, api)
    T.assert_false(okFull)
    T.assert_true(errFull:find("full") ~= nil)

    -- Account-wide tab still has room
    e2.macro.perCharacter = false
    local okAcc, actionAcc, idxAcc = MacroManager.SaveMacro(e2, api)
    T.assert_true(okAcc)
    T.assert_eq(actionAcc, "created")
    T.assert_eq(idxAcc, 1)
end)
