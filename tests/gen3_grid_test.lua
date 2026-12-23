-- Standalone: luajit mods/gen3_dex/tests/gen3_grid_test.lua
--
-- The Gen 3 half of the suite. It loads the SAME entry file with
-- `generation = 3`, which is how the loader knows to hand the mod a Gen 3
-- boot (tests/modkit/sdk.lua), and then drives the screen the cart would
-- push: enter, poll input, draw.
--
-- What is under test is the part that cannot be read off the source: that
-- the screen registers where the Gen 3 bridge looks for it, that the dex it
-- shows is the CART's seen/caught state and not a copy, that the filters
-- count what they claim, and that the start menu's POKeDEX row really opens
-- this grid. The colours and the art are the tester's job
-- (tools/render_screen.lua), not this file's.
package.path = "./?.lua;./?/init.lua;" .. package.path
if not _G.love then _G.love = require("tests.love_stub") end

local T = require("tests.modkit")
local Runtime = require("src.mods.Runtime")

local DIR = os.getenv("GEN3_DEX_DIR") or "mods/gen3_dex"

-- Gen 3 is a claim in the manifest (`games`), and a mod that does not claim
-- it is never loaded on a Ruby/Sapphire/Emerald/FireRed boot at all. Assert
-- the claim, not just the load: a missing claim is a silent no-op for every
-- player on Gen 3.
local function manifestGames()
  local f = io.open(DIR .. "/manifest.json", "rb")
  if not f then return nil end
  local body = f:read("*a"); f:close()
  local games = body:match('"games"%s*:%s*%[(.-)%]')
  return games
end
local games = manifestGames()
if games then
  T.check(games:find('"gen3"', 1, true) ~= nil, "the manifest claims Gen 3")
end

local run = T.sdk.loadMod(DIR, { generation = 3, data = T.sdk.gen3Data() })
T.eq(#run.errors, 0, "loads on Gen 3 with no boot errors ("
  .. tostring(run.errors[1]) .. ")")
-- `state`, not only `#errors`: a mod that fails its games gate is skipped
-- without raising, and `#errors == 0` is true and meaningless for it.
T.eq(run.mod and run.mod.state, "loaded",
  "runs on Gen 3 (" .. tostring(run.mod and run.mod.skipReason) .. ")")

-- ------- the screen, where the bridge looks for it
--
-- src/ui/game3/mod_ui.lua:113-122 refuses an id that is not in
-- `game.data.screens`, so registration is the whole permission slip.
local factory = run.data.screens and run.data.screens.Gen3DexGrid
T.check(factory ~= nil, "Gen3DexGrid is registered in content.screens")

local loader = run.loader
loader.modOptions = loader.modOptions or {}
loader.modOptions.gen3_dex = loader.modOptions.gen3_dex or {}
local store = loader.modOptions.gen3_dex

-- ------- a fake game
--
-- `game.input` is the only input a Gen 3 mod screen has: the adapter's
-- handleInput is empty (src/ui/game3/mod_ui.lua:26), so the screen polls.
local pressed, down = {}, {}
local pops = 0
local function fakeGame(dex, version)
  dex = dex or { seen = {}, caught = {}, owned = {} }
  return {
    data = run.data,
    save = { version = version or "firered", dex = dex },
    session = { version = version or "firered", dex = dex },
    stack = {
      pop = function() pops = pops + 1 end,
      top = function() return nil end,
    },
    input = {
      wasPressed = function(_, k) return pressed[k] == true end,
      isDown = function(_, k) return down[k] == true end,
    },
  }
end
local function press(k) pressed = {}; pressed[k] = true end
local function hold(k) down = {}; down[k] = true end
local function release() pressed = {}; down = {} end

local function screenWith(dex, version)
  local g = fakeGame(dex, version)
  local s = factory.new(g)
  if s.enter then s:enter() end
  return s, g
end

loader.modSave = loader.modSave or {}
loader.modSave.gen3_dex = loader.modSave.gen3_dex or {}
local saved = loader.modSave.gen3_dex

-- ------- WHAT'S NEW, Gen 3's own
--
-- Once per version, on the first open; its own "seen" key, apart from the
-- Gen 1/2 one, so neither generation marks the other's read.
do
  saved.newsSeen3 = nil
  local s = screenWith(nil)
  T.eq(s.news, 1, "the first open shows WHAT'S NEW")
  press("right"); s:update(0); release()
  T.eq(s.index, 0, "and WHAT'S NEW owns the keys while it is up")
  T.eq(s.news, 2, "RIGHT turns its page")
  press("b"); s:update(0); release()
  T.eq(s.news, nil, "B closes it")
  T.eq(pops, 0, "without closing the grid under it")
  T.check(saved.newsSeen3 ~= nil, "and marks it read in the mod's save (newsSeen3)")
  T.eq(saved.newsSeen, nil, "never in the Gen 1/2 key")
  local again = screenWith(nil)
  T.eq(again.news, nil, "the next open goes straight to the grid")
  press("start"); again:update(0); release()
  T.check(again.menu ~= nil, "START opens the screen's menu")
  press("down"); again:update(0); release()
  press("a"); again:update(0); release()
  T.eq(again.news, 1, "and its WHAT'S NEW opens it again on purpose")
  T.eq(again.menu, nil, "in place of the menu")
  for _ = 1, 10 do press("a"); again:update(0); release() end
  T.eq(again.news, nil, "A through the last page closes it")

  -- SKIN, on the screen: it changes on the spot, it is kept in the save, and
  -- it goes round to PLAIN and back
  saved.skin3 = nil
  press("start"); again:update(0); release()
  press("right"); again:update(0); release()
  T.eq(saved.skin3, "crimson", "RIGHT on SKIN is the next skin, kept in the mod's save")
  T.check(again.index == 0, "and the grid behind has not moved")
  press("left"); again:update(0); release()
  T.eq(saved.skin3, "teal", "LEFT goes back")
  press("left"); again:update(0); release()
  T.eq(saved.skin3, "plain", "and round to PLAIN")
  press("b"); again:update(0); release()
  T.eq(again.menu, nil, "B closes the menu")
  T.eq(pops, 0, "and not the grid")
  saved.skin3 = nil
