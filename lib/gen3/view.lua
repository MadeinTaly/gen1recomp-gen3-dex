-- Drawing the Gen 3 grid: cells, DATA CARD, header, footer and the two popups.
-- Everything is in frame pixels; drawFull scales the frame to the window.
local Pokemon3 = require("src.core.game3.pokemon")

-- from this cell size up, the cart's 64x64 Pokedex picture instead of the icon
local FRONT_AT = 64
-- the cart's party icons step between their two frames about every ten ticks
local ANIM_PERIOD = 10 / 60

local STATE_LABEL = { owned = "OWNED", seen = "SEEN" }

return function(Grid, common, settings, paint, skin, layout, dex, news)
  local FILTERS = common.filters
  local C, TEXT, DIM, DIM_SKIN = paint.colours, paint.text, paint.dim, paint.dimOnSkin
  local fill, label, measure = paint.fill, paint.label, paint.measure
  local nine = skin.nine

  local function cached(cache, species, load, ...)
    if cache[species] == nil then
      local ok, pic = pcall(load, species, ...)
      cache[species] = (ok and type(pic) == "table" and pic.image) and pic or false
    end
    return cache[species] or nil
  end

  function Grid:front(species)
    return cached(self.fronts, species, Pokemon3.dexFrontPic, 0, "dex")
  end

  function Grid:pic(species)
    return cached(self.pics, species, Pokemon3.dexIcon, 0)
  end

  -- an icon is a two-frame sheet (idle, moving) with a quad per frame
  function Grid:blit(pic, x, y, cell, frame)
    local w = tonumber(pic.w) or 32
    local scale = cell / (w > 0 and w or 32)
    local quad = pic.quads and (pic.quads[frame or 0] or pic.quads[0])
    if quad then
      return pcall(love.graphics.draw, pic.image, quad, x, y, 0, scale, scale)
    end
    return pcall(love.graphics.draw, pic.image, x, y, 0, scale, scale)
  end

  function Grid:frameOf(e, under)
    if e.state ~= "owned" then return 0 end
    local anim = common.option("anim", "all")
    if anim == "off" or (anim == "one" and not under) then return 0 end
    return math.floor(self.clock / ANIM_PERIOD) % 2
  end

  -- Built on first use; without shaders the tint alone is the fallback.
  local ghostShader
  local function silhouette()
    if ghostShader == nil then
      local ok, sh = pcall(love.graphics.newShader, [[
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
          return vec4(color.rgb, Texel(tex, tc).a * color.a);
        }
      ]])
      ghostShader = (ok and sh) or false
    end
    return ghostShader or nil
  end

  -- The shape in one flat colour. A tint alone only darkens the colours.
  local function beginSilhouette()
    local shader = silhouette()
    if shader then pcall(love.graphics.setShader, shader) end
    love.graphics.setColor(C.silhouette[1], C.silhouette[2], C.silhouette[3], 1)
  end

  local function endSilhouette()
    if silhouette() then pcall(love.graphics.setShader) end
    love.graphics.setColor(1, 1, 1, 1)
  end

  function Grid:drawCell(e, x, y, cell, under)
    if cell >= FRONT_AT and e.state ~= "unknown" then
      local front = self:front(e.species)
      if front then return self:drawFront(e, front, x, y, cell / 64) end
    end
    local pic = self:pic(e.species)
    if pic and e.state == "owned" then
      love.graphics.setColor(1, 1, 1, 1)
      self:blit(pic, x, y, cell, self:frameOf(e, under))
    elseif pic and e.state == "seen" then
      beginSilhouette()
      self:blit(pic, x, y, cell, 0)
      endSilhouette()
    else
      label("?", x + cell / 2 - 3, y + cell / 2 - 7, DIM)
    end
  end

  function Grid:drawFront(e, front, x, y, scale)
    local seen = e.state ~= "owned"
    if seen then beginSilhouette() else love.graphics.setColor(1, 1, 1, 1) end
    pcall(love.graphics.draw, front.image, x, y, 0, scale, scale)
    if seen then endSilhouette() end
  end

  -- The front picture plays the cart's own animation once each time the cursor
  -- lands on a new species. False when there is none to play (FireRed and
  -- LeafGreen have no data for it), and the picture stands still.
  function Grid:animFront(e, front, cx, cy, scale)
    if common.option("anim", "all") == "off" or e.state ~= "owned" then return false end
    local okA, MonAnim = pcall(require, "src.core.game3.mon_anim")
    if not (okA and MonAnim.enabled and MonAnim.enabled()) then return false end
    local a = self.cardAnim
    if not a or a.species ~= e.species then
      local sp = e.species
      local sprite = MonAnim.newSprite(sp, { affineMode = "off", hFlip = false })
      sprite.data[0] = sp
      sprite.callback = function(playing)
        playing.data[1] = 1
        MonAnim.summary(playing, sp, false)
      end
      a = { species = sp, sprite = sprite, last = self.clock }
      self.cardAnim = a
    end
    local steps = math.min(8, math.floor((self.clock - a.last) * 60))
    for _ = 1, steps do MonAnim.step(a.sprite, true) end
    a.last = a.last + steps / 60
    local pic = MonAnim.framePic(e.species, a.sprite.frame, false) or front
    love.graphics.setColor(1, 1, 1, 1)
    MonAnim.draw(a.sprite, pic.image, cx, cy, { scale = scale })
    return true
  end

  function Grid:drawCard(card, skinned)
    local px, py = card.x + 4, card.y + 4
    if card.wide then px = card.x + math.floor((card.w - 64) / 2) end
    local tx = px + 72
    if skinned then
      nine("panel", card.x, card.y, card.w, card.h)
      if not card.wide then
        px = card.x + 7
        tx = px + 75
        nine("plate", px + 69, card.y + 5, card.w - px - 69 - 5, card.h - 10)
      end
      nine("window", px - 2, py - 2, 68, 68)
    else
      fill(card.x, card.y, card.w, card.h, C.header, 0.55)
    end
    fill(px, py, 64, 64, C.background)
    local e = self:current()
    if not e then return end
    local front = e.state ~= "unknown" and self:front(e.species) or nil
    if front then
      local ok, drawn = pcall(self.animFront, self, e, front, px + 32, py + 32, 1)
      if not (ok and drawn) then self:drawFront(e, front, px, py, 1) end
    else
      label("?", px + 29, py + 25, DIM)
    end
    local no = string.format("No.%03d", e.num)
    local name = e.state == "unknown" and "-----" or dex.name(e.species)
    local state = STATE_LABEL[e.state] or "NOT MET"
    local dim = skinned and DIM_SKIN or DIM
    if card.wide then
      local lx = card.x + (skinned and 9 or 4)
      label(no, lx, py + 70, dim)
      label(name, lx, py + 84, TEXT)
      label(state, lx, py + 98, dim)
    else
      label(no, tx, py + 6, dim)
      label(name, tx, py + 22, TEXT, false)
      label(state, tx, py + 44, dim)
    end
  end

  local function popup(frame, skinned, x, y, w, h, shade)
    fill(0, 0, frame.W, frame.H, C.background, shade)
    if skinned then return nine("panel", x, y, w, h) end
    fill(x, y, w, h, C.header)
    fill(x, y, w, 1, C.line); fill(x, y + h - 1, w, 1, C.line)
    fill(x, y, 1, h, C.line); fill(x + w - 1, y, 1, h, C.line)
  end

  -- shared with touch.lua, which has to hit the rows drawn here
  function Grid:menuRect(frame)
    local n = #self:menuRows()
    local w, h = math.min(frame.W - 16, 150), 26 + n * 18
    return math.floor((frame.W - w) / 2), math.floor((frame.H - h) / 2), w, h
  end

  function Grid:drawMenu(frame, skinned)
    local x, y, w, h = self:menuRect(frame)
    popup(frame, skinned, x, y, w, h, 0.55)
    for i, row in ipairs(self:menuRows()) do
      local ry = y + 6 + (i - 1) * 18
      if i == self.menu.row then label(">", x + 8, ry, TEXT) end
      if row == "skin" then
        local name = skin.label()
        label("SKIN", x + 18, ry, TEXT)
        label(name, x + w - measure(name) - 10, ry, DIM)
      elseif row == "type" then
        local name = self.type and dex.typeName(self.type) or "ANY"
        label("TYPE", x + 18, ry, TEXT)
        label(name, x + w - measure(name) - 10, ry, DIM)
      elseif row == "evo" then
        label("EVO LINE", x + 18, ry, TEXT)
      else
        label("WHAT'S NEW", x + 18, ry, TEXT)
      end
    end
    label("A: CHANGE   B: CLOSE", x + 10, y + h - 18, DIM)
  end

  -- The popup and, node by node, its cells: shared with touch.lua.
  function Grid:evoRects(frame)
    local n = self.evo.rows
    local cell = n > 3 and 24 or 32
    local w, h = common.evoPerRow * (cell + 4) + 20, n * (cell + 6) + 34
    local box = { x = math.floor((frame.W - w) / 2), y = math.floor((frame.H - h) / 2), w = w, h = h }
    local cells = {}
    for i, node in ipairs(self.evo.nodes) do
      cells[i] = { x = math.floor(box.x + w / 2 + node.x * (cell + 4) - cell / 2),
        y = box.y + 8 + node.y * (cell + 6), w = cell, h = cell }
      node.rect = cells[i]
    end
    return box, cells
  end

  function Grid:drawEvo(frame, skinned)
    local box, cells = self:evoRects(frame)
    popup(frame, skinned, box.x, box.y, box.w, box.h, 0.75)
    local nodes = self.evo.nodes
    love.graphics.setColor(C.line[1], C.line[2], C.line[3], 1)
    for i, node in ipairs(nodes) do
      if node.parent then
        local from, to = node.parent.rect, cells[i]
        love.graphics.line(from.x + from.w / 2, from.y + from.h, to.x + to.w / 2, to.y)
      end
    end
    for i, node in ipairs(nodes) do
      local c, under = cells[i], i == self.evo.at
      fill(c.x, c.y, c.w, c.h, under and C.picked or C.background)
      if node.state ~= "unknown" then self:drawCell(node, c.x, c.y, c.w, under) end
      if under then
        love.graphics.setColor(C.line[1], C.line[2], C.line[3], 1)
        love.graphics.rectangle("line", c.x + 0.5, c.y + 0.5, c.w - 1, c.h - 1)
      end
    end
    local at = nodes[self.evo.at]
    local y = box.y + box.h - 24
    label(at.state == "unknown" and "-----" or dex.name(at.species), box.x + 10, y, TEXT)
    local hint = #nodes > 1 and "B: CLOSE" or "NO EVOLUTIONS"
    label(hint, box.x + box.w - measure(hint) - 10, y, DIM)
  end

  function Grid:drawNews(frame, skinned)
    local page = news.pages[self.news] or news.pages[1]
    local w, h = math.min(frame.W - 16, 224), 126
    local x, y = math.floor((frame.W - w) / 2), math.floor((frame.H - h) / 2)
    popup(frame, skinned, x, y, w, h, 0.75)
    label(string.format("WHAT'S NEW %s  %d/%d", news.version, self.news, #news.pages), x + 8, y + 4, DIM)
    label(page.title, x + 8, y + 18, TEXT)
    for i, line in ipairs(page.lines) do
      label(line, x + 8, y + 22 + i * 12, TEXT)
    end
    label(self.news < #news.pages and "A: NEXT   B: CLOSE" or "A / B: CLOSE", x + 8, y + h - 16, DIM)
  end

  function Grid:drawCells(L, pageStart)
    for slot = 0, L.per - 1 do
      local e = self.entries and self.entries[pageStart + slot + 1]
      if not e then break end
      local x = L.x + (slot % L.cols) * L.cell
      local y = L.y + math.floor(slot / L.cols) * L.cell
      local under = pageStart + slot == self.index
      if L.skin then nine("cell", x, y, L.cell, L.cell) end
      if under then fill(x + 1, y + 1, L.cell - 2, L.cell - 2, C.picked) end
      self:drawCell(e, x, y, L.cell, under)
    end
  end

  function Grid:drawCursor(L, pageStart)
    local at = self.index - pageStart
    local x = L.x + (at % L.cols) * L.cell
    local y = L.y + math.floor(at / L.cols) * L.cell
    love.graphics.setColor(C.line[1], C.line[2], C.line[3], 1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, L.cell - 1, L.cell - 1)
  end

  function Grid:drawCaptions(frame, L, pageStart)
    local W, H = frame.W, frame.H
    local e = self:current()
    -- a species never met keeps its name to itself, as the cart does
    local name = (e and string.format("%03d", e.num) or "---") .. " "
      .. ((e and e.state ~= "unknown") and dex.name(e.species) or "-----")
    local counts = string.format("SEEN %03d  OWNED %03d", self.seenCount or 0, self.ownCount or 0)
    local filter = (FILTERS[self.filter] or FILTERS[1]).label
    local pages = math.max(1, math.ceil(#(self.entries or {}) / L.per))
    local where = string.format("%d/%d", math.min(pages, math.ceil(pageStart / L.per) + 1), pages)
    if self.type then where = dex.typeName(self.type) .. " " .. where end

    if not frame.full then
      label("DEX", 4, 1, TEXT)
      label(counts, W - measure(counts) - 4, 1, DIM)
      label(name, 4, H - L.foot, TEXT)
      local right = filter .. " " .. where
      label(right, W - measure(right) - 4, H - L.foot, DIM)
      return
    end
    local tx, y1, y2 = 4, 2, 15
    if L.skin then tx, y1, y2 = 13, 5, 18 end
    local dim = L.skin and DIM_SKIN or DIM
    label("DEX", tx, y1, TEXT)
    label(counts, W - measure(counts) - tx, y1, dim)
    label(name, tx, y2, TEXT)
    label(where, W - measure(where) - tx, y2, dim)
    for _, b in ipairs(L.buttons) do
      if L.skin then nine("button", b.x, b.y, b.w, b.h) else fill(b.x, b.y, b.w, b.h, C.button) end
      local text = b.text or filter
      label(text, b.x + math.floor((b.w - measure(text)) / 2), b.y + math.floor(b.h / 2) - 7, TEXT)
    end
  end

  function Grid:drawFrame(frame)
    local L = layout.grid(frame)
    local W, H = frame.W, frame.H
    fill(0, 0, W, H, C.background)
    if L.skin then
      local P = L.panel
      skin.tiled(P.x + 3, P.y + 3, P.w - 6, P.h - 6)
      nine("panel", P.x, P.y, P.w, P.h, true)
      nine("header", 0, 0, W, L.head)
    else
      fill(0, 0, W, L.head, C.header)
      fill(0, L.head - 1, W, 1, C.line)
      fill(0, H - L.foot, W, L.foot, C.footer)
    end

    local pageStart = self:first(L)
    self:drawCells(L, pageStart)
    if L.card then self:drawCard(L.card, L.skin) end
    self:drawCursor(L, pageStart)
    self:drawCaptions(frame, L, pageStart)
    if self.menu then self:drawMenu(frame, L.skin) end
    if self.evo then self:drawEvo(frame, L.skin) end
    if self.news then self:drawNews(frame, L.skin) end
    love.graphics.setColor(1, 1, 1, 1)
  end

  -- On the cart's 240x160 canvas, which FULL SCREEN covers from render.hud.
  function Grid:draw()
    if settings.fullOn() then
      return fill(0, 0, layout.frameW, layout.frameH, C.background)
    end
    self:drawFrame(layout.frame(false))
  end

  -- Over the whole window, from render.hud.
  function Grid:drawFull(vp)
    local frame = layout.frame(true, vp and vp.width, vp and vp.height)
    self.ww, self.wh = frame.ww, frame.wh
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    fill(0, 0, frame.ww, frame.wh, C.background)
    love.graphics.translate(frame.ox, frame.oy)
    love.graphics.scale(frame.k, frame.k)
    self:drawFrame(frame)
    love.graphics.pop()
  end
end
