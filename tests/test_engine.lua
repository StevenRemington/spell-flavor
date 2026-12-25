local T = ...
local ns = T.load_addon()
local Engine = ns.Engine

T.test("NormalizeKey converts punctuation and whitespace to snake_case", function()
    T.assert_eq(Engine.NormalizeKey("Fireball"), "fireball")
    T.assert_eq(Engine.NormalizeKey("  Power Word: Shield  "), "power_word_shield")
    T.assert_eq(Engine.NormalizeKey("Avenger's Shield!"), "avenger_s_shield")
    T.assert_eq(Engine.NormalizeKey("   "), "spell")
end)

T.test("GenerateUniqueKey appends incremental suffixes on collision and avoids reserved words", function()
    local existing = { fireball = true, fireball_2 = true }
    T.assert_eq(Engine.GenerateUniqueKey("Fireball", existing), "fireball_3")
    T.assert_eq(Engine.GenerateUniqueKey("Frostbolt", existing), "frostbolt")
    T.assert_eq(Engine.GenerateUniqueKey("Help", existing), "help_spell")
    T.assert_eq(Engine.GenerateUniqueKey("Test", existing), "test_spell")
end)

T.test("ClampChance clamps to [0, 100] and handles invalid input", function()
    T.assert_eq(Engine.ClampChance(-10), 0)
    T.assert_eq(Engine.ClampChance(0), 0)
    T.assert_eq(Engine.ClampChance(42.5), 42.5)
    T.assert_eq(Engine.ClampChance(150), 100)
    T.assert_eq(Engine.ClampChance("not-a-number"), Engine.DEFAULT_CHANCE)
end)

T.test("ClampCooldown clamps to >= 0 and handles invalid input", function()
    T.assert_eq(Engine.ClampCooldown(-5), 0)
    T.assert_eq(Engine.ClampCooldown(0), 0)
    T.assert_eq(Engine.ClampCooldown(15), 15)
    T.assert_eq(Engine.ClampCooldown(nil), Engine.DEFAULT_COOLDOWN)
end)

T.test("SanitizeChannel allows SAY, YELL, EMOTE and defaults invalid values", function()
    T.assert_eq(Engine.SanitizeChannel("say"), "SAY")
    T.assert_eq(Engine.SanitizeChannel(" YELL "), "YELL")
    T.assert_eq(Engine.SanitizeChannel("Emote"), "EMOTE")
    T.assert_eq(Engine.SanitizeChannel("RAID"), "SAY")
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

T.test("EvaluateTrigger speaks when roll < chance and starts cooldown", function()
    local sent = {}
    local cooldowns = {}
    local now = 100
    local rngValues = { 0.10, 0.60 } -- roll = 10 (< 25%), phrase idx = floor(0.6 * 2) + 1 = 2
    local rngIdx = 0
    local function fakeRandom()
        rngIdx = rngIdx + 1
        return rngValues[rngIdx]
    end

    local entry = {
        key = "fireball",
        spellName = "Fireball",
        enabled = true,
        chance = 25,
        channel = "YELL",
        cooldown = 10,
        phrases = { "First phrase", "Second phrase" },
    }

    local res1 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = fakeRandom,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
    })

    T.assert_true(res1.triggered)
    T.assert_eq(res1.phrase, "Second phrase")
    T.assert_eq(res1.channel, "YELL")
    T.assert_eq(#sent, 1)
    T.assert_eq(sent[1].msg, "Second phrase")
    T.assert_eq(sent[1].ch, "YELL")

    -- Within cooldown (5s later): blocked
    now = 105
    local res2 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = function() return 0.0 end,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
    })
    T.assert_false(res2.triggered)
    T.assert_eq(res2.reason, "cooldown")
    T.assert_eq(res2.remaining, 5)
    T.assert_eq(#sent, 1)

    -- After cooldown expires (10s later): triggers again
    now = 110
    local res3 = Engine.EvaluateTrigger(entry, {
        nowFn = function() return now end,
        randomFn = function() return 0.0 end,
        sendFn = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end,
        cooldownState = cooldowns,
    })
    T.assert_true(res3.triggered)
    T.assert_eq(res3.phrase, "First phrase")
    T.assert_eq(#sent, 2)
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
        phrases = { "Chill out!" },
    }

    local miss = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 50 end,
        randomFn = function() return 0.50 end, -- 50 >= 25 -> miss
        sendFn = function() error("should not send") end,
        cooldownState = cooldowns,
    })
    T.assert_false(miss.triggered)
    T.assert_eq(miss.reason, "missed")
    T.assert_eq(cooldowns.frostbolt, nil)

    local hit = Engine.EvaluateTrigger(entry, {
        nowFn = function() return 51 end,
        randomFn = function() return 0.10 end, -- 10 < 25 -> hit
        sendFn = function() end,
        cooldownState = cooldowns,
    })
    T.assert_true(hit.triggered)
    T.assert_eq(cooldowns.frostbolt, 51)
end)

T.test("EvaluateTrigger handles disabled, empty phrases, 0%, 100%, and dryRun", function()
    local base = {
        key = "blink",
        spellName = "Blink",
        enabled = false,
        chance = 100,
        channel = "EMOTE",
        cooldown = 0,
        phrases = { "vanishes in a flash!" },
    }

    local rDisabled = Engine.EvaluateTrigger(base, { sendFn = function() error("no") end })
    T.assert_false(rDisabled.triggered)
    T.assert_eq(rDisabled.reason, "disabled")

    base.enabled = true
    base.phrases = { "   " }
    local rEmpty = Engine.EvaluateTrigger(base, { sendFn = function() error("no") end })
    T.assert_false(rEmpty.triggered)
    T.assert_eq(rEmpty.reason, "no_phrases")

    base.phrases = { "vanishes in a flash!" }
    base.chance = 0
    local rZero = Engine.EvaluateTrigger(base, { sendFn = function() error("no") end })
    T.assert_false(rZero.triggered)
    T.assert_eq(rZero.reason, "chance_zero")

    base.chance = 100
    local called = false
    local cooldowns = {}
    local rDry = Engine.EvaluateTrigger(base, {
        dryRun = true,
        nowFn = function() return 10 end,
        randomFn = function() return 0.999 end,
        sendFn = function() called = true end,
        cooldownState = cooldowns,
    })
    T.assert_true(rDry.triggered)
    T.assert_false(called)
    T.assert_eq(cooldowns.blink, nil)
end)
