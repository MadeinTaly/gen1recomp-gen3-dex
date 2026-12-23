-- The menus over the grid: what A offers on a species, the VIEW panel on
-- SELECT, and the scene chooser inside it. Drawn by the grid screen itself: a
-- pushed menu would become the top state and shrink the surface under it.
local Font = require("src.render.Font")
local Screens = require("src.ui.Screens")
local Strings = require("src.core.Strings")
-- the cursor is a glyph code: ">" is not in the game's charmap
local Theme = require("src.ui.Theme")

local TEXT_X = 4

return function(mod, self, common, isGen2, clip, settings)
  local game = self.game
  local FILTERS = common.filters

  -- ------- the species menu

  local function pushEntry(species)
    if not isGen2(game) then
      Screens.push(game, "DexEntryMenu", species)
      return
    end
    -- Gold's entry is part of its whole Pokedex. `newEntry` shows just the two
    -- pages and closes, instead of backing out into Gold's own list. That
    -- screen never pops itself: without onClose it is a soft lock.
    return Screens.push(game, "Gen2PokedexMenu", {
      entrySpecies = species,
      newEntry = true,
      onClose = function() game.stack:pop() end,
    })
  end

  self.choices = {
    { label = "DATA", act = pushEntry },
    -- like the original, a cry does not close the menu
    { label = "CRY", keepOpen = true, act = function(species)
        require("src.core.Sound").playCry(game.data, species)
      end },
    { label = "AREA", act = function(species)
        -- Gold has no map screen of its own: AREA is a view inside the entry,
        -- and the keys of `newEntry` never lead to it
        if isGen2(game) then
          local entry = pushEntry(species)
          if entry and entry.view == "entry" then entry.view = "area" end
          return
        end
        Screens.push(game, "TownMap", { nestSpecies = species })
      end },
  }

  local evoChoice = { label = "EVO", act = function(species) self.openEvo(species) end }

  function self:open(species)
    if common.option("action", "menu") == "data" then return pushEntry(species) end
    self.choices[4] = settings.evoOn() and evoChoice or nil
    self.choice = { species = species, index = 1 }
  end

  function self.updateChoice(input)
    local c, choices = self.choice, self.choices
    if input:wasPressed("b") then
      self.choice = nil
    elseif input:wasPressed("up") then
      c.index = (c.index - 2) % #choices + 1
    elseif input:wasPressed("down") then
      c.index = c.index % #choices + 1
    elseif input:wasPressed("a") then
      local picked = choices[c.index]
      if not picked.keepOpen then self.choice = nil end
      picked.act(c.species)
    end
  end

  function self.drawChoice(L)
    local w = 7 * 8
    local x, y = L.w - w - 8, 16
    Font.drawBox(x / 8, y / 8, w / 8, #self.choices + 2)
    love.graphics.setColor(0, 0, 0, 1)
    for i, c in ipairs(self.choices) do
      local rowY = y + 8 + (i - 1) * 8
      if i == self.choice.index then Font.drawCode(Theme.cursor, x + 8, rowY) end
      Font.draw(c.label, x + 16, rowY)
    end
  end

  -- ------- the VIEW panel

  local function openChooser()
    local id, hand = self.sceneChoice()
    local list, at = self.sceneList(), 1
    for i, scene in ipairs(list) do if scene == id then at = i end end
    self.view = nil
    self.pick = { scenes = list, at = at, hand = hand, wasScene = id, wasHand = hand }
  end

  -- a row has `step` (left, right, A) or `open` (A)
  function self.viewRows()
    local rows = {
      { label = "SHOW",
        value = function() return FILTERS[self.filter].label end,
        step = function(d)
          self.filter = (self.filter - 1 + d) % #FILTERS + 1
          if FILTERS[self.filter].id == "here" and not self.here() then
            self.filter = (self.filter - 1 + d) % #FILTERS + 1
          end
          self.index = 0
          self.rebuild()
        end },
      { label = "THEME", value = self.backdropLabel, open = openChooser },
      { label = "WHAT'S NEW",
        value = function() return self.newsVersion end,
        open = function()
          self.view = nil
          self.openNews()
        end },
    }
    if settings.sortOn() then
      table.insert(rows, 2, { label = "SORT", value = self.orderName, step = self.stepOrder })
    end
    local types = self.types()
    if #types > 0 then
      table.insert(rows, 2, { label = "TYPE",
        value = function() return self.type and self.typeName(self.type) or "ANY" end,
        step = function(d)
          self.type = common.stepType(types, self.type, d)
          self.index = 0
          self.rebuild()
        end })
    end
    return rows
  end

  function self.updateView(input)
    local rows = self.viewRows()
    self.view.row = math.min(self.view.row, #rows) -- an option can take a row away
    local row = rows[self.view.row]
    if input:wasPressed("b") or input:wasPressed("select") then
      self.view = nil
    elseif input:wasPressed("up") then
      self.view.row = (self.view.row - 2) % #rows + 1
    elseif input:wasPressed("down") then
      self.view.row = self.view.row % #rows + 1
    elseif input:wasPressed("a") then
      if row.open then row.open() else row.step(1) end
    elseif input:wasPressed("left") then
      if row.step then row.step(-1) end
    elseif input:wasPressed("right") then
      if row.step then row.step(1) end
    end
  end

  function self.drawView(L)
    local rows = self.viewRows()
    local tilesW, tilesH = math.floor(L.w / 8), #rows + 2
    local tileY = math.floor((L.h - 26) / 8) - tilesH
    local left, right = 6, tilesW * 8 - 6
    Font.drawBox(0, tileY, tilesW, tilesH)
    love.graphics.setColor(0, 0, 0, 1)
    for i, row in ipairs(rows) do
      local y = (tileY + i) * 8 + 2
      if i == self.view.row then Font.drawCode(Theme.cursor, left, y) end
      Font.draw(row.label, left + 10, y)
      -- the value gets what the label leaves, or a long hand runs over it
      local value = clip(row.value(), right - (left + 10 + Font.width(row.label) + 8))
      Font.draw(value, right - Font.width(value), y)
    end
    love.graphics.setColor(0, 0, 0, 1)
  end

  -- ------- the scene chooser: the screen itself is the preview

  function self.updatePick(input)
    local pick = self.pick
    local function hands() return math.max(1, #self.handsFor(pick.scenes[pick.at])) end
    local function stepScene(d)
      pick.at = (pick.at - 1 + d) % #pick.scenes + 1
      pick.hand = math.min(pick.hand, hands())
      pick.moved = true
    end
    local function stepHand(d)
      pick.hand = (pick.hand - 1 + d) % hands() + 1
      pick.moved = true
    end
    local function close(scene, hand)
      mod.save:set("scene", scene)
      mod.save:set("hand", hand)
      self.pick = nil
    end
    if input:wasPressed("up") then stepScene(-1)
    elseif input:wasPressed("down") then stepScene(1)
    elseif input:wasPressed("left") then stepHand(-1)
    elseif input:wasPressed("right") then stepHand(1)
    elseif input:wasPressed("a") then close(pick.scenes[pick.at], pick.hand)
    elseif input:wasPressed("b") then close(pick.wasScene, pick.wasHand)
    end
  end

  function self.drawPick(L)
    local id = self.pick.scenes[self.pick.at]
    local hand = self.handOf(id, self.pick.hand)
    local by = (hand and hand.by) or "-"
    local y1, y2 = L.h - 22, L.h - 12
    local function line(text, y) Font.draw(clip(text, L.w - TEXT_X * 2), TEXT_X, y) end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", 0, L.h - 24, L.w, 24)
    love.graphics.setColor(0, 0, 0, 1)
    local trouble = self.sceneTrouble()
    if trouble then
      line(Strings("%s", trouble), y1)
      line(Strings("SCENES NEED THE BOX MOD"), y2)
    elseif self.pick.moved then
      line(Strings("%s", id), y1)
      local credit = Strings("<%s>", by)
      Font.draw(credit, L.w - TEXT_X - Font.width(credit), y1)
      line(Strings("A:KEEP B:BACK"), y2)
    else
      -- until the D-pad is touched, say what it does
      line(Strings("%s <%s>", id, by), y1)
      line(Strings("UP/DN SCENE  L/R HAND"), y2)
    end
  end
end
