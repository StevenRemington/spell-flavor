local _, ns = ...
ns = ns or {}

local SpellBook = {}
ns.SpellBook = SpellBook

function SpellBook.FilterSpells(spells, filterText)
    spells = spells or {}
    local query = ns.Engine.Trim(filterText or ""):lower()
    if query == "" then
        return spells
    end

    local filtered = {}
    for i = 1, #spells do
        local spell = spells[i]
        if spell.name and spell.name:lower():find(query, 1, true) then
            filtered[#filtered + 1] = spell
        end
    end
    return filtered
end

function SpellBook.GetSpells(filterText)
    local spells = ns.Compat.GetPlayerSpellbookSpells()
    return SpellBook.FilterSpells(spells, filterText)
end

return SpellBook
