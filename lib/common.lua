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
