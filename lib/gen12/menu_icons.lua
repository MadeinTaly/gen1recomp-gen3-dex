-- The game's own 16x16 menu icon, for the small cells it fits whole. Read from
-- the engine's icon data and through the `pokemon.icon` hook, so every icon mod
-- shows here as it does in the party list.
local Assets = require("src.render.Assets")

local ICON = 16

return function(self, isGen2, settings, pictures, colours)
  local game = self.game

  local function hookedPath(def, path, name)
    local ok, hooked = pcall(function()
      return require("src.pokemon.Sprites").iconPath(
        game.data, { species = def.id }, path, { name = name })
    end)
    return ok, hooked
  end

  local images = {}
  local function gen2Icon(def)
    local icons = game.data and game.data.gen2Icons
    local sheetId = icons and icons.species and icons.species[def.id]
    local sheet = sheetId and icons.icons and icons.icons[sheetId]
    local path = sheet and sheet.image
    local ok, hooked = hookedPath(def, path, sheetId)
    if ok and hooked then path = hooked end
    if type(path) ~= "string" or path == "" then return nil end

    if images[path] == nil then
      local okImg, img = pcall(Assets.image, path)
      images[path] = (okImg and img) or false
    end
    local img = images[path]
    if not img then return nil end
    local okDim, w, h = pcall(function() return img:getWidth(), img:getHeight() end)
    if not (okDim and w and h) or w <= 0 or h <= 0 then return nil end
    -- a 16x32 strip is two frames; the top one is the mon standing still
    local frameH = h >= w * 2 and h / 2 or h
    local okQuad, quad = pcall(love.graphics.newQuad, 0, 0, w, frameH, w, h)
    if not (okQuad and quad) then return nil end
    return { image = img, quad = quad, w = w, h = frameH }
  end

  -- The same three sources as PartyMenu.drawIcon, in its order, except that the
  -- last one -- nine shapes shared by the whole dex -- counts only for ALWAYS.
  local function gen1HasIcon(def, mode)
    local icons = game.data and game.data.icons
    if not icons then return false end
    local entry = (icons.bySpecies and icons.bySpecies[def.id]) or def.icon
    local name, path
    if type(entry) == "string" then
      name = entry
      path = icons.icons and icons.icons[entry]
    elseif type(entry) == "table" then
      path = entry.image
    end
    if not path and mode == "always" then
      name = def.dex and icons.byDex and icons.byDex[def.dex]
      path = name and icons.icons and icons.icons[name]
    end
    if not path then return false end
    local ok, hooked = hookedPath(def, path, name)
    -- the hook may take the icon away
    return not ok or (hooked and true or false)
  end

  -- True when it drew; false leaves the cell to the battle picture. `alpha`
  -- and `mode` default to full strength and the MENU ICONS setting.
  function self.drawMenuIcon(def, x, y, cell, alpha, mode)
    alpha, mode = alpha or 1, mode or settings.iconMode()
    if mode == "off" then return false end
    if isGen2(game) then
      local icon = gen2Icon(def)
      if not icon then return false end
      local k = pictures.scale(icon.w, icon.h, cell)
      return colours.draw(icon, x + (cell - icon.w * k) / 2, y + (cell - icon.h * k) / 2,
        k, colours.of(game, def.id), alpha)
    end

    local okMenu, PartyMenu = pcall(require, "src.ui.PartyMenu")
    local drawIcon = okMenu and type(PartyMenu) == "table" and PartyMenu.drawIcon or nil
    if type(drawIcon) ~= "function" then return false end
    -- drawIcon says nothing when the species has no icon, so that is asked first
    if not gen1HasIcon(def, mode) then return false end
    love.graphics.setColor(1, 1, 1, alpha)
    -- selected = false, counter = 0: the bobbing frame reads an HP this has not
    local drew = pcall(drawIcon, game, { species = def.id },
      x + (cell - ICON) / 2, y + (cell - ICON) / 2, false, 0)
    love.graphics.setColor(1, 1, 1, 1)
    return drew
  end
end
