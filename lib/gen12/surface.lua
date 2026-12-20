-- How big this screen is and where its cells go, on every kind of surface.
local Renderer = require("src.render.Renderer")

-- CLASSIC is the Game Boy screen; BIG asks for a 320x288 surface. 56 is the
-- size of a battle picture, so in BIG it is drawn whole. Origins are multiples
-- of 8 because palette zones are addressed in tiles.
local LAYOUT = {
  classic = { cell = 28, gridX = 8, gridY = 24, w = 160, h = 144 },
  big     = { cell = 56, gridX = 16, gridY = 40, w = 320, h = 288 },
}

-- the grid of both; a full-screen layout carries its own `cols` and `rows`
local COLS, ROWS = 5, 4

-- what the engine accepts from uiSize()
local MIN_W, MIN_H, MAX_W, MAX_H = 160, 144, 640, 576

return function(settings)
  local surface = { layouts = LAYOUT }

  -- off the live save, never a version allow-list
  function surface.isGen2(game)
    local save = game and game.save
    return save ~= nil and save.generation == 2
  end

  local function windowSize()
    local ok, w, h = pcall(function() return love.graphics.getDimensions() end)
    if ok and type(w) == "number" and w > 0 and h > 0 then return w, h end
    return MIN_W, MIN_H
  end

  -- FULL SCREEN: the window's own proportions, as large as the engine accepts,
  -- and as many cells as that holds. The scale that follows is fractional.
  local function fullLayout()
    local ww, wh = windowSize()
    local k = math.max(ww / MAX_W, wh / MAX_H, 1)
    local w = math.max(MIN_W, math.min(MAX_W, math.floor(ww / k)))
    local h = math.max(MIN_H, math.min(MAX_H, math.floor(wh / k)))
    local cell = (LAYOUT[settings.gridChoice()] or LAYOUT.big).cell
    -- room for at least three cells across, even on a narrow phone
    w = math.max(w, math.min(MAX_W, 3 * cell + 16))
    w, h = w - w % 8, h - h % 8
    local cols = math.max(3, math.floor((w - 16) / cell))
    local rows = math.max(2, math.floor((h - 24 - 26) / cell))
    local gridX = math.floor((w - cols * cell) / 2)
    return {
      cell = cell, w = w, h = h, full = true, cols = cols, rows = rows,
      gridX = gridX - gridX % 8, gridY = 24,
    }
  end

  -- what the player asked for
  function surface.wanted()
    if settings.fullOn() then return fullLayout() end
    return LAYOUT[settings.gridChoice()] or LAYOUT.big
  end

  -- What fits the surface being drawn right now. On Gen 1 anything pushed over
  -- this screen puts the canvas back to 160x144 while the grid still shows
  -- underneath. Gold has no uiSize(): the surface there is the window itself.
  function surface.current(game)
    local L = surface.wanted()
    if surface.isGen2(game) then
      if L.full then return L end
      local w, h = love.graphics.getDimensions()
      if w >= L.w and h >= L.h then return L end
      return LAYOUT.classic
    end
    local w, h = Renderer.uiWidth or Renderer.WIDTH, Renderer.uiHeight or Renderer.HEIGHT
    if w >= L.w and h >= L.h then return L end
    return LAYOUT.classic
  end

  function surface.cols(L) return L.cols or COLS end
  function surface.rows(L) return L.rows or ROWS end

  return surface
end
