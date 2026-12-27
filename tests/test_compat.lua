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

T.test("IsSpellReady skips target range check when opts.mouseover is enabled", function()
    local rangeChecked = false
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function() return nil end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        IsSpellInRange = function()
            rangeChecked = true
            return 0
        end,
        GetSpellCooldown = function() return 0, 0, 1 end,
    }, function()
        local ready = Compat.IsSpellReady("Flash Heal", { castLine = "/cast Flash Heal", mouseover = "help" })
        T.assert_true(ready)
        T.assert_false(rangeChecked)
    end)
end)

T.test("GetSpellTargetKind detects help, harm, and dual-use spells across Classic and Retail APIs", function()
    -- Classic API (IsHelpfulSpell / IsHarmfulSpell)
    WithMockGlobals({
        C_Spell = nil,
        IsHelpfulSpell = function(name) return name == "Flash Heal" or name == "Penance" end,
        IsHarmfulSpell = function(name) return name == "Mind Blast" or name == "Penance" end,
    }, function()
        T.assert_eq(Compat.GetSpellTargetKind("Flash Heal"), "help")
        T.assert_eq(Compat.GetSpellTargetKind("Mind Blast"), "harm")
        T.assert_eq(Compat.GetSpellTargetKind("Penance"), "any")
        T.assert_eq(Compat.GetSpellTargetKind("Unknown Spell"), "any")
    end)

    -- Retail API (C_Spell.IsSpellHelpful / IsSpellHarmful)
    WithMockGlobals({
        C_Spell = {
            IsSpellHelpful = function(name) return name == "Power Word: Shield" or name == "Dispel Magic" end,
            IsSpellHarmful = function(name) return name == "Shadow Word: Pain" or name == "Dispel Magic" end,
        },
    }, function()
        T.assert_eq(Compat.GetSpellTargetKind("Power Word: Shield"), "help")
        T.assert_eq(Compat.GetSpellTargetKind("Shadow Word: Pain"), "harm")
        T.assert_eq(Compat.GetSpellTargetKind("Dispel Magic"), "any")
    end)
end)

T.test("GetMouseoverTargetName filters mouseover units according to help/harm/dead/any modes", function()
    local unitState = { exists = true, name = "Tankbro", friendly = true, canAssist = true, attackable = false, dead = false }
    WithMockGlobals({
        UnitExists = function(u) return u == "mouseover" and unitState.exists end,
        UnitName = function(u) return u == "mouseover" and unitState.name or nil end,
        UnitIsFriend = function(_, u) return u == "mouseover" and unitState.friendly end,
        UnitCanAssist = function(_, u) return u == "mouseover" and unitState.canAssist end,
        UnitCanAttack = function(_, u) return u == "mouseover" and unitState.attackable end,
        UnitIsDeadOrGhost = function(u) return u == "mouseover" and unitState.dead end,
    }, function()
        -- Living friendly ally
        T.assert_eq(Compat.GetMouseoverTargetName("help"), "Tankbro")
        T.assert_eq(Compat.GetMouseoverTargetName("any"), "Tankbro")
        T.assert_eq(Compat.GetMouseoverTargetName("harm"), nil)
        T.assert_eq(Compat.GetMouseoverTargetName("dead"), nil)

        -- Dead friendly ally (Resurrection: WoW UnitCanAssist returns false on dead allies while UnitIsFriend is true)
        unitState.dead = true
        unitState.canAssist = false
        T.assert_eq(Compat.GetMouseoverTargetName("dead"), "Tankbro")
        T.assert_eq(Compat.GetMouseoverTargetName("help"), nil)
        T.assert_eq(Compat.GetMouseoverTargetName("any"), nil)

        -- Dead enemy must NOT match dead (Resurrection) mode
        unitState.friendly = false
        T.assert_eq(Compat.GetMouseoverTargetName("dead"), nil)

        -- Living enemy
        unitState.name = "Ragnaros"
        unitState.friendly = false
        unitState.canAssist = false
        unitState.attackable = true
        unitState.dead = false
        T.assert_eq(Compat.GetMouseoverTargetName("harm"), "Ragnaros")
        T.assert_eq(Compat.GetMouseoverTargetName("any"), "Ragnaros")
        T.assert_eq(Compat.GetMouseoverTargetName("help"), nil)
        T.assert_eq(Compat.GetMouseoverTargetName("dead"), nil)

        -- No mouseover unit
        unitState.exists = false
        T.assert_eq(Compat.GetMouseoverTargetName("any"), nil)
    end)
end)

