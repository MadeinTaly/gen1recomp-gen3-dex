-- The Gen 1/2 grid: what is listed, the keys, and drawing the page. The menus,
-- the backdrop, the pictures and WHAT'S NEW each attach their part to it.
local Font = require("src.render.Font")
local PaletteFX = require("src.render.PaletteFX")
local Strings = require("src.core.Strings")
local TypeChart = require("src.battle.TypeChart")

-- how strongly a seen-but-not-caught species is drawn
local DIM_SEEN = 0.3
local TEXT_X = 4

local ORDERS = { "NUMBER", "NAME", "TYPE" }

local function typesOf(e) return e.def.types or {} end

-- Corner brackets, not an outline: they read at any cell size.
local function drawCursor(x, y, cell)
  local t = math.max(1, math.floor(cell / 14))
  local arm = math.floor(cell / 3)
  local x0, y0, x1, y1 = x - t, y - t, x + cell, y + cell
  love.graphics.rectangle("fill", x0, y0, arm, t)
  love.graphics.rectangle("fill", x0, y0, t, arm)
  love.graphics.rectangle("fill", x1 - arm + t, y0, arm, t)
  love.graphics.rectangle("fill", x1, y0, t, arm)
  love.graphics.rectangle("fill", x0, y1, arm, t)
  love.graphics.rectangle("fill", x0, y1 - arm + t, t, arm)
  love.graphics.rectangle("fill", x1 - arm + t, y1, arm, t)
  love.graphics.rectangle("fill", x1, y1 - arm + t, t, arm)
end

