local T = ...
local ns = T.load_addon()
local Compat = ns.Compat

local function WithMockGlobals(mocks, fn)
    local saved = {}
    for k, v in pairs(mocks) do
        saved[k] = _G[k]
        _G[k] = v
    end
    local ok, err = pcall(fn)
    for k in pairs(mocks) do
        _G[k] = saved[k]
    end
    if not ok then
        error(err, 2)
    end
end

T.test("IsSpellReady respects spell-queue grace window and /stopcasting", function()
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function()
            -- Cast ends at 100.5s (0.5s remaining -> outside 0.2s grace)
            return "Fireball", nil, nil, 98000, 100500
        end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        IsSpellInRange = function() return 1 end,
        GetSpellCooldown = function() return 0, 0, 1 end,
    }, function()
        local ready1, r1 = Compat.IsSpellReady("Frostbolt", { castLine = "/cast Frostbolt" })
        T.assert_false(ready1)
        T.assert_eq(r1, "casting")

        -- /stopcasting bypasses active cast check
        local readyStop = Compat.IsSpellReady("Counterspell", { castLine = "/stopcasting /cast Counterspell" })
        T.assert_true(readyStop)
    end)

    -- Within 0.2s spell queue window (cast ends at 100.1s) -> ready!
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function()
            return "Fireball", nil, nil, 98000, 100100
        end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        IsSpellInRange = function() return 1 end,
        GetSpellCooldown = function() return 0, 0, 1 end,
    }, function()
        local readyQueue = Compat.IsSpellReady("Frostbolt", { castLine = "/cast Frostbolt" })
        T.assert_true(readyQueue)
    end)
end)

T.test("IsSpellReady skips target range check for @mouseover/@focus/@player macros", function()
    local rangeChecked = false
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function() return nil end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        IsSpellInRange = function()
            rangeChecked = true
            return 0 -- main target out of range
        end,
        GetSpellCooldown = function() return 0, 0, 1 end,
    }, function()
        -- Regular target cast -> blocked as out_of_range
        local rTarget, reason = Compat.IsSpellReady("Fireball", { castLine = "/cast Fireball" })
        T.assert_false(rTarget)
        T.assert_eq(reason, "out_of_range")
        T.assert_true(rangeChecked)

        -- Mouseover, @boss1, @targettarget, and @PlayerName casts skip "target" range check
        for _, line in ipairs({
            "/cast [@mouseover,harm,nodead][] Fireball",
            "/cast [@boss1] Counterspell",
            "/cast [@targettarget] Healing Wave",
            "/cast [@Gandalf] Power Infusion",
        }) do
            rangeChecked = false
            local rOther = Compat.IsSpellReady("Fireball", { castLine = line })
            T.assert_true(rOther)
            T.assert_false(rangeChecked)
        end

        -- Explicit @target still checks target range
        rangeChecked = false
        local rExplicitTarget = Compat.IsSpellReady("Fireball", { castLine = "/cast [@target,harm] Fireball" })
        T.assert_false(rExplicitTarget)
        T.assert_true(rangeChecked)
    end)
end)

T.test("IsSpellReady blocks paused-cooldown active buffs (enabled == 0 / isEnabled == false)", function()
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function() return nil end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        IsSpellInRange = function() return nil end,
        GetSpellCooldown = function() return 0, 0, 0 end, -- paused cooldown (e.g. Stealth active)
    }, function()
        local ready, reason = Compat.IsSpellReady("Stealth", { castLine = "/cast Stealth" })
        T.assert_false(ready)
        T.assert_eq(reason, "spell_cooldown")
    end)
end)
