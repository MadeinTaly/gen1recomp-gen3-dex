-- Backdrops by other artists: small tiles repeated behind the list. To enter
-- the contest, put the picture in assets/backdrops/ and add a row here.
local Assets = require("src.render.Assets")

-- id:    the scene's name; two rows may share one and become two hands of it
-- by:    the artist, as shown in the chooser
-- speed: sideways drift, only for a tile whose left and right edges join
-- veil:  how dark it is, 0 to 1 (0.2 unless given)
local BORROWED = {
  { id = "BRICKS", by = "KENNEY",    image = "bricks_kenney.png",   speed = 0.02 },
  { id = "BRICKS", by = "GABOTTLES", image = "wall_gabottles.png",  speed = 0.02 },
  { id = "BLOCKS", by = "KENNEY",    image = "blocks_kenney.png",   speed = 0.02 },
  { id = "PEBBLES", by = "KENNEY",   image = "pebbles_kenney.png",  speed = 0.03 },
  { id = "PLANKS", by = "KENNEY",    image = "planks_kenney.png",   speed = 0.02 },
  { id = "TILES",  by = "CAELES",    image = "tiles_caeles.png",    speed = 0.02 },
  { id = "PAPER2", by = "CRON",      image = "parchment_cron.png" },
  { id = "SPACE",  by = "ZANIN",     image = "space_zanin.png", veil = 0.55 },
}

return function(mod)
  local tiles = { list = BORROWED, byId = {} }
  for _, entry in ipairs(BORROWED) do
    tiles.byId[entry.id] = tiles.byId[entry.id] or {}
    table.insert(tiles.byId[entry.id], entry)
  end

  local images = {}
  local function imageOf(entry)
    if images[entry.image] == nil then
      local ok, img = pcall(Assets.image, mod.assets:path("assets/backdrops/" .. entry.image))
      images[entry.image] = (ok and img) or false
    end
    return images[entry.image] or nil
  end

  -- True when it drew. The scale comes from the width and nothing else, so a tall
  -- screen gets more tiles rather than bigger ones.
  function tiles.draw(entry, w, h, tick)
    local img = imageOf(entry)
    if not img then return false end
    local okDim, iw, ih = pcall(function() return img:getWidth(), img:getHeight() end)
    if not (okDim and iw and iw > 0 and ih and ih > 0) then return false end
    local scale = math.max(1, math.min(2, math.floor(w / 160)))
    local across, down = iw * scale, ih * scale
    local ox = 0
    if (entry.speed or 0) > 0 then
      ox = math.floor(tick * entry.speed) % across
    elseif across > w then
      ox = math.floor((across - w) / 2)
    end
    return (pcall(function()
      love.graphics.setColor(1, 1, 1, 1)
      for y = 0, h - 1, down do
        for x = -ox, w - 1, across do
          love.graphics.draw(img, x, y, 0, scale, scale)
        end
      end
    end))
  end

  return tiles
end
