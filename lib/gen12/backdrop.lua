-- What is behind the list: which scene, by whose hand, and painting it. Three
-- kinds share one list of names: scenes.lua, tiles.lua, and the box mod's
-- wallpapers when that mod is installed.
local BOX_MOD = "gen3_box"

-- pale washes, used when no scene can be drawn
local WASHES = {
  soft  = { { 236, 242, 250 }, { 214, 228, 246 }, { 190, 212, 238 } },
  paper = { { 246, 244, 236 }, { 232, 228, 214 }, { 208, 202, 182 } },
  mint  = { { 234, 248, 240 }, { 208, 238, 224 }, { 176, 220, 202 } },
  peach = { { 252, 240, 232 }, { 248, 222, 208 }, { 238, 196, 178 } },
}
local BANDS = 6

-- the box's entries that are not places
local NOT_A_PLACE = { PLAIN = true, FAVE = true }

-- How much white the cells need over a scene, solved from its DARKEST tone so
-- that black type stays readable: an average would hide the dark floor of a
-- night scene behind its bright stars.
local function veilFor(palette)
  local darkest
  for i = 1, 4 do
    local c = palette and palette[i]
    if type(c) == "table" and c[1] and c[2] and c[3] then
      local luma = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]
      darkest = math.min(darkest or 255, luma)
    end
  end
  if not darkest then return 0.5 end
  return math.max(0.15, math.min(0.82, (180 - darkest) / (255 - darkest)))
end

local function drawRuledPaper(set, w, h)
  set(2, 0.75)
  for y = 8, h, 12 do love.graphics.rectangle("fill", 0, y, w, 1) end
  set(3, 0.35)
  for x = 12, w, 12 do love.graphics.rectangle("fill", x, 0, 1, h) end
end

local function drawHills(set, w, h)
  local horizon = math.floor(h * 0.72)
  set(2, 0.7)
  for x = 0, w, 2 do
    local y = horizon
      - math.floor(6 * math.sin(x / 37))
      - math.floor(3 * math.sin(x / 13))
    love.graphics.rectangle("fill", x, y, 2, h - y)
  end
  set(3, 0.5)
  for x = 0, w, 2 do
    local y = horizon + 8
      - math.floor(5 * math.sin((x + 60) / 29))
    love.graphics.rectangle("fill", x, y, 2, h - y)
  end
  for i = 0, 23 do
    local hx = (i * 2654435761) % 4294967296
    local x = math.floor(hx / 65536) % w
    local y = math.floor(hx / 7) % math.max(1, horizon - 12)
    set(2, 0.5)
    love.graphics.rectangle("fill", x, y + 6, 2 + (i % 2), 2)
  end
end

local function drawWash(name, w, h)
  local tones = WASHES[name]
  if not tones then return end
  local function set(i, a)
    local c = tones[i]
    love.graphics.setColor(c[1] / 255, c[2] / 255, c[3] / 255, a or 1)
  end
  for i = 0, BANDS - 1 do
    set(1, 1 - i * 0.06)
    love.graphics.rectangle("fill", 0, math.floor(h * i / BANDS), w, math.ceil(h / BANDS) + 1)
  end
  if name == "paper" then drawRuledPaper(set, w, h) else drawHills(set, w, h) end
  love.graphics.setColor(1, 1, 1, 1)
end

