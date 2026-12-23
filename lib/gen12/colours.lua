-- A species' four colours, and drawing a picture in them.
--
-- The colours go to the PICTURE through the shade-remap shader, not to a
-- palette zone: a zone is a rectangle of whole tiles, so it cannot sit on a
-- 28-pixel cell, and over a scene it repaints the background white.
local PaletteFX = require("src.render.PaletteFX")

return function(isGen2)
  local colours = {}

  -- lightest first, or nil. Gold keeps its own table: PaletteFX.monPal reads
  -- the Gen 1 pack and answers nil there.
  function colours.of(game, species)
    if not isGen2(game) then return PaletteFX.monPal(game.data, species) end
    local okP, Palettes = pcall(require, "src.world.gen2.Palettes")
    if not (okP and type(Palettes) == "table"
            and type(Palettes.monColors) == "function") then
      return nil
    end
    -- never shiny: a dex row is a species, not an individual
    local ok, four = pcall(Palettes.monColors,
      game.data and game.data.gen2Palettes, species, false)
    return ok and four or nil
  end

  -- PaletteFX.shader and not the keyed variant, which would punch holes
  -- through every white belly. nil (headless) draws in the four greys.
  local function shaderFor(four)
    if not four or type(PaletteFX.shader) ~= "function" then return nil end
    local ok, shader = pcall(PaletteFX.shader)
    if ok and shader and pcall(PaletteFX.sendColors, shader, four) then return shader end
    return nil
  end

  -- one per size: a page asks for a handful of sizes, many times a frame
  local canvases = {}
  local function canvasFor(w, h)
    local key = w .. "x" .. h
    if canvases[key] == nil then
      local ok, made = pcall(love.graphics.newCanvas, w, h)
      canvases[key] = (ok and made) or false
    end
    return canvases[key] or nil
  end

  local function blit(img, quad, x, y, k)
    if quad then return (pcall(love.graphics.draw, img, quad, x, y, 0, k, k)) end
    return (pcall(love.graphics.draw, img, x, y, 0, k, k))
  end

  local function shadedCanvas(img, quad, w, h, shader)
    local canvas = canvasFor(w, h)
    if not canvas then return nil end
    local g = love.graphics
    -- pop puts the engine's own canvas back, even after a failed draw: a bare
    -- setCanvas() would send the rest of the frame to the window
    if not pcall(g.push, "all") then return nil end
    local drew = pcall(function()
      g.setCanvas(canvas)
      -- on Gold the screen's scale and offset are still on the stack
      g.origin()
      g.clear(0, 0, 0, 0)
      g.setShader(shader)
      g.setColor(1, 1, 1, 1)
      if quad then g.draw(img, quad, 0, 0) else g.draw(img, 0, 0) end
    end)
    pcall(g.pop)
    return drew and canvas or nil
  end

  -- pic = { image, quad, w, h } in source pixels, `quad` optional. True when
  -- it drew.
  function colours.draw(pic, x, y, k, four, alpha)
    local g = love.graphics
    local img, quad = pic.image, pic.quad
    local shader = shaderFor(four)
    -- The shader ignores setColor's alpha, so a faded coloured picture goes
    -- through a canvas. Without one, colour wins over the fade.
    if shader and alpha < 1 then
      local canvas = shadedCanvas(img, quad, pic.w, pic.h, shader)
      if canvas then img, quad, shader = canvas, nil, nil end
    end
    if shader then pcall(g.setShader, shader) end
    g.setColor(1, 1, 1, alpha)
    local ok = blit(img, quad, x, y, k)
    if shader then pcall(g.setShader) end
    g.setColor(1, 1, 1, 1)
    return ok
  end

  return colours
end
