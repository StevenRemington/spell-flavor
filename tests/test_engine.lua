local T = ...
local ns = T.load_addon()
local Engine = ns.Engine

T.test("NormalizeKey converts punctuation and whitespace to snake_case", function()
    T.assert_eq(Engine.NormalizeKey("Fireball"), "fireball")
    T.assert_eq(Engine.NormalizeKey("  Power Word: Shield  "), "power_word_shield")
    T.assert_eq(Engine.NormalizeKey("Avenger's Shield!"), "avenger_s_shield")
    T.assert_eq(Engine.NormalizeKey("   "), "spell")
end)

T.test("GenerateUniqueKey appends incremental suffixes and avoids reserved slash words", function()
    local existing = { fireball = true, fireball_2 = true }
    T.assert_eq(Engine.GenerateUniqueKey("Fireball", existing), "fireball_3")
    T.assert_eq(Engine.GenerateUniqueKey("Frostbolt", existing), "frostbolt")
    T.assert_eq(Engine.GenerateUniqueKey("Help", existing), "help_spell")
    T.assert_eq(Engine.GenerateUniqueKey("Mute", existing), "mute_spell")
    T.assert_eq(Engine.GenerateUniqueKey("Sync", existing), "sync_spell")
end)

T.test("ClampChance clamps to [0, 100] and handles invalid input", function()
    T.assert_eq(Engine.ClampChance(-10), 0)
    T.assert_eq(Engine.ClampChance(0), 0)
    T.assert_eq(Engine.ClampChance(42.5), 42.5)
    T.assert_eq(Engine.ClampChance(150), 100)
    T.assert_eq(Engine.ClampChance("not-a-number"), Engine.DEFAULT_CHANCE)
end)

T.test("ClampCooldown clamps to [0, MAX_COOLDOWN] and rejects inf/NaN", function()
    T.assert_eq(Engine.ClampCooldown(-5), 0)
    T.assert_eq(Engine.ClampCooldown(0), 0)
    T.assert_eq(Engine.ClampCooldown(15), 15)
    T.assert_eq(Engine.ClampCooldown(99999), Engine.MAX_COOLDOWN)
    T.assert_eq(Engine.ClampCooldown("inf"), Engine.DEFAULT_COOLDOWN)
    T.assert_eq(Engine.ClampCooldown(math.huge), Engine.DEFAULT_COOLDOWN)
    T.assert_eq(Engine.ClampCooldown(nil), Engine.DEFAULT_COOLDOWN)
    T.assert_eq(Engine.ClampChance("inf"), Engine.DEFAULT_CHANCE)
end)

T.test("SanitizeChannel allows SAY, YELL, EMOTE, PARTY, RAID, INSTANCE_CHAT", function()
    T.assert_eq(Engine.SanitizeChannel("say"), "SAY")
    T.assert_eq(Engine.SanitizeChannel(" YELL "), "YELL")
    T.assert_eq(Engine.SanitizeChannel("Emote"), "EMOTE")
    T.assert_eq(Engine.SanitizeChannel("party"), "PARTY")
    T.assert_eq(Engine.SanitizeChannel("RAID"), "RAID")
    T.assert_eq(Engine.SanitizeChannel("instance_chat"), "INSTANCE_CHAT")
    T.assert_eq(Engine.SanitizeChannel("GUILD"), "SAY")
    T.assert_eq(Engine.SanitizeChannel(nil), "SAY")
end)

T.test("ValidatePhrase trims, strips newlines, and enforces 255-byte cap", function()
    local ok, cleaned = Engine.ValidatePhrase("  Feel\nthe burn!  ")
    T.assert_true(ok)
    T.assert_eq(cleaned, "Feel the burn!")

    local okEmpty = Engine.ValidatePhrase("   ")
    T.assert_false(okEmpty)

    local okExact = Engine.ValidatePhrase(string.rep("a", 255))
    T.assert_true(okExact)

    local okTooLong = Engine.ValidatePhrase(string.rep("a", 256))
    T.assert_false(okTooLong)
end)