T.test("ExpandTokens uses Compat self-cast fallback for Help mouseover spells targeting an enemy", function()
    local units = {
        player = { exists = true, name = "Alaria", friendly = true, canAssist = true, attackable = false, dead = false },
        target = { exists = true, name = "Ragnaros", friendly = false, canAssist = false, attackable = true, dead = false },
        mouseover = { exists = false },
    }
    WithMockGlobals({
        UnitExists = function(u) return units[u] and units[u].exists end,
        UnitName = function(u) return units[u] and units[u].exists and units[u].name or nil end,
        UnitIsFriend = function(_, u) return units[u] and units[u].friendly end,
        UnitCanAssist = function(_, u) return units[u] and units[u].canAssist end,
        UnitCanAttack = function(_, u) return units[u] and units[u].attackable end,
        UnitIsDeadOrGhost = function(u) return units[u] and units[u].dead end,
    }, function()
        local shieldEntry = {
            spellName = "Power Word: Shield",
            macro = { castLine = "/cast Power Word: Shield", mouseover = "help" },
        }
        -- Targeting enemy boss with no mouseover -> Auto Self-Cast resolves %t to player name
        T.assert_eq(ns.Engine.ExpandTokens("Shielding %t!", shieldEntry), "Shielding Alaria!")

        -- Hovering living ally while targeting enemy boss -> resolves %t to ally
        units.mouseover = { exists = true, name = "Tankbro", friendly = true, canAssist = true, attackable = false, dead = false }
        T.assert_eq(ns.Engine.ExpandTokens("Shielding %t!", shieldEntry), "Shielding Tankbro!")

        -- Targeting living ally with no mouseover -> resolves %t to ally
        units.mouseover = { exists = false }
        units.target = { exists = true, name = "Healerbro", friendly = true, canAssist = true, attackable = false, dead = false }
        T.assert_eq(ns.Engine.ExpandTokens("Shielding %t!", shieldEntry), "Shielding Healerbro!")
    end)
end)

T.test("IsSpellReady blocks targeted Harm spells with no/dead target and preserves AoE spells", function()
    local units = {
        target = { exists = false },
        mouseover = { exists = false },
    }
    local rangeMap = { target = 1, mouseover = 1 }
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        UnitCastingInfo = function() return nil end,
        UnitChannelInfo = function() return nil end,
        IsUsableSpell = function() return true, false end,
        GetSpellCooldown = function() return 0, 0, 1 end,
        SpellHasRange = function(spell) return spell == "Shadow Word: Death" end,
        IsHarmfulSpell = function(spell) return spell == "Shadow Word: Death" or spell == "Psychic Scream" end,
        IsHelpfulSpell = function() return false end,
        IsSpellInRange = function(_, unit) return rangeMap[unit] end,
        UnitExists = function(u) return units[u] and units[u].exists end,
        UnitName = function(u) return units[u] and units[u].exists and units[u].name or nil end,
        UnitIsFriend = function(_, u) return units[u] and units[u].friendly end,
        UnitCanAssist = function(_, u) return units[u] and units[u].friendly end,
        UnitCanAttack = function(_, u) return units[u] and units[u].attackable end,
        UnitIsDeadOrGhost = function(u) return units[u] and units[u].dead end,
    }, function()
        -- Shadow Word: Death (Harm mouseover) with no target & no mouseover -> blocked as no_target
        local r1, why1 = Compat.IsSpellReady("Shadow Word: Death", { castLine = "/cast Shadow Word: Death", mouseover = "harm" })
        T.assert_false(r1)
        T.assert_eq(why1, "no_target")

        -- Non-mouseover Shadow Word: Death with no target -> also blocked as no_target
        local r1b, why1b = Compat.IsSpellReady("Shadow Word: Death", { castLine = "/cast Shadow Word: Death" })
        T.assert_false(r1b)
        T.assert_eq(why1b, "no_target")

        -- Dead enemy target -> blocked as no_target
        units.target = { exists = true, name = "Defias", friendly = false, attackable = true, dead = true }
        local r2, why2 = Compat.IsSpellReady("Shadow Word: Death", { castLine = "/cast Shadow Word: Death", mouseover = "harm" })
        T.assert_false(r2)
        T.assert_eq(why2, "no_target")

        -- Living enemy mouseover out of range -> blocked as out_of_range
        units.mouseover = { exists = true, name = "Kobold", friendly = false, attackable = true, dead = false }
        rangeMap.mouseover = 0
        local r3, why3 = Compat.IsSpellReady("Shadow Word: Death", { castLine = "/cast Shadow Word: Death", mouseover = "harm" })
        T.assert_false(r3)
        T.assert_eq(why3, "out_of_range")

        -- Living enemy mouseover in range -> ready!
        rangeMap.mouseover = 1
        local r4 = Compat.IsSpellReady("Shadow Word: Death", { castLine = "/cast Shadow Word: Death", mouseover = "harm" })
        T.assert_true(r4)

        -- Point-blank AoE (Psychic Scream, SpellHasRange = false) with no target -> still ready!
        units.target = { exists = false }
        units.mouseover = { exists = false }
        local rAoe = Compat.IsSpellReady("Psychic Scream", { castLine = "/cast Psychic Scream", mouseover = "harm" })
        T.assert_true(rAoe)
    end)
end)

