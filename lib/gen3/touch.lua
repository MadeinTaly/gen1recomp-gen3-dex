-- Fingers on the Gen 3 grid: tap, drag and pinch.
local SLOP = 12            -- a tap that wanders less than this is still a tap
local PINCH_OUT, PINCH_IN = 1.3, 0.77
local MENU_STEP, NEWS_STEP = 24, 32
local MAX_ROW_DRAG = 48    -- the biggest pictures do not ask for a whole row of thumb

return function(Grid, settings, layout)
  -- Where a point of the window is on the cart's 240x160, or nil outside it.
  local function cartFrame(ev)
    local okD, Display = pcall(require, "src.core.game3.display")
    local okV, Viewport = pcall(require, "src.render.GameViewport")
    if not (okD and okV) then return nil end
    local w, h = Viewport.dimensions()
    local sx, ox, oy, _, _, sy = Display.fit(w, h)
    if not sx then return nil end
    local x, y = (ev.gameX - ox) / sx, (ev.gameY - oy) / (sy or sx)
    if x < 0 or y < 0 or x >= layout.frameW or y >= layout.frameH then return nil end
    return x, y
  end

  -- ...and in the frame the grid is laid out in
  local function toFrame(grid, ev)
    if not settings.fullOn() then return cartFrame(ev) end
    local f = grid:frame()
    local x, y = (ev.gameX - f.ox) / f.k, (ev.gameY - f.oy) / f.k
    if x < 0 or y < 0 or x >= f.W or y >= f.H then return nil end
    return x, y
  end

  local function inside(r, x, y)
    return x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h
  end

  function Grid:tapMenu(x, y)
    local mx, my, mw, mh = self:menuRect(self:frame())
    if not inside({ x = mx, y = my, w = mw, h = mh }, x, y) then self.menu = nil; return true end
    local i = math.floor((y - my - 3) / 18) + 1
    if i >= 1 and i <= #self:menuRows() then
      self.menu.row = i
      self:menuAct()
    end
    return true
  end

  -- on a cell it points; off the popup it closes, as there may be no B
  function Grid:tapEvo(x, y)
    local box, cells = self:evoRects(self:frame())
    if not inside(box, x, y) then self.evo = nil; return true end
    for i, cell in ipairs(cells) do
      if inside(cell, x, y) then self.evo.at = i end
    end
    return true
  end

  function Grid:tapButton(id)
    if id == "prev" then self:page(-1)
    elseif id == "next" then self:page(1)
    elseif id == "filter" then self:cycleFilter()
    elseif id == "close" then self:close() end
    return true
  end

  function Grid:tap(x, y)
    if self.news then return self:nextNews() end
    if self.menu then return self:tapMenu(x, y) end
    if self.evo then return self:tapEvo(x, y) end
    local L = self:layout()
    if y < L.head then self.menu = { row = 1 }; return true end
    for _, b in ipairs(L.buttons or {}) do
      if inside(b, x, y) then return self:tapButton(b.id) end
    end
    if L.card and inside(L.card, x, y) then
      self:openEntry()
      return true
    end
    local col = math.floor((x - L.x) / L.cell)
    local row = math.floor((y - L.y) / L.cell)
    if col < 0 or col >= L.cols or row < 0 or row >= L.rows then return false end
    local at = self:first(L) + row * L.cols + col
    if not (self.entries and self.entries[at + 1]) then return false end
    -- the first tap points, a second on the same cell opens
    if self.index == at then self:openEntry() else self.index = at; self:announce() end
    return true
  end

  -- One finger that has moved dx, dy frame pixels since it last did something.
  -- True when it did something now, and the count starts again from here.
  function Grid:dragMenu(dx, dy)
    local across = math.abs(dx) > math.abs(dy)
    local travel = across and dx or dy
    if math.abs(travel) < MENU_STEP then return false end
    local dir = travel < 0 and 1 or -1
    if across then self:menuAct(dir) else self:menuMove(dir) end
    return true
  end

  function Grid:dragEvo(dx, dy)
    local travel = math.abs(dy) > math.abs(dx) and dy or dx
    if math.abs(travel) < MENU_STEP then return false end
    self:evoMove(travel < 0 and 1 or -1)
    return true
  end

  function Grid:dragNews(dx, dy)
    local travel = math.abs(dy) > math.abs(dx) and dy or dx
    if math.abs(travel) < NEWS_STEP then return false end
    if travel < 0 then self:nextNews()
    elseif self.news > 1 then self.news = self.news - 1 end
    return true
  end

  local fingers, pinch = {}, nil

  local function count()
    local n = 0
    for _ in pairs(fingers) do n = n + 1 end
    return n
  end

  local function spread()
    local a, b
    for _, f in pairs(fingers) do if not a then a = f elseif not b then b = f end end
    if not (a and b) then return nil end
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
  end

  function Grid:pinch()
    local d = spread()
    if not (d and pinch.d and pinch.d > 0) then return end
    local ratio = d / pinch.d
    if ratio > PINCH_OUT then self:zoom(1); pinch.d = d
    elseif ratio < PINCH_IN then self:zoom(-1); pinch.d = d end
  end

  function Grid:drag(f, x, y)
    local act = self.menu and self.dragMenu or self.news and self.dragNews
      or self.evo and self.dragEvo
    if act then
      if act(self, x - f.ax, y - f.ay) then f.ax, f.ay = x, y end
      return
    end
    local rowH = math.min(self:layout().cell, MAX_ROW_DRAG)
    local dy = y - f.ay
    local rows = math.floor(math.abs(dy) / rowH)
    if rows > 0 then
      f.ay = f.ay + (dy > 0 and rows or -rows) * rowH
      self:scroll(dy > 0 and -rows or rows)
    end
  end

  function Grid:pressed(id, ev)
    local fx, fy = toFrame(self, ev)
    fingers[id] = { x = ev.gameX, y = ev.gameY, x0 = ev.gameX, y0 = ev.gameY, ax = fx, ay = fy }
    if count() == 2 then pinch = { d = spread() } end
    return true
  end

  function Grid:moved(id, ev)
    local f = fingers[id]
    if not f then return false end
    f.x, f.y = ev.gameX, ev.gameY
    if math.abs(f.x - f.x0) > SLOP or math.abs(f.y - f.y0) > SLOP then f.moved = true end
    if pinch and count() == 2 then
      self:pinch()
    elseif f.moved and not pinch and count() == 1 then
      local fx, fy = toFrame(self, ev)
      if fx and f.ax then self:drag(f, fx, fy) end
    end
    return true
  end

  local function forget(id)
    fingers[id] = nil
    if count() == 0 then pinch = nil end
  end

  function Grid:released(id, ev)
    local f = fingers[id]
    local wasPinch = pinch ~= nil
    forget(id)
    if ev.phase ~= "released" or wasPinch then return true end
    -- no press seen (a mouse click delivered as one event) is a tap too; a
    -- finger that scrolled is not
    if f and f.moved then return true end
    local x, y = toFrame(self, ev)
    if not x then return false end
    return self:tap(x, y)
  end

  function Grid:pointer(ev)
    local id = ev.id or "mouse"
    if ev.phase == "pressed" then return self:pressed(id, ev) end
    if ev.phase == "moved" then return self:moved(id, ev) end
    if ev.phase == "released" or ev.phase == "cancelled" then return self:released(id, ev) end
    return false
  end

  -- For an event the grid is not handed: a finger lifted over another screen,
  -- left here, would turn every later tap into the second one of a pinch.
  local function missed(ev)
    if ev.phase == "released" or ev.phase == "cancelled" then forget(ev.id or "mouse") end
  end

  return { cartFrame = cartFrame, missed = missed }
end