T.test("SanitizeChatText strips control chars and WoW escape sequences while keeping plain pipes", function()
    local ok1, p1 = Engine.ValidatePhrase("Hello\0world\7!")
    T.assert_true(ok1)
    T.assert_eq(p1, "Helloworld!")

    local ok2, p2 = Engine.ValidatePhrase("|cffff0000Burn|r |Hitem:19019|h[Thunderfury]|h! 100% fire | 0% chill")
    T.assert_true(ok2)
    T.assert_eq(p2, "Burn [Thunderfury]! 100% fire | 0% chill")

    local ok3 = Engine.ValidatePhrase("|cffff0000|r")
    T.assert_false(ok3)

    -- Nested colored hyperlink & uppercase |C / nested escapes
    local ok4, p4 = Engine.ValidatePhrase("|Hspell:133|h|cff71d5ff[Fireball]|r|h |CFFFF0000|c|cffff0000hits!")
    T.assert_true(ok4)
    T.assert_eq(p4, "[Fireball] hits!")
end)

T.test("TruncateUTF8 never splits multi-byte UTF-8 codepoints", function()
    -- 'é' is 2 bytes (0xC3 0xA9), '—' is 3 bytes (0xE2 0x80 0x94)
    local s = "caf\195\169\226\128\148hi"
    T.assert_eq(Engine.TruncateUTF8(s, 3), "caf")
    T.assert_eq(Engine.TruncateUTF8(s, 4), "caf")       -- would split 'é'
    T.assert_eq(Engine.TruncateUTF8(s, 5), "caf\195\169")
    T.assert_eq(Engine.TruncateUTF8(s, 7), "caf\195\169") -- would split '—'
    T.assert_eq(Engine.TruncateUTF8(s, 8), "caf\195\169\226\128\148")
end)

