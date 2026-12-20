-- The skins: one atlas each, all cut the same way, drawn as nine-slice pieces
-- at whole frame pixels. No atlas (PLAIN, or art that cannot load) leaves the
-- flat dark screen.

-- { x, y, w, h, border } in the atlas
local PIECES = {
  header = { 0, 0, 258, 23, 8 },
  window = { 0, 24, 54, 52, 4 },
  plate = { 0, 77, 187, 49, 4 },
  cell = { 0, 127, 27, 25, 2 },
  button = { 0, 153, 29, 18, 4 },
  panel = { 0, 172, 34, 34, 13 },
}

-- tile = { y, w, h } of the background pattern
local SKINS = {
  { id = "teal", label = "TEAL", tile = { 207, 13, 29 } },
  { id = "crimson", label = "CRIMSON", tile = { 207, 13, 17 } },
  { id = "pocket", label = "POCKET", tile = { 207, 13, 16 } },
  { id = "neon", label = "NEON", tile = { 207, 13, 17 } },
  { id = "sakura", label = "SAKURA", tile = { 207, 13, 36 } },
  { id = "gadget", label = "DEX", tile = { 207, 13, 31 } },
  { id = "plain", label = "PLAIN" },
}

return function(mod, common)
  local skin = {}

  local function current()
    local saved = common.saved("skin3")
    for i, entry in ipairs(SKINS) do if entry.id == saved then return i, entry end end
    return 1, SKINS[1]
  end

  function skin.label()
    local _, entry = current()
    return entry.label
  end

  function skin.step(dir)
    common.remember("skin3", SKINS[(current() - 1 + dir) % #SKINS + 1].id)
  end

  local images = {}
  local function image()
    local _, e = current()
    if e.id == "plain" then return nil end
    if images[e.id] == nil then
      local ok, img = pcall(function() return mod.assets:image("assets/gen3/skin_" .. e.id .. ".png") end)
      images[e.id] = (ok and img) or false
      if images[e.id] then pcall(function() img:setFilter("nearest", "nearest") end) end
    end
    return images[e.id] or nil
  end

  -- only FULL SCREEN has the room for one
  function skin.on(frame)
    return frame.full and image() ~= nil
  end

  local quad
  local function piece(img, sx, sy, sw, sh, x, y, w, h)
    if sw <= 0 or sh <= 0 or w <= 0 or h <= 0 then return end
    local iw, ih = img:getDimensions()
    if quad then quad:setViewport(sx, sy, sw, sh, iw, ih)
    else quad = love.graphics.newQuad(sx, sy, sw, sh, iw, ih) end
    love.graphics.draw(img, quad, x, y, 0, w / sw, h / sh)
  end

  function skin.nine(name, x, y, w, h, hollow)
    local img = image()
    if not img then return end
    local a = PIECES[name]
    local ax, ay, aw, ah, b = a[1], a[2], a[3], a[4], a[5]
    local bx, by = math.min(b, math.floor(w / 2)), math.min(b, math.floor(h / 2))
    local mw, mh = aw - 2 * b, ah - 2 * b
    love.graphics.setColor(1, 1, 1, 1)
    piece(img, ax, ay, b, b, x, y, bx, by)
    piece(img, ax + aw - b, ay, b, b, x + w - bx, y, bx, by)
    piece(img, ax, ay + ah - b, b, b, x, y + h - by, bx, by)
    piece(img, ax + aw - b, ay + ah - b, b, b, x + w - bx, y + h - by, bx, by)
    piece(img, ax + b, ay, mw, b, x + bx, y, w - 2 * bx, by)
    piece(img, ax + b, ay + ah - b, mw, b, x + bx, y + h - by, w - 2 * bx, by)
    piece(img, ax, ay + b, b, mh, x, y + by, bx, h - 2 * by)
    piece(img, ax + aw - b, ay + b, b, mh, x + w - bx, y + by, bx, h - 2 * by)
    if not hollow then piece(img, ax + b, ay + b, mw, mh, x + bx, y + by, w - 2 * bx, h - 2 * by) end
  end

  -- the pattern, repeated rather than stretched
  function skin.tiled(x, y, w, h)
    local img = image()
    if not img then return end
    local _, e = current()
    local ay, aw, ah = e.tile[1], e.tile[2], e.tile[3]
    love.graphics.setColor(1, 1, 1, 1)
    for ty = y, y + h - 1, ah do
      for tx = x, x + w - 1, aw do
        local cw, ch = math.min(aw, x + w - tx), math.min(ah, y + h - ty)
        piece(img, 0, ay, cw, ch, tx, ty, cw, ch)
      end
    end
  end

  return skin
end
