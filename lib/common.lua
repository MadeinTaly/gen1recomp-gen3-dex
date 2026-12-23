-- What both screens share: the filters, reading options and the save, and
-- finding the game's own POKeDEX row.
local FILTERS = {
  { id = "all",     label = "ALL" },
  { id = "owned",   label = "OWNED" },
  { id = "missing", label = "MISSING" },
  { id = "seen",    label = "SEEN ONLY" },
}

return function(mod)
  local common = { filters = FILTERS }

  function common.keeps(filter, state)
    if filter == "owned" then return state == "owned" end
    if filter == "seen" then return state == "seen" end
    if filter == "missing" then return state ~= "owned" end
    return true
  end

  -- The types the TYPE filter can pick: those of the species already met, so the
  -- wheel says nothing of the others.
  function common.metTypes(entries, typesOf, nameOf)
    local out, listed = {}, {}
    for _, e in ipairs(entries) do
      for _, id in ipairs(e.state ~= "unknown" and typesOf(e) or {}) do
        if not listed[id] then
          listed[id] = true
          out[#out + 1] = id
        end
      end
    end
    table.sort(out, function(a, b) return nameOf(a) < nameOf(b) end)
    return out
  end

  -- The type `d` steps from `current` on that wheel, where nil is ANY.
  function common.stepType(types, current, d)
    local at = 0
    for i, id in ipairs(types) do if id == current then at = i end end
    return types[(at + d) % (#types + 1)]
  end

  -- A species never met is left out: being listed would tell its type.
  function common.isType(e, wanted, typesOf)
    if wanted == nil then return true end
    if e.state == "unknown" then return false end
    for _, id in ipairs(typesOf(e)) do if id == wanted then return true end end
    return false
  end

  function common.option(key, fallback)
    local ok, value = pcall(function() return mod.options:get(key) end)
    if not ok or value == nil then return fallback end
    return value
  end

  function common.saved(key)
    local ok, value = pcall(function() return mod.save:get(key) end)
    return ok and value or nil
  end

  -- `mod.options` is read-only: whatever is chosen on the screen goes here
  function common.remember(key, value)
    return (pcall(function() mod.save:set(key, value) end))
  end

  -- Every game shows this row only once the player has a Pokedex, so its
  -- presence is the permission. Matched on `id` first: labels get translated.
  function common.pokedexRow(items)
    for _, item in ipairs(items) do
      local label = tostring(item.label or "")
      if item.id == "pokedex" or (label:find("POK") and label:find("DEX")) then
        return item
      end
    end
    return nil
  end

  return common
end
