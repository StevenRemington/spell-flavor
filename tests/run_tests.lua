-- Standalone unit test runner for SpellFlavor (Lua 5.1 / LuaJIT / Lua 5.4 / Lua 5.5 compatible)
-- Usage: lua tests/run_tests.lua

local passed = 0
local failed = 0
local failures = {}

local T = {}

function T.assert_eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format(
            "%s\n  expected: %s\n  actual:   %s",
            msg or "Assertion failed",
            tostring(expected),
            tostring(actual)
        ), 2)
    end
end

function T.assert_true(val, msg)
    if not val then
        error((msg or "Expected truthy value") .. ", got: " .. tostring(val), 2)
    end
end

function T.assert_false(val, msg)
    if val then
        error((msg or "Expected falsy value") .. ", got: " .. tostring(val), 2)
    end
end

function T.test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("  [PASS] " .. name)
    else
        failed = failed + 1
        failures[#failures + 1] = { name = name, err = tostring(err) }
        print("  [FAIL] " .. name)
        print("         " .. tostring(err))
    end
end

function T.load_addon()
    local ns = {}
    local files = {
        "SpellFlavor/Compat.lua",
        "SpellFlavor/Engine.lua",
        "SpellFlavor/MacroManager.lua",
        "SpellFlavor/Serializer.lua",
        "SpellFlavor/SpellBook.lua",
        "SpellFlavor/Core.lua",
    }
    for i = 1, #files do
        local chunk, err = loadfile(files[i])
        assert(chunk, "Failed to load " .. files[i] .. ": " .. tostring(err))
        chunk("SpellFlavor", ns)
    end
    return ns
end

local suites = {
    "tests/test_engine.lua",
    "tests/test_macro_manager.lua",
    "tests/test_serializer.lua",
    "tests/test_compat.lua",
}

for i = 1, #suites do
    print("Running " .. suites[i] .. "...")
    local chunk, err = loadfile(suites[i])
    assert(chunk, "Failed to load suite " .. suites[i] .. ": " .. tostring(err))
    chunk(T)
end

print("")
print(string.format("Results: %d passed, %d failed", passed, failed))
if failed > 0 then
    os.exit(1)
end