T.test("ParseBulkPhrases parses multi-line text and reports oversized lines", function()
    local input = "First line!\r\n\n  Second line  \n" .. string.rep("z", 260) .. "\nThird line"
    local added, errs = Engine.ParseBulkPhrases(input)
    T.assert_eq(#added, 3)
    T.assert_eq(added[1], "First line!")
    T.assert_eq(added[2], "Second line")
    T.assert_eq(added[3], "Third line")
    T.assert_eq(#errs, 1)
    T.assert_eq(errs[1].line, 4)
end)

T.test("ExpandTokens replaces %t, %f, %s, %p safely with fallbacks", function()
    local entry = { spellName = "Pyroblast" }
    local units = { target = "Onyxia", player = "Jaina" }
    local unitFn = function(u) return units[u] end

    local out1 = Engine.ExpandTokens("%p casts %s at %t (focus: %f)!", entry, unitFn)
    T.assert_eq(out1, "Jaina casts Pyroblast at Onyxia (focus: someone)!")

    -- Uppercase tokens and no target
    units.target = nil
    local out2 = Engine.ExpandTokens("Watch out, %T!", entry, unitFn)
    T.assert_eq(out2, "Watch out, someone!")
end)

T.test("ResolveChannel handles group channels safely and respects fallbackToSay", function()
    T.assert_eq(Engine.ResolveChannel("SAY", {}, false), "SAY")
    T.assert_eq(Engine.ResolveChannel("PARTY", { inGroup = true }, false), "PARTY")
    T.assert_eq(Engine.ResolveChannel("PARTY", { inInstanceGroup = true }, false), "INSTANCE_CHAT")
    T.assert_eq(Engine.ResolveChannel("RAID", { inRaid = true }, false), "RAID")
    T.assert_eq(Engine.ResolveChannel("RAID", { inRaid = true, inInstanceGroup = true }, false), "INSTANCE_CHAT")
    T.assert_eq(Engine.ResolveChannel("RAID", { inGroup = true }, false), "PARTY")
    T.assert_eq(Engine.ResolveChannel("INSTANCE_CHAT", { inInstanceGroup = true }, false), "INSTANCE_CHAT")

    -- Solo without fallback -> nil (silent skip)
    T.assert_eq(Engine.ResolveChannel("PARTY", {}, false), nil)
    T.assert_eq(Engine.ResolveChannel("RAID", {}, false), nil)
    -- Solo with fallback -> SAY
    T.assert_eq(Engine.ResolveChannel("PARTY", {}, true), "SAY")
end)

T.test("IsMutedByContext checks raid, dungeon, pvp, city, and stealth filters", function()
    local qz = { raid = true, dungeon = true, pvp = true, city = true, stealthed = true }

    local m1, r1 = Engine.IsMutedByContext(qz, { instanceType = "raid" })
    T.assert_true(m1); T.assert_eq(r1, "quiet_raid")

    local m2, r2 = Engine.IsMutedByContext(qz, { instanceType = "party" })
    T.assert_true(m2); T.assert_eq(r2, "quiet_dungeon")

    local m3, r3 = Engine.IsMutedByContext(qz, { instanceType = "arena" })
    T.assert_true(m3); T.assert_eq(r3, "quiet_pvp")

    local m4, r4 = Engine.IsMutedByContext(qz, { instanceType = "none", isResting = true })
    T.assert_true(m4); T.assert_eq(r4, "quiet_city")

    local m5, r5 = Engine.IsMutedByContext(qz, { instanceType = "none", isStealthed = true })
    T.assert_true(m5); T.assert_eq(r5, "quiet_stealthed")

    local m6 = Engine.IsMutedByContext(qz, { instanceType = "none", isResting = false, isStealthed = false })
    T.assert_false(m6)
end)

T.test("PickPhrase shuffle bag exhausts all phrases and avoids back-to-back repeats", function()
    local phrases = { "Alpha", "Beta", "Gamma" }
    local bags = {}
    local prev = nil
    local seenCycle1 = {}

    -- Always pick index 0 (first candidate) to test boundary behavior deterministically
    local zeroRng = function() return 0.0 end

    for i = 1, 3 do
        local p = Engine.PickPhrase("fireball", phrases, true, zeroRng, bags, false)
        T.assert_true(p ~= prev, "Should not repeat previous phrase")
        seenCycle1[p] = true
        prev = p
    end
    T.assert_true(seenCycle1["Alpha"] and seenCycle1["Beta"] and seenCycle1["Gamma"])

    -- Next draw starts a new shuffle bag and MUST NOT repeat `prev` ("Gamma")
    local p4 = Engine.PickPhrase("fireball", phrases, true, zeroRng, bags, false)
    T.assert_true(p4 ~= prev, "Reshuffled bag must avoid repeating last phrase immediately")
end)

T.test("EvaluateTrigger speaks when roll < chance, expands tokens, and starts cooldown", function()
    local sent = {}
    local cooldowns = {}
    local bags = {}
    local now = 100
    local rngValues = { 0.10, 0.60 } -- roll = 10 (< 25%), phrase pick -> 2nd phrase
    local rngIdx = 0
    local function fakeRandom()
        rngIdx = rngIdx + 1
        return rngValues[rngIdx] or 0.0
    end

    local entry = {
        key = "fireball",
        spellName = "Fireball",
        enabled = true,
        chance = 25,
        channel = "YELL",
        cooldown = 10,
        requireReady = true,
        noRepeat = false,
        phrases = { "First!", "Burn, %t!" },
    }

    local res1 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = fakeRandom,
        readyFn = function() return true end,
        unitNameFn = function(u) return u == "target" and "Ragnaros" or nil end,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
        bagState = bags,
    })

    T.assert_true(res1.triggered)
    T.assert_eq(res1.phrase, "Burn, Ragnaros!")
    T.assert_eq(res1.channel, "YELL")
    T.assert_eq(#sent, 1)

    -- Within cooldown (5s later): blocked
    now = 105
    local res2 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = function() return 0.0 end,
        readyFn = function() return true end,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
        bagState = bags,
    })
    T.assert_false(res2.triggered)
    T.assert_eq(res2.reason, "cooldown")
    T.assert_eq(res2.remaining, 5)

    -- After cooldown expires: triggers again
    now = 110
    local res3 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = function() return 0.0 end,
        readyFn = function() return true end,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
        bagState = bags,
    })
    T.assert_true(res3.triggered)
    T.assert_eq(res3.phrase, "First!")
    T.assert_eq(#sent, 2)
end)

