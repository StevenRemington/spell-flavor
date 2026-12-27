local T = ...
local ns = T.load_addon()
local Serializer = ns.Serializer

T.test("Base64Encode and Base64Decode roundtrip across padding lengths", function()
    local samples = {
        "a",
        "ab",
        "abc",
        "Hello, World! 100% | pipe & %t",
        "Line 1\nLine 2\nLine 3",
    }
    for i = 1, #samples do
        local enc = Serializer.Base64Encode(samples[i])
        local dec, err = Serializer.Base64Decode(enc)
        T.assert_eq(err, nil)
        T.assert_eq(dec, samples[i])
    end
end)

T.test("ExportSpell and ImportString roundtrip all spell settings and special characters", function()
    local entry = {
        key = "fireball",
        spellName = "Fireball",
        chance = 40,
        channel = "PARTY",
        cooldown = 15,
        requireReady = false,
        noRepeat = true,
        fallbackToSay = true,
        phrases = {
            "Catch this, %t!",
            "100% fire | 0% chill!",
        },
        macro = {
            name = "SF: Fireball",
            perCharacter = true,
            castLine = "/cast [@mouseover,harm,nodead][] Fireball",
        },
    }

    local exported, expErr = Serializer.ExportSpell(entry)
    T.assert_eq(expErr, nil)
    T.assert_eq(exported:sub(1, 4), "SF1:")

    -- Simulate pasted whitespace/newlines around the string
    local ok, imported = Serializer.ImportString("  \n" .. exported .. "\n  ")
    T.assert_true(ok)
    T.assert_eq(#imported, 1)

    local s = imported[1]
    T.assert_eq(s.spellName, "Fireball")
    T.assert_eq(s.chance, 40)
    T.assert_eq(s.channel, "PARTY")
    T.assert_eq(s.cooldown, 15)
    T.assert_false(s.requireReady)
    T.assert_true(s.noRepeat)
    T.assert_true(s.fallbackToSay)
    T.assert_eq(s.castLine, "/cast [@mouseover,harm,nodead][] Fireball")
    T.assert_eq(s.macroName, "SF: Fireball")
    T.assert_eq(#s.phrases, 2)
    T.assert_eq(s.phrases[1], "Catch this, %t!")
    T.assert_eq(s.phrases[2], "100% fire | 0% chill!")
end)

T.test("ExportProfile roundtrips multiple spells and rejects corrupted strings", function()
    local list = {
        {
            spellName = "Polymorph",
            chance = 75,
            channel = "EMOTE",
            cooldown = 5,
            requireReady = true,
            noRepeat = true,
            fallbackToSay = false,
            phrases = { "turns %t into a fluffy sheep." },
            macro = { name = "SF: Polymorph", castLine = "/cast Polymorph" },
        },
        {
            spellName = "Blink",
            chance = 10,
            channel = "SAY",
            cooldown = 20,
            requireReady = true,
            noRepeat = false,
            fallbackToSay = false,
            phrases = { "Now you see me...", "...now you don't!" },
            macro = { name = "SF: Blink", castLine = "/cast Blink" },
        },
    }

    local encoded = Serializer.ExportProfile(list)
    local ok, parsed = Serializer.ImportString(encoded)
    T.assert_true(ok)
    T.assert_eq(#parsed, 2)
    T.assert_eq(parsed[1].spellName, "Polymorph")
    T.assert_eq(parsed[2].spellName, "Blink")
    T.assert_eq(#parsed[2].phrases, 2)

    local bad1 = Serializer.ImportString("NOT_SF1:abc")
    T.assert_false(bad1)

    local bad2 = Serializer.ImportString("SF1:!!!invalid!!!")
    T.assert_false(bad2)

    -- Malformed Base64 padding (mid-string '=' and '=X' quantum)
    local badPad1 = Serializer.Base64Decode("AB=C")
    T.assert_eq(badPad1, nil)
    local badPad2 = Serializer.Base64Decode("QQ==QQ==")
    T.assert_eq(badPad2, nil)
end)

T.test("ImportString rejects malicious /run, /gquit, and multi-line castLine injections", function()
    local payloads = {
        "/run SendMail('Scammer','',0)",
        "/script DeleteCursorItem()",
        "/gquit",
        "/cast Fireball\n/run print('pwned')",
    }

    for i = 1, #payloads do
        local crafted = "V1\nS|Fireball|50|SAY|10|1|1|0|" .. payloads[i]:gsub("\n", "%%0A") .. "|SF: Fireball\nP|Boom!"
        local str = "SF1:" .. Serializer.Base64Encode(crafted)
        local ok, imported = Serializer.ImportString(str)
        T.assert_true(ok)
        T.assert_eq(imported[1].castLine, "", "Malicious castLine must be rejected: " .. payloads[i])
    end

    -- Safe /castsequence and /use remain allowed
    local safeCrafted = "V1\nS|Fireball|50|SAY|10|1|1|0|/cast [@mouseover,harm][] Fireball|SF: Fireball\nP|Boom!"
    local okSafe, safeImported = Serializer.ImportString("SF1:" .. Serializer.Base64Encode(safeCrafted))
    T.assert_true(okSafe)
    T.assert_eq(safeImported[1].castLine, "/cast [@mouseover,harm][] Fireball")
end)

T.test("Core presets, ImportSpells merge/add, and global mute work end-to-end", function()
    SpellFlavorDB = nil
    SpellFlavorCharDB = nil
    ns:InitDB()

    T.assert_false(ns:IsMuted())
    ns:SetMuted(true, true)
    T.assert_true(ns:IsMuted())
    ns:ToggleMute(true)
    T.assert_false(ns:IsMuted())

    local fb = ns:AddSpell({ spellName = "Fireball" })
    fb.chance = 60
    fb.channel = "YELL"
    fb.phrases = { "Hot stuff!", "Watch out, %t!" }

    -- Save account-wide preset
    local okSave = ns:SavePreset("Mage Fire", fb)
    T.assert_true(okSave)
    local presets = ns:GetSortedPresets()
    T.assert_eq(#presets, 1)
    T.assert_eq(presets[1].name, "Mage Fire")

    -- Append preset preserves target spell's own chance & channel
    local pyro = ns:AddSpell({ spellName = "Pyroblast" })
    pyro.chance = 10
    pyro.channel = "PARTY"
    pyro.phrases = { "Big boom!" }
    T.assert_true(ns:ApplyPresetToSpell("Mage Fire", pyro, true))
    T.assert_eq(#pyro.phrases, 3)
    T.assert_eq(pyro.chance, 10)
    T.assert_eq(pyro.channel, "PARTY")

    -- Full Apply replaces both settings and phrases
    T.assert_true(ns:ApplyPresetToSpell("Mage Fire", pyro, false))
    T.assert_eq(#pyro.phrases, 2)
    T.assert_eq(pyro.chance, 60)
    T.assert_eq(pyro.channel, "YELL")

    -- ImportSpells updates matching spell when replaceMatching=true
    local exported = Serializer.ExportSpell(fb)
    local _, parsed = Serializer.ImportString(exported)
    parsed[1].chance = 88
    local added, updated = ns:ImportSpells(parsed, true)
    T.assert_eq(added, 0)
    T.assert_eq(updated, 1)
    T.assert_eq(fb.chance, 88)

    T.assert_true(ns:DeletePreset("Mage Fire"))
    T.assert_eq(#ns:GetSortedPresets(), 0)

    -- Case-insensitive GetSpell lookup
    T.assert_eq(ns:GetSpell("Fireball"), fb)
    T.assert_eq(ns:GetSpell("FIREBALL"), fb)

    -- InitDB prunes corrupted non-table entries safely
    SpellFlavorCharDB.spells["corrupt_entry"] = "not-a-table"
    ns:InitDB()
    T.assert_eq(SpellFlavorCharDB.spells["corrupt_entry"], nil)
    T.assert_true(#ns:GetSortedSpells() >= 2)
end)

T.test("Serializer roundtrips mouseover modes and Core SetAllSpellsMouseover toggles all spells", function()
    SpellFlavorDB = nil
    SpellFlavorCharDB = nil
    ns:InitDB()

    local fh = ns:AddSpell({ spellName = "Flash Heal", mouseover = "help", phrases = { "Stand firm, %t!" } })
    local rez = ns:AddSpell({ spellName = "Resurrection", mouseover = "dead", phrases = { "Rise, %t!" } })
    local mb = ns:AddSpell({ spellName = "Mind Blast", mouseover = false, phrases = { "Shatter!" } })

    local exported = Serializer.ExportProfile({ fh, rez, mb })
    local ok, imported = Serializer.ImportString(exported)
    T.assert_true(ok)
    T.assert_eq(#imported, 3)
    T.assert_eq(imported[1].mouseover, "help")
    T.assert_eq(imported[2].mouseover, "dead")
    T.assert_eq(imported[3].mouseover, false)

    -- Legacy 10-field SF1 string (without mouseover field) imports with mouseover = nil and preserves existing setting
    local legacyRaw = "V1\nS|Flash Heal|25|SAY|10|1|1|0|/cast Flash Heal|SF: Flash Heal\nP|Updated phrase!"
    local okLegacy, legacy = Serializer.ImportString("SF1:" .. Serializer.Base64Encode(legacyRaw))
    T.assert_true(okLegacy)
    T.assert_eq(legacy[1].mouseover, nil)

    local addedLeg, updatedLeg = ns:ImportSpells(legacy, true)
    T.assert_eq(addedLeg, 0)
    T.assert_eq(updatedLeg, 1)
    T.assert_eq(fh.macro.mouseover, "help", "Legacy 10-field import must not wipe existing mouseover setting")

    -- SetAllSpellsMouseover(true) enables mouseover on ranged spells, preserves existing 'dead', and skips self/AoE spells
    local sf = ns:AddSpell({ spellName = "Shadowform", mouseover = false, phrases = { "Darkness." } })
    local savedSpellHasRange = _G.SpellHasRange
    _G.SpellHasRange = function(spell) return spell ~= "Shadowform" end
    local changedOn, totalOn, skippedOn = ns:SetAllSpellsMouseover(true)
    _G.SpellHasRange = savedSpellHasRange

    T.assert_eq(totalOn, 4)
    T.assert_eq(changedOn, 1)
    T.assert_eq(skippedOn, 1)
    T.assert_eq(rez.macro.mouseover, "dead")
    T.assert_true(mb.macro.mouseover ~= false)
    T.assert_eq(sf.macro.mouseover, false, "Self-only/AoE spells without range must be skipped by bulk mouseover")
    T.assert_eq(ns:GetSpellCount(), 4)

    -- SetAllSpellsMouseover(false) disables all enabled spells
    local changedOff = ns:SetAllSpellsMouseover(false)
    T.assert_eq(changedOff, 3)
    T.assert_eq(fh.macro.mouseover, false)
    T.assert_eq(rez.macro.mouseover, false)
    T.assert_eq(mb.macro.mouseover, false)
end)