end

-- ------- FIRST FILTER is the filter the grid opens on
do
  store.first = "missing"
  local s = screenWith(nil)
  T.eq(s:filterId(), "missing", "FIRST FILTER MISSING opens on MISSING")
  store.first = nil
  local d = screenWith(nil)
  T.eq(d:filterId(), "all", "and its default is ALL")
end

-- ------- it opens, and it counts what the cart counted

do
  local dex = { seen = { [4] = true, [16] = true }, caught = { [4] = true }, owned = {} }
  local s = screenWith(dex)
  T.check(#s.all > 100, "eleven dozen species at least (" .. #s.all .. ")")
  T.eq(s.ownCount, 1, "one owned, from the cart's own dex")
  T.eq(s.seenCount, 2, "two seen, owned included")
  T.eq(#s.entries, #s.all, "ALL is every species, caught or not")
end

-- A save with no dex at all is a save nobody has read: an empty grid, not a
-- crash. (The cart writes `save.dex` on a new game,
-- src/core/game3/save_schema_firered.lua:230, but an imported .sav need not.)
do
  local ok, s = pcall(screenWith, nil)
  T.check(ok, "a save with no dex still opens (" .. tostring(not ok and s or "") .. ")")
  T.eq(s and s.ownCount, 0, "and owns nothing")
end

-- ------- the filters filter, and the counts do not move

do
  local dex = { seen = { [4] = true, [16] = true, [29] = true }, caught = { [4] = true }, owned = {} }
  local s = screenWith(dex)
  local function ids()
    local t = {}
    for _, e in ipairs(s.entries) do t[#t + 1] = string.format("%03d", e.num) end
    return table.concat(t, ",")
  end

  s:cycleFilter()                       -- OWNED
  T.eq(s:filterId(), "owned", "SELECT steps to OWNED")
  T.eq(#s.entries, 1, "one owned entry")
  T.eq(ids(), "004", "and it is the one caught")

  s:cycleFilter()                       -- MISSING
  T.eq(#s.entries, #s.all - 1, "MISSING is everything but the caught ones")
  for _, e in ipairs(s.entries) do
    T.check(e.state ~= "owned", "MISSING holds no owned species")
    break
  end

  s:cycleFilter()                       -- SEEN ONLY
  T.eq(#s.entries, 2, "SEEN ONLY is what was met and not taken")
  for _, e in ipairs(s.entries) do
    T.check(e.state == "seen", "SEEN ONLY holds seen-but-uncaught species")
  end

  s:cycleFilter()                       -- back to ALL
  T.eq(s:filterId(), "all", "and back round to ALL")
  T.eq(#s.entries, #s.all, "with the whole dex again")
end

-- ------- the cursor
--
-- A grid is rows of ten. DOWN has to be ten, or the cursor is a list with a
-- pretty picture behind it.

do
  local s = screenWith(nil)
  T.eq(s.index, 0, "it opens on the first cell")
  s:move(1); T.eq(s.index, 1, "RIGHT moves one")
  s:move(-1); T.eq(s.index, 0, "LEFT moves back")
  s:move(-1); T.eq(s.index, 0, "and clamps at the start")
  s:move(10); T.eq(s.index, 10, "DOWN is a whole row")
  s:move(-10); T.eq(s.index, 0, "UP is a whole row back")
  s:move(#s.entries + 5); T.eq(s.index, #s.entries - 1, "and clamps at the end")
end

-- ------- the keys, through the same poll the engine ticks

do
  local s, g = screenWith({ seen = { [4] = true }, caught = { [4] = true }, owned = {} })
  press("right"); s:update(0); release()
  T.eq(s.index, 1, "RIGHT pressed is RIGHT taken")

  press("select"); s:update(0); release()
  T.eq(s:filterId(), "owned", "SELECT steps the filter")

  press("a")
  -- the cart's Pokedex is not booted here (no cart art, no profile session),
  -- so this must be a refusal that costs nothing, not a crash
  local ok, err = pcall(function() s:update(0) end)
  release()
  T.check(ok, "A on a species does not throw (" .. tostring(err) .. ")")

  press("b"); s:update(0); release()
  T.eq(pops, 1, "B leaves, through the screen's own stack")
end

-- held directions repeat: a 386-species grid walked one press at a time is a
-- grid nobody uses
do
  local s = screenWith(nil)
  press("right"); s:update(1 / 60); release()
  local afterOne = s.index
  hold("right")
  s:update(1 / 60)
  s:update(1 / 60)
  T.eq(s.index, afterOne, "a held key does not repeat instantly")
  for _ = 1, 120 do s:update(1 / 60) end
  T.check(s.index > afterOne, "but it does repeat once held (" .. s.index .. ")")
  release()
end

-- ------- A opens the CART's Pokedex on the species
--
-- What is asserted is the call and the species, through a stand-in for
-- src/ui/game3/screens: whether FireRed really lands on the entry page is a
-- question about the cart, not about this mod, and the field writes are
-- guarded for exactly that reason.
do
  local realScreens = package.loaded["src.ui.game3.screens"]
  local poke = {
    selectedSpecies = 1, mode = "kanto", currentOrder = "numerical_kanto",
    screen = "mode_select", page = "list", dataPage = 1,
  }
  poke.show = function(_, opts) poke.shown = opts or {} end
  package.loaded["src.ui.game3.screens"] = { get = function() return poke end }

  local s = screenWith({ seen = { [4] = true, [5] = true }, caught = { [4] = true }, owned = {} })
  local audio = package.loaded["src.core.game3.audio"]
  local cries = {}
  package.loaded["src.core.game3.audio"] = {
    playCry = function(species) cries[#cries + 1] = species end,
  }
  local function at(state)
    for i, e in ipairs(s.entries) do
      if e.state == state then s.index = i - 1; return e end
    end
  end
  T.check(at("unknown") ~= nil, "the list has a species never met")
  s:announce()
  s:openEntry()
  T.eq(#cries, 0, "a species never met does not cry")
  T.eq(poke.screen, "mode_select", "nor has a page: the cart's own menu stays")
  local entry = at("owned")
  s:announce()
  T.eq(cries[1], entry.species, "a caught one cries")
  package.loaded["src.core.game3.audio"] = audio
  poke.shown = nil
  s:openEntry()
  package.loaded["src.ui.game3.screens"] = realScreens

  T.check(poke.shown ~= nil, "A pushes the cart's own Pokedex")
  T.eq(poke.screen, "data", "on the species' page")
  T.eq(poke.selectedSpecies, entry.species, "with that species selected")
end

-- ------- the ways in
--
-- On Gen 3 the start-menu row carries the cart's own `onSelect`
-- (src/ui/game3/start_menu.lua:262), so REPLACE DEX is a wrap. The push is
-- asserted through the bridge, which is the object an api 3 mod would be
-- handed and the only one that can put a screen on Gen 3's stack.

do
  local realBridge = package.loaded["src.ui.game3.mod_ui"]
  local pushed
  package.loaded["src.ui.game3.mod_ui"] = {
    push = function(_, id) pushed = id; return true end,
  }

  local vanillaRan = false
  local function rows()
    return {
      { id = "pokedex", label = "POKEDEX",
        onSelect = function() vanillaRan = true end },
      { id = "pokemon", label = "POKEMON" },
      { id = "save", label = "SAVE" },
    }
  end

  store.replace = true
  local out = Runtime.call("ui.start_menu.items", function(_, i) return i end, fakeGame(), rows())
  local dexRow
  for _, r in ipairs(out) do if r.id == "pokedex" then dexRow = r end end
  T.check(dexRow ~= nil, "the POKeDEX row is still there")
  T.check(type(dexRow.onSelect) == "function", "and it has something to do")
  dexRow.onSelect(fakeGame(), {})
  T.eq(pushed, "Gen3DexGrid", "which is this grid")
  T.check(not vanillaRan, "and not the cart's list")

  -- the cart's own dispatch is the fallback: a push that fails must not turn
  -- the POKeDEX row into a dead one
  pushed, vanillaRan = nil, false
  package.loaded["src.ui.game3.mod_ui"] = { push = function() return false end }
  local out2 = Runtime.call("ui.start_menu.items", function(_, i) return i end, fakeGame(), rows())
  for _, r in ipairs(out2) do
    if r.id == "pokedex" then r.onSelect(fakeGame(), {}) end
  end
  T.check(vanillaRan, "a failed push leaves the cart's Pokedex reachable")

  -- REPLACE DEX off: the grid gets a row of its own, and POKeDEX is untouched
  pushed, vanillaRan = false, false
  package.loaded["src.ui.game3.mod_ui"] = { push = function(_, id) pushed = id; return true end }
  store.replace = false
  local out3 = Runtime.call("ui.start_menu.items", function(_, i) return i end, fakeGame(), rows())
  local gridRow
  for _, r in ipairs(out3) do if r.label == "DEX GRID" then gridRow = r end end
  T.check(gridRow ~= nil, "REPLACE DEX off adds DEX GRID")
  T.check(type(gridRow.onSelect) == "function", "with a way to open it")
  gridRow.onSelect(fakeGame(), {})
  T.eq(pushed, "Gen3DexGrid", "which pushes this grid")
  for _, r in ipairs(out3) do
    if r.id == "pokedex" then r.onSelect(fakeGame(), {}) end
  end
  T.check(vanillaRan, "and the cart's POKeDEX row still opens the cart's Pokedex")

  -- no Pokedex row, no grid: the row appears only once Oak has handed one over
  store.replace = true
  local out4 = Runtime.call("ui.start_menu.items", function(_, i) return i end,
    fakeGame(), { { id = "pokemon", label = "POKEMON" }, { id = "save", label = "SAVE" } })
  T.eq(#out4, 2, "without the POKeDEX row the menu is untouched")

  -- a translated label still finds the row, because the id is the id
  local out5 = Runtime.call("ui.start_menu.items", function(_, i) return i end, fakeGame(),
    { { id = "pokedex", label = "POKEDEX" } })
  T.check(type(out5[1].onSelect) == "function", "the row is matched on its id")

  package.loaded["src.ui.game3.mod_ui"] = realBridge
  store.replace = true
end

-- ------- FULL SCREEN, GRID and the frame
--
-- FULL SCREEN lays the grid out in the window cut by a whole scale, so a
-- phone held upright gets a tall grid and a desktop a wide one. With it off,
-- the cart's 240x160.
do
  local s = screenWith(nil)
  store.fullscreen = false
  store.grid = "big"
  local L = s:layout()
  T.eq(L.cols .. "x" .. L.rows, "7x4", "FULL SCREEN off, BIG: 7x4 in the cart's 240x160")
  store.grid = "classic"
  L = s:layout()
  T.eq(L.cols .. "x" .. L.rows, "10x5", "FULL SCREEN off, CLASSIC: 10x5")

  store.fullscreen = nil -- the default
  store.grid = nil
  s.ww, s.wh = 540, 960
  local f = s:frame()
  T.check(f.full, "FULL SCREEN is on by default")
  T.eq(f.k, 2, "a 540x960 phone is cut at scale 2")
  L = s:layout()
  T.eq(L.cell, 32, "GRID is BIG by default")
  T.check(L.rows > L.cols, "upright, the grid is tall (" .. L.cols .. "x" .. L.rows .. ")")
  T.check(L.per > 50, "and holds more than the small frame (" .. L.per .. ")")
  T.check(L.buttons and #L.buttons == 4, "with PAGE, FILTER and CLOSE buttons")

  s.ww, s.wh = 1280, 960
  L = s:layout()
  T.check(L.cols > L.rows, "on a desktop the grid is wide (" .. L.cols .. "x" .. L.rows .. ")")

  -- DOWN is a whole row of whatever the layout is
  s.index = 0
  press("down"); s:update(0); release()
  T.eq(s.index, L.cols, "DOWN moves one row of the full-screen grid")
  s.index = 0
  press("r"); s:update(0); release()
  T.eq(s.index, L.per, "R moves one page of it")
  s.ww, s.wh = nil, nil
end

-- ------- on top of the cart's stack: hud, pad, touch, wheel
--
-- What is on top is the cart's stack saying so (src/ui/game3/stack.lua), so
-- the grid is pushed there the way the bridge pushes it.
do
  local Stack3 = require("src.ui.game3.stack")
  local realScreens = package.loaded["src.ui.game3.screens"]
  local poke = { selectedSpecies = 1 }
  poke.show = function() poke.shown = true end
  package.loaded["src.ui.game3.screens"] = { get = function() return poke end }

  local s, g = screenWith({ seen = { [4] = true }, caught = { [4] = true }, owned = {} })
  s:closeNews()
  pops = 0
  Stack3.push("gen3_dex_test", { state = s })

  local tc = { enabled = true, reset = function() end }
  g.touchControls = tc
  local vp = { width = 540, height = 960 }
  local function hud() return Runtime.call("render.hud", function() end, g, vp) end

  store.fullscreen, store.touch = nil, nil
  local ok, err = pcall(hud)
  T.check(ok, "the full-screen hud draws (" .. tostring(err) .. ")")
  T.eq(tc.enabled, false, "FULL SCREEN with TOUCH hides the on-screen pad")
  T.eq(s.ww, 540, "and lays out from the window it was handed")

  store.touch = false
  hud()
  T.eq(tc.enabled, true, "TOUCH off puts the pad back: a phone needs a way out")
  store.touch = nil
  hud()
  T.eq(tc.enabled, false, "TOUCH on hides it again")

  -- a tap on a cell points, a second tap opens the cart's Pokedex
  local f = s:frame()
  local L = s:layout()
  local function at(fx, fy, phase)
    return { phase = phase, gameX = f.ox + fx * f.k, gameY = f.oy + fy * f.k, id = 1 }
  end
  local function tap(fx, fy)
    Runtime.call("input.pointer", function() return false end, g, at(fx, fy, "pressed"))
    return Runtime.call("input.pointer", function() return false end, g, at(fx, fy, "released"))
  end
  local cx, cy = L.x + L.cell * 2 + 4, L.y + 4
  T.check(tap(cx, cy), "a tap on the grid is taken")
  T.eq(s.index, 2, "and points at the cell it landed on")
  T.check(not poke.shown, "the first tap only points")
  tap(cx, cy)
  T.check(poke.shown, "a second tap on the same cell opens the cart's Pokedex")
  T.check(s.away, "and the grid knows it left")
  s:update(0)
  T.eq(s.away, nil, "it reads the dex again when it is back on top")

  -- a drag follows the finger, a row per cell, while the finger is still down
  s.index, s.top = 0, 0
  poke.shown = nil
  Runtime.call("input.pointer", function() return false end, g, at(100, 200, "pressed"))
  Runtime.call("input.pointer", function() return false end, g, at(100, 180, "moved"))
  T.eq(s.top, 0, "a short drag has not scrolled yet")
  Runtime.call("input.pointer", function() return false end, g, at(100, 136, "moved"))
  T.eq(s.top, 2 * L.cols, "two cells of drag up is two rows, before letting go")
  T.eq(s.index, 2 * L.cols, "and the cursor is carried along, in its column")
  Runtime.call("input.pointer", function() return false end, g, at(100, 136, "released"))
  T.check(not poke.shown, "letting go of a drag is not a tap")
  Runtime.call("input.pointer", function() return false end, g, at(100, 100, "pressed"))
  Runtime.call("input.pointer", function() return false end, g, at(100, 132, "moved"))
  Runtime.call("input.pointer", function() return false end, g, at(100, 132, "released"))
  T.eq(s.top, L.cols, "a drag down scrolls back")
  for _ = 1, 2 do
    Runtime.call("input.pointer", function() return false end, g, at(100, 100, "pressed"))
    Runtime.call("input.pointer", function() return false end, g, at(100, 200, "moved"))
    Runtime.call("input.pointer", function() return false end, g, at(100, 200, "released"))
  end
  T.eq(s.top, 0, "and stops at the top")
  for _ = 1, 40 do
    Runtime.call("input.pointer", function() return false end, g, at(100, 300, "pressed"))
    Runtime.call("input.pointer", function() return false end, g, at(100, 100, "moved"))
    Runtime.call("input.pointer", function() return false end, g, at(100, 100, "released"))
  end
  T.eq(s.top, s:maxFirst(L), "and at the bottom")
  T.check(s.index >= s.top and s.index < s.top + L.per, "with the cursor on screen")
  s.index, s.top = 0, 0

  -- the wheel steps the zoom, through the save, and it sticks
  Runtime.call("input.wheel", function() return false end, g, -1)
  T.eq(saved.zoom3, 24, "wheel down is CLASSIC's 24, kept in the mod's save")
  T.eq(s:layout().cell, 24, "and the grid is CLASSIC")
  Runtime.call("input.wheel", function() return false end, g, 1)
  T.eq(s:layout().cell, 32, "wheel up is BIG again")
  Runtime.call("input.wheel", function() return false end, g, 1)
  T.eq(s:layout().cell, 64, "one more: the cart's own Pokedex picture, at scale 1")
  Runtime.call("input.wheel", function() return false end, g, 1)
  T.eq(s:layout().cell, 128, "and at scale 2")
  Runtime.call("input.wheel", function() return false end, g, 1)
  T.eq(s:layout().cell, 128, "and no further")
  local okZ, errZ = pcall(hud)
  T.check(okZ, "the zoomed-in grid draws (" .. tostring(errZ) .. ")")
  -- the card: a tap on it opens the species
  local Lc = s:layout()
  T.check(Lc.card ~= nil, "upright, the DATA CARD is a band")
  poke.shown = nil
  tap(Lc.card.x + 10, Lc.card.y + 10)
  T.check(poke.shown, "a tap on the card opens the cart's Pokedex")
  s:update(0)
  saved.zoom3 = 32

  -- the footer: FILTER and CLOSE are buttons, because the pad is hidden
  L = s:layout()
  local function button(id) for _, b in ipairs(L.buttons) do if b.id == id then return b end end end
  local fb = button("filter")
  tap(fb.x + 2, fb.y + 2)
  T.eq(s:filterId(), "owned", "FILTER steps the filter")
  local cb = button("close")
  tap(cb.x + 2, cb.y + 2)
  T.eq(pops, 1, "CLOSE closes the grid")

  -- not on top: the cart's Pokedex above it gets the window and the fingers
  Stack3.push("pokedex", { state = {} })
  local idx = s.index
  T.eq(tap(cx + L.cell, cy), false, "a finger over the cart's Pokedex is the cart's")
  T.eq(s.index, idx, "and moves nothing here")
  -- and a drag on it is the d-pad, through mod.input
  local tapped = {}
  g.input.sourcePress = function(_, btn) tapped[#tapped + 1] = btn end
  g.input.sourceRelease = function() end
  local function win(fx, fy, phase) return { phase = phase, gameX = fx, gameY = fy, id = 7 } end
  local w1, h1 = 540, 960
  local Display = require("src.core.game3.display")
  local sc, dox, doy = Display.fit(w1, h1)
  if sc then
    local cx0, cy0 = dox + 120 * sc, doy + 100 * sc
    Runtime.call("input.pointer", function() return false end, g, win(cx0, cy0, "pressed"))
    Runtime.call("input.pointer", function() return false end, g, win(cx0, cy0 - 20 * sc, "moved"))
    T.eq(tapped[1], "down", "dragging the cart's list up is DOWN")
    Runtime.call("input.pointer", function() return false end, g, win(cx0, cy0, "moved"))
    T.eq(tapped[2], "up", "and back is UP")
    T.eq(Runtime.call("input.pointer", function() return false end, g, win(cx0, cy0, "released")), true,
      "letting go of that drag is no tap on the cart")
  end
  hud()
  T.eq(tc.enabled, true, "and the pad is back for the cart's screen")
  Stack3.pop("pokedex")

  -- a finger lifted over another screen is gone: left behind, it would make
  -- every later tap the second finger of a pinch
  do
    local function finger(id, phase, fx, fy)
      local ev = at(fx, fy, phase)
      ev.id = id
      return Runtime.call("input.pointer", function() return false end, g, ev)
    end
    s.open = true -- CLOSE and FILTER were tapped above
    s:applyFilter(1)
    s.index, s.top = 0, 0
    L = s:layout()
    local x, y = L.x + L.cell + 4, L.y + 4
    finger("first", "pressed", x, y)
    Stack3.push("pokedex", { state = {} })
    finger("first", "released", x, y)
    Stack3.pop("pokedex")
    finger("second", "pressed", x, y)
    finger("second", "released", x, y)
    T.eq(s.index, 1, "the next tap is still a tap")
  end

  -- FULL SCREEN off: no window, no hidden pad
  store.fullscreen = false
  hud()
  T.eq(tc.enabled, true, "FULL SCREEN off leaves the pad alone")
  local okD, errD = pcall(function() s:draw() end)
  T.check(okD, "and the small grid draws (" .. tostring(errD) .. ")")
  store.fullscreen = nil

  Stack3.pop("gen3_dex_test")
  hud()
  T.eq(tc.enabled, true, "the grid gone, the pad is as it was")
  package.loaded["src.ui.game3.screens"] = realScreens
  saved.zoom3 = nil
end

-- ------- the DATA CARD: where it goes, and that it can go
do
  local s = screenWith(nil)
  store.fullscreen = nil
  s.ww, s.wh = 540, 960
  local L = s:layout()
  T.check(L.card and L.card.w == s:frame().W, "upright, the card spans the frame")
  T.check(L.y >= L.card.y + L.card.h, "and the grid starts under it")
  s.ww, s.wh = 1280, 960
  L = s:layout()
  T.check(L.card and L.card.h > L.card.w, "wide, the card is a column")
  T.check(L.x >= L.card.w, "and the grid sits beside it")
  store.card = false
  L = s:layout()
  T.eq(L.card, nil, "DATA CARD off: no card")
  T.eq(L.x < 40, true, "and the grid has its room")
  store.card = nil
  store.fullscreen = false
  T.eq(s:layout().card, nil, "the cart's 240x160 has no card")
  store.fullscreen = nil
  s.ww, s.wh = nil, nil
end

-- ------- ANIMATE: caught Pokemon step their two icon frames
do
  local s = screenWith(nil)
  local owned, seen = { state = "owned" }, { state = "seen" }
  s.clock = 10 / 60
  store.anim = nil
  T.eq(s:frameOf(owned, false), 1, "ANIMATE ALL (default) steps every caught species")
  T.eq(s:frameOf(seen, true), 0, "a seen one stays still")
  store.anim = "one"
  T.eq(s:frameOf(owned, false), 0, "ONE leaves the rest still")
  T.eq(s:frameOf(owned, true), 1, "and steps the one under the cursor")
  store.anim = "off"
  T.eq(s:frameOf(owned, true), 0, "OFF steps none")
  store.anim = nil
end

-- ------- drawing runs, with no cart art
--
-- The suite has no ROM and therefore no species pictures; the screen has to
-- survive that (a headless draw is exactly what the modkit does when it packs
-- the mod) and still put its frame and its text down.
do
  local s = screenWith({ seen = { [4] = true }, caught = { [4] = true }, owned = {} })
  local ok, err = pcall(function() s:draw() end)
  T.check(ok, "draw runs without cart art (" .. tostring(err) .. ")")
end

-- ------- TYPE, on FireRed and LeafGreen
--
-- 4 and 5 are FIRE (10), 16 NORMAL and FLYING (0, 2), 29 POISON (3).
local Pokemon3 = require("src.core.game3.pokemon")
local GameVersion = require("src.core.GameVersion")
local realTypes = Pokemon3.types
local TYPES = { [4] = { 10, 10 }, [5] = { 10, 10 }, [16] = { 0, 2 }, [29] = { 3, 3 } }
Pokemon3.types = function(species) return TYPES[species] or { 11, 11 } end

local function species(s)
  local out = {}
  for i, e in ipairs(s.entries) do out[i] = e.species end
  return table.concat(out, " ")
end
local function schemaHas(r, key)
  for _, row in ipairs(r.loader.optionSchemas.gen3_dex) do
    if row.key == key then return row end
  end
  return nil
end
local function hasRow(s, name)
  for i, row in ipairs(s:menuRows()) do if row == name then return i end end
  return nil
end

do
  store.fullscreen = nil
  saved.skin3 = "plain" -- the love stub's quads have no setViewport
  local s = screenWith({ seen = { [4] = true, [5] = true, [16] = true }, caught = { [4] = true } })
  local wheel = s:types()
  T.eq(#wheel, 3, "the TYPE wheel has the types met: FIRE, NORMAL, FLYING")
  T.check(schemaHas(run, "types").default == true, "TYPE FILTER ships on")

  -- through the keys, on the menu
  s.index = 40
  press("start"); s:update(0); release()
  s.menu.row = hasRow(s, "type")
  for _ = 1, 4 do
    press("right"); s:update(0); release()
    if s.type == 10 then break end
  end
  T.eq(species(s), "4 5", "FIRE lists the FIRE species met")
  T.eq(s.index, 0, "from the first cell")
  press("b"); s:update(0); release()
  s:cycleFilter()
  T.eq(species(s), "4", "with OWNED, the caught one")
  s:cycleFilter()
  T.eq(species(s), "5", "with MISSING, only the one met")
  s:setType(11)
  T.eq(#s.entries, 0, "a type nobody met has is an empty list, not a spoiler")
  for _, k in ipairs({ "left", "right", "up", "down", "l", "r", "a" }) do
    press(k); s:update(0); release()
    T.eq(s.index, 0, k .. " on an empty list moves nothing")
  end
  T.eq(s:first(s:layout()), 0, "and the page is the first")
  s:scroll(3)
  T.check(not s:tap(s:layout().x + 4, s:layout().y + 4), "a tap finds no cell")
  local ok, err = pcall(s.drawFrame, s, s:frame())
  T.check(ok, "and it draws (" .. tostring(err) .. ")")

  store.types = false
  s:update(0)
  T.eq(s.type, nil, "TYPE FILTER off drops the type in use")
  T.eq(hasRow(s, "type"), nil, "and the menu's row")
  T.eq(#s.entries, #s.all - 1, "MISSING is whole again")
  store.types = nil
  T.check(hasRow(s, "type") ~= nil, "by default the row is there")
end

-- Ruby, Sapphire and Emerald search by type in their own Pokedex
local rse
local rseScreen
do
  local before = GameVersion.get()
  GameVersion.set("emerald")
  rse = T.sdk.loadMod(DIR, { generation = 3, data = T.sdk.gen3Data() })
  GameVersion.set(before)
  T.eq(#rse.errors, 0, "loads on Emerald")
  T.eq(schemaHas(rse, "types"), nil, "no TYPE FILTER option on Emerald")
  local s = rse.data.screens.Gen3DexGrid.new(
    fakeGame({ seen = { [4] = true }, caught = {} }, "emerald"))
  s:enter()
  T.eq(hasRow(s, "type"), nil, "nor a row for it")
  rseScreen = function(dex)
    local g = rse.data.screens.Gen3DexGrid.new(fakeGame(dex, "emerald"))
    g:enter()
    g.news = nil
    return g
  end
end

-- ------- every cart: opens, draws, and answers every key
for _, cart in ipairs({ "ruby", "sapphire", "emerald", "firered", "leafgreen" }) do
  local before = GameVersion.get()
  GameVersion.set(cart)
  local r = T.sdk.loadMod(DIR, { generation = 3, data = T.sdk.gen3Data() })
  T.eq(r.mod and r.mod.state, "loaded", cart .. ": loads")
  local frlg = cart == "firered" or cart == "leafgreen"
  T.eq(schemaHas(r, "types") ~= nil, frlg, cart .. ": TYPE FILTER only where the cart has no search")
  local g = r.data.screens.Gen3DexGrid.new(
    fakeGame({ seen = { [4] = true, [252] = true }, caught = { [4] = true } }, cart))
  -- the stub's quads have no methods
  local realQuad = love.graphics.newQuad
  love.graphics.newQuad = function() return { setViewport = function() end } end
  local ok, err = pcall(function()
    g:enter()
    -- a full round of the keys, three times, from wherever the last one led
    for _ = 1, 3 do
      for _, key in ipairs({ "a", "start", "down", "a", "right", "b", "select", "l", "r", "up", "left", "b" }) do
        if g.open == false then g:enter() end
        press(key); g:update(0); release()
        g:drawFrame(g:frame())
      end
    end
  end)
  love.graphics.newQuad = realQuad
  GameVersion.set(before)
  T.check(ok, cart .. ": no key or frame fails (" .. tostring(err) .. ")")
  r.release()
end

-- ------- EVO LINE, on both families
do
  local realEvos = Pokemon3.evolutions
  local EVOS = {
    [4] = { { method = 4, param = 16, target = 5 } }, [5] = { { 4, 36, 6 } },
    [133] = { { target = 134 }, { target = 135 }, { target = 136 }, { target = 196 }, { target = 197 } },
    [172] = { { target = 25 } }, [25] = { { target = 26 } },
  }
  Pokemon3.evolutions = function(species) return EVOS[species] or {} end
  local met = { seen = { [5] = true, [25] = true, [133] = true, [135] = true, [128] = true },
    caught = { [5] = true } }

  local function check(label, s, options, schema)
    T.check(schema and schema.default == true, label .. "EVO LINE ships on")
    options.fullscreen = nil
    local function open(species)
      for i, e in ipairs(s.entries) do if e.species == species then s.index = i - 1 end end
      press("start"); s:update(0); release()
      local row = hasRow(s, "evo")
      if not row then s.menu = nil; return nil end
      s.menu.row = row
      press("a"); s:update(0); release()
      return s.evo
    end
    local function line()
      local out = {}
      for i, node in ipairs(s.evo.nodes) do out[i] = node.y .. ":" .. node.species .. node.state:sub(1, 1) end
      return table.concat(out, " ")
    end
    T.check(open(5) ~= nil, label .. "START on a species met offers EVO LINE")
    T.eq(s.menu, nil, label .. "in place of the menu")
    T.eq(line(), "0:4u 1:5o 2:6u", label .. "three stages, asked from the middle one")
    T.eq(s.evo.nodes[s.evo.at].species, 5, label .. "with the cursor on it")

    -- what is drawn and written: nothing of the stages never met
    local cells, names = {}, {}
    local realName, realCell = Pokemon3.name, s.drawCell
    Pokemon3.name = function(sp) names[#names + 1] = sp; return "N" .. sp end
    s.drawCell = function(_, e) cells[#cells + 1] = e.species end
    for i = 1, 3 do s.evo.at = i; s:drawEvo(s:frame()) end
    Pokemon3.name, s.drawCell = realName, realCell
    T.eq(table.concat(cells, " "), "5 5 5", label .. "only the stage met is drawn")
    T.eq(table.concat(names, " "), "5", label .. "and named")

    local index = s.index
    s.evo.at = 1
    press("right"); s:update(0); release()
    T.eq(s.evo.at .. " " .. s.index, "2 " .. index, label .. "the keys move in it, not in the grid")
    press("b"); s:update(0); release()
    T.eq(s.evo, nil, label .. "B closes it")
    T.check(s.open, label .. "and not the grid")

    open(133)
    T.eq(line(), "0:133s 1:135s 1:134u 1:136u 1:196u 1:197u",
      label .. "five branches, the one met first")
    for _, size in ipairs({ { 240, 160 }, { 540, 960 } }) do
      s.ww, s.wh = size[1], size[2]
      local f = s:frame()
      local box, rects = s:evoRects(f)
      local out = box.x < 0 or box.y < 0 or box.x + box.w > f.W or box.y + box.h > f.H
      for _, c in ipairs(rects) do
        if c.x < box.x or c.x + c.w > box.x + box.w then out = true end
      end
      T.check(not out, label .. "it fits a " .. size[1] .. "x" .. size[2] .. " window")
    end
    -- fingers: a cell points, off the popup closes, the grid never moves
    local box, rects = s:evoRects(s:frame())
    index = s.index
    s:tap(rects[4].x + 2, rects[4].y + 2)
    T.eq(s.evo.at, 4, label .. "a tap points at a cell")
    s:tap(box.x - 2, box.y - 2)
    T.eq(s.evo, nil, label .. "a tap outside closes it")
    T.eq(s.index, index, label .. "without reaching the grid")

    open(128)
    T.eq(line(), "0:128s", label .. "a species that does not evolve is alone")
    s.evo = nil
    T.eq(open(1), nil, label .. "a species never met has no EVO LINE")

    open(25)
    T.eq(line(), "0:172u 1:25s 2:26u", label .. "a baby is the first stage, regional dex or not")
    options.evo = false
    s:update(0)
    T.eq(s.evo, nil, label .. "EVO LINE off closes it")
    T.eq(open(5), nil, label .. "and takes its row away")
    options.evo = nil
    s.ww, s.wh = nil, nil
  end

  check("frlg: ", screenWith(met), store, schemaHas(run, "evo"))
  rse.loader.modOptions = { gen3_dex = {} }
  check("rse: ", rseScreen(met), rse.loader.modOptions.gen3_dex, schemaHas(rse, "evo"))
  Pokemon3.evolutions = realEvos
end

-- ------- WHAT'S NEW: each game's own pages, inside their box
do
  local FrlgFont = require("src.ui.game3.frlg_font")
  local function titles(s)
    local out, real = {}, FrlgFont.draw
    local bad = {}
    s.news = 1
    while s.news do
      local texts = {}
      FrlgFont.draw = function(text, x, y) texts[#texts + 1] = { text = text, x = x, y = y } end
      s:drawNews({ W = 240, H = 160 }, false)
      FrlgFont.draw = real
      out[#out + 1] = texts[2].text
      for i, t in ipairs(texts) do
        if t.x + #t.text * 6 > 232 or t.y + 12 > 143 then bad[#bad + 1] = t.text end
        if i > 1 and t.y - texts[i - 1].y < 12 then bad[#bad + 1] = t.text end
      end
      s:nextNews()
    end
    T.eq(table.concat(bad, "; "), "", "every line is in the box, and none over another")
    return "|" .. table.concat(out, "|") .. "|"
  end
  saved.newsSeen3 = "0.23.0"
  local s = screenWith(nil)
  T.eq(s.news, 1, "whoever updates sees WHAT'S NEW")
  local frlg = titles(s)
  T.eq(screenWith(nil).news, nil, "once")
  T.check(frlg:find("|EVO LINE|TYPE FILTER|", 1, true), "FRLG: EVO LINE and TYPE FILTER (" .. frlg .. ")")
  local emerald = titles(rseScreen({ seen = {}, caught = {} }))
  T.check(emerald:find("|EVO LINE|", 1, true) and not emerald:find("TYPE", 1, true),
    "RSE: EVO LINE, and no TYPE FILTER it does not have")
  T.check(not (frlg .. emerald):find("HERE", 1, true) and not (frlg .. emerald):find("SORT", 1, true),
    "neither HERE nor SORT on Gen 3")
end

rse.release()
Pokemon3.types = realTypes
T.finish("gen3_grid")
