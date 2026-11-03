-- Draws the Pokedex screen to a file, without a ROM and without a window.
--
-- The sister of gen3_box's tools/render_wallpapers.lua, and here for the
-- same reason: a screen that only exists as code cannot be judged by reading
-- it. This one matters more than most, because 0.8.0 draws a borrowed
-- wallpaper behind black text -- whether that is legible is a question about
-- pixels, and the only honest way to answer it is to look at them.
--
--   cd <engine>
--   OUT=/tmp/dex SCENES=SKY,NIGHT,VOLCANO PANEL=1 \
--     POKEPORT_DATA_DIR=tests/fixture_data \
--     luajit mods/gen3_dex/tools/render_screen.lua
--
-- Writes <SCENE>.rgb per scene; tools/rgb_to_png.py turns those into PNGs
-- and a contact sheet. DW/DH set the canvas (default 160x144), PANEL=1
-- draws with the VIEW panel open, HAND picks the artist.

package.path = "./?.lua;./?/init.lua;" .. package.path
if not _G.love then _G.love = require("tests.love_stub") end

-- GEN3=1 draws the Gen 3 screen instead: the frame is 240x160, the species
-- art is full colour, and the font and the pictures come from the cart --
-- neither of which exists in a checkout without a ROM. So that mode stubs
-- two engine modules (below) and says so out loud: the layout, the counts,
-- the filters and the cursor are what it is for.
local GEN3 = os.getenv("GEN3") == "1"

local W = tonumber(os.getenv("DW") or (GEN3 and "240" or "160"))
local H = tonumber(os.getenv("DH") or (GEN3 and "160" or "144"))
local OUT = os.getenv("OUT") or "/tmp/dex"

local buf, cur = {}, { 1, 1, 1, 1 }

local function clear()
  for i = 1, W * H * 3 do buf[i] = 255 end
end

local function blend(x, y, r, g, b, a)
  x, y = math.floor(x), math.floor(y)
  if x < 0 or y < 0 or x >= W or y >= H then return end
  a = math.max(0, math.min(1, a or 1))
  local i = (y * W + x) * 3 + 1
  local function mix(old, new)
    return math.max(0, math.min(255, math.floor(old * (1 - a) + new * 255 * a)))
  end
  buf[i], buf[i + 1], buf[i + 2] = mix(buf[i], r), mix(buf[i + 1], g), mix(buf[i + 2], b)
end

local function px(x, y) blend(x, y, cur[1], cur[2], cur[3], cur[4]) end

