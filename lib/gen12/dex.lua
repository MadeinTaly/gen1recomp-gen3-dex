-- The dex as data, read fresh on every open.
local dex = {}

-- Gold spells the caught half `caught` where Gen 1 says `owned`.
local function seenAndOwned(game)
  local saved = game.save.pokedex or {}
  return saved.seen or {}, saved.owned or saved.caught or {}
end

-- Every species in dex order, each with its state: owned, seen or unknown.
-- The size is the highest number present: `constants` can be missing on Gold,
-- where 151 would cut Johto off at Mew.
function dex.entries(game)
  local seen, owned = seenAndOwned(game)
  local byDex, highest = {}, 0
  for _, def in pairs(game.data.pokemon) do
    if def.dex then
      byDex[def.dex] = def
      highest = math.max(highest, def.dex)
    end
  end
  local constants = game.data.constants or {}
  local out = {}
  for n = 1, math.max(tonumber(constants.dexSize) or 0, highest, 151) do
    local def = byDex[n]
    if def then
      local state = owned[def.id] and "owned" or seen[def.id] and "seen" or "unknown"
      out[#out + 1] = { n = n, def = def, state = state }
    end
  end
  return out
end

return dex