T.test("EvaluateTrigger blocks when spell is not ready, globally muted, or in a quiet zone", function()
    local cooldowns = {}
    local entry = {
        key = "pyro",
        spellName = "Pyroblast",
        enabled = true,
        chance = 100,
        channel = "SAY",
        cooldown = 10,
        requireReady = true,
        phrases = { "Boom!" },
    }

    -- Not ready (spell on cooldown)
    local rNotReady = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 10 end,
        readyFn = function() return false, "spell_cooldown" end,
        sendFn = function() error("should not send") end,
        cooldownState = cooldowns,
    })
    T.assert_false(rNotReady.triggered)
    T.assert_eq(rNotReady.reason, "spell_cooldown")
    T.assert_eq(cooldowns.pyro, nil)

    -- Global mute
    local rMuted = Engine.EvaluateTrigger(entry, {
        muted = true,
        readyFn = function() return true end,
        sendFn = function() error("should not send") end,
        cooldownState = cooldowns,
    })
    T.assert_false(rMuted.triggered)
    T.assert_eq(rMuted.reason, "muted")

    -- Quiet zone (raid)
    local rQuiet = Engine.EvaluateTrigger(entry, {
        quietZones = { raid = true },
        context = { instanceType = "raid" },
        readyFn = function() return true end,
        sendFn = function() error("should not send") end,
        cooldownState = cooldowns,
    })
    T.assert_false(rQuiet.triggered)
    T.assert_eq(rQuiet.reason, "quiet_raid")

    -- requireReady = false bypasses readiness check
    entry.requireReady = false
    local sent = false
    local rBypass = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 20 end,
        readyFn = function() return false, "spell_cooldown" end,
        sendFn = function() sent = true end,
        cooldownState = cooldowns,
    })
    T.assert_true(rBypass.triggered)
    T.assert_true(sent)
end)

T.test("EvaluateTrigger failed roll does NOT trigger anti-spam cooldown", function()
    local cooldowns = {}
    local entry = {
        key = "frostbolt",
        spellName = "Frostbolt",
        enabled = true,
        chance = 25,
        channel = "SAY",
        cooldown = 30,
        requireReady = false,
        phrases = { "Chill out!" },
    }

    local miss = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 50 end,
        randomFn = function() return 0.50 end,
        sendFn = function() error("should not send") end,
        cooldownState = cooldowns,
    })
    T.assert_false(miss.triggered)
    T.assert_eq(miss.reason, "missed")
    T.assert_eq(cooldowns.frostbolt, nil)

    local hit = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 51 end,
        randomFn = function() return 0.10 end,
        sendFn = function() end,
        cooldownState = cooldowns,
    })
    T.assert_true(hit.triggered)
    T.assert_eq(cooldowns.frostbolt, 51)
end)

T.test("EvaluateTrigger does not consume cooldown or shuffle bag when sendFn fails", function()
    local cooldowns = {}
    local bags = {}
    local entry = {
        key = "arcane",
        spellName = "Arcane Missiles",
        enabled = true,
        chance = 100,
        channel = "SAY",
        cooldown = 30,
        requireReady = false,
        noRepeat = true,
        phrases = { "Pew!", "Zap!" },
    }

    local failRes = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 100 end,
        randomFn = function() return 0.0 end,
        sendFn = function() return false end,
        cooldownState = cooldowns,
        bagState = bags,
    })
    T.assert_false(failRes.triggered)
    T.assert_eq(failRes.reason, "send_failed")
    T.assert_eq(cooldowns.arcane, nil)
    T.assert_eq(bags.arcane.lastPhrase, nil)
    T.assert_eq(#bags.arcane.remaining, 2)

    -- Next call succeeds and still picks "Pew!" since bag wasn't consumed
    local okRes = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 101 end,
        randomFn = function() return 0.0 end,
        sendFn = function() return true end,
        cooldownState = cooldowns,
        bagState = bags,
    })
    T.assert_true(okRes.triggered)
    T.assert_eq(okRes.phrase, "Pew!")
    T.assert_eq(cooldowns.arcane, 101)
    T.assert_eq(#bags.arcane.remaining, 1)
end)

