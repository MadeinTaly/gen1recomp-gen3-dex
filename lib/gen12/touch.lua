-- Fingers on the Gen 1/2 grid. `attach` adds what a finger may do to a screen,
-- through the same cursor and the same open() the buttons use; `install` hooks
-- the pointer to whichever screen is on top.
local TAP_SLOP = 12    -- a tap that wanders less than this is still a tap
local DRAG_STEP = 28   -- travel that turns a drag into one page
local DRAG_MAX = 4     -- pages per event: a teleported pointer is ONE huge delta
local PINCH_STEP = 48  -- gap change that counts as a deliberate pinch
local PINCH_MIN = 16   -- fingers closer than this are not a pinch yet

local touch = {}

function touch.attach(mod, self, surface)
  local game = self.game

  -- cellRect read backwards: the slot under a point of this screen's surface
  function self.slotAt(px, py)
    local L = self.layout()
    local cols, rows = surface.cols(L), surface.rows(L)
    local c = math.floor((px - L.gridX) / L.cell)
    local r = math.floor((py - L.gridY) / L.cell)
    if c < 0 or r < 0 or c >= cols or r >= rows then return nil end
    return r * cols + c
  end

  -- A point of the window on this screen's surface. While the screen scales
  -- itself (Gold, BIG or FULL) it recorded how; otherwise the renderer says
  -- where it put the UI.
  function self.toUI(x, y)
    local t = self:drawsWidescreen() and self.touchXform
    if t and t.sx > 0 and t.sy > 0 then
      return (x - t.ox) / t.sx, (y - t.oy) / t.sy
    end
    local okR, R = pcall(require, "src.render.Renderer")
    if not okR then return x, y end
    local ok, r = pcall(function() return R:frameRects() end)
    if ok and type(r) == "table" and r.Ux and r.Ux > 0 and r.Uy and r.Uy > 0 then
      return (x - (r.uox or 0)) / r.Ux, (y - (r.uoy or 0)) / r.Uy
    end
    return x, y
  end

  local function popup()
    return self.news or self.choice or self.evo or self.pick or self.view
  end

  -- Both answer true when they did something, so the hook knows whether to
  -- consume the event.
  function self.pageBy(dir)
    -- a popup owns the finger as it owns the keys
    if popup() then
      local button
      if self.news then button = dir > 0 and "right" or "left"
      else button = dir > 0 and "down" or "up" end
      pcall(function() mod.input:tap(game, button) end)
      return true
    end
    local per, n = self.perPage(), #self.entries
    if n <= per then return false end
    local at = math.floor(self.index / per)
    local to = math.max(0, math.min(math.floor((n - 1) / per), at + dir))
    if to == at then return false end
    self.index = to * per
    return true
  end

  -- The first tap only moves the cursor; the second, on the same cell, is A.
  function self.touchTap(slot)
    if popup() then return false end
    local index = self.pageStart() + slot
    local e = self.entries[index + 1]
    if not e then return false end
    if index ~= self.index then
      self.index = index
      return true
    end
    if e.state == "unknown" then return false end
    self:open(e.def.id)
    return true
  end
end

-- `current()` is the last grid built; it counts only while it is on top.
function touch.install(mod, settings, current)
  local fingers = {}     -- id -> { x, y, x0, y0, moved }
  local pinch = nil      -- { a, b, gap } while two fingers are measuring

  local function count()
    local n = 0
    for _ in pairs(fingers) do n = n + 1 end
    return n
  end

  local function onTop(game)
    local live = current()
    if not live then return nil end
    local ok, top = pcall(function() return game.stack:top() end)
    return ok and top == live and live or nil
  end

  local function gapOf(a, b)
    local dx, dy = a.x - b.x, a.y - b.y
    return math.sqrt(dx * dx + dy * dy)
  end

  local function beginPinch()
    if pinch or count() < 2 then return end
    local ids = {}
    for id in pairs(fingers) do ids[#ids + 1] = id end
    local gap = gapOf(fingers[ids[1]], fingers[ids[2]])
    if gap >= PINCH_MIN then pinch = { a = ids[1], b = ids[2], gap = gap } end
  end

  -- Two fingers drive the GRID choice, so the change sticks.
  local function updatePinch()
    if not pinch then return false end
    local a, b = fingers[pinch.a], fingers[pinch.b]
    if not (a and b) then pinch = nil; return false end
    local gap = gapOf(a, b)
    local change = gap - pinch.gap
    if math.abs(change) < PINCH_STEP then return false end
    pinch.gap = gap
    return settings.setGridChoice(change > 0 and "big" or "classic")
  end

  -- Whole pages: the grid has no half-scrolled state to draw.
  local function drag(live, f)
    local dy = f.y - f.y0
    local steps = math.min(math.floor(math.abs(dy) / DRAG_STEP), DRAG_MAX)
    if steps == 0 then return false end
    f.y0 = f.y
    local paged = false
    for _ = 1, steps do
      if live.pageBy(dy > 0 and -1 or 1) then paged = true end
    end
    return paged
  end

  local function pressed(live, ev)
    if not ev.insideGame then return false end
    local x, y = live.toUI(ev.gameX, ev.gameY)
    fingers[ev.id] = { x = x, y = y, x0 = x, y0 = y, moved = false }
    beginPinch()
    return false
  end

  local function moved(live, ev)
    local f = fingers[ev.id]
    if not f then return false end
    f.x, f.y = live.toUI(ev.gameX, ev.gameY)
    if math.abs(f.x - f.x0) > TAP_SLOP or math.abs(f.y - f.y0) > TAP_SLOP then
      f.moved = true
    end
    if count() < 2 then return drag(live, f) end
    beginPinch()
    return updatePinch()
  end

  local function forget(id)
    fingers[id] = nil
    if pinch and (id == pinch.a or id == pinch.b) then
      pinch = nil
      -- the finger still down was pinching: lifting it is not a tap, and its
      -- travel so far is not a drag
      for _, f in pairs(fingers) do f.moved, f.y0 = true, f.y end
    end
  end

  local function released(live, ev)
    local f = fingers[ev.id]
    if not f then return false end
    local wasPinch = pinch ~= nil
    forget(ev.id)
    if ev.phase == "cancelled" or f.moved or wasPinch then return false end
    local slot = live.slotAt(f.x, f.y)
    return slot ~= nil and live.touchTap(slot)
  end

  local HANDLERS = {
    pressed = pressed, moved = moved, released = released, cancelled = released,
  }

  mod.hooks:wrap("input.pointer", function(next, game, ev)
    local live = ev and settings.touchOn() and onTop(game)
    local handle = live and HANDLERS[ev.phase]
    if handle and handle(live, ev) then return true end
    -- lifted over another screen: left here it would turn every later tap into
    -- the second finger of a pinch
    if ev and not live and (ev.phase == "released" or ev.phase == "cancelled") then
      forget(ev.id)
    end
    return next(game, ev)
  end)
end

return touch
