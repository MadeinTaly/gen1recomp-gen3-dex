-- The Gen 3 grid: what is listed, where the cursor is, and what the keys do.
-- Drawing is in view.lua, fingers in touch.lua; both add to this class.

-- held directions repeat: a 386-species grid is not walked a press at a time
local REPEAT_DELAY, REPEAT_RATE = 0.30, 0.06

return function(common, settings, skin, layout, dex, news)
  local FILTERS = common.filters

  local Grid = {}
  Grid.__index = Grid

  local function filterIndex(id)
    for i, f in ipairs(FILTERS) do if f.id == id then return i end end
    return 1
  end

  function Grid.new(game)
    return setmetatable({
      game = game,
      isOpaque = true,
      gbaCanvas = true,   -- 240x160 is the frame, not a 160x144 corner of it
      index = 0,
      filter = filterIndex(common.option("first", "all")),
      pics = {},
      fronts = {},
      clock = 0,
      open = true,
    }, Grid)
  end

  -- called once by the engine's bridge, after the push
  function Grid:enter()
    self:rebuild()
    if not news.seen() then self.news = 1 end
  end

  function Grid:exit()
    self.open = false
  end

  -- Read on every call, so a window turned on its side re-lays itself out.
  function Grid:frame()
    return layout.frame(settings.fullOn(), self.ww, self.wh)
  end

  function Grid:layout()
    return layout.grid(self:frame())
  end

  function Grid:current()
    return self.entries and self.entries[self.index + 1]
  end

  function Grid:filterId()
    return (FILTERS[self.filter] or FILTERS[1]).id
  end

  function Grid:rebuild()
    local session = dex.session(self.game)
    local found = dex.of(self.game)
    self.national = dex.national(session)
    self.all = dex.roster(session, self.national)
    self.seenCount, self.ownCount = 0, 0
    for _, e in ipairs(self.all) do
      e.state = dex.state(found, e.species)
      if e.state == "owned" then self.ownCount = self.ownCount + 1 end
      if e.state ~= "unknown" then self.seenCount = self.seenCount + 1 end
    end
    self:applyFilter(self.filter)
  end

  function Grid:applyFilter(n)
    self.filter = n
    local id = self:filterId()
    local out = {}
    for _, e in ipairs(self.all or {}) do
      if common.keeps(id, e.state) and common.isType(e, self.type, dex.types) then out[#out + 1] = e end
    end
    self.entries = out
    if self.index > #out - 1 then self.index = math.max(0, #out - 1) end
  end

  function Grid:cycleFilter()
    self:applyFilter((self.filter % #FILTERS) + 1)
    self.index = 0
  end

  -- empty when TYPE FILTER is off, on RSE, or when nothing was met yet
  function Grid:types()
    if not settings.typesOn() then return {} end
    return common.metTypes(self.all or {}, dex.types, dex.typeName)
  end

  function Grid:setType(id)
    self.type = id
    self:applyFilter(self.filter)
    self.index = 0
  end

  -- clamps at both ends, as the cart's own list does
  function Grid:move(delta)
    local n = #(self.entries or {})
    if n == 0 then return end
    local i = math.max(0, math.min(n - 1, self.index + delta))
    if i ~= self.index then
      self.index = i
      self:announce()
    end
  end

  function Grid:maxFirst(L)
    local last = math.floor(math.max(#(self.entries or {}) - 1, 0) / L.cols) * L.cols
    return math.max(0, last - (L.rows - 1) * L.cols)
  end

  -- The first entry on screen. It moves by whole rows: the keys drag it along
  -- only when the cursor walks off the edge, a finger moves it directly.
  function Grid:first(L)
    local top = self.top or 0
    if self.index < top then
      top = math.floor(self.index / L.cols) * L.cols
    elseif self.index >= top + L.per then
      top = (math.floor(self.index / L.cols) - (L.rows - 1)) * L.cols
    end
    top = math.floor(top / L.cols) * L.cols
    self.top = math.max(0, math.min(top, self:maxFirst(L)))
    return self.top
  end

  function Grid:page(dir)
    local L = self:layout()
    self.top = self:first(L) + dir * L.per
    self:move(dir * L.per)
  end

  -- A finger: whole rows, the cursor carried along in its own column, and no
  -- cry per row.
  function Grid:scroll(rows)
    local L = self:layout()
    local n = #(self.entries or {})
    if n == 0 then return end
    local top = self:first(L) + rows * L.cols
    top = math.max(0, math.min(top, self:maxFirst(L)))
    local i = self.index
    while i < top do i = i + L.cols end
    while i >= top + L.per do i = i - L.cols end
    self.index = math.max(0, math.min(i, n - 1))
    self.top = top
  end

  -- Pinch and wheel drive the saved cell size, so the change sticks.
  function Grid:zoom(dir)
    settings.stepCell(self:layout().cell, dir)
  end

  function Grid:announce()
    if common.option("cry", true) == false then return end
    local e = self:current()
    -- the cart keeps the cry of a species never met to itself
    if not e or e.state == "unknown" then return end
    pcall(function()
      require("src.core.game3.audio").playCry(e.species, { noDuck = true })
    end)
  end

  -- A: the cart's Pokedex on this species. FireRed and LeafGreen keep the
  -- selection on the module, so landing on it is a few field writes. Ruby,
  -- Sapphire and Emerald drive a state machine that cannot be entered from
  -- here: there the Pokedex opens on its own list.
  function Grid:openEntry()
    local e = self:current()
    if not e then return end
    local session = dex.session(self.game)
    local okS, Screens3 = pcall(require, "src.ui.game3.screens")
    if not okS then return end
    local okP, Pokedex = pcall(Screens3.get, "pokedex", session)
    if not (okP and Pokedex and Pokedex.show) then return end
    pcall(Pokedex.show, dex.of(self.game), { session = session })
    self.away = true
    pcall(function()
      -- never met: the cart has no page for it, so its own menu stays up
      if Pokedex.selectedSpecies == nil or e.state == "unknown" then return end
      Pokedex.selectedSpecies = e.species
      Pokedex.mode = self.national and "national" or "kanto"
      Pokedex.currentOrder = self.national and "numerical_national" or "numerical_kanto"
      Pokedex.screen = "data"
      Pokedex.page = "list"
      Pokedex.dataPage = 1
    end)
  end

  function Grid:close()
    self.open = false
    pcall(function() self.game.stack:pop() end)
  end

  -- START, or a finger on the header. A skin shows only under FULL SCREEN, so
  -- only there is it offered.
  function Grid:menuRows()
    local rows = {}
    if settings.fullOn() then rows[#rows + 1] = "skin" end
    if #self:types() > 0 then rows[#rows + 1] = "type" end
    local e = self:current()
    if settings.evoOn() and e and e.state ~= "unknown" then rows[#rows + 1] = "evo" end
    rows[#rows + 1] = "news"
    return rows
  end

  function Grid:menuAct(dir)
    local row = self:menuRows()[self.menu.row]
    if row == "skin" then
      skin.step(dir or 1)
    elseif row == "type" then
      self:setType(common.stepType(self:types(), self.type, dir or 1))
    elseif not dir then
      self.menu = nil
      if row == "evo" then self:openEvo() else self.news = 1 end
    end
  end

  -- Over all 386, not the list on screen: the regional dex can lack a stage.
  function Grid:openEvo()
    local species = self:current().species
    local found = dex.of(self.game)
    local known, ids = {}, {}
    for _, e in ipairs(dex.roster(dex.session(self.game), true)) do
      known[e.species] = dex.state(found, e.species)
      ids[#ids + 1] = e.species
    end
    local function nextOf(id)
      local out = {}
      for _, to in ipairs(dex.evolutions(id)) do
        if known[to] then out[#out + 1] = to end
      end
      return out
    end
    local function met(id) return known[id] ~= "unknown" end
    local nodes, rows = common.evoLine(species, ids, nextOf, met)
    self.evo = { nodes = nodes, rows = rows, at = 1 }
    for i, node in ipairs(nodes) do
      node.species, node.state = node.id, known[node.id]
      if node.id == species then self.evo.at = i end
    end
  end

  function Grid:evoMove(d)
    self.evo.at = (self.evo.at - 1 + d) % #self.evo.nodes + 1
  end

  function Grid:updateEvo(input)
    if input:wasPressed("a") or input:wasPressed("b") then self.evo = nil; return end
    if input:wasPressed("left") or input:wasPressed("up") then return self:evoMove(-1) end
    if input:wasPressed("right") or input:wasPressed("down") then return self:evoMove(1) end
  end

  function Grid:menuMove(d)
    local n = #self:menuRows()
    self.menu.row = (self.menu.row - 1 + d) % n + 1
  end

  function Grid:closeNews()
    self.news = nil
    news.markSeen()
  end

  function Grid:nextNews()
    if (self.news or 1) >= #news.pages then return self:closeNews() end
    self.news = self.news + 1
  end

  function Grid:poll(input, name, dt, action)
    if input:wasPressed(name) then
      self.held = { name = name, t = 0 }
      action()
      return true
    end
    if self.held and self.held.name == name and input:isDown(name) then
      self.held.t = self.held.t + (dt or 0)
      if self.held.t >= REPEAT_DELAY then
        self.held.t = REPEAT_DELAY - REPEAT_RATE
        action()
      end
      return true
    end
    return false
  end

  function Grid:updateNews(input)
    if input:wasPressed("b") then return self:closeNews() end
    if input:wasPressed("a") or input:wasPressed("right") then return self:nextNews() end
    if input:wasPressed("left") and self.news > 1 then self.news = self.news - 1 end
  end

  function Grid:updateMenu(input)
    self.menu.row = math.min(self.menu.row, #self:menuRows()) -- an option can take a row away
    if input:wasPressed("b") or input:wasPressed("start") then self.menu = nil; return end
    if input:wasPressed("up") then return self:menuMove(-1) end
    if input:wasPressed("down") then return self:menuMove(1) end
    if input:wasPressed("left") then return self:menuAct(-1) end
    if input:wasPressed("right") then return self:menuAct(1) end
    if input:wasPressed("a") then return self:menuAct() end
  end

  -- Polled here: a mod screen on Gen 3 is never handed `handleInput`.
  function Grid:update(dt)
    self.clock = self.clock + (dt or 0)
    -- back from the cart's Pokedex: what was caught there shows here
    if self.away then self.away = nil; self:rebuild() end
    if self.evo and not settings.evoOn() then self.evo = nil end
    if self.type and not settings.typesOn() then self:setType(nil) end
    local input = self.game.input
    if not input then return end
    if self.news then return self:updateNews(input) end
    if self.menu then return self:updateMenu(input) end
    if self.evo then return self:updateEvo(input) end
    if input:wasPressed("b") then return self:close() end
    if input:wasPressed("start") then self.menu = { row = 1 }; return end
    if input:wasPressed("select") then return self:cycleFilter() end
    if input:wasPressed("a") then return self:openEntry() end
    local cols = self:layout().cols
    self:poll(input, "left", dt, function() self:move(-1) end)
    self:poll(input, "right", dt, function() self:move(1) end)
    self:poll(input, "up", dt, function() self:move(-cols) end)
    self:poll(input, "down", dt, function() self:move(cols) end)
    if input:wasPressed("l") then self:page(-1) end
    if input:wasPressed("r") then self:page(1) end
  end

  return Grid
end