T.test("ExpandTokens supports %m and resolves %t to mouseover target on mouseover spells", function()
    local units = { target = "Ragnaros", mouseover = "Tankbro", player = "Alaria" }
    local mockUnit = function(u) return units[u] end

    -- Non-mouseover spell: %t prefers target and falls back to mouseover when target is nil
    local normalEntry = {
        spellName = "Flash Heal",
        macro = { castLine = "/cast Flash Heal", mouseover = false },
    }
    T.assert_eq(Engine.ExpandTokens("Healing %t (hover %m)", normalEntry, mockUnit), "Healing Ragnaros (hover Tankbro)")

    units.target = nil
    T.assert_eq(Engine.ExpandTokens("Healing %t", normalEntry, mockUnit), "Healing Tankbro")
    units.target = "Ragnaros"

    -- Mouseover-enabled spell: %t prefers mouseover, falls back to target, then player on Help self-cast
    local moEntry = {
        spellName = "Flash Heal",
        macro = { castLine = "/cast Flash Heal", mouseover = "help" },
    }
    T.assert_eq(Engine.ExpandTokens("Stand firm, %t!", moEntry, mockUnit), "Stand firm, Tankbro!")

    units.mouseover = nil
    T.assert_eq(Engine.ExpandTokens("Stand firm, %t!", moEntry, mockUnit), "Stand firm, Ragnaros!")

    units.target = nil
    T.assert_eq(Engine.ExpandTokens("Stand firm, %t!", moEntry, mockUnit), "Stand firm, Alaria!")
    units.target = "Ragnaros"

    -- Manual @mouseover in castLine also makes %t mouseover-aware
    units.mouseover = "Healerbro"
    local manualMoEntry = {
        spellName = "Resurrection",
        macro = { castLine = "/cast [@mouseover,help,dead][] Resurrection", mouseover = false },
    }
    local capturedMode = nil
    local modeUnit = function(u, mode)
        if u == "mouseover" then
            capturedMode = mode
        end
        return units[u]
    end
    T.assert_eq(Engine.ExpandTokens("Rise, %t!", manualMoEntry, modeUnit), "Rise, Healerbro!")
    T.assert_eq(capturedMode, "dead")

    -- CreateSpellEntry respects defaults.mouseover and avoids 'mouseover' reserved slash key
    local key = Engine.GenerateUniqueKey("Mouseover", {})
    T.assert_eq(key, "mouseover_spell")

    local created = Engine.CreateSpellEntry({ spellName = "Flash Heal" }, {}, { mouseover = true })
    T.assert_true(created.macro.mouseover ~= false)
end)

T.test("EvaluateTrigger prefers non-%t phrases when target name is unavailable or secret", function()
    local entry = {
        key = "pyroblast",
        spellName = "Pyroblast",
        enabled = true,
        chance = 100,
        channel = "SAY",
        cooldown = 0,
        requireReady = false,
        noRepeat = true,
        phrases = { "The crucible claims you, %t.", "All things return to cinders." },
    }

    -- Target unavailable (e.g. secret value in combat/instance): picks targetless phrase instead of "someone"
    local resNoTarget = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 10 end,
        randomFn = function() return 0.0 end,
        unitNameFn = function() return nil end,
        sendFn = function() return true end,
        cooldownState = {},
        bagState = {},
    })
    T.assert_true(resNoTarget.triggered)
    T.assert_eq(resNoTarget.phrase, "All things return to cinders.")

    -- When target IS resolvable, %t phrase is eligible again
    local resWithTarget = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 20 end,
        randomFn = function() return 0.0 end,
        unitNameFn = function(u) return u == "target" and "Ragnaros" or nil end,
        sendFn = function() return true end,
        cooldownState = {},
        bagState = {},
    })
    T.assert_true(resWithTarget.triggered)
    T.assert_eq(resWithTarget.phrase, "The crucible claims you, Ragnaros.")

    -- When ALL phrases require %t and target is unavailable, falls back to "someone"
    local allTargetEntry = {
        key = "only_t",
        spellName = "Fireball",
        enabled = true,
        chance = 100,
        channel = "SAY",
        cooldown = 0,
        requireReady = false,
        phrases = { "Ashes to ashes, %t." },
    }
    local resFallback = Engine.EvaluateTrigger(allTargetEntry, {
        nowFn = function() return 30 end,
        randomFn = function() return 0.0 end,
        unitNameFn = function() return nil end,
        sendFn = function() return true end,
        cooldownState = {},
        bagState = {},
    })
    T.assert_true(resFallback.triggered)
    T.assert_eq(resFallback.phrase, "Ashes to ashes, someone.")
end)
