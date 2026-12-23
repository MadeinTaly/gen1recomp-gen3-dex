-- Gen 3's options, and the two choices the screen itself writes to the save.

-- Every zoom step is a whole scale of what it draws: 24 and 32 are the party
-- icon, from 64 up a cell shows the cart's own Pokedex picture.
local ZOOM = { 24, 32, 64, 128 }
local CELL = { big = 32, classic = 24 }

return function(mod, common)
  local option = common.option

  -- The Pokedex of Ruby, Sapphire and Emerald already searches by type.
  local okF, family = pcall(function() return require("src.core.game3.profile").active().family end)
  local hasTypes = not (okF and family == "rse")

  -- The Gen 1/2 options that mean something here, same names and defaults.
  local rows = {
    { key = "grid", label = "GRID", type = "choice", default = "big",
      choices = { { "BIG", "big" }, { "CLASSIC", "classic" } } },
    { key = "first", label = "FIRST FILTER", type = "choice", default = "all",
      choices = {
        { "ALL", "all" },
        { "OWNED", "owned" },
        { "MISSING", "missing" },
        { "SEEN ONLY", "seen" },
      } },
    { key = "replace", label = "REPLACE DEX", type = "toggle", default = true },
    { key = "menu", label = "START MENU", type = "toggle", default = true },
    { key = "fullscreen", label = "FULL SCREEN", type = "toggle", default = true },
    { key = "touch", label = "TOUCH", type = "toggle", default = true },
    { key = "anim", label = "ANIMATE", type = "choice", default = "all",
      choices = { { "ALL", "all" }, { "ONE", "one" }, { "OFF", "off" } } },
    { key = "cry", label = "CRY ON CURSOR", type = "toggle", default = true },
    { key = "card", label = "DATA CARD", type = "toggle", default = true },
    { key = "evo", label = "EVO LINE", type = "toggle", default = true },
  }
  if hasTypes then
    rows[#rows + 1] = { key = "types", label = "TYPE FILTER", type = "toggle", default = true }
  end
  mod.options:define(rows)

  local settings = { zoomSteps = ZOOM, defaultCell = CELL.big, hasTypes = hasTypes }

  -- The save first, the option second. Its own key: Gen 1/2's `grid` does not
  -- have these steps.
  function settings.cell()
    local saved = common.saved("zoom3")
    for _, cell in ipairs(ZOOM) do if cell == saved then return cell end end
    return option("grid", "big") == "classic" and CELL.classic or CELL.big
  end

  -- `from` is the cell the screen actually shows, so a step never lands on a
  -- size the window cannot hold and looks like it did nothing.
  function settings.stepCell(from, dir)
    local at = 1
    for i, cell in ipairs(ZOOM) do if cell == from then at = i end end
    local to = math.max(1, math.min(#ZOOM, at + (dir > 0 and 1 or -1)))
    common.remember("zoom3", ZOOM[to])
  end

  function settings.typesOn() return hasTypes and option("types", true) ~= false end
  function settings.evoOn() return option("evo", true) ~= false end
  function settings.cardOn() return option("card", true) ~= false end
  function settings.fullOn() return option("fullscreen", true) ~= false end
  function settings.touchOn() return option("touch", true) ~= false end

  return settings
end