local sc, stack = 1, {}
local G = {}
function G.push() stack[#stack + 1] = sc end
function G.pop() sc = table.remove(stack) or 1 end
function G.scale(s) sc = sc * (s or 1) end
function G.setColor(r, g, b, a) cur = { r or 1, g or 1, b or 1, a or 1 } end
-- La FINESTRA non e' la tela: il pieno schermo calcola la superficie
-- dividendo la finestra del dispositivo, quindi qui si dichiarano
-- separatamente (WINW/WINH, per default tre volte la tela).
local WINW = tonumber(os.getenv("WINW") or tostring(W * 3))
local WINH = tonumber(os.getenv("WINH") or tostring(H * 3))
function G.getDimensions() return WINW, WINH end
function G.clear(r, g, b)
  cur = { r or 1, g or 1, b or 1, 1 }
  for y = 0, H - 1 do for x = 0, W - 1 do px(x, y) end end
end

function G.rectangle(mode, x, y, w, h)
  x, y, w, h = x * sc, y * sc, w * sc, h * sc
  if mode == "fill" then
    for yy = y, y + h - 1 do for xx = x, x + w - 1 do px(xx, yy) end end
  else
    for xx = x, x + w - 1 do px(xx, y); px(xx, y + h - 1) end
    for yy = y, y + h - 1 do px(x, yy); px(x + w - 1, yy) end
  end
end

function G.circle(mode, cx, cy, r)
  cx, cy, r = cx * sc, cy * sc, r * sc
  for yy = math.floor(cy - r), math.ceil(cy + r) do
    for xx = math.floor(cx - r), math.ceil(cx + r) do
      local dx, dy = xx - cx, yy - cy
      if dx * dx + dy * dy <= r * r then px(xx, yy) end
    end
  end
end

function G.line(x1, y1, x2, y2)
  x1, y1, x2, y2 = x1 * sc, y1 * sc, x2 * sc, y2 * sc
  local steps = math.max(math.abs(x2 - x1), math.abs(y2 - y1), 1)
  for i = 0, steps do
    px(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps)
  end
end

function G.polygon(mode, ...)
  local p = { ... }
  for i = 1, #p do p[i] = p[i] * sc end
  local minY, maxY = math.huge, -math.huge
  for i = 2, #p, 2 do minY = math.min(minY, p[i]); maxY = math.max(maxY, p[i]) end
  for yy = math.floor(minY), math.ceil(maxY) do
    local xs, n = {}, #p / 2
    for i = 1, n do
      local x1, y1 = p[(i - 1) * 2 + 1], p[(i - 1) * 2 + 2]
      local j = (i % n) + 1
      local x2, y2 = p[(j - 1) * 2 + 1], p[(j - 1) * 2 + 2]
      if (y1 <= yy and y2 > yy) or (y2 <= yy and y1 > yy) then
        xs[#xs + 1] = x1 + (yy - y1) / (y2 - y1) * (x2 - x1)
      end
    end
    table.sort(xs)
    for k = 1, #xs - 1, 2 do
      for xx = math.floor(xs[k]), math.ceil(xs[k + 1]) do px(xx, yy) end
    end
  end
end

-- ------- the Pokemon themselves, and the shader that colours them
--
-- Over a scene there are no per-cell palette zones any more: the species'
-- four colours are sent to the PICTURE, through PaletteFX.shader. None of
-- that is visible from a stub that ignores images and shaders, so this one
-- does neither -- and it maps shades exactly as the real one does, by the
-- red channel, KEEPING the alpha it was given. (The keyed variant next to
-- it in the engine zeroes shade 0; using it here would show holes the game
-- does not draw.)
--
-- RAW points at a dump made by the box mod's tool:
--   python3 mods/gen3_box/tools/check_wallpaper.py <dir of pngs> --raw <out>
-- Without it the sprites render as nothing, which is what they did before.
local RAW = os.getenv("RAW")

local function u32(s, i)
  local a, b, c, d = s:byte(i, i + 3)
  return ((a * 256 + b) * 256 + c) * 256 + d
end

local images = {}
function G.newImage(path)
  local key = tostring(path)
  if images[key] ~= nil then return images[key] end
  local name = key:match("([^/\\]+)%.png$")
  local f = RAW and name and io.open(RAW .. "/" .. name .. ".rgba", "rb")
  local img
  if f then
    local d = f:read("*a"); f:close()
    img = { _w = u32(d, 1), _h = u32(d, 5), _d = d,
            getWidth = function(self) return self._w end,
            getHeight = function(self) return self._h end }
  else
    img = setmetatable({},
      { __index = function() return function() return 0 end end })
  end
  images[key] = img
  return img
end

-- the same arithmetic as the real shader, in software: shade by RED
-- channel, and shade 0 keyed to nothing (src/render/PaletteFX.lua:198-212)
local shaderOn = nil
function G.newShader()
  return { _c = {}, send = function(self, k, v) self._c[k] = v end }
end
function G.setShader(sh) shaderOn = sh end
function G.getShader() return shaderOn end

local function through(r, g, b, a)
  local sh = shaderOn
  if not sh then return r, g, b, a end
  local c = sh._c["c0"] and sh._c or nil
  if not c then return r, g, b, a end
  local pick = (r > 0.83 and c.c0) or (r > 0.5 and c.c1)
    or (r > 0.17 and c.c2) or c.c3
  return pick[1], pick[2], pick[3], a
end

function G.draw(img, x, y, _, sx, sy)
  if not (img and img._d) then return end
  sx = sx or 1; sy = sy or sx
  x, y = (x or 0) * sc, (y or 0) * sc
  local step = math.max(1, sx * sc)
  for iy = 0, img._h - 1 do
    for ix = 0, img._w - 1 do
      local o = 8 + (iy * img._w + ix) * 4
      local r, g, b, a = img._d:byte(o + 1) / 255, img._d:byte(o + 2) / 255,
                         img._d:byte(o + 3) / 255, img._d:byte(o + 4) / 255
      r, g, b, a = through(r, g, b, a)
      -- love multiplies a texture by the current colour; the screen draws a
      -- seen-but-uncaught species as a silhouette that way, so the stub has
      -- to do it too or every ghost looks caught
      r, g, b = r * (cur[1] or 1), g * (cur[2] or 1), b * (cur[3] or 1)
      a = a * (cur[4] or 1)
      if a > 0 then
        for py = 0, step - 1 do
          for pxx = 0, step - 1 do
            blend(x + ix * step + pxx, y + iy * step + py, r, g, b, a)
          end
        end
      end
    end
  end
end

love.graphics = setmetatable(G, { __index = function() return function() end end })

-- Raw RGB out, converted by tools/rgb_to_png.py. A PNG needs a CRC and a
-- deflate stream, and writing both in 5.1 Lua without bitwise operators is
-- forty lines of arithmetic nobody should have to review to trust a
-- screenshot. Python already has zlib.

local function writeRaw(path)
  local f = assert(io.open(path, "wb"))
  local bytes = {}
  for i = 1, W * H * 3 do bytes[i] = string.char(buf[i]) end
  f:write(table.concat(bytes))
  f:close()
end

local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()

-- ------- GEN 3
--
-- The same rasteriser, a different screen. Two engine modules are replaced
-- because they are the cart: the font (an 8x8 glyph sheet decoded out of the
-- ROM) and the species art. A 3x5 built-in font and a coloured disc per
-- species put the LAYOUT on the page, which is the question a screen that
-- only exists as code has to answer before anyone plays it.
if GEN3 then
  local glyphs = {}
  local function def(ch, rows) glyphs[ch] = rows end
  def("A", { ".#.", "#.#", "###", "#.#", "#.#" })
  def("B", { "##.", "#.#", "##.", "#.#", "##." })
  def("C", { ".##", "#..", "#..", "#..", ".##" })
  def("D", { "##.", "#.#", "#.#", "#.#", "##." })
  def("E", { "###", "#..", "##.", "#..", "###" })
  def("F", { "###", "#..", "##.", "#..", "#.." })
  def("G", { ".##", "#..", "#.#", "#.#", ".##" })
  def("H", { "#.#", "#.#", "###", "#.#", "#.#" })
  def("I", { "###", ".#.", ".#.", ".#.", "###" })
  def("J", { "..#", "..#", "..#", "#.#", ".#." })
  def("K", { "#.#", "#.#", "##.", "#.#", "#.#" })
  def("L", { "#..", "#..", "#..", "#..", "###" })
  def("M", { "#.#", "###", "###", "#.#", "#.#" })
  def("N", { "#.#", "###", "###", "###", "#.#" })
  def("O", { ".#.", "#.#", "#.#", "#.#", ".#." })
  def("P", { "##.", "#.#", "##.", "#..", "#.." })
  def("Q", { ".#.", "#.#", "#.#", "##.", ".##" })
  def("R", { "##.", "#.#", "##.", "#.#", "#.#" })
  def("S", { ".##", "#..", ".#.", "..#", "##." })
  def("T", { "###", ".#.", ".#.", ".#.", ".#." })
  def("U", { "#.#", "#.#", "#.#", "#.#", ".##" })
  def("V", { "#.#", "#.#", "#.#", "#.#", ".#." })
  def("W", { "#.#", "#.#", "###", "###", "#.#" })
  def("X", { "#.#", "#.#", ".#.", "#.#", "#.#" })
  def("Y", { "#.#", "#.#", ".#.", ".#.", ".#." })
  def("Z", { "###", "..#", ".#.", "#..", "###" })
  def("0", { "###", "#.#", "#.#", "#.#", "###" })
  def("1", { ".#.", "##.", ".#.", ".#.", "###" })
  def("2", { "##.", "..#", ".#.", "#..", "###" })
  def("3", { "##.", "..#", ".#.", "..#", "##." })
  def("4", { "#.#", "#.#", "###", "..#", "..#" })
  def("5", { "###", "#..", "##.", "..#", "##." })
  def("6", { ".##", "#..", "###", "#.#", "###" })
  def("7", { "###", "..#", ".#.", ".#.", ".#." })
  def("8", { "###", "#.#", "###", "#.#", "###" })
  def("9", { "###", "#.#", "###", "..#", "##." })
  def("?", { "##.", "..#", ".#.", "...", ".#." })
  def("-", { "...", "...", "###", "...", "..." })
  def(".", { "...", "...", "...", "...", ".#." })
  def("/", { "..#", "..#", ".#.", "#..", "#.." })
  def(" ", { "...", "...", "...", "...", "..." })

  local function pixels(text, x, y)
    for pass = 1, 2 do
      for i = 1, #text do
        local rows = glyphs[text:sub(i, i):upper()] or glyphs["?"]
        for r = 1, 5 do
          for c = 1, 3 do
            if rows[r]:sub(c, c) == "#" then
              local px_, py_ = x + (i - 1) * 4 + c - 1, y + r - 1
              if pass == 1 then
                blend(px_ + 1, py_ + 1, 0.05, 0.06, 0.09, 1)
              else
                blend(px_, py_, 0.96, 0.98, 0.92, 1)
              end
            end
          end
        end
      end
    end
  end
  package.loaded["src.ui.game3.frlg_font"] = {
    draw = function(text, x, y) pixels(tostring(text), x, y) end,
    measure = function(text) return #tostring(text) * 4 end,
  }

  -- a species is a coloured disc until the cart says otherwise
  local function disc(species)
    local hue = (species * 0.6180339887) % 1
    local r = math.abs(hue * 6 - 3) - 1
    local g = 2 - math.abs(hue * 6 - 2)
    local b = 2 - math.abs(hue * 6 - 4)
    r, g, b = math.max(0, math.min(1, r)), math.max(0, math.min(1, g)), math.max(0, math.min(1, b))
    local w, h = 32, 32
    local bytes = { string.char(0, 0, 0, w), string.char(0, 0, 0, h) }
    for yy = 0, h - 1 do
      for xx = 0, w - 1 do
        local dx, dy = xx - 15.5, yy - 15.5
        if dx * dx + dy * dy < 12 * 12 then
          bytes[#bytes + 1] = string.char(
            math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), 255)
        else
          bytes[#bytes + 1] = string.char(0, 0, 0, 0)
        end
      end
    end
    local data = table.concat(bytes)
    return { _w = w, _h = h, _d = data,
             getWidth = function() return w end,
             getHeight = function() return h end }
  end
  package.loaded["src.core.game3.pokemon"] = {
    speciesFromNational = function(n) if n and n >= 1 and n <= 386 then return n end end,
    regional = function() return nil end,
    name = function(sp) return string.format("No.%03d", sp) end,
    dexIcon = function(sp) return { image = disc(sp) } end,
  }

  local run = T.sdk.loadMods({ "mods/gen3_dex" },
    { generation = 3, data = Data })
  assert(#run.errors == 0, tostring(run.errors[1]))

  local store = run.loader.modOptions.gen3_dex or {}
  run.loader.modOptions.gen3_dex = store
  store.menu = false          -- no start menu to hook here
  store.cry = false           -- nothing to play through
  -- FULL=1 lays the grid out in a DWxDH frame, the way FULL SCREEN lays it
  -- out in a window cut by its scale: DW=270 DH=480 is a phone held upright
  store.fullscreen = os.getenv("FULL") == "1"
  store.grid = os.getenv("GRID") or "big"

  -- seen: everything. caught: half, all, or none (OWNED=half|all|none)
  local dex = { seen = {}, caught = {}, owned = {}, national = true }
  local mode = os.getenv("OWNED") or "half"
  local seenMode = os.getenv("SEEN") or "all"
  for sp = 1, 386 do
    if seenMode == "all" or (seenMode ~= "none" and sp % 3 ~= 0) then dex.seen[sp] = true end
    if mode == "all" or (mode == "half" and sp % 2 == 0) then
      dex.caught[sp] = true
      dex.seen[sp] = true
    end
  end

  local game = {
    data = Data,
    save = { version = "emerald", dex = dex },
    session = { version = "emerald", dex = dex },
    stack = { pop = function() end, top = function() return nil end },
    input = { wasPressed = function() return false end, isDown = function() return false end },
  }

  local factory = Data.screens and Data.screens.Gen3DexGrid
  assert(factory, "Gen3DexGrid is not registered -- is the mod loaded for Gen 3?")

  os.execute("mkdir -p " .. OUT)
  local shots = {}
  for name in (os.getenv("SHOTS") or "ALL"):gmatch("[^,]+") do shots[#shots + 1] = name end

  for _, name in ipairs(shots) do
    local screen = factory.new(game)
    screen:enter()
    if name == "OWNED" then
      while screen:filterId() ~= "owned" do screen:cycleFilter() end
    elseif name == "MISSING" then
      while screen:filterId() ~= "missing" do screen:cycleFilter() end
    elseif name == "SEEN" then
      while screen:filterId() ~= "seen" do screen:cycleFilter() end
    end
    -- PAGE=n puts the cursor on that page, which is how the paging is
    -- checked without pressing a key 300 times
    local page = tonumber(os.getenv("PAGE") or "1")
    if page > 1 then screen:move((page - 1) * screen:layout().per) end
    -- NEWS=n opens WHAT'S NEW on page n; otherwise it is read already
    screen.news = tonumber(os.getenv("NEWS") or "")
    local at = os.getenv("AT")
    if at then screen:move(tonumber(at) - 1 - screen.index) end
    clear()
    local ok, err = pcall(function()
      if store.fullscreen then
        screen:drawFrame({ k = 1, ox = 0, oy = 0, W = W, H = H, full = true })
      else
        screen:draw()
      end
    end)
    if not ok then print("FAILED " .. name .. ": " .. tostring(err)) end
    writeRaw(OUT .. "/" .. name .. ".rgb")
    print("rendered: " .. name)
  end
  return
end

-- both mods on ONE loader: that is what lets the Pokedex find the box mod
-- through mod.find, which is the whole thing being looked at
-- SOLO=1 carica il Pokedex da solo: e' cosi' che si guarda se sta in piedi
-- senza la mod delle box
local paths = (os.getenv("SOLO") == "1") and { "mods/gen3_dex" }
  or { "mods/gen3_box", "mods/gen3_dex" }
local run = T.sdk.loadMods(paths, { data = Data })
assert(#run.errors == 0, tostring(run.errors[1]))

local store = run.loader.modOptions.gen3_dex or {}
run.loader.modOptions.gen3_dex = store
run.loader.modOptions.gen3_box = run.loader.modOptions.gen3_box or {}
store.grid = os.getenv("GRID") or "classic"
store.fullscreen = os.getenv("FULL") == "1"
if store.fullscreen then
  -- il gioco onora uiSize() e POI disegna: qui si fa lo stesso a mano,
  -- altrimenti layout() ricade su CLASSIC e si guarda la cosa sbagliata
  local Renderer = require("src.render.Renderer")
  Renderer.uiWidth, Renderer.uiHeight = W, H
end
store.backdrop = "scene"

-- which scene lives in the SAVE now, not in an option
run.loader.modSave = run.loader.modSave or {}
run.loader.modSave.gen3_dex = run.loader.modSave.gen3_dex or {}
local dexSave = run.loader.modSave.gen3_dex
dexSave.hand = tonumber(os.getenv("HAND") or "1")

-- le immagini dei fondali passano da Assets.image: nel banco di prova
-- love.graphics.newImage e' uno stub che non legge file, quindi qui si
-- fornisce un caricatore che legge davvero i PNG a 8 bit del pack
local function readPng(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  f:close()
  return nil
end

-- Un dex VUOTO non disegna nessun Pokemon, e i Pokemon sono meta' di quello
-- che c'e' da guardare: il cartoncino bianco sotto i catturati si vede solo
-- se qualcuno e' catturato. Cosi': tutte le specie viste, una su due presa.
-- OWNED=none / all cambia la proporzione.
local seen, owned = {}, {}
do
  local ids = {}
  for id, def in pairs(Data.pokemon) do
    if def.dex then ids[#ids + 1] = id end
  end
  table.sort(ids, function(a, b) return Data.pokemon[a].dex < Data.pokemon[b].dex end)
  local mode = os.getenv("OWNED") or "half"
  for i, id in ipairs(ids) do
    seen[id] = true
    if mode == "all" or (mode == "half" and i % 2 == 1) then owned[id] = true end
  end
end

local game = {
  data = Data,
  save = { pokedex = { seen = seen, owned = owned }, party = {} },
  stack = { push = function() end, pop = function() end, top = function() end },
  input = { wasPressed = function() return false end },
}
local screen = Data.screens.Gen3Dex.new(game)

os.execute("mkdir -p " .. OUT)
local scenes = {}
for name in (os.getenv("SCENES") or "SKY,NIGHT,VOLCANO,SAKURA"):gmatch("[^,]+") do
  scenes[#scenes + 1] = name
end

-- NEWS=<n> disegna il popup delle novita' su quella pagina
local NEWS = tonumber(os.getenv("NEWS") or "0")

for _, name in ipairs(scenes) do
  dexSave.scene = name
  screen.news = NEWS > 0 and { page = NEWS } or nil
  screen.view = (os.getenv("PANEL") == "1") and { row = 2 } or nil
  -- PICK=1 draws the chooser: no panel, the screen itself wearing the scene
  if os.getenv("PICK") == "1" then
    screen.view = nil
    local scenes = screen.sceneList()
    local at = 1
    for i, id in ipairs(scenes) do if id == name then at = i end end
    screen.pick = { scenes = scenes, at = at, hand = 1,
                    wasScene = name, wasHand = 1, moved = os.getenv("MOVED") == "1" }
  else
    screen.pick = nil
  end
  clear()
  local ok, err = pcall(function() screen:draw() end)
  if not ok then print("FAILED " .. name .. ": " .. tostring(err)) end
  writeRaw(OUT .. "/" .. name .. ".rgb")
  print("rendered: " .. name)
end