T.test("GetUnitName checks issecretvalue before string comparison", function()
    local secretSentinel = setmetatable({}, {
        __eq = function() error("cannot compare secret value") end,
    })
    WithMockGlobals({
        issecretvalue = function(v) return v == secretSentinel end,
        UnitName = function() return secretSentinel end,
    }, function()
        T.assert_eq(Compat.GetUnitName("target"), nil)
    end)
end)

T.test("IsSpellReady succeeds when UnitName is secret and guards secret cooldown/usability fields", function()
    local secretSentinel = setmetatable({}, {
        __eq = function() error("cannot compare secret value") end,
    })
    WithMockGlobals({
        GetTime = function() return 100.0 end,
        issecretvalue = function(v) return v == secretSentinel end,
        UnitCastingInfo = function() return nil end,
        UnitChannelInfo = function() return nil end,
        UnitExists = function(u) return u == "target" end,
        UnitName = function() return secretSentinel end,
        UnitCanAttack = function(_, u) return u == "target" end,
        UnitIsDeadOrGhost = function() return false end,
        SpellHasRange = function() return true end,
        IsHarmfulSpell = function() return true end,
        IsHelpfulSpell = function() return false end,
        IsSpellInRange = function() return 1 end,
        C_Spell = {
            IsSpellUsable = function() return true, secretSentinel end,
            GetSpellCooldown = function()
                return { startTime = 0, duration = 0, isEnabled = secretSentinel }
            end,
            IsSpellInRange = function() return true end,
            SpellHasRange = function() return true end,
            IsSpellHarmful = function() return true end,
            IsSpellHelpful = function() return false end,
        },
    }, function()
        -- UnitName is secret, yet UnitExists + UnitCanAttack confirm a valid living enemy -> ready!
        local ready = Compat.IsSpellReady("Shadow Word: Death", {
            castLine = "/cast Shadow Word: Death",
            mouseover = "harm",
        })
        T.assert_true(ready)

        -- Manual @mouseover in castLine (checkbox off) also gets unit/range validation
        local readyManual = Compat.IsSpellReady("Shadow Word: Death", {
            castLine = "/cast [@mouseover,harm,nodead][] Shadow Word: Death",
            mouseover = false,
        })
        T.assert_true(readyManual)
    end)
end)

T.test("ExpandTokens filters harm/dead targets and supports Auto Self-Cast on helpful Any spells", function()
    local units = {
        player = { exists = true, name = "Alaria", friendly = true, canAssist = true, attackable = false, dead = false },
        target = { exists = true, name = "Tankbro", friendly = true, canAssist = true, attackable = false, dead = false },
        mouseover = { exists = false },
    }
    WithMockGlobals({
        UnitExists = function(u) return units[u] and units[u].exists end,
        UnitName = function(u) return units[u] and units[u].exists and units[u].name or nil end,
        UnitIsFriend = function(_, u) return units[u] and units[u].friendly end,
        UnitCanAssist = function(_, u) return units[u] and units[u].canAssist end,
        UnitCanAttack = function(_, u) return units[u] and units[u].attackable end,
        UnitIsDeadOrGhost = function(u) return units[u] and units[u].dead end,
        IsHelpfulSpell = function(s) return s == "Penance" end,
        IsHarmfulSpell = function(s) return s == "Penance" or s == "Silence" end,
    }, function()
        -- Harm spell while targeting a friendly ally -> does not name the ally
        local silenceEntry = {
            spellName = "Silence",
            macro = { castLine = "/cast Silence", mouseover = "harm" },
        }
        T.assert_eq(ns.Engine.ExpandTokens("Hush, %t!", silenceEntry), "Hush, someone!")

        -- Dual-use Any spell (Penance) with no target & no mouseover -> Auto Self-Cast names player
        units.target = { exists = false }
        local penanceEntry = {
            spellName = "Penance",
            macro = { castLine = "/cast Penance", mouseover = "any" },
        }
        T.assert_eq(ns.Engine.ExpandTokens("Mend %t!", penanceEntry), "Mend Alaria!")

        -- Live EvaluateTrigger (no injected unitNameFn) uses Compat.GetUnitNameForMode, not raw GetUnitName
        units.target = { exists = true, name = "Ragnaros", friendly = false, canAssist = false, attackable = true, dead = false }
        units.mouseover = { exists = false }
        local shieldLive = {
            key = "pw_shield",
            spellName = "Power Word: Shield",
            enabled = true,
            chance = 100,
            channel = "SAY",
            cooldown = 0,
            requireReady = false,
            phrases = { "Iron ward on %t!" },
            macro = { castLine = "/cast Power Word: Shield", mouseover = "help" },
        }
        local liveRes = ns.Engine.EvaluateTrigger(shieldLive, {
            nowFn = function() return 50 end,
            randomFn = function() return 0.0 end,
            sendFn = function() return true end,
            cooldownState = {},
            bagState = {},
        })
        T.assert_true(liveRes.triggered)
        T.assert_eq(liveRes.phrase, "Iron ward on Alaria!")
    end)
end)
