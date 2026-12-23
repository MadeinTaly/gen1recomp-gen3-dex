-- Gen 3 Dex: the Pokedex as a grid of pictures instead of a list of names.
--
-- Only the LIST is replaced. The species page stays the game's own, so a mod
-- that adds pages there (Useful Dex) keeps working behind this grid.
--
-- Two screens, one per engine: lib/gen12 for Red, Blue, Yellow and Gold,
-- lib/gen3 for Ruby, Sapphire, Emerald, FireRed and LeafGreen. This file only
-- loads the pieces and hands them to each other.

-- `mod.generation` is the seam a headless run uses instead of a booted game.
local function isGen3(mod)
  if mod.generation ~= nil then return mod.generation == 3 end
  local ok, generation = pcall(function()
    return require("src.core.GameVersion").generation()
  end)
  return ok and generation == 3
end

-- `require` does not resolve a mod's own files. A lib that is missing or broken
-- raises: the loader then reports the mod instead of leaving it silently inert.
local function loaderFor(mod)
  return function(name)
    local path = "lib/" .. name .. ".lua"
    local source = mod:read(path)
    if not source then error(("%s is missing -- reinstall the mod"):format(path), 0) end
    return assert(load(source, "@" .. mod.path .. "/" .. path))()
  end
end

local function gen3(mod, lib, common)
  local SCREEN = "Gen3DexGrid"
  local settings = lib("gen3/settings")(mod, common)
  local paint = lib("gen3/paint")
  local skin = lib("gen3/skin")(mod, common)
  local layout = lib("gen3/layout")(settings, skin)
  local dex = lib("gen3/dex")
  local news = lib("gen3/news")(common, settings)

  local Grid = lib("gen3/grid")(common, settings, skin, layout, dex, news)
  lib("gen3/view")(Grid, common, settings, paint, skin, layout, dex, news)
  local touch = lib("gen3/touch")(Grid, settings, layout)

  local cartDrag = lib("gen3/cart_drag")(mod, touch.cartFrame)
  lib("gen3/hooks")(mod, SCREEN, Grid, settings, touch, cartDrag)
  mod.exports.filters = common.filters
  lib("gen3/start_menu")(mod, SCREEN, common)
end

local function gen12(mod, lib, common)
  local SCREEN = "Gen3Dex"
  common.filters[#common.filters + 1] = { id = "here", label = "HERE" }
  local settings = lib("gen12/settings")(mod, common)
  local surface = lib("gen12/surface")(settings)
  local clip = lib("gen12/clip")
  local colours = lib("gen12/colours")(surface.isGen2)
  local pictures = lib("gen12/pictures")
  local menuIcons = lib("gen12/menu_icons")
  local owSprites = lib("gen12/ow_sprites")
  local scenes, tiles = lib("gen12/scenes"), lib("gen12/tiles")(mod)
  local backdrop = lib("gen12/backdrop")
  local news = lib("gen12/news")
  local menus = lib("gen12/menus")
  local evo = lib("gen12/evo")
  local touch = lib("gen12/touch")

  local dex = lib("gen12/dex")
  local newScreen = lib("gen12/screen")({
    common = common, surface = surface, dex = dex, clip = clip,
    here = function() return dex.here(mod) end, hereOn = settings.hereOn,
    typesOn = settings.typesOn, evoOn = settings.evoOn, sortOn = settings.sortOn,
    attach = function(screen)
      screen.gridChoice, screen.setGridChoice = settings.gridChoice, settings.setGridChoice
      pictures.attach(screen, settings, colours)
      owSprites(mod, screen, pictures, colours)
      menuIcons(screen, surface.isGen2, settings, pictures, colours)
      backdrop(mod, screen, common, scenes, tiles)
      news(screen, common, clip)
      menus(mod, screen, common, surface.isGen2, clip, settings)
      evo(screen, common, dex, surface)
      touch.attach(mod, screen, surface)
    end,
  })

  local live = nil
  touch.install(mod, settings, function() return live end)
  mod.content.screens:register(SCREEN, { new = function(game)
    live = newScreen(game)
    return live
  end })
  mod.exports.filters = common.filters
  mod.exports.layouts = surface.layouts
  lib("gen12/start_menu")(mod, SCREEN, common)
end

return function(mod)
  local lib = loaderFor(mod)
  local common = lib("common")(mod)
  if isGen3(mod) then return gen3(mod, lib, common) end
  return gen12(mod, lib, common)
end
