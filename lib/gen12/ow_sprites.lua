-- Wilds of Kanto's overworld sprites in the small cells, when that mod is
-- installed. Reached only through mod.find, and every call into it is pcall'ed:
-- a throw in a draw loop takes the frame down.
local Assets = require("src.render.Assets")

local OTHER_MOD = "overworld_wild_spawns"
local SILHOUETTE = "black" -- that mod's provider for "nothing found"

return function(mod, self, pictures, colours)
  local game = self.game

  function self.owHandle()
    local ok, handle = pcall(mod.find, OTHER_MOD)
    if not ok then return nil end
    return handle
  end

  -- Each reason a cell fell back is logged once per screen, so a bug report
  -- carries it.
  local said = {}
  local function miss(reason, detail)
    if said[reason] then return nil end
    said[reason] = true
    mod.log:info("OW SPRITES: %s%s", reason,
      detail and (" (" .. tostring(detail) .. ")") or "")
    return nil
  end

  -- The resolver behind that mod's own party menu, the path known to work. It
  -- wants a Pokemon, so it gets a table with the species on it.
  local function viaPartyIcon(exports, def)
    local service = exports.follower and exports.follower.spriteService
    if not service or type(service.resolvePartyIconDef) ~= "function" then return nil end
    local ok, found = pcall(function()
      return service:resolvePartyIconDef({ species = def.id }, game)
    end)
    if not ok then return miss("its party-icon resolver threw", found) end
    if type(found) ~= "table" or not found.image then
      return miss("its party-icon resolver had no art for a species")
    end
    if found.fallback == true then
      return miss("it answered with its own missing-sprite placeholder "
        .. "-- check the SPRITE STYLE setting and that the art pack that "
        .. "style needs is installed")
    end
    return found, service
  end

  -- The documented general seam. Style nil is the player's own Sprite Style.
  local function viaProviders(exports, def)
    local providers = exports.spriteProviders
    if not providers or type(providers.resolve) ~= "function" then return nil end
    local ok, result = pcall(function()
      return providers:resolve(nil, def.id, nil, game)
    end)
    if not ok or type(result) ~= "table" then
      return miss("its provider chain threw or answered with nothing",
        ok and type(result) or result)
    end
    if result.error or result.providerId == SILHOUETTE then
      return miss("its provider chain has no art for a species",
        result.error or result.providerId)
    end
    local found = result.def
    if not found or not found.image then
      return miss("its provider chain answered without a picture")
    end
    return found
  end

  local function load(path, service)
    if service and type(service.getPartyIconImage) == "function" then
      local ok, img = pcall(function() return service:getPartyIconImage(path) end)
      if ok and img then return img end
    end
    local ok, img = pcall(Assets.image, path)
    return ok and img or nil
  end

  local function resolve(def)
    local handle = self.owHandle()
    if not handle then
      return miss("Wilds of Kanto is not there -- absent, switched off, "
        .. "or it failed to load")
    end
    if not handle.exports then return miss("Wilds of Kanto is loaded but exports nothing") end

    local found, service = viaPartyIcon(handle.exports, def)
    if not found then found = viaProviders(handle.exports, def) end
    if not found then return nil end
    local img = load(found.image, service)
    if not img then return miss("the art it named could not be loaded", found.image) end

    local okDim, w, h = pcall(function() return img:getWidth(), img:getHeight() end)
    if not (okDim and w and h) or w <= 0 or h <= 0 then return nil end
    -- frames stack vertically, the idle one on top; sizes vary by provider
    local frames = type(found.frames) == "number" and found.frames >= 1 and found.frames or 1
    local frameH = h / frames
    local okQuad, quad = pcall(love.graphics.newQuad, 0, 0, w, frameH, w, h)
    if not (okQuad and quad) then return nil end
    return {
      image = img, quad = quad, w = w, h = frameH,
      getWidth = function() return w end,
      getHeight = function() return frameH end,
    }
  end

  -- { image, quad, w, h } or nil, asked once per species for this screen
  local cache = {}
  function self.owSprite(def)
    if cache[def.id] == nil then cache[def.id] = resolve(def) or false end
    return cache[def.id] or nil
  end

  -- true when it drew; the art is already coloured
  function self.drawOwSprite(def, x, y, cell, alpha)
    local sprite = self.owSprite(def)
    if not sprite then return false end
    local k = pictures.scale(sprite.w, sprite.h, cell)
    return colours.draw(sprite, x + (cell - sprite.w * k) / 2, y + (cell - sprite.h * k) / 2,
      k, nil, alpha)
  end
end
