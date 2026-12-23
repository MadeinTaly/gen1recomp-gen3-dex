-- The dex as data: the cart's own seen/caught reader over the live session.
local Dex = require("src.core.game3.dex")
local Pokemon3 = require("src.core.game3.pokemon")

local NATIONAL_COUNT = 386

local dex = {}

function dex.session(game)
  return game.session or game.save or {}
end

-- The live session first: `game.save` is a table built at load, and a dex the
-- session grows after that is not in it.
function dex.of(game)
  local found = (type(game.session) == "table" and game.session.dex) or (game.save or {}).dex
  if type(found) ~= "table" then return { seen = {}, caught = {}, owned = {} } end
  found.seen = found.seen or {}
  found.caught = found.caught or found.owned or {}
  return found
end

function dex.national(session)
  local ok, national = pcall(Dex.nationalEnabled, session)
  return ok and national == true
end

-- The regional list until the player unlocks the national one, as the carts
-- do. With no cart data to read (headless) it is the national list rather
-- than an empty grid.
function dex.roster(session, national)
  local version = type(session) == "table" and session.version or nil
  local out = {}
  for nat = 1, NATIONAL_COUNT do
    local okS, species = pcall(Pokemon3.speciesFromNational, nat)
    if okS and species then
      local num = nat
      if not national then
        local okN, regional = pcall(Dex.regionalNumber, species, version)
        num = okN and regional or nil
      end
      if num then out[#out + 1] = { nat = nat, species = species, num = num } end
    end
  end
  if #out == 0 and not national then return dex.roster(session, true) end
  table.sort(out, function(a, b)
    if a.num ~= b.num then return a.num < b.num end
    return a.nat < b.nat
  end)
  return out
end

function dex.state(found, species)
  if Dex.isCaught(found, species) then return "owned" end
  if Dex.isSeen(found, species) then return "seen" end
  return "unknown"
end

function dex.name(species)
  local ok, name = pcall(Pokemon3.name, species)
  if ok and type(name) == "string" and name ~= "" then return name end
  return "-----"
end

function dex.evolutions(species)
  local ok, rows = pcall(Pokemon3.evolutions, species)
  local out = {}
  for _, row in ipairs(ok and rows or {}) do
    out[#out + 1] = tonumber(row.target or row[3])
  end
  return out
end

function dex.types(e)
  local ok, types = pcall(Pokemon3.types, e.species)
  return ok and types or {}
end

function dex.typeName(id)
  local ok, name = pcall(function() return require("src.core.game3.battle.types").name(id) end)
  return ok and type(name) == "string" and name or tostring(id)
end

return dex