return function(mod, self, common, scenes, tiles)
  local sceneById = {}
  for _, scene in ipairs(scenes) do sceneById[scene.id] = scene end

  -- the drift of the scenes and the animation of the pictures count on this
  self.sceneTick = 0

  -- The save is where it is chosen; an option left by an old install, from when
  -- BACKDROP was a row, still counts.
  local function backdropName()
    local saved = common.saved("backdrop")
    if type(saved) == "string" then return saved end
    local value = common.option("backdrop")
    if type(value) == "string" then return value end
    return "scene"
  end

  function self.boxHandle()
    local ok, handle = pcall(mod.find, BOX_MOD)
    if not ok then return nil end
    return handle
  end

  -- the box's exports, when it is new enough (1.15+) to paint
  local function boxPainter()
    local handle = self.boxHandle()
    local exports = handle and handle.exports
    return exports and exports.paintWallpaper and exports or nil
  end

  -- While the chooser is open the screen wears what the cursor is on.
  function self.sceneChoice()
    if self.pick then
      return self.pick.scenes[self.pick.at], self.pick.hand
    end
    local saved, hand = mod.save:get("scene"), mod.save:get("hand")
    local id = type(saved) == "string" and saved ~= "" and saved or nil
    return id, math.max(1, tonumber(hand) or 1)
  end

  -- This mod's own first, then the box's.
  function self.sceneList()
    local out, seen = {}, {}
    local function add(id)
      if not seen[id] then seen[id] = true; out[#out + 1] = id end
    end
    for _, scene in ipairs(scenes) do add(scene.id) end
    for _, tile in ipairs(tiles.list) do add(tile.id) end
    local box = boxPainter()
    for _, paper in ipairs(box and box.wallpapers or {}) do
      if not NOT_A_PLACE[paper.id] then add(paper.id) end
    end
    return out
  end

  -- Every hand on a scene, in the same order: own drawing, tiles, the box's.
  function self.handsFor(id)
    local out = {}
    if sceneById[id] then out[#out + 1] = { by = "GEN3 DEX", own = true } end
    for _, tile in ipairs(tiles.byId[id] or {}) do
      out[#out + 1] = { by = tile.by, borrowed = tile }
    end
    local box = boxPainter()
    for _, art in ipairs(box and (box.wallpaperArt or {})[id] or {}) do
      out[#out + 1] = art
    end
    return out
  end

  function self.handOf(id, hand)
    local hands = self.handsFor(id)
    return hands[math.max(1, math.min(#hands, hand))]
  end

  -- Why the chosen scene cannot be painted, as a text for the screen, or nil.
  -- A box mod before 1.15 exports its list but not its painter: without this
  -- the chooser fills with names that change nothing.
  function self.sceneTrouble()
    local id = self.sceneChoice()
    if id == nil or sceneById[id] or tiles.byId[id] then return nil end
    local handle = self.boxHandle()
    local exports = handle and handle.exports
    if not (exports and exports.wallpapers and exports.wallpapers[1]) then
      return "NEEDS GEN3 BOX"
    end
    if not exports.paintWallpaper then return "NEEDS BOX 1.15+" end
    return nil
  end

  function self.backdropLabel()
    if backdropName() ~= "scene" then return "OFF" end
    local trouble = self.sceneTrouble()
    if trouble then return trouble end
    local id, hand = self.sceneChoice()
    local chosen = self.handOf(id, hand)
    return (id or "-") .. ((chosen and chosen.by) and (" " .. chosen.by) or "")
  end

  -- Whether a scene will be painted this frame. The palette zones and the cells
  -- ask before anything is drawn.
  function self.sceneIsDrawn()
    if backdropName() ~= "scene" then return false end
    local id, hand = self.sceneChoice()
    if id == nil then return true end
    local chosen = self.handOf(id, hand)
    if chosen and (chosen.own or chosen.borrowed) then return true end
    return boxPainter() ~= nil
  end

  local function paintBox(id, hand, w, h)
    local box = boxPainter()
    if not (box and box.wallpapers) then return false end
    -- a scene the box no longer has falls back to its first place
    local paper, first
    for _, candidate in ipairs(box.wallpapers) do
      if candidate.id == id then paper = candidate end
      if not first and not NOT_A_PLACE[candidate.id] then first = candidate end
    end
    paper = paper or first
    if not paper then return false end
    -- `hand` counts this mod's hands first
    local styles = (box.wallpaperArt or {})[id] or {}
    local ahead = (sceneById[id] and 1 or 0) + #(tiles.byId[id] or {})
    local style = styles[math.max(1, math.min(#styles, hand - ahead))]
    if not pcall(box.paintWallpaper, paper, w, h, style, self.sceneTick) then return false end
    self.sceneVeil = veilFor((style and style.palette) or paper.palette)
    return true
  end

  local function paintScene(w, h)
    local id, hand = self.sceneChoice()
    id = id or scenes[1].id
    local chosen = self.handOf(id, hand)
    if chosen and chosen.own then
      local scene = sceneById[id]
      if not pcall(scene.draw, w, h, self.sceneTick, scene.palette) then return false end
      self.sceneVeil = veilFor(scene.palette)
      return true
    end
    if chosen and chosen.borrowed then
      if not tiles.draw(chosen.borrowed, w, h, self.sceneTick) then return false end
      self.sceneVeil = chosen.borrowed.veil or 0.2
      return true
    end
    return paintBox(id, hand, w, h)
  end

  function self.drawBackdrop(w, h)
    local name = backdropName()
    if name == "scene" then
      if paintScene(w, h) then return end
      name = "soft"
    end
    drawWash(name, w, h)
  end
end