return function(deps)
  local common, surface, dex, clip = deps.common, deps.surface, deps.dex, deps.clip
  local FILTERS, LAYOUT, isGen2 = common.filters, surface.layouts, surface.isGen2

  local function newScreen(game)
    local self = {
      game = game,
      isOpaque = true,
      index = 0,      -- zero-based, into the filtered list
      filter = 1,
      order = 1,
    }

    -- nil where HERE has nothing to show, or is switched off
    function self.here() return deps.hereOn() and deps.here() or nil end

    function self.typeName(id) return TypeChart.displayName(id, game.data) end
    function self.orderName() return ORDERS[self.order] end

    -- By name or type the species never met go last, in dex order: among the
    -- others their place would tell who they are. In HERE always, since there
    -- they do not show their number.
    local function sort(entries, here)
      local order = self.orderName()
      if order == "NUMBER" and not here then return end
      local function key(e)
        if order == "NAME" then return e.def.name end
        return order == "TYPE" and self.typeName(typesOf(e)[1] or "") or ""
      end
      table.sort(entries, function(a, b)
        local lastA, lastB = a.state == "unknown", b.state == "unknown"
        if lastA ~= lastB then return lastB end
        if not lastA and key(a) ~= key(b) then return key(a) < key(b) end
        return a.n < b.n
      end)
    end

    function self.rebuild()
      local filter = FILTERS[self.filter].id
      local here = filter == "here" and (self.here() or {})
      local all = dex.entries(game)
      local out, seen, owned = {}, 0, 0
      for _, e in ipairs(all) do
        if e.state ~= "unknown" then seen = seen + 1 end
        if e.state == "owned" then owned = owned + 1 end
        local shown
        if here then shown = here[e.def.id] else shown = common.keeps(filter, e.state) end
        if shown and common.isType(e, self.type, typesOf) then
          out[#out + 1] = e
        end
      end
      sort(out, here)
      self.entries, self.seen, self.owned, self.total = out, seen, owned, #all
      if self.index >= #out then self.index = math.max(0, #out - 1) end
    end
    self.rebuild()

    -- empty when TYPE FILTER is off or nothing was met yet
    function self.types()
      if not deps.typesOn() then return {} end
      return common.metTypes(dex.entries(game), typesOf, self.typeName)
    end

    function self.stepOrder(d)
      self.order = (self.order - 1 + d) % #ORDERS + 1
      self.index = 0
      self.rebuild()
    end

    -- ------- the page

    function self.layout() return surface.current(game) end

    function self.perPage()
      local L = self.layout()
      return surface.cols(L) * surface.rows(L)
    end

    function self.pageStart()
      local per = self.perPage()
      return math.floor(self.index / per) * per
    end

    function self.cellRect(slot)
      local L = self.layout()
      local cols = surface.cols(L)
      return L.gridX + (slot % cols) * L.cell, L.gridY + math.floor(slot / cols) * L.cell
    end

    deps.attach(self)

    -- ------- what the engine asks a screen

    -- What is wanted, not what is there: Game:draw sizes the canvas from it.
    function self:uiSize()
      local L = surface.wanted()
      return L.w, L.h
    end

    -- Gold only: on Gen 1 this would turn BIG's whole-pixel fit into a stretch.
    function self:wantsFillScale()
      return isGen2(game) and self.layout() == LAYOUT.big
    end

    -- Gold has no uiSize(): a screen gets more than 160x144 there by painting
    -- the window itself.
    function self:drawsWidescreen()
      local L = self.layout()
      return isGen2(game) and (L == LAYOUT.big or L.full == true)
    end

    function self:drawWidescreen(winW, winH)
      local L = self.layout()
      -- FULL fills the window, BIG stays on whole pixels
      local fit = math.min(winW / L.w, winH / L.h)
      local scale = (L.full and fit) or math.max(1, math.floor(fit))
      local ox = math.floor((winW - L.w * scale) / 2)
      local oy = math.floor((winH - L.h * scale) / 2)
      -- for touch: only this knows how a window point maps back to a cell
      self.touchXform = { ox = ox, oy = oy, sx = scale, sy = scale }
      love.graphics.push()
      love.graphics.translate(ox, oy)
      love.graphics.scale(scale, scale)
      self:draw()
      love.graphics.pop()
    end

    -- One base zone for the whole surface, or the captions composite black on
    -- black. Over a scene it opts out of the shade remap, which would flatten
    -- the scene to four greys. No zones per cell: see colours.lua.
    function self:sgbPalettes()
      if isGen2(game) then return nil end
      local L = self.layout()
      if L.cell % 8 ~= 0 or L.gridX % 8 ~= 0 or L.gridY % 8 ~= 0 then return nil end
      local right, bottom = L.w / 8 - 1, L.h / 8 - 1
      if self.sceneIsDrawn() and type(PaletteFX.trueColorZone) == "function" then
        return { PaletteFX.trueColorZone(0, 0, right, bottom) }
      end
      return { PaletteFX.zone(PaletteFX.GRAYS, 0, 0, right, bottom) }
    end

    -- ------- input

    -- Wraps in its own column, past the holes of a short last row.
    local function moveRows(step)
      local n, cols = #self.entries, surface.cols(self.layout())
      local slots = math.ceil(n / cols) * cols
      repeat self.index = (self.index + step * cols) % slots until self.index < n
    end

    local function updateGrid(input)
      local n = #self.entries
      if input:wasPressed("b") then
        game.stack:pop()
      elseif input:wasPressed("select") then
        self.view = { row = 1 }
      elseif n == 0 then
        return
      elseif input:wasPressed("left") then
        self.index = (self.index - 1) % n
      elseif input:wasPressed("right") then
        self.index = (self.index + 1) % n
      elseif input:wasPressed("up") then
        moveRows(-1)
      elseif input:wasPressed("down") then
        moveRows(1)
      elseif input:wasPressed("start") then
        moveRows(surface.rows(self.layout()))
      elseif input:wasPressed("a") then
        local e = self.entries[self.index + 1]
        if e.state ~= "unknown" then self:open(e.def.id) end
      end
    end

    -- An option turned off while its feature is in use leaves nothing of it.
    local function dropDisabled()
      local hereGone = FILTERS[self.filter].id == "here" and not deps.hereOn()
      if not deps.evoOn() then self.evo = nil end
      local typeGone = self.type ~= nil and not deps.typesOn()
      local orderGone = self.order ~= 1 and not deps.sortOn()
      if hereGone then self.filter = 1 end
      if typeGone then self.type = nil end
      if orderGone then self.order = 1 end
      if hereGone or typeGone or orderGone then
        self.index = 0
        self.rebuild()
      end
    end

    function self:update()
      dropDisabled()
      -- counted on the logic step, not per drawn frame: a 120Hz phone would
      -- animate at twice the speed
      self.sceneTick = self.sceneTick + 1
      local input = game.input
      if self.news then return self.updateNews() end
      if self.choice then return self.updateChoice(input) end
      if self.evo then return self.updateEvo(input) end
      if self.pick then return self.updatePick(input) end
      if self.view then return self.updateView(input) end
      updateGrid(input)
    end

    -- ------- drawing

    local function drawSpecies(e, x, y, cell, isCursor)
      if e.state == "unknown" then return end
      local alpha = e.state == "seen" and DIM_SEEN or 1
      -- by the cell, not the layout: full screen with GRID CLASSIC is another
      -- layout with the same small cell
      if cell == LAYOUT.classic.cell then
        if common.option("ow_sprites", false) and self.drawOwSprite(e.def, x, y, cell, alpha) then
          return
        end
        if self.drawMenuIcon(e.def, x, y, cell, alpha) then return end
      end
      self.drawPicture(e, x, y, cell, isCursor, alpha)
    end

    self.drawSpecies, self.drawCursor = drawSpecies, drawCursor -- for evo.lua

    local function drawCells(L, start, onScene)
      -- black rules vanish on a night scene, so there they are white
      local dark = onScene and (self.sceneVeil or 0) > 0.5
      for slot = 0, self.perPage() - 1 do
        local x, y = self.cellRect(slot)
        -- The cells touch, so this washes the whole screen: 15% and no more.
        if onScene then
          love.graphics.setColor(1, 1, 1, 0.15)
          love.graphics.rectangle("fill", x, y, L.cell, L.cell)
        end
        if dark then
          love.graphics.setColor(1, 1, 1, 0.4)
        else
          love.graphics.setColor(0, 0, 0, 0.25)
        end
        love.graphics.rectangle("line", x + 0.5, y + 0.5, L.cell - 1, L.cell - 1)
        love.graphics.setColor(1, 1, 1, 1)
        local e = self.entries[start + slot + 1]
        if e then drawSpecies(e, x, y, L.cell, start + slot == self.index) end
      end
      love.graphics.setColor(0, 0, 0, 1)
    end

    local function entryLine()
      local e = self.entries[self.index + 1]
      if self.evo then e = self.evo.nodes[self.evo.at].entry end
      if not e then return Strings("NOTHING HERE") end
      -- on a list this short the number alone would name the species
      local short = self.evo or FILTERS[self.filter].id == "here"
      if e.state == "unknown" and short then return "-----" end
      local number = ("%%0%dd"):format((game.data.constants or {}).dexDigits or 3):format(e.n)
      return number .. " " .. (e.state == "unknown" and "-----" or e.def.name)
    end

    function self:draw()
      local L = self.layout()
      local function caption(text, y) Font.draw(clip(text, L.w - TEXT_X * 2), TEXT_X, y) end
      love.graphics.clear(1, 1, 1, 1)
      self.drawBackdrop(L.w, L.h)
      local onScene = self.sceneIsDrawn()
      -- the captions are black type: over a scene they get solid bands
      if onScene then
        love.graphics.setColor(1, 1, 1, 0.92)
        love.graphics.rectangle("fill", 0, 0, L.w, 14)
        love.graphics.rectangle("fill", 0, L.h - 24, L.w, 24)
      end
      love.graphics.setColor(0, 0, 0, 1)
      local filter = FILTERS[self.filter].label
      if self.type then
        -- the type before the counts: a narrow screen cuts the end
        caption(Strings("%s %s %d/%d", filter, self.typeName(self.type), self.owned, self.total), 4)
      else
        caption(Strings("POKeDEX %d/%d %s", self.owned, self.total, filter), 4)
      end

      local start = self.pageStart()
      drawCells(L, start, onScene)
      local x, y = self.cellRect(self.index - start)
      drawCursor(x, y, L.cell)

      caption(entryLine(), L.h - 22)
      if self.evo then
        caption(Strings(#self.evo.nodes > 1 and "B:BACK" or "NO EVOLUTIONS"), L.h - 12)
        self.drawEvo(L)
      else
        caption(Strings("SEEN %d SEL:VIEW B:EXIT", self.seen), L.h - 12)
      end

      if self.view then self.drawView(L) end
      if self.pick then self.drawPick(L) end
      if self.choice then self.drawChoice(L) end
      if self.news then self.drawNews() end
    end

    return self
  end

  return newScreen
end
