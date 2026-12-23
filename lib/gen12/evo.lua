-- EVO in the species menu: the evolution line, a row per stage, over the grid.
local Font = require("src.render.Font")

local BORDER = 8
local GAP_X, GAP_Y = 4, 6
local FOOTER = 26

return function(self, common, dex, surface)
  local game = self.game

  function self.openEvo(species)
    local byId, ids = {}, {}
    for _, e in ipairs(dex.entries(game)) do
      byId[e.def.id] = e
      ids[#ids + 1] = e.def.id
    end
    local function nextOf(id)
      local out = {}
      for _, evo in ipairs(byId[id].def.evolutions or {}) do
        -- Gold says `into` where Gen 1 says `species`
        local to = evo.into or evo.species
        if byId[to] then out[#out + 1] = to end
      end
      return out
    end
    local function met(id) return byId[id].state ~= "unknown" end
    local nodes, rows, widest = common.evoLine(species, ids, nextOf, met)
    self.evo = { nodes = nodes, rows = rows, widest = widest, at = 1 }
    for i, node in ipairs(nodes) do
      node.entry = byId[node.id]
      if node.id == species then self.evo.at = i end
    end
  end

  function self.updateEvo(input)
    local evo = self.evo
    if input:wasPressed("a") or input:wasPressed("b") then
      self.evo = nil
    elseif input:wasPressed("left") or input:wasPressed("up") then
      evo.at = (evo.at - 2) % #evo.nodes + 1
    elseif input:wasPressed("right") or input:wasPressed("down") then
      evo.at = evo.at % #evo.nodes + 1
    end
  end

  function self.drawEvo(L)
    local evo = self.evo
    local bottom = math.floor((L.h - FOOTER) / 8)
    local function height(cell) return evo.rows * (cell + GAP_Y) - GAP_Y + 2 * BORDER end
    local cell = L.cell
    if height(cell) > bottom * 8 or evo.widest * (cell + GAP_X) > L.w then
      cell = surface.layouts.classic.cell
    end
    local tilesH = math.ceil(height(cell) / 8)
    local top = (bottom - tilesH) * 8
    Font.drawBox(0, bottom - tilesH, math.floor(L.w / 8), tilesH)
    local function corner(node)
      return math.floor(L.w / 2 + node.x * (cell + GAP_X) - cell / 2),
        top + BORDER + node.y * (cell + GAP_Y)
    end
    -- the lines first, so no picture has one across it
    love.graphics.setColor(0, 0, 0, 1)
    for _, node in ipairs(evo.nodes) do
      if node.parent then
        local x0, y0 = corner(node.parent)
        local x1, y1 = corner(node)
        love.graphics.line(x0 + cell / 2, y0 + cell, x1 + cell / 2, y1)
      end
    end
    for i, node in ipairs(evo.nodes) do
      local x, y = corner(node)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.rectangle("fill", x, y, cell, cell)
      love.graphics.setColor(0, 0, 0, 0.25)
      love.graphics.rectangle("line", x + 0.5, y + 0.5, cell - 1, cell - 1)
      love.graphics.setColor(1, 1, 1, 1)
      self.drawSpecies(node.entry, x, y, cell, i == evo.at)
      love.graphics.setColor(0, 0, 0, 1)
      if i == evo.at then self.drawCursor(x, y, cell) end
    end
  end
end
