-- Where everything goes: the frame (the cart's 240x160, or the whole window
-- under FULL SCREEN) and the header, card, grid and buttons inside it.
local FRAME_W, FRAME_H = 240, 160

-- The DATA CARD: a band when the frame is upright, a column when it is wide.
local CARD_H, CARD_W = 72, 92

local HEAD, FOOT = 16, 14
-- FULL SCREEN hides the engine's on-screen pad, so its footer is buttons a
-- finger can hit
local HEAD_FULL, FOOT_FULL = 30, 26
local HEAD_SKIN = 36

return function(settings, skin)
  local layout = { frameW = FRAME_W, frameH = FRAME_H }

  local function windowSize()
    local ok, w, h = pcall(function() return require("src.render.GameViewport").dimensions() end)
    if ok and type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then return w, h end
    return 1280, 960 -- headless: a desktop window's worth
  end

  -- A whole scale `k` that keeps the short side at least 240 frame pixels, and
  -- as much frame as the window then holds.
  function layout.frame(full, w, h)
    if not full then return { k = 1, ox = 0, oy = 0, W = FRAME_W, H = FRAME_H, full = false } end
    w, h = w or 0, h or 0
    if w <= 0 or h <= 0 then w, h = windowSize() end
    local k = math.max(1, math.floor(math.min(w, h) / FRAME_W))
    local W, H = math.floor(w / k), math.floor(h / k)
    return { k = k, W = W, H = H, full = true, ww = w, wh = h,
             ox = math.floor((w - W * k) / 2), oy = math.floor((h - H * k) / 2) }
  end

  local function cardRect(frame, head, foot)
    if not (frame.full and settings.cardOn()) then return nil end
    if frame.H >= frame.W then
      return { x = 0, y = head, w = frame.W, h = CARD_H, wide = false }
    end
    return { x = 0, y = head, w = CARD_W, h = frame.H - head - foot, wide = true }
  end

  -- PAGE at the ends, FILTER and CLOSE between them: with the pad hidden a
  -- finger has no other B
  local function buttons(frame, foot)
    local y, h = frame.H - foot + 3, foot - 6
    local side = h + 8
    local mid = frame.W - 2 * (side + 8) - 8
    local half = math.floor(mid / 2)
    return {
      { id = "prev", x = 4, y = y, w = side, h = h, text = "<" },
      { id = "filter", x = side + 12, y = y, w = half, h = h },
      { id = "close", x = side + 16 + half, y = y, w = mid - half, h = h, text = "CLOSE" },
      { id = "next", x = frame.W - side - 4, y = y, w = side, h = h, text = ">" },
    }
  end

  function layout.grid(frame)
    local skinned = skin.on(frame)
    local head = skinned and HEAD_SKIN or (frame.full and HEAD_FULL or HEAD)
    local foot = frame.full and FOOT_FULL or FOOT
    local card = cardRect(frame, head, foot)
    local gx = card and card.wide and card.w or 0
    local gy = card and not card.wide and head + card.h or head
    local gw, gh = frame.W - gx, frame.H - gy - foot
    local panel = { x = gx, y = gy, w = gw, h = gh }
    if skinned then gx, gy, gw, gh = gx + 5, gy + 5, gw - 10, gh - 10 end
    -- the biggest step up to the one asked for that still fits one cell
    local want = settings.cell()
    local cell = settings.zoomSteps[1]
    for _, c in ipairs(settings.zoomSteps) do
      if c <= want and c <= gw and c <= gh then cell = c end
    end
    local cols = math.max(1, math.floor(gw / cell))
    local rows = math.max(1, math.floor(gh / cell))
    return {
      cell = cell, cols = cols, rows = rows, per = cols * rows,
      head = head, foot = foot, card = card, panel = panel, skin = skinned,
      x = gx + math.floor((gw - cols * cell) / 2),
      y = gy + math.floor((gh - rows * cell) / 2),
      buttons = frame.full and buttons(frame, foot) or nil,
    }
  end

  return layout
end
