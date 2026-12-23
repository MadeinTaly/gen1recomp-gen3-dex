-- Standalone: luajit mods/gen3_dex/tests/gen3_dex_test.lua
--
-- Written against what the last three releases of Gen 3 Box got wrong on a
-- real screen and not in a suite: text placed with numbers meant for a
-- 144-tall canvas, palette zones for a pane that was not on screen, a base
-- zone that was missing entirely so everything around the cells composited
-- black, and a picture scale that assumed the ROM's own sprite size.
--
-- So this file checks the LAYOUT and the ZONES, not only the data.
package.path = "./?.lua;./?/init.lua;" .. package.path
if not _G.love then _G.love = require("tests.love_stub") end

local T = require("tests.modkit")
local Data = require("src.core.Data")
Data:load()

local Font = require("src.render.Font")
local PaletteFX = require("src.render.PaletteFX")
local Runtime = require("src.mods.Runtime")

local DIR = os.getenv("GEN3_DEX_DIR") or "mods/gen3_dex"
local run = T.sdk.loadMod(DIR, { data = Data })
T.eq(#run.errors, 0, "loads clean (" .. tostring(run.errors[1]) .. ")")

-- Registration, through the registry the game uses -- not by reading the
-- file. A screen that registers but cannot be opened is the failure mode
-- that shipped Modern Kanto 0.1.0 inert.
local factory = Data.screens and Data.screens.Gen3Dex
T.check(factory ~= nil, "the Gen3Dex screen is registered")

local loader = run.loader
loader.modOptions = loader.modOptions or {}
loader.modOptions.gen3_dex = loader.modOptions.gen3_dex or {}
local store = loader.modOptions.gen3_dex

-- ------- WHAT'S NEW, marked as already read
--
-- Il popup si apre sul primo schermo costruito dopo un aggiornamento e si
-- prende tutti i tasti finche' e' aperto -- che e' il suo scopo, e che
-- farebbe finire ogni pressione di questo file su una pagina di note. Il
-- salvataggio dice che sono state lette, come farebbe il secondo avvio; il
-- blocco in fondo lo azzera per provare il popup.
-- Il timbro NON ricopia la costante della mod. Ricopiarla la incolla a una
-- versione: al primo bump di NEWS_VERSION le due si staccano, la popup si
-- apre in ogni schermo costruito qui e si mangia ogni pressione -- sette
-- test scoppiano in punti che con le note non c'entrano niente, ed e'
-- esattamente quello che e' successo salendo a 0.18.0.
--
-- Un timbro FUTURO invece regge qualsiasi bump: `olderThan` e'
-- PIU' VECCHIO-DI, quindi un save piu' nuovo della build non riapre mai il
-- pannello. Il blocco in fondo lo azzera per provare il popup davvero, e
-- c'e' un test apposta sulla regola di quando deve uscire.
local NEWS_SEEN_FUTURE = "99999.0.0"
-- Dalla 0.20.0 FULL SCREEN e TOUCH sono ACCESI di default. Questo file e'
-- stato scritto quando erano spenti e quasi ogni blocco lo da' per
-- scontato: superficie 160x144, niente widescreen, nessun dito. Fissarli
-- qui tiene quelle prove a dire quello che volevano dire. Il default
-- SPEDITO e' verificato a parte, sullo schema, in fondo al file.
loader.modOptions = loader.modOptions or {}
loader.modOptions.gen3_dex = loader.modOptions.gen3_dex or {}
loader.modOptions.gen3_dex.fullscreen = false
loader.modOptions.gen3_dex.touch = false
loader.modSave = loader.modSave or {}
loader.modSave.gen3_dex = loader.modSave.gen3_dex or {}
local newsStore = loader.modSave.gen3_dex
newsStore.newsSeen = NEWS_SEEN_FUTURE

-- ------- a save to look at
--
-- Three states, because the screen draws three: owned, seen, and never
-- met. Anything that only tested "owned" would miss two thirds of it.

local dexOrder = {}
for id, def in pairs(Data.pokemon) do
  if def.dex then dexOrder[def.dex] = id end
end
local ordered = {}
for n = 1, 151 do if dexOrder[n] then ordered[#ordered + 1] = dexOrder[n] end end
T.check(#ordered > 0, ("the dataset has a dex to show (%d)"):format(#ordered))

-- The counts below are taken as FRACTIONS of whatever dex this dataset
-- carries: CI boots a 3-species fixture and the ROM gives 151, and a test
-- written around "30 owned" only works on one of them.
local OWNED = math.max(1, math.floor(#ordered / 3))
local SEENX = math.max(1, math.floor(#ordered / 6))
T.check(OWNED + SEENX <= #ordered, "the sample fits the dataset")

local pressed = {}
local pushedStates = {}
local function fakeGame(ownedN, seenN)
  pushedStates = {}
  local owned, seen = {}, {}
  for i = 1, ownedN do owned[ordered[i]] = true; seen[ordered[i]] = true end
  for i = ownedN + 1, ownedN + seenN do seen[ordered[i]] = true end
  return {
    data = Data,
    save = { pokedex = { owned = owned, seen = seen } },
    stack = { pop = function() end,
              push = function(_, st) pushedStates[#pushedStates + 1] = st end },
    input = { wasPressed = function(_, k) return pressed[k] end },
  }
end
local function press(k) pressed = {}; pressed[k] = true end

-- ------- it opens, and it counts

store.grid = "big"
do
  local g = fakeGame(OWNED, SEENX)
  local ok, s = pcall(factory.new, g)
  T.check(ok, "the screen OPENS (" .. tostring(not ok and s or "") .. ")")
  T.eq(s.owned, OWNED, "it counts what you own")
  T.eq(s.seen, OWNED + SEENX, "and what you have seen, owned included")
  T.eq(s.total, #ordered, "against the whole dex")
  T.eq(#s.entries, #ordered, "and ALL is every entry, caught or not")
end

-- ------- the filters actually filter
--
-- SELECT opens the VIEW panel now rather than cycling the filter blind: the
-- first row of that panel is SHOW, and RIGHT steps it. Four states with no
-- label, found by watching the list change, is what this replaced.

do
  local g = fakeGame(OWNED, SEENX)
  local s = factory.new(g)
  press("select"); s:update()
  T.check(s.view ~= nil, "SELECT apre il pannello invece di ciclare al buio")
  local names, counts = {}, {}
  -- without the last, HERE: this game has no map, so the panel steps over it
  for i = 1, #run.loader.exports.gen3_dex.filters - 1 do
    names[i] = run.loader.exports.gen3_dex.filters[i].label
    counts[i] = #s.entries
    press("right"); s:update()
  end
  T.eq(s.viewRows()[1].label, "SHOW", "e la prima riga del pannello e' il filtro")
  press("select"); s:update()
  T.check(s.view == nil, "e SELECT lo richiude")
  T.eq(counts[1], #ordered, "ALL shows everything")
  T.eq(counts[2], OWNED, "OWNED shows only what you own")
  T.eq(counts[3], #ordered - OWNED, "MISSING shows everything you do not own")
  T.eq(counts[4], SEENX, "SEEN ONLY shows what you met but never caught")
  -- and it comes back round rather than running off the end
  T.eq(#s.entries, #ordered, "and the filter cycles back to ALL")
end

-- ------- the cursor moves, wraps, and pages

do
  local g = fakeGame(#ordered, 0)
  local s = factory.new(g)
  T.eq(s.index, 0, "it starts at the first entry")
  if #s.entries < 26 then
    T.check(true, ("only %d entries here: the paging checks need a real dex")
      :format(#s.entries))
    goto skipNav
  end
  press("right"); s:update()
  T.eq(s.index, 1, "RIGHT steps one")
  press("left"); s:update()
  T.eq(s.index, 0, "LEFT steps back")
  press("left"); s:update()
  T.eq(s.index, #s.entries - 1, "and wraps to the end rather than sticking")
  press("right"); s:update()
  T.eq(s.index, 0, "and back round")
  press("down"); s:update()
  T.eq(s.index, 5, "DOWN moves a whole row")
  press("start"); s:update()
  T.eq(s.index, 25, "START jumps a page")
  ::skipNav::
end

-- ------- A opens the ENGINE's entry page, which is where Useful Dex lives

do
  -- A OPENS = DATA goes straight to the engine's own species page, which
  -- is where a mod like Useful Dex hangs its extra pages
  local Screens = require("src.ui.Screens")
  store.action = "data"
  local g = fakeGame(math.min(5, #ordered), 0)
  local s = factory.new(g)
  local pushed, arg
  local realPush = Screens.push
  Screens.push = function(_, id, a) pushed, arg = id, a end
  press("a"); s:update()
  Screens.push = realPush
  store.action = "menu"
  T.eq(pushed, "DexEntryMenu",
    "A OPENS=DATA reaches the engine's own species page, not a copy of it")
  T.eq(arg, ordered[1], "for the species under the cursor")
end

-- ------- DATA / CRY / AREA
--
-- The vanilla list offered all three (PokedexMenuItemsText). The first
-- version of this grid went straight to DATA and silently dropped the
-- other two -- including AREA, which is the engine's own
-- LoadTownMap_Nest: TownMap with nestSpecies, blinking an icon on every
-- map whose wild slots hold the species. The "where does this live"
-- screen was already in the engine the whole time.
do
  local Screens = require("src.ui.Screens")
  local g = fakeGame(math.min(5, #ordered), 0)
  local s = factory.new(g)
  press("a"); s:update()

  -- The choice is drawn BY this screen, not pushed as one of its own.
  -- A pushed menu becomes the top state, and Game:draw sizes the canvas
  -- from the top state -- so a menu with no uiSize() shrinks the surface
  -- back to 160x144 while this grid is still visible underneath, laid out
  -- for 320x288. That shipped in 0.2.0 and showed three columns of five.
  T.eq(#pushedStates, 0, "A pushes nothing on top of the grid")
  T.check(s.choice ~= nil, "it opens its own choice instead")

  local byLabel = {}
  for _, c in ipairs(s.choices) do byLabel[c.label] = c end
  T.check(byLabel.DATA ~= nil, "the choice offers DATA")
  T.check(byLabel.CRY ~= nil, "and CRY, which 0.1.0 lost")
  T.check(byLabel.AREA ~= nil, "and AREA, the map of where it lives")

  -- AREA must reach the ENGINE's nest screen, not a lookalike
  local pushed, arg
  local realPush = Screens.push
  Screens.push = function(_, id, a) pushed, arg = id, a end
  byLabel.AREA.act(ordered[1])
  Screens.push = realPush
  T.eq(pushed, "TownMap", "AREA opens the town map")
  T.eq(type(arg) == "table" and arg.nestSpecies or nil, ordered[1],
    "asking it to blink the nests of this species")

  -- and the choice takes the input while it is up, rather than letting the
  -- cursor wander behind it
  local before = s.index
  press("down"); s:update()
  T.eq(s.index, before, "the grid cursor does not move while the choice is up")
  T.eq(s.choice.index, 2, "the choice cursor does")
  press("b"); s:update()
  T.check(s.choice == nil, "and B closes it")
end

-- ------- the layout follows the SURFACE, not the preference
--
-- This is the 0.2.0 bug, made into an assertion. Game:draw sizes the
-- canvas from the top state, so anything over this screen puts it back to
-- 160x144 while this one still draws underneath. Laying out for 320x288
-- on a 160-wide surface draws three of five columns and runs the header
-- off the edge.
do
  local Renderer = require("src.render.Renderer")
  local g = fakeGame(math.min(5, #ordered), 0)
  local s = factory.new(g)

  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = 320, 288
  T.eq(select(1, s:uiSize()), 320, "it still ASKS for the big surface")

  local wide = {}
  local realDraw = Font.draw
  Font.draw = function(text, x, y)
    wide[#wide + 1] = { x = x, y = y, w = Font.width(text), text = text }
  end
  s:draw()

  -- now pretend something took the canvas back, as a pushed screen does
  Renderer.uiWidth, Renderer.uiHeight = 160, 144
  local narrow = {}
  Font.draw = function(text, x, y)
    narrow[#narrow + 1] = { x = x, y = y, w = Font.width(text), text = text }
  end
  s:draw()
  Font.draw = realDraw
  Renderer.uiWidth, Renderer.uiHeight = w0, h0

  local bad = {}
  for _, l in ipairs(narrow) do
    if l.x + l.w > 160 then
      bad[#bad + 1] = ("%q runs to %d on a 160-wide surface"):format(l.text, l.x + l.w)
    end
    if l.y + 8 > 144 then
      bad[#bad + 1] = ("%q runs to %d on a 144-tall surface"):format(l.text, l.y + 8)
    end
  end
  T.eq(#bad, 0, "on a shrunken surface nothing runs off it (" ..
    table.concat(bad, "; ") .. ")")

  -- and the two layouts really are different, or the check above is empty
  local movedFooter = false
  for i = 1, math.min(#wide, #narrow) do
    if wide[i].y ~= narrow[i].y then movedFooter = true end
  end
  T.check(movedFooter, "and the layout really did change with the surface")
end

do
  -- and refuses a species you have never met, as the vanilla list does
  local Screens = require("src.ui.Screens")
  local g = fakeGame(0, 0)
  local s = factory.new(g)
  local pushed
  local realPush = Screens.push
  Screens.push = function(_, id) pushed = id end
  press("a"); s:update()
  Screens.push = realPush
  T.check(pushed == nil, "and does nothing on a species you have never met")
end

-- ------- the surface, and the zones on it

do
  local Renderer = require("src.render.Renderer")
  local g = fakeGame(OWNED, SEENX)
  local s = factory.new(g)
  local w, h = s:uiSize()
  T.eq(w, 320, "BIG asks for a 320-wide surface")
  T.eq(h, 288, "and 288 tall")
  T.check(w <= 640 and h <= 576, "within what setUISize will grant")

  -- Game:draw grants the surface BEFORE anything draws, so the zones are
  -- computed against 320x288. Standing in for that here rather than
  -- assuming it.
  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = w, h

  if PaletteFX.monPal(Data, ordered[1]) then
    local zones = s:sgbPalettes()
    T.check(zones ~= nil, "BIG asks for zones")

    -- zone 1 is the BASE, and it must span the WHOLE surface. Without it
    -- only the cells are remapped and everything else composites black,
    -- header and footer included since they are drawn in black.
    -- PaletteFX.whole() cannot serve: it is hardcoded to 160x144.
    local base = zones[1]
    T.eq(base.x, 0, "the base zone starts at the origin")
    T.eq(base.y, 0, "in both axes")
    T.eq(base.w, w, "and spans the whole surface width")
    T.eq(base.h, h, "and the whole height")

    -- one per OWNED entry on the page, and nothing for the rest: a
    -- species you have not caught should not advertise its colours
    local onPage = math.min(20, OWNED)
    T.eq(#zones, 1 + onPage, "the base plus one per owned entry on the page")

    local bad = {}
    for i = 2, #zones do
      local z = zones[i]
      if z.x % 8 ~= 0 or z.y % 8 ~= 0 then
        bad[#bad + 1] = ("zone %d starts mid-tile (%d,%d)"):format(i, z.x, z.y)
      end
      if z.x + z.w > w or z.y + z.h > h then
        bad[#bad + 1] = ("zone %d runs off the canvas"):format(i)
      end
      if z.w ~= 56 or z.h ~= 56 then
        bad[#bad + 1] = ("zone %d is %dx%d, not one cell"):format(i, z.w, z.h)
      end
      for j = i + 1, #zones do
        local o = zones[j]
        if z.x < o.x + o.w and o.x < z.x + z.w
           and z.y < o.y + o.h and o.y < z.y + z.h then
          bad[#bad + 1] = ("zones %d and %d overlap"):format(i, j)
        end
      end
    end
    T.eq(#bad, 0, "every zone is aligned, on screen and alone (" ..
      table.concat(bad, "; ") .. ")")

    -- a page of nothing-but-unowned must still carry the base, or the
    -- screen goes black exactly where there is least to look at
    local empty = factory.new(fakeGame(0, math.min(5, #ordered)))
    local ez = empty:sgbPalettes()
    T.eq(#ez, 1, "a page with nothing owned still carries its base zone")
    T.eq(ez[1].w, w, "covering the surface")
  else
    T.check(true, "fixture dataset: no species palettes, zone checks skipped")
  end
  Renderer.uiWidth, Renderer.uiHeight = w0, h0
end

-- ------- CLASSIC: the Game Boy surface, and no zones it cannot align

do
  store.grid = "classic"
  local g = fakeGame(OWNED, SEENX)
  local s = factory.new(g)
  T.eq(select(1, s:uiSize()), 160, "CLASSIC keeps the Game Boy surface")
  T.eq(select(2, s:uiSize()), 144, "in both directions")
  T.check(s:sgbPalettes() == nil,
    "and asks for no zones -- a 28px cell is three and a half tiles")
  store.grid = "big"
end

-- ------- Gen 2: BIG reaches the screen through Gold's own widescreen
-- contract, not through `uiSize()`
--
-- Game2 (src/core/Game2.lua) grants a bigger surface only to a state that
-- answers `drawsWidescreen()` true and paints itself through
-- `drawWidescreen(w, h)` -- see Game2:drawScene, Game2.lua:1450-1600, and
-- PcMenu.lua:77-78/325, SummaryMenu.lua:230-231/1119 and PokedexMenu.lua:
-- 134-135/1462 for the pattern real Gold screens follow. This checks the
-- same contract this screen now answers on a Gen 2 save, and that CLASSIC
-- never takes a single step toward it.

local function fakeGen2Game(ownedN, seenN)
  local g = fakeGame(ownedN, seenN)
  g.save.generation = 2
  return g
end

do
  store.grid = "big"
  local g = fakeGen2Game(OWNED, SEENX)
  local s = factory.new(g)
  T.check(s:drawsWidescreen(),
    "BIG on Gen 2 opts into Gold's widescreen contract")
  T.check(s:wantsFillScale(), "and answers wantsFillScale the same way")

  -- drawWidescreen must not crash, and must actually draw the wider BIG
  -- layout inside whatever window Game2 hands it -- not the 160-wide
  -- Game Boy one CLASSIC would use
  local lines = {}
  local realDraw = Font.draw
  Font.draw = function(text, x, y)
    lines[#lines + 1] = { text = text, x = x, y = y, w = Font.width(text) }
  end
  local ok, err = pcall(s.drawWidescreen, s, 640, 576)
  Font.draw = realDraw
  T.check(ok, "drawWidescreen runs clean (" .. tostring(not ok and err or "") .. ")")
  T.check(#lines > 0, "and actually draws something")
  local wide = false
  for _, l in ipairs(lines) do
    if l.x + l.w > 160 then wide = true end
  end
  T.check(wide, "using the wider BIG layout, not the 160-wide Game Boy one")

  -- Gold colours itself: porting the palette-zone half was explicitly out
  -- of scope, and BIG no longer forcing CLASSIC here must not resurrect it
  T.check(s:sgbPalettes() == nil,
    "no per-species palette zones on Gen 2, even for BIG")
end

do
  -- CLASSIC must be untouched: no widescreen opt-in, and the same answers
  -- this screen has always given on a Gen 2 save.
  store.grid = "classic"
  local g = fakeGen2Game(OWNED, SEENX)
  local s = factory.new(g)
  T.check(not s:drawsWidescreen(),
    "CLASSIC never opts into the widescreen contract, even on Gen 2")
  T.check(not s:wantsFillScale(), "or asks for a fill scale")
  T.eq(select(1, s:uiSize()), 160,
    "uiSize follows the option, which is CLASSIC here")
  T.eq(select(2, s:uiSize()), 144, "in both directions")
  T.check(s:sgbPalettes() == nil, "and CLASSIC still asks for no zones")
  store.grid = "big"
end

-- ------- nothing is drawn where it cannot be read

do
  local Renderer = require("src.render.Renderer")
  local g = fakeGame(OWNED, SEENX)
  local s = factory.new(g)
  local W, H = s:uiSize()
  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = W, H
  local gx, gy, cell = 16, 40, 56
  local gridBottom = gy + 4 * cell

  local lines = {}
  local realDraw = Font.draw
  Font.draw = function(text, x, y)
    lines[#lines + 1] = { text = text, x = x, y = y, w = Font.width(text) }
  end
  s:draw()
  Font.draw = realDraw

  T.check(#lines > 0, "the screen draws some text")
  local bad = {}
  for _, l in ipairs(lines) do
    if l.x + l.w > W then
      bad[#bad + 1] = ("%q runs to %d on a %d-wide surface")
        :format(l.text, l.x + l.w, W)
    end
    if l.y + 8 > H then
      bad[#bad + 1] = ("%q runs to %d on a %d-tall surface")
        :format(l.text, l.y + 8, H)
    end
    if l.y + 8 > gy and l.y < gridBottom and l.x < gx + 5 * cell then
      bad[#bad + 1] = ("%q at y=%d is inside the grid (%d..%d)")
        :format(l.text, l.y, gy, gridBottom)
    end
  end
  T.eq(#bad, 0, "no line lands on the grid or off the surface (" ..
    table.concat(bad, "; ") .. ")")

  -- and the wider surface is actually used, rather than measured as 160
  s.entries[1] = { n = 1, def = { id = "X", name = "ABCDEFGHIJKLMNOPQRSTUVWXYZ" },
                   state = "owned" }
  s.index = 0
  local shown
  Font.draw = function(text, _, y) if y >= gridBottom then shown = text end end
  s:draw()
  Font.draw = realDraw
  T.check(shown and #shown > 19,
    ("BIG uses its width: %d glyphs (19 would be the Game Boy)")
      :format(shown and #shown or 0))
  Renderer.uiWidth, Renderer.uiHeight = w0, h0
end

-- ------- a custom sprite must not spill into its neighbours

do
  local s = factory.new(fakeGame(math.min(5, #ordered), 0))
  local function img(n)
    return { getWidth = function() return n end, getHeight = function() return n end }
  end
  local over = {}
  for _, cell in ipairs({ 28, 56 }) do
    for _, size in ipairs({ 40, 56, 64, 112, 160, 168, 224 }) do
      local k = s.picScale(img(size), cell)
      if size * k > cell then
        over[#over + 1] = ("%dpx pic drawn %gpx in a %d cell")
          :format(size, size * k, cell)
      end
      local whole = (k >= 1 and k % 1 == 0) or (k < 1 and (1 / k) % 1 == 0)
      if not whole then
        over[#over + 1] = ("%dpx pic scaled by %g, not a whole step"):format(size, k)
      end
    end
  end
  T.eq(#over, 0, "no picture ever spills its cell (" ..
    table.concat(over, "; ") .. ")")
end

-- ------- Wilds of Kanto's overworld sprites: the seam, not the pixels
--
-- No graphics context in this suite and the other mod is never actually
-- installed, so this stubs the accessor the seam is funnelled through
-- (self.owHandle, which wraps mod.find in a pcall) rather than loading a
-- second mod, and checks what SEAM.md asks for: absence changes nothing,
-- a hit is drawn CLASSIC-only, a black fallback and a throwing resolve
-- both fall back silently, and the option gate means the seam is never
-- even consulted when it is off.

local function fakeOwHandle(resolveFn)
  return { id = "overworld_wild_spawns", version = "1.14.0",
           exports = { spriteProviders = { resolve = resolveFn } } }
end

do
  store.ow_sprites = true
  local sampleId = ordered[1]

  -- absence: no handle at all
  do
    local s = factory.new(fakeGame(math.min(5, #ordered), 0))
    s.owHandle = function() return nil end
    T.check(s.owSprite({ id = sampleId }) == nil,
      "no handle: the seam answers nothing")
  end

  -- a hit: def + frames stacked vertically, resolved with OUR species id,
  -- the player's own Sprite Style (style = nil), and the default variant
  do
    local s = factory.new(fakeGame(math.min(5, #ordered), 0))
    local seenArgs
    s.owHandle = function()
      return fakeOwHandle(function(_, style, speciesId, variant, game)
        seenArgs = { style = style, speciesId = speciesId, variant = variant,
                     game = game }
        return { def = { image = "assets/ow_fake.png", frames = 6 },
                 providerId = "followers_ex" }
      end)
    end
    local sprite = s.owSprite({ id = sampleId })
    T.check(sprite ~= nil, "a real def resolves to a drawable sprite")
    T.check(type(sprite.getWidth) == "function"
      and type(sprite.getHeight) == "function",
      "shaped so picScale can size it like any other picture")
    T.eq(seenArgs.style, nil, "style nil takes the player's own Sprite Style")
    T.eq(seenArgs.speciesId, sampleId, "asking for OUR species id")
    T.eq(seenArgs.variant, nil, "and the default variant")
  end

  -- black fallback: treated as a miss, not a hit
  do
    local s = factory.new(fakeGame(math.min(5, #ordered), 0))
    s.owHandle = function()
      return fakeOwHandle(function()
        return { def = { image = "assets/ow_fake.png", frames = 1 },
                 providerId = "black", error = "all providers failed" }
      end)
    end
    T.check(s.owSprite({ id = sampleId }) == nil,
      "a black-silhouette result falls back rather than drawing it")
  end

  -- a throwing resolve is caught, not propagated
  do
    local s = factory.new(fakeGame(math.min(5, #ordered), 0))
    s.owHandle = function()
      return fakeOwHandle(function() error("boom") end)
    end
    local ok, sprite = pcall(s.owSprite, { id = sampleId })
    T.check(ok, "a throwing resolve does not take the caller down with it")
    T.check(ok and sprite == nil, "and is treated as a miss")
  end

  -- a handle with no spriteProviders (an older release, say) is a miss too
  do
    local s = factory.new(fakeGame(math.min(5, #ordered), 0))
    s.owHandle = function() return { id = "overworld_wild_spawns", exports = {} } end
    T.check(s.owSprite({ id = sampleId }) == nil,
      "no spriteProviders export: a miss, not a crash")
  end

  store.ow_sprites = false
end

-- the option gate: off means the seam is never even consulted
do
  local Renderer = require("src.render.Renderer")
  store.ow_sprites = false
  store.grid = "classic"
  local s = factory.new(fakeGame(math.min(5, #ordered), 0))
  local calls = 0
  s.owHandle = function() calls = calls + 1
    return fakeOwHandle(function()
      return { def = { image = "x", frames = 1 }, providerId = "followers_ex" }
    end)
  end
  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = select(1, s:uiSize()), select(2, s:uiSize())
  s:draw()
  Renderer.uiWidth, Renderer.uiHeight = w0, h0
  T.eq(calls, 0, "OW SPRITES off: the seam is never consulted, even in CLASSIC")
  store.grid = "big"
end

-- CLASSIC only: BIG keeps the battle pictures even with a working handle
do
  local Renderer = require("src.render.Renderer")
  store.ow_sprites = true
  store.grid = "big"
  local s = factory.new(fakeGame(math.min(5, #ordered), 0))
  local calls = 0
  s.owHandle = function() calls = calls + 1
    return fakeOwHandle(function()
      return { def = { image = "x", frames = 1 }, providerId = "followers_ex" }
    end)
  end
  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = select(1, s:uiSize()), select(2, s:uiSize())
  s:draw()
  Renderer.uiWidth, Renderer.uiHeight = w0, h0
  T.eq(calls, 0, "BIG never consults the seam, option on or not")
  store.ow_sprites = false
end

-- CLASSIC, option on, a working handle: the seam IS consulted, and only
-- for species that are not a blank -- a never-met species must not have
-- the other mod asked to draw it, or its sprite would reveal a Pokemon
-- the player has not encountered
do
  local Renderer = require("src.render.Renderer")
  store.ow_sprites = true
  store.grid = "classic"
  -- Sized off the dataset rather than off 5 and 3: CI runs the engine's
  -- fixture set, which is three species, and a fixed 5/3 split made seenN
  -- NEGATIVE there -- so the "must not be asked" loop started inside the
  -- range the test had just marked owned and failed on its own arithmetic.
  -- At least one of each state, and always one never-met left over, which
  -- is the state this whole block exists to protect.
  local ownedN = math.min(5, math.max(0, #ordered - 2))
  local seenN = math.min(3, math.max(0, #ordered - ownedN - 1))
  local g = fakeGame(ownedN, seenN)
  local s = factory.new(g)
  local asked = {}
  s.owHandle = function()
    return fakeOwHandle(function(_, _, speciesId)
      asked[speciesId] = true
      return { def = { image = "x", frames = 1 }, providerId = "followers_ex" }
    end)
  end
  local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
  Renderer.uiWidth, Renderer.uiHeight = select(1, s:uiSize()), select(2, s:uiSize())
  s:draw()
  Renderer.uiWidth, Renderer.uiHeight = w0, h0

  local askedAny = false
  for _ in pairs(asked) do askedAny = true break end
  T.check(askedAny, "CLASSIC + on + a hit: the seam is actually used")

  for i = 1, ownedN + seenN do
    T.check(asked[ordered[i]], ("owned/seen species %s was asked for")
      :format(ordered[i]))
  end
  for i = ownedN + seenN + 1, math.min(#ordered, ownedN + seenN + 10) do
    T.check(not asked[ordered[i]],
      ("never-met species %s must stay a blank, not be asked for")
        :format(ordered[i]))
  end
  store.ow_sprites = false
  store.grid = "big"
end

-- ------- the ways in

do
  local function startRows()
    return { { label = "POKéDEX" }, { label = "POKéMON" }, { label = "SAVE" } }
  end
  local rows = Runtime.call("ui.start_menu.items", function(_, i) return i end,
    {}, startRows())
  local dexRow
  for _, r in ipairs(rows) do
    local l = tostring(r.label)
    if l:find("POK") and l:find("DEX") then dexRow = r end
  end
  T.check(dexRow ~= nil, "the POKeDEX row is still there")
  T.check(type(dexRow.onSelect) == "function",
    "and REPLACE DEX gave it something to do")

  local Screens = require("src.ui.Screens")
  local pushed
  local realPush = Screens.push
  Screens.push = function(_, id) pushed = id end
  pcall(dexRow.onSelect)
  Screens.push = realPush
  T.eq(pushed, "Gen3Dex", "which is this grid")

  -- another mod's row must survive the wrap
  local shared = Runtime.call("ui.start_menu.items", function(_, items)
    table.insert(items, 1, { label = "DEXNAV" })
    return items
  end, {}, startRows())
  local kept = false
  for _, r in ipairs(shared) do if r.label == "DEXNAV" then kept = true end end
  T.check(kept, "another mod's start-menu row survives the wrap")

  -- ------- SENZA POKEDEX NON C'E' NIENTE DA APRIRE
  --
  -- Tutti e due i menu mostrano la riga POKeDEX solo dopo che Oak lo
  -- consegna: Gen 1 lo dice a parole (src/ui/StartMenu.lua:30), Gold la
  -- gata su ENGINE_POKEDEX, il flag scritto a casa di Mr. Pokemon
  -- (src/ui/gen2/StartMenu.lua:49,161-172). La PRESENZA di quella riga e'
  -- quindi la risposta a "questo giocatore ha il Pokedex", su entrambe le
  -- generazioni e senza che questo file sappia un numero di flag.
  --
  -- Prima la riga DEX GRID veniva aggiunta comunque: su un Gold appena
  -- iniziato il mod consegnava un Pokedex ore prima che lo facesse il
  -- gioco.
  local noDex = Runtime.call("ui.start_menu.items", function(_, i) return i end,
    {}, { { label = "POKéMON" }, { label = "SAVE" } })
  T.eq(#noDex, 2, "senza la riga POKeDEX il menu resta di due voci")
  for _, r in ipairs(noDex) do
    T.check(tostring(r.label) ~= "DEX GRID",
      "e la griglia non si aggiunge da sola")
  end

  -- e la riga si riconosce dall'id anche quando l'etichetta e' tradotta
  local translated = Runtime.call("ui.start_menu.items",
    function(_, i) return i end, {},
    { { id = "pokedex", label = "AGENDA" }, { label = "SAVE" } })
  local byId
  for _, r in ipairs(translated) do if r.id == "pokedex" then byId = r end end
  T.check(byId and type(byId.onSelect) == "function",
    "la riga si trova per id anche con un'etichetta che non dice POKEDEX")
end

-- ------- the choice has a visible cursor
--
-- 0.2.1 drew one with Font.draw(">"). The game's charmap has no ">", and
-- Font.encode answers a missing character with a space -- in the draw
-- path, once, to the log -- so the arrow came out blank and every row
-- looked the same. The cursor is a glyph CODE (Theme.cursor, $ED), which
-- is what every menu in the engine uses.
--
-- Last in the file on purpose: Font.load changes what Font.width answers,
-- and the width assertions above were written against the unloaded
-- fallback.
do
  local Theme = require("src.ui.Theme")
  Font.load(Data)
  T.check(Font.encode("A")[1] ~= 0x7F,
    "sanity: the font is loaded -- unloaded, EVERY glyph reads as a space "
    .. "and the check below would pass for the wrong reason")
  T.eq(Font.encode(">")[1], 0x7F,
    "\">\" is not in the charmap: it encodes to a space, which is the bug")

  store.grid = "big"
  local s = factory.new(fakeGame(math.min(5, #ordered), 0))
  press("a"); s:update()
  T.check(s.choice ~= nil, "the choice is open")

  -- Font.drawBox draws its border through drawCode too, so the corners
  -- come back in the same list -- which is what locates the box.
  local realDraw, realDrawCode = Font.draw, Font.drawCode
  local function capture()
    local texts, codes = {}, {}
    Font.draw = function(t, x, y)
      texts[#texts + 1] = { text = t, x = x, y = y, w = Font.width(t) }
      return 0
    end
    Font.drawCode = function(c, x, y) codes[#codes + 1] = { code = c, x = x, y = y } end
    s:draw()
    Font.draw, Font.drawCode = realDraw, realDrawCode
    local cursors, labels = {}, {}
    for _, c in ipairs(codes) do
      if c.code == Theme.cursor then cursors[#cursors + 1] = c end
    end
    for _, t in ipairs(texts) do
      for _, c in ipairs(s.choices) do
        if t.text == c.label then labels[c.label] = t end
      end
    end
    return cursors, labels, codes
  end

  local cursors, labels, codes = capture()
  T.eq(#cursors, 1, "exactly one cursor glyph is drawn")
  T.check(labels.DATA and labels.CRY and labels.AREA,
    "all three labels are drawn")
  -- guarded: with no cursor at all every line below would crash on nil and
  -- take the rest of the file with it, hiding the checks after this block
  if cursors[1] and labels.DATA then
    T.eq(cursors[1].y, labels.DATA.y, "it sits on the selected row")
    T.check(cursors[1].x + 8 <= labels.DATA.x,
      ("the cursor clears the label (cursor ends %d, label starts %d)")
        :format(cursors[1].x + 8, labels.DATA.x))
  end

  -- inside the box, not spilling over its right border
  local br
  for _, c in ipairs(codes) do
    if c.code == Font.BORDER.br then br = c end
  end
  T.check(br ~= nil, "the choice box is drawn")
  local widest, name = 0, nil
  for label, t in pairs(labels) do
    if t.x + t.w > widest then widest, name = t.x + t.w, label end
  end
  if br then
    T.check(widest <= br.x,
      ("the box holds its longest label: %s ends at %d, the right border is at %d")
        :format(tostring(name), widest, br.x))
  end

  -- and it follows the selection rather than being painted once
  press("down"); s:update()
  T.eq(s.choice.index, 2, "the choice moved to CRY")
  local moved = capture()
  T.eq(#moved, 1, "still exactly one cursor")
  if moved[1] and labels.CRY and cursors[1] then
    T.eq(moved[1].y, labels.CRY.y, "and it moved down with it")
    T.check(moved[1].y ~= cursors[1].y, "which is a different row than before")
  end

  press("b"); s:update()
  T.check(s.choice == nil, "B closes the choice")
  local gone = capture()
  T.eq(#gone, 0, "and no cursor is left behind on the grid")
end


-- ------- the party-menu resolver is preferred over spriteProviders
--
-- Wilds of Kanto draws the sprites a player can already see in the vanilla
-- party menu by patching PartyMenu.drawIcon and going through its follower
-- sprite service (lib/follower/sprite_service.lua:222,384), not through
-- spriteProviders. So that resolver is asked first -- it is the path with a
-- screenshot behind it -- and the never-met gate must survive the change,
-- because a sprite on an unmet species is a spoiler whichever seam drew it.

do
  local Renderer = require("src.render.Renderer")
  store.ow_sprites = true
  store.grid = "classic"

  local function handleWith(partyFn, providerFn)
    return { id = "overworld_wild_spawns", version = "1.14.0", exports = {
      follower = { spriteService = {
        resolvePartyIconDef = function(_, m, g) return partyFn(m, g) end,
      } },
      spriteProviders = providerFn and { resolve = providerFn } or nil,
    } }
  end

  local function drawWith(handle, ownedN, seenN)
    local g = fakeGame(ownedN, seenN)
    local s = factory.new(g)
    s.owHandle = function() return handle end
    local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
    Renderer.uiWidth, Renderer.uiHeight = select(1, s:uiSize()), select(2, s:uiSize())
    s:draw()
    Renderer.uiWidth, Renderer.uiHeight = w0, h0
  end

  local ownedN = math.min(5, math.max(0, #ordered - 2))
  local seenN = math.min(3, math.max(0, #ordered - ownedN - 1))

  -- both offered: the party resolver answers, the provider is never reached
  do
    local partyCalls, providerCalls = 0, 0
    drawWith(handleWith(function()
      partyCalls = partyCalls + 1
      return { image = "assets/party_fake.png", frames = 1 }
    end, function()
      providerCalls = providerCalls + 1
      return { def = { image = "assets/prov_fake.png", frames = 6 },
               providerId = "pokemmo" }
    end), ownedN, seenN)
    T.check(partyCalls > 0, "the party resolver is asked")
    T.eq(providerCalls, 0, "and spriteProviders is not reached behind it")
  end

  -- the never-met gate holds on the new path too
  do
    local asked = {}
    drawWith(handleWith(function(m)
      asked[m and m.species] = true
      return { image = "assets/party_fake.png", frames = 1 }
    end), ownedN, seenN)
    for i = 1, ownedN + seenN do
      T.check(asked[ordered[i]],
        ("owned/seen species %s reaches the party resolver"):format(ordered[i]))
    end
    for i = ownedN + seenN + 1, math.min(#ordered, ownedN + seenN + 10) do
      T.check(not asked[ordered[i]],
        ("never-met species %s is not asked, on this seam either")
          :format(ordered[i]))
    end
  end

  -- a party resolver that throws is caught, and the grid still draws
  do
    local okDraw = pcall(function()
      drawWith(handleWith(function() error("boom") end), ownedN, seenN)
    end)
    T.check(okDraw, "a throwing party resolver does not take the frame down")
  end

  store.ow_sprites = false
end


run.release()

-- ------- the game's own menu icon in a CLASSIC cell (issue #1)
--
-- The reporter had no follower mod at all and expected the mini icons the
-- party list draws. Those come out of the engine's `icons` registry, which
-- is also where every icon mod writes (menyas/unique-menu-icons overrides
-- exactly this table) -- so what is asserted here is the REGISTRY being
-- honoured, not any one mod's art.
--
-- The second assertion is the one that would have shipped a bug: on Gen 1
-- the draw goes through PartyMenu.drawIcon, which returns nothing and stops
-- when a species has no icon. A pcall around it answers "true" for a cell it
-- never painted, and the grid would have left that cell EMPTY instead of
-- falling back to the battle picture.
do
  local species = ordered[1]
  local screen = factory.new(fakeGame(1, 0))
  T.eq(type(screen.drawMenuIcon), "function",
    "the screen exposes its icon draw, the way it exposes owSprite")

  Data.icons = Data.icons or {}
  Data.icons.bySpecies = Data.icons.bySpecies or {}
  local realEntry = Data.icons.bySpecies[species]

  Data.icons.bySpecies[species] = { image = "mods/gen3_dex/assets/probe.png" }
  T.check(screen.drawMenuIcon(Data.pokemon[species], 0, 0, 28, false),
    "a species the icons registry answers for is drawn as its menu icon")

  Data.icons.bySpecies[species] = nil
  T.check(not screen.drawMenuIcon(Data.pokemon[species], 0, 0, 28, false),
    "and a species with no icon anywhere is a MISS, so the battle picture "
    .. "still gets the cell rather than the cell going blank")

  -- THE RULE THAT KEEPS A VANILLA BOOT UNCHANGED: Gen 1's own icons are
  -- nine shared shapes handed out by dex number (icons.byDex), so accepting
  -- them here would turn 151 cells into nine repeating pictures -- strictly
  -- worse than the halved battle picture, which at least identifies the
  -- Pokemon. Only an icon chosen for THIS species counts, which is what an
  -- icon mod writes and what a vanilla dataset does not have.
  -- ALWAYS is the setting that accepts it, for a player who prefers the
  -- icon look to a battle picture even when Gen 1 hands out nine shapes --
  -- which is what the reporter of #1 asked for after seeing both.
  local realByDex0 = Data.icons.byDex
  local realIcons0 = Data.icons.icons
  Data.icons.icons = Data.icons.icons or {}
  Data.icons.icons.BALL = Data.icons.icons.BALL or "mods/gen3_dex/assets/probe.png"
  Data.icons.byDex = { [Data.pokemon[species].dex] = "BALL" }
  T.check(screen.drawMenuIcon(Data.pokemon[species], 0, 0, 28, false, "always"),
    "MENU ICONS = ALWAYS does accept the shared shape, for players who want it")
  T.check(not screen.drawMenuIcon(Data.pokemon[species], 0, 0, 28, false, "off"),
    "and OFF draws no icon at all, whatever the dataset carries")
  Data.icons.byDex = realByDex0
  Data.icons.icons = realIcons0

  local realByDex
  local realIcons = Data.icons.icons
  local dex = Data.pokemon[species].dex
  Data.icons.icons = Data.icons.icons or {}
  Data.icons.icons.BALL = Data.icons.icons.BALL or "mods/gen3_dex/assets/probe.png"
  Data.icons.byDex = { [dex] = "BALL" }
  T.check(not screen.drawMenuIcon(Data.pokemon[species], 0, 0, 28, false, "unique"),
    "the vanilla dex-indexed shape is NOT accepted by UNIQUE -- a boot with "
    .. "no icon mod draws exactly what it drew before")
  Data.icons.byDex = realByDex
  Data.icons.icons = realIcons

  Data.icons.bySpecies[species] = realEntry
end

-- ------- runs on Gen 2, and reads Gold's own dex table
--
-- Two separate claims. The gate: a mod is loaded on a Gold boot only if the
-- manifest says so, and a skip is not an error, so the STATE is asserted.
-- The data: Gold keeps the caught half under `caught`
-- (src/core/gen2/Save.lua:216) where Gen 1 says `owned` -- read the Gen 1
-- name on a Gen 2 save and every species reads as seen-but-never-caught,
-- which is a total wrong answer that throws nothing.
do
  local D = T.fixtures.fresh()
  setmetatable(D, { __index = function(_, k)
    local v = Data[k]
    if type(v) == "function" then return v end
    return nil
  end })
  local gen2Run = T.sdk.loadMod(DIR, { data = D, generation = 2 })
  T.eq(gen2Run.mod and gen2Run.mod.state, "loaded",
    "runs on gen 2 (" .. tostring(gen2Run.mod and gen2Run.mod.skipReason) .. ")")
  T.eq(#gen2Run.errors, 0, "and loads on gen 2 with no boot errors")
  gen2Run.release()
end

local function saveOf()
  run.loader.modSave = run.loader.modSave or {}
  run.loader.modSave.gen3_dex = run.loader.modSave.gen3_dex or {}
  return run.loader.modSave.gen3_dex
end

-- ------- the box's wallpapers, borrowed
--
-- gen1recomp-gen3-boxes draws ninety-one scenes and ships the art for them.
-- Copying either the code or the files here would mean two of everything and
-- a slow drift between them, so the Pokedex asks that mod for its painter
-- through mod.find -- the same soft seam OW SPRITES uses for Wilds of Kanto.
-- Everything below drives self.boxHandle rather than a second mod on the
-- loader, for the same reason the OW tests drive self.owHandle.
do
  store.backdrop = "scene"

  local function fakeBox(recorder, wallpapers, art)
    return { exports = {
      wallpapers = wallpapers or {
        { id = "SKY", pattern = "SKY",
          palette = { { 240, 250, 255 }, { 186, 224, 248 },
                      { 120, 178, 226 }, { 50, 96, 150 } } },
        { id = "VOLCANO", pattern = "VOLCANO",
          palette = { { 30, 30, 40 }, { 70, 70, 92 },
                      { 140, 140, 168 }, { 226, 226, 240 } } },
      },
      wallpaperArt = art or {
        SKY = { { by = "GEN3 BOX" }, { by = "DUSTDFG" } },
        VOLCANO = { { by = "GEN3 BOX" } },
      },
      paintWallpaper = function(paper, w, h, style, tick)
        recorder[#recorder + 1] = { id = paper and paper.id, w = w, h = h,
                                    by = style and style.by, tick = tick }
      end,
    } }
  end

  -- no box mod: the screen still draws, and draws a backdrop of its own
  do
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return nil end
    local ok = pcall(function() s:draw() end)
    T.check(ok, "senza la mod delle box il Pokedex si disegna lo stesso")
  end

  -- the scene and the hand the options name, at the Pokedex's own size
  do
    -- la scelta vive nel save, non piu' in due righe di opzioni
    saveOf().scene, saveOf().hand = "SKY", 2
    local painted = {}
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return fakeBox(painted) end
    s:draw()
    T.eq(#painted, 1, "con la mod installata lo sfondo lo dipinge lei")
    T.eq(painted[1].id, "SKY", "e dipinge la scena scelta nelle opzioni")
    T.eq(painted[1].by, "DUSTDFG", "con la mano scelta nelle opzioni")
    local L = s.layout and s.layout() or nil
    T.check(painted[1].w > 0 and painted[1].h > 0,
      "alla misura dello schermo del Pokedex, non a quella della box")
  end

  -- a HAND past the end of a scene's list is a player who set 7 and then
  -- chose a scene with one hand: clamp, do not draw nothing
  do
    saveOf().scene, saveOf().hand = "VOLCANO", 7
    local painted = {}
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return fakeBox(painted) end
    s:draw()
    T.eq(#painted, 1, "una MANO oltre la fine non lascia lo schermo vuoto")
    T.eq(painted[1].by, "GEN3 BOX", "ma ricade sull'ultima che esiste")
  end

  -- an older box mod, without the seam: fall back rather than raise
  do
    saveOf().scene, saveOf().hand = "SKY", 1
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return { exports = { wallpapers = {} } } end
    local ok = pcall(function() s:draw() end)
    T.check(ok, "una mod delle box senza il seam non fa cadere il frame")
  end

  -- a painter that raises must not take the Pokedex with it
  do
    saveOf().scene, saveOf().hand = "SKY", 1
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function()
      return { exports = {
        wallpapers = { { id = "SKY", pattern = "SKY", palette = {
          { 240, 250, 255 }, { 186, 224, 248 }, { 120, 178, 226 }, { 50, 96, 150 } } } },
        wallpaperArt = { SKY = { { by = "GEN3 BOX" } } },
        paintWallpaper = function() error("boom") end,
      } }
    end
    local ok = pcall(function() s:draw() end)
    T.check(ok, "e un painter che esplode nemmeno")
  end

  -- ------- THEME opens the box's chooser, and the screen is the preview
  do
    store.backdrop = "scene"
    saveOf().scene, saveOf().hand = "SKY", 1
    local painted = {}
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return fakeBox(painted) end

    press("select"); s:update()
    local rows = s.viewRows()
    local theme
    for i, row in ipairs(rows) do if row.label == "THEME" then theme = i end end
    T.check(theme ~= nil,
      "il pannello ha una riga THEME, non due righe da scorrere al buio")

    s.view.row = theme
    press("a"); s:update()
    T.check(s.view == nil and s.pick ~= nil,
      "A su THEME apre il selettore invece di cambiare un valore")

    -- muovendosi, lo SFONDO cambia: e' l'anteprima, e non c'e' un pannello
    -- che la copre
    painted = {}
    s:draw()
    local before = painted[1] and painted[1].id
    press("down"); s:update()
    painted = {}
    s:draw()
    local after = painted[1] and painted[1].id
    T.check(before and after and before ~= after,
      "e muovendo giu' lo sfondo dietro cambia davvero")

    -- B rimette quello che c'era
    press("b"); s:update()
    T.check(s.pick == nil, "B chiude il selettore")
    painted = {}
    s:draw()
    T.eq(painted[1] and painted[1].id, "SKY",
      "e rimette la scena che c'era prima di entrare")

    -- A tiene quella scelta
    press("select"); s:update()
    s.view.row = theme
    press("a"); s:update()
    press("down"); s:update()
    local chosen = s.pick.scenes[s.pick.at]
    press("a"); s:update()
    T.check(s.pick == nil, "A chiude il selettore")
    painted = {}
    s:draw()
    T.eq(painted[1] and painted[1].id, chosen, "e tiene quella scelta")
  end

  -- ------- il Pokedex sta in piedi da solo
  --
  -- Due mod che stanno in piedi da sole sono due mod; una che diventa bianca
  -- senza l'altra e' meta' di una. Le scene qui sotto sono disegnate in
  -- questo file, con la sua arte: quelle della mod delle box, se c'e', si
  -- aggiungono in coda.
  do
    -- un save che non ha mai scelto: e' il caso di chi installa solo questa
    saveOf().scene, saveOf().hand = nil, nil
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return nil end
    local scenes = s.sceneList()
    T.check(#scenes >= 6,
      "senza la mod delle box il Pokedex ha comunque le sue scene")
    T.eq(s.sceneTrouble(), nil, "e non si lamenta di niente")
    T.eq(s.handsFor(scenes[1])[1].by, "GEN3 DEX",
      "e la mano di una scena sua e' questa mod")

    -- e le disegna davvero: qualcosa finisce sullo schermo
    local drew = 0
    local G = love.graphics
    local realRect = G.rectangle
    G.rectangle = function() drew = drew + 1 end
    saveOf().scene = scenes[1]
    s:draw()
    G.rectangle = realRect
    T.check(drew > 20, "e disegnandola riempie lo schermo, non lo lascia bianco")

    -- con la mod delle box installata, le sue si aggiungono
    local painted = {}
    s.boxHandle = function() return fakeBox(painted) end
    local both = s.sceneList()
    T.check(#both > #scenes, "con la mod delle box le scene diventano di piu'")
    local hasOwn, hasBorrowed = false, false
    for _, id in ipairs(both) do
      if id == scenes[1] then hasOwn = true end
      if id == "SKY" then hasBorrowed = true end
    end
    T.check(hasOwn and hasBorrowed, "e le due serie convivono nella stessa lista")
  end

  -- ------- una scena tiene i suoi colori
  --
  -- Una scena e' dipinta col SUO RGB, e la passata di palette la
  -- riappiattirebbe su quattro grigi lasciando colorati solo i Pokemon
  -- sopra -- che e' esattamente quello che la mod delle box ha spedito
  -- nella 1.10.1 e corretto nella 1.10.2. Qui la zona di fondo esce dal
  -- rimappaggio quando c'e' una scena, e resta GRAYS quando non c'e'.
  do
    local PaletteFX = require("src.render.PaletteFX")
    -- le zone esistono solo in BIG: in CLASSIC una cella e' tre tessere e
    -- mezza e sgbPalettes risponde nil, quindi qui si guarda la griglia
    -- giusta invece di guardare nel vuoto
    local wasGrid = store.grid
    store.grid = "big"
    local Renderer = require("src.render.Renderer")
    local w0, h0 = Renderer.uiWidth, Renderer.uiHeight
    Renderer.uiWidth, Renderer.uiHeight = 320, 288
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return nil end
    saveOf().scene = nil
    store.backdrop = "scene"
    local zones = s:sgbPalettes()
    if zones then
      T.eq(zones[1].colors, false,
        "con una scena la superficie esce dal rimappaggio")
    end
    -- e SOPRA UNA SCENA non c'e' nessuna zona per cella.
    --
    -- Una zona e' un rettangolo: rimappa anche la scena che si vede dentro
    -- la cella, e con lo sfondo della figura reso trasparente la
    -- riporterebbe a bianco -- il cartoncino bianco sotto i catturati,
    -- grande quanto la cella invece che quanto la figura. Con una scena i
    -- colori viaggiano con la FIGURA (lo shader di paintPic), non col
    -- rettangolo.
    if zones then
      T.eq(#zones, 1, "con una scena c'e' solo la zona di fondo")
    end
    store.backdrop = "white"
    zones = s:sgbPalettes()
    if zones then
      T.check(zones[1].colors == PaletteFX.GRAYS,
        "e senza scena resta il grigio di sempre")
      -- ------- E LE ZONE PER-CELLA NON ESISTONO PIU', SU NESSUNA SUPERFICIE
      --
      -- Prima qui se ne aspettava una per cella occupata. I colori
      -- viaggiano con la FIGURA adesso, sempre: una seconda strada
      -- colorerebbe gli stessi pixel due volte, e sopra una scena
      -- ridipingerebbe tutto il rettangolo della cella -- il cartoncino
      -- bianco per cui questa schermata e' stata segnalata.
      --
      -- E comunque non poteva funzionare ovunque: una zona si indirizza in
      -- TILE e la cella di CLASSIC e' 28, che non e' multiplo di 8. Su quel
      -- layout non veniva emessa nessuna zona e i Pokemon restavano grigi,
      -- che e' come e' stato segnalato.
      T.eq(#zones, 1,
        "una zona sola anche senza scena: la figura e' l'unica strada")
    end
    store.backdrop = "scene"
    store.grid = wasGrid
    Renderer.uiWidth, Renderer.uiHeight = w0, h0
  end

  -- ------- la figura passa dal gancio che una mod di sprite intercetta
  --
  -- Il record della specie e' congelato dopo il caricamento: un pack che
  -- sostituisce l'arte (gli sprite di Crystal, per dirne una) non puo'
  -- riscrivere `spriteFront`. Il seam e' `pokemon.sprite`, alzato da
  -- Sprites.path, e questo schermo era l'unico del gioco che leggeva il
  -- record diretto -- cioe' l'unico che mostrava ancora l'arte vanilla
  -- mentre tutto il resto mostrava quella del pack.
  do
    local Sprites = require("src.pokemon.Sprites")
    local Assets = require("src.render.Assets")
    local real = Sprites.path
    local askedFor, askedKind = nil, nil
    local other = nil
    for _, id in ipairs(ordered) do
      local def = Data.pokemon[id]
      if def and def.spriteFront and def.spriteFront ~= Data.pokemon[ordered[1]].spriteFront then
        other = def.spriteFront
        break
      end
    end
    -- se il dataset ha una seconda figura si intercetta con QUELLA, cosi'
    -- il confronto distingue davvero il gancio dal record; se ne ha una
    -- sola si intercetta con la stessa, e resta comunque vero che la
    -- figura disegnata e' quella che il gancio ha risposto
    local hooked = other or Data.pokemon[ordered[1]].spriteFront
    Sprites.path = function(_, species, side, opts)
      askedFor, askedKind = species, opts and opts.kind
      return hooked, false
    end
    local s = factory.new(fakeGame(3, 0))
    local img = s.picOf(Data.pokemon[ordered[1]])
    Sprites.path = real
    T.eq(askedFor, ordered[1], "la figura si chiede a Sprites.path per specie")
    T.eq(askedKind, "dex", "dicendo quale schermo la sta chiedendo")
    local okReal, want = pcall(Assets.image, hooked)
    T.check(okReal and want and img == want,
      "e quello che torna il gancio e' quello che si disegna")

    -- ...ma un gancio che risponde con qualcosa che NON e' un'immagine non
    -- svuota la cella: si ricade sul record della specie.
    --
    -- Una mod che disegna i Pokemon in un altro modo -- un atlante, un
    -- foglio, roba che Assets.image non carica -- risponde legittimamente
    -- con un percorso che qui non si puo' disegnare, e la 0.16.0 lo leggeva
    -- come "nessuna figura": centocinquanta celle vuote sopra la scena.
    -- nel banco di prova Assets.image non fallisce mai (lo stub restituisce
    -- un'immagine finta per qualsiasi percorso), quindi il fallimento va
    -- messo a mano: e' quello che fa il dispositivo vero con un file che
    -- non c'e'
    local BAD = "no/such/sprite/at/all.png"
    local realImage = Assets.image
    Assets.image = function(path)
      if path == BAD then return nil end
      return realImage(path)
    end
    Sprites.path = function() return BAD, false end
    local s4 = factory.new(fakeGame(3, 0))
    local fallback = s4.picOf(Data.pokemon[ordered[1]])
    Sprites.path = real
    Assets.image = realImage
    local okVanilla, vanilla = pcall(Assets.image,
      Data.pokemon[ordered[1]].spriteFront)
    T.check(okVanilla and vanilla and fallback == vanilla,
      "un percorso che non si carica ricade sulla figura del gioco")
  end

  -- ------- le due colonne del pannello non si toccano
  --
  -- Etichetta a sinistra, valore a destra, e il valore troncato a quello che
  -- resta: con una mano chiamata GEN3 EMBER la prima versione scriveva il
  -- valore SOPRA la parola THEME. Otto pixel di altezza condivisi da due
  -- stringhe sono illeggibili, e un test che guarda solo che non crashi non
  -- se ne accorge mai.
  do
    local painted = {}
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return fakeBox(painted) end
    saveOf().scene, saveOf().hand = "SKY", 2
    local Font = require("src.render.Font")
    local L = { w = 160 }
    local left, right = 6, L.w - 6
    local worst = 0
    for _, row in ipairs(s.viewRows()) do
      local value = tostring(row.value() or "")
      local budget = right - (left + 10 + Font.width(row.label) + 8)
      while #value > 1 and Font.width(value) > budget do
        value = value:sub(1, #value - 1)
      end
      local labelEnd = left + 10 + Font.width(row.label)
      local valueStart = right - Font.width(value)
      worst = math.max(worst, labelEnd - valueStart)
    end
    T.check(worst <= 0,
      "etichetta e valore non si sovrappongono mai, nemmeno col nome piu' lungo")
  end

  -- ------- una mod delle box troppo vecchia lo dice, invece di tacere
  --
  -- Le versioni prima della 1.15.0 esportano la LISTA degli sfondi ma non il
  -- pittore: il selettore si riempiva di nomi e lo sfondo restava quello di
  -- ripiego, cioe' sembrava un'anteprima rotta ed era una dipendenza che
  -- manca. Il motivo e' una stringa che lo schermo puo' mostrare.
  do
    local s = factory.new(fakeGame(3, 0))
    s.boxHandle = function() return nil end
    T.eq(s.sceneTrouble(), "NEEDS GEN3 BOX",
      "senza la mod delle box lo dice")

    s.boxHandle = function()
      return { version = "1.14.2", exports = {
        wallpapers = { { id = "SKY", pattern = "SKY", palette = {
          { 240, 250, 255 }, { 186, 224, 248 }, { 120, 178, 226 }, { 50, 96, 150 } } } },
        wallpaperArt = { SKY = { { by = "GEN3 BOX" } } },
      } }
    end
    T.eq(s.sceneTrouble(), "NEEDS BOX 1.15+",
      "e con una troppo vecchia dice quale versione serve")

    local painted = {}
    s.boxHandle = function() return fakeBox(painted) end
    T.eq(s.sceneTrouble(), nil, "mentre con una buona non si lamenta")
  end

  store.backdrop = "soft"
end

-- ------- FULL SCREEN
--
-- The surface follows the device and the room goes on MORE ROWS. Same
-- arithmetic as the box mod's, and the same limits: what the engine will
-- accept, and whole tiles so a palette zone never starts mid-tile.
do
  store.fullscreen = true
  local G = love.graphics
  local realDim = G.getDimensions
  local unpack = table.unpack or unpack
  local function withWindow(w, h, fn)
    G.getDimensions = function() return w, h end
    local out = { fn() }
    G.getDimensions = realDim
    return unpack(out)
  end

  for _, size in ipairs({ { 1080, 2160 }, { 2400, 1080 }, { 1600, 1200 },
                          { 320, 240 } }) do
    withWindow(size[1], size[2], function()
      local s = factory.new(fakeGame(3, 0))
      local w, h = s:uiSize()
      T.check(w >= 160 and w <= 640 and h >= 144 and h <= 576,
        string.format("finestra %dx%d: superficie accettabile (%dx%d)",
          size[1], size[2], w, h))
      T.check(w % 8 == 0 and h % 8 == 0, "e in tessere intere")
    end)
  end

  -- piu' righe, non righe piu' grandi.
  --
  -- layout() ricade su CLASSIC finche' la superficie del renderer non e'
  -- davvero grande quanto quella chiesta -- e' la guardia che impedisce di
  -- disegnare cinque colonne su una tela da 160 quando qualcosa e' stato
  -- spinto sopra questo schermo -- quindi il test la simula, come fa il
  -- gioco dopo aver onorato uiSize().
  local function fullLayoutOf()
    local Renderer = require("src.render.Renderer")
    local s = factory.new(fakeGame(3, 0))
    local w, h = s:uiSize()
    local prevW, prevH = Renderer.uiWidth, Renderer.uiHeight
    Renderer.uiWidth, Renderer.uiHeight = w, h
    local L = s.layout and s.layout() or nil
    Renderer.uiWidth, Renderer.uiHeight = prevW, prevH
    return L
  end

  store.grid = "big"
  withWindow(1080, 2160, function()
    local L = fullLayoutOf()
    if L then
      T.check(L.full, "col pieno schermo la disposizione e' quella piena")
      T.check(L.rows > 4, "e ci stanno piu' righe delle quattro del Game Boy")
      T.eq(L.cell, 56,
        "con la cella grande: a 28 la figura del Pokemon si disegna dimezzata")
    end
  end)

  -- GRID non viene scavalcato nemmeno qui: e' la stessa domanda -- quanto e'
  -- grande una cella -- e ha una risposta su qualsiasi superficie. Come
  -- nella mod delle box, che e' stata segnalata proprio per questo.
  store.grid = "classic"
  withWindow(1080, 2160, function()
    local L = fullLayoutOf()
    if L then
      T.eq(L.cell, 28, "in pieno schermo GRID CLASSIC da' la cella piccola")
      T.check(L.rows > 8, "e con quella ci stanno molte piu' righe")
    end
  end)
  store.grid = "big"

  store.fullscreen = false
end

-- ------- WHAT'S NEW
--
-- Stessa forma della mod delle box: si apre da solo la prima volta dopo un
-- aggiornamento, si prende i tasti mentre e' aperto, si chiude e non torna.
-- E ogni riga deve ENTRARE nel riquadro: una pagina di testo che sborda e'
-- il difetto che solo una misura vede.
do
  local g = fakeGame(OWNED, SEENX)
  newsStore.newsSeen = nil
  local s = factory.new(g)
  T.check(s.news ~= nil, "senza note lette il popup si apre da solo")
  T.eq(s.news.page, 1, "dalla prima pagina")

  -- giu' non e' un tasto del popup, quindi non deve fare NIENTE: ne'
  -- girare pagina ne' muovere il cursore dietro
  local was = s.index
  press("down"); s:update()
  T.eq(s.index, was, "mentre e' aperto il cursore della lista non si muove")
  T.eq(s.news.page, 1, "e la pagina resta quella")

  press("a"); s:update()
  T.eq(s.news.page, 2, "A gira pagina")
  press("left"); s:update()
  T.eq(s.news.page, 1, "e sinistra torna indietro")

  for _ = 1, #s.newsPages do
    if s.news then press("a"); s:update() end
  end
  T.check(s.news == nil, "A sull'ultima pagina chiude")
  T.eq(newsStore.newsSeen, s.newsVersion,
    "e il salvataggio si segna la versione letta")

  local s2 = factory.new(g)
  T.check(s2.news == nil, "riaprendo la schermata non torna")

  -- dal pannello VIEW si rilegge quando si vuole
  local found = nil
  for _, row in ipairs(s2.viewRows()) do
    if row.label == "WHAT'S NEW" then found = row end
  end
  T.check(found ~= nil, "e c'e' la riga WHAT'S NEW nel pannello VIEW")
  if found then
    found.open()
    T.check(s2.news ~= nil, "che lo riapre")
    press("b"); s2:update()
    T.check(s2.news == nil, "B chiude da qualsiasi pagina")
  end

  -- ------- e adesso lo si DISEGNA davvero
  --
  -- 0.17.0 e' uscita con `fitTo` dentro drawNews: e' il nome che ha la mod
  -- delle box, questa schermata ha `fit`, e quindi era una chiamata a nil
  -- che chiudeva l'applicazione al primo fotogramma del popup. Nessun test
  -- di questo file aveva mai chiamato draw(), quindi 175 controlli verdi
  -- non dicevano niente su una funzione che non esisteva.
  --
  -- love_stub disegna nel vuoto ma ESEGUE tutto, quindi ogni pagina viene
  -- disegnata qui, in tutte e due le griglie.
  do
    local grid = store.grid
    for _, which in ipairs({ "classic", "big" }) do
      store.grid = which
      local s3 = factory.new(g)
      for page = 1, #s3.newsPages do
        s3.news = { page = page }
        local ok, err = pcall(function() s3:draw() end)
        T.check(ok, ("la pagina %d si disegna in %s (%s)")
          :format(page, which, tostring(err)))
      end
      s3.news = nil
      local ok, err = pcall(function() s3:draw() end)
      T.check(ok, ("e la schermata si disegna in %s senza popup (%s)")
        :format(which, tostring(err)))
    end
    store.grid = grid
  end

  local x, y, w, h, k = s2.newsRect()
  local L = s2.layout()
  T.check(x >= 0 and y >= 0 and x + w <= L.w and y + h <= L.h,
    "il riquadro sta dentro la superficie")
  local inner = s2.newsInner()
  h = math.floor(h / k)
  local tooWide, tooTall = {}, {}
  for i, page in ipairs(s2.newsPages) do
    T.check(Font.width(page.title) <= inner,
      "il titolo della pagina " .. i .. " ci sta")
    local rows = 0
    for _, entry in ipairs(page.lines) do
      local text = type(entry) == "table" and entry[1] or entry
      for _, line in ipairs(s2.wrapNews(text, inner)) do
        rows = rows + 1
        if Font.width(line) > inner then
          tooWide[#tooWide + 1] = ("pagina %d: %s"):format(i, line)
        end
      end
    end
    if 14 + rows * 10 + 12 > h then
      tooTall[#tooTall + 1] = ("pagina %d: %d righe"):format(i, rows)
    end
  end
  T.eq(#tooWide, 0, "nessuna riga sborda dal riquadro (" ..
    table.concat(tooWide, "; ") .. ")")
  T.eq(#tooTall, 0, "e nessuna pagina e' piu' lunga del riquadro (" ..
    table.concat(tooTall, "; ") .. ")")

  local all = {}
  for _, page in ipairs(s2.newsPages) do
    for _, entry in ipairs(page.lines) do
      all[#all + 1] = type(entry) == "table" and entry[1] or entry
    end
  end
  local blob = table.concat(all, " ")
  for _, option in ipairs({ "HERE FILTER", "TYPE FILTER", "EVO LINE", "SORT" }) do
    T.check(blob:find(option, 1, true), "the notes say where " .. option .. " is turned off")
  end
  T.check(s2.newsOlderThan("0.19.0", s2.newsVersion), "whoever updates sees them")
  T.check(blob:find("THEME"), "le note dicono dove si cambia lo sfondo")
  T.check(blob:find("OPTIONS"), "e dove si accende il pieno schermo")
  T.check(blob:find("CONTEST"), "e che il contest esiste")
end

-- ------- UN CATTURATO SI MUOVE, UN VISTO STA FERMO
--
-- I pack che animano -- crystal_animated_sprites_with_shiny_visuals e'
-- quello contro cui e' stato scritto -- tengono una cartella per specie e
-- numerano i frame dentro. Il gancio `pokemon.sprite` ne risponde UNO solo
-- (src/pokemon/Sprites.lua:24-41: torna una stringa, mai una lista), ma
-- quel percorso e' la mappa: i fratelli si trovano chiedendoli finche' la
-- risposta e' no.
--
-- Le tre cose che questo blocco tiene ferme, in ordine di quanto fanno
-- male: che i frame si trovino, che il disegno li percorra col tempo, e
-- che un'arte SENZA fratelli -- la ROM -- resti ferma invece di sparire.
-- La terza e' il ripiego, e non ha un ramo suo: "nessun fratello" e
-- "nessun pack" sono la stessa risposta.
do
  local Sprites = require("src.pokemon.Sprites")
  local Assets = require("src.render.Assets")
  local realPath, realImage = Sprites.path, Assets.image
  local DIR, FRAMES = "mods/gen3_dex/assets/anim/", 3
  local function framePath(n) return ("%s%03d.png"):format(DIR, n) end
  local fake = {}
  for i = 1, FRAMES do
    fake[i] = { getWidth = function() return 56 end,
                getHeight = function() return 56 end }
  end
  -- Nel banco di prova Assets.image non fallisce MAI, mentre in gioco
  -- love.graphics.newImage solleva su un file che non c'e'
  -- (src/render/Assets.lua:57-65) e il pcall di tryImage lo raccoglie.
  -- Senza un quarto frame mancante il sondaggio non avrebbe un fondo.
  Assets.image = function(path)
    local n = path:match("^" .. DIR .. "(%d+)%.png$")
    if n then
      local i = tonumber(n)
      if i > FRAMES then error("no such file: " .. path) end
      return fake[i]
    end
    return realImage(path)
  end

  Sprites.path = function() return framePath(1), false end
  local s = factory.new(fakeGame(#ordered, 0))
  T.check(s.picOf(Data.pokemon[ordered[1]]) == fake[1],
    "la figura di partenza e' il primo frame")
  local frames = s.animOf(Data.pokemon[ordered[1]])
  T.check(frames and #frames == FRAMES,
    "i frame accanto al primo si trovano chiedendoli")

  local realGDraw = love.graphics.draw
  local function drawnAt(screen, tick)
    local hit = {}
    screen.sceneTick = tick
    love.graphics.draw = function(img, ...)
      hit[img] = true
      return realGDraw(img, ...)
    end
    screen:draw()
    love.graphics.draw = realGDraw
    return hit
  end

  local atZero = drawnAt(s, 0)
  local atSix = drawnAt(s, 6)
  T.check(atZero[fake[1]], "a tick zero si disegna il primo frame")
  T.check(atSix[fake[2]], "sei fotogrammi dopo si disegna il secondo")
  T.check(not atSix[fake[1]], "e il primo non e' piu' quello disegnato")

  -- un VISTO non si muove: e' meta' dell'informazione che la griglia porta
  local s2 = factory.new(fakeGame(0, #ordered))
  s2.picOf(Data.pokemon[ordered[1]])
  local seenAtSix = drawnAt(s2, 6)
  T.check(seenAtSix[fake[1]], "un visto resta sul primo frame")
  T.check(not seenAtSix[fake[2]], "e non avanza col tempo")

  -- 025.png seguito da 026.png e' la specie DOPO, non il fotogramma dopo:
  -- una serie che non parte da 001 animerebbe un Pikachu in un Raichu.
  Sprites.path = function() return framePath(2), false end
  local s3 = factory.new(fakeGame(#ordered, 0))
  s3.picOf(Data.pokemon[ordered[1]])
  T.check(s3.animOf(Data.pokemon[ordered[1]]) == nil,
    "una figura che non parte da 001 non viene animata")

  -- e il ripiego: l'arte del gioco non ha fratelli e resta ferma
  Sprites.path, Assets.image = realPath, realImage
  local s4 = factory.new(fakeGame(#ordered, 0))
  s4.picOf(Data.pokemon[ordered[1]])
  T.check(s4.animOf(Data.pokemon[ordered[1]]) == nil,
    "l'arte della ROM non ha frame accanto e resta ferma")
end

-- ------- LA POPPUP ESCE SOLO PER UNA FEATURE, O AL PRIMO AVVIO
--
-- Due casi e due soltanto. Il confronto e' PIU' VECCHIO-DI, non
-- DIVERSO-DA: `~=` riapriva il pannello a chi tornava indietro da una
-- prerelease, annunciandogli feature che la build NON ha.
--
-- Qui NEWS_VERSION e la versione del manifest coincidono, ed e' giusto:
-- 0.18.0 CAMBIA quello che lo schermo fa. La regola non e' che debbano
-- differire, e' che NEWS_VERSION non sia INCOLLATA al manifest -- 0.17.1,
-- 0.17.2 e 0.17.3 sono passate senza toccarla.
do
  local s = factory.new(fakeGame(3, 0))
  local older = s.newsOlderThan
  local V = s.newsVersion

  T.check(older(nil, V), "prima installazione: nessun timbro, si apre")
  T.check(older("", V), "e un timbro vuoto conta come nessun timbro")
  T.check(not older(V, V), "chi l'ha gia' vista non la rivede")
  T.check(not older("99.0.0", V),
    "un timbro piu' nuovo della build NON riapre il pannello")
  T.check(older("0.17.0", V), "un aggiornamento che porta la feature la mostra")
  T.check(not older("0.17.3", "0.17.3"),
    "e tre bugfix di fila, che non la toccano, non la mostrano")
  T.check(older("0.17.0-beta.2", "0.18.0"),
    "una prerelease piu' vecchia si aggiorna comunque")
end

-- ------- IL TOCCO
--
-- Spento di default, e finche' e' spento la griglia e' quella di prima: il
-- gancio esce prima di guardare qualsiasi cosa. E' tutto qui "tocco
-- disabilitato = formato standard", senza un ramo apposta.
--
-- Le due azioni passano per lo STESSO codice dei tasti -- il cursore e'
-- `self.index`, aprire e' `self:open` -- perche' un secondo sistema di
-- navigazione in parallelo e' come si finisce con due cursori che non
-- vanno d'accordo.
do
  local optStore = loader.modOptions and loader.modOptions.gen3_dex
  local s = factory.new(fakeGame(3, 0))
  local per = s.layout and (function()
    local L = s.layout(); return (L.cols or 4) * (L.rows or 1)
  end)() or 4

  -- un dito diventa una cella con la stessa aritmetica del disegno,
  -- letta al contrario: cellRect dice dove sta lo slot, slotAt chi c'e'
  for slot = 0, math.min(3, per - 1) do
    local x, y = s.cellRect(slot)
    local L = s.layout()
    T.eq(s.slotAt(x + L.cell / 2, y + L.cell / 2), slot,
      "il centro della cella " .. slot .. " torna alla cella " .. slot)
  end
  local L = s.layout()
  T.check(s.slotAt(L.gridX - 4, L.gridY - 4) == nil,
    "un dito sopra e a sinistra della griglia non e' su nessuna cella")

  -- il PRIMO tocco su una cella sposta solo il cursore, il SECONDO apre:
  -- su un telefono una cella e' pochi millimetri, e aprire al primo tocco
  -- vuol dire aprire quello che ti capita sotto il dito
  s.index = 0
  T.check(s.touchTap(1) == true, "il primo tocco su un'altra cella fa qualcosa")
  T.eq(s.index, 1, "e quel qualcosa e' spostarci il cursore, non aprire")
  T.check(s.choice == nil, "niente si e' aperto al primo tocco")
  s.touchTap(1)
  T.check(s.choice ~= nil, "il secondo tocco sulla stessa cella apre")

  -- una cella oltre la fine della lista non fa niente invece di sbagliare
  T.check(s.touchTap(9999) == false, "un tocco fuori dalla lista non fa nulla")

  -- il trascinamento pagina, e su una lista che sta in una pagina sola non
  -- ha niente da paginare
  local s2 = factory.new(fakeGame(3, 0))
  local n = #s2.entries
  s2.index = 0
  if n > per then
    T.check(s2.pageBy(1) == true, "trascinare in su cambia pagina")
    T.check(s2.index >= per, "e il cursore va nella pagina dopo")
    T.check(s2.pageBy(-1) == true, "e in giu' si torna")
    T.eq(s2.index, 0, "alla prima")
    T.check(s2.pageBy(-1) == false, "e sotto la prima non si scende")
  else
    T.check(s2.pageBy(1) == false,
      "con una pagina sola non c'e' niente da paginare")
  end

  -- un popup aperto si tiene il dito come si tiene i tasti: la griglia dietro
  -- non si muove, e il trascinamento arriva al popup come un tasto vero
  do
    local g3 = fakeGame(3, 0)
    local tapped = {}
    g3.input = g3.input or {}
    g3.input.sourcePress = function(_, btn) tapped[#tapped + 1] = btn end
    g3.input.sourceRelease = function() end
    local s3 = factory.new(g3)
    s3.index = 0
    s3.pick = { scenes = { "A", "B" }, at = 1, hand = 1 }
    T.check(s3.pageBy(1) == true, "col chooser aperto il trascinamento e' suo")
    T.eq(s3.index, 0, "e la griglia dietro non si muove")
    T.eq(tapped[1], "down", "arriva come DOWN")
    T.check(s3.touchTap(1) == false, "e un tocco non sposta il cursore dietro")
    s3.pick = nil
    s3.view = { row = 1 }
    T.check(s3.pageBy(-1) == true, "lo stesso col pannello VIEW")
    T.eq(tapped[2], "up", "dove indietro e' UP")
    s3.view = nil
    s3.news = { page = 1 }
    s3.pageBy(1)
    T.eq(tapped[3], "right", "e su WHAT'S NEW si gira pagina")
    s3.news = nil
  end

  -- ------- IL PINCH CAMBIA DAVVERO LA GRIGLIA
  --
  -- `mod.options` e' di sola LETTURA: ha `define` e `get` e nient'altro
  -- (src/mods/Loader.lua:1493-1510). La prima versione del pinch chiamava
  -- `mod.options:set`, che non esiste, dentro un pcall -- quindi falliva in
  -- silenzio e il gesto sembrava non fare niente. La scelta vive nel SAVE,
  -- che si puo' scrivere, e viene letta prima dell'opzione.
  do
    local store = loader.modSave and loader.modSave.gen3_dex
    local had = store and store.grid
    local s3 = factory.new(fakeGame(3, 0))
    if s3.setGridChoice and s3.gridChoice then
      local from = s3.gridChoice()
      local to = from == "big" and "classic" or "big"
      T.check(s3.setGridChoice(to) == true, "il pinch cambia la griglia")
      T.eq(s3.gridChoice(), to, "e la scelta e' quella nuova")
      T.check(s3.setGridChoice(to) == false,
        "chiedere la misura che hai gia' non e' un cambiamento")
      -- e la scelta sopravvive alla schermata, perche' sta nel save
      local s4 = factory.new(fakeGame(3, 0))
      T.eq(s4.gridChoice(), to, "e sopravvive a uscire e rientrare")
      s3.setGridChoice(from)
    end
    if store then store.grid = had end
  end

  if optStore then optStore.touch = nil end
end

-- ------- I DEFAULT SPEDITI SONO ACCESI, E BACKDROP NON E' PIU' UN'OPZIONE
--
-- Il banco di prova li spegne in cima per non riscrivere trenta blocchi,
-- quindi il valore che vede chi installa va letto sullo SCHEMA.
do
  local schema = loader.optionSchemas and loader.optionSchemas.gen3_dex
  T.check(schema ~= nil, "lo schema delle opzioni c'e'")
  if schema then
    local seen = {}
    for _, row in ipairs(schema) do seen[row.key] = row end
    T.check(seen.fullscreen and seen.fullscreen.default == true,
      "FULL SCREEN parte acceso")
    T.check(seen.touch and seen.touch.default == true,
      "e TOUCH pure -- si tornano a spegnere dalle opzioni")
    T.check(seen.backdrop == nil,
      "BACKDROP non e' piu' una riga: si sceglie dalla schermata, dove si " ..
      "vede quello che si sta scegliendo")
  end
end

-- ------- L'OPZIONE ANIMATE ESISTE E HA LE TRE SCELTE
do
  local schema = loader.optionSchemas and loader.optionSchemas.gen3_dex
  if schema then
    local row
    for _, r in ipairs(schema) do if r.key == "anim" then row = r end end
    T.check(row ~= nil, "il dex ha la riga ANIMATE")
    local want = { all = false, one = false, off = false }
    for _, c in ipairs((row and row.choices) or {}) do
      if want[c[2]] ~= nil then want[c[2]] = true end
    end
    T.check(want.all and want.one and want.off,
      "con ALL, ONE e OFF fra le scelte")
  end
end

-- ------- a finger lifted while another screen is on top is gone
--
-- Its release never reaches the grid. Left in the table it makes every later
-- tap look like the second finger of a pinch, and taps stop working.
do
  local g = fakeGame(3, 0)
  local s = factory.new(g)
  local top = s
  g.stack.top = function() return top end
  store.touch, store.grid = true, "classic"
  local function finger(id, phase, slot)
    local x, y = s.cellRect(slot)
    -- the loader's own hooks: Runtime let go of them with run.release()
    return loader.hooks:call("input.pointer", function() return false end, g,
      { id = id, phase = phase, gameX = x + 4, gameY = y + 4, insideGame = true })
  end
  s.toUI = function(x, y) return x, y end
  s.index = 0
  finger("first", "pressed", 0)
  top = {}
  finger("first", "released", 0)
  top = s
  finger("second", "pressed", 1)
  T.eq(finger("second", "released", 1), true, "the next tap is still a tap")
  T.eq(s.index, 1, "and points at its cell")
  store.touch, store.grid = false, "big"
end

-- ------- the species menu owns the finger, as VIEW does
do
  local g = fakeGame(3, 0)
  local tapped = {}
  g.input.sourcePress = function(_, btn) tapped[#tapped + 1] = btn end
  g.input.sourceRelease = function() end
  local s = factory.new(g)
  s:open(s.entries[1].def.id)
  T.check(s.touchTap(1) == false, "a tap does not reach the grid under the menu")
  T.eq(s.index, 0, "so the cursor stays on the species the menu is about")
  T.check(s.pageBy(1) == true, "a drag belongs to the menu")
  T.eq(tapped[1], "down", "and moves its cursor")
end

-- ------- the finger that held still during a pinch is not a tap
do
  local g = fakeGame(3, 0)
  local s = factory.new(g)
  g.stack.top = function() return s end
  s.toUI = function(x, y) return x, y end
  store.touch, store.grid = true, "classic"
  local x, y = s.cellRect(1)
  local function finger(id, phase, dx)
    return loader.hooks:call("input.pointer", function() return false end, g,
      { id = id, phase = phase, gameX = x + 4 + dx, gameY = y + 4, insideGame = true })
  end
  s.index = 0
  finger("still", "pressed", 0)
  finger("moving", "pressed", 40)
  finger("moving", "moved", 60)
  finger("moving", "released", 60)
  finger("still", "released", 0)
  T.eq(s.index, 0, "lifting it leaves the cursor alone")
  finger("next", "pressed", 0)
  finger("next", "released", 0)
  T.eq(s.index, 1, "and the next tap works")
  store.touch, store.grid = false, "big"
end

-- ------- UP, DOWN and START keep the column over a short last row
do
  local s = factory.new(fakeGame(#ordered, 0))
  local e = s.entries[1]
  s.entries = {}
  for i = 1, 23 do s.entries[i] = e end   -- 5 columns, 3 in the last row
  local function go(k, from) s.index = from; press(k); s:update(); return s.index end
  T.eq(go("up", 1), 21, "UP from the top lands under the same column")
  T.eq(go("down", 21), 1, "and DOWN comes back to it")
  T.eq(go("up", 4), 19, "a column the last row lacks stops one row higher")
  T.eq(go("down", 19), 4, "and DOWN skips the hole")
  T.eq(go("start", 2), 22, "START jumps a page")
  s.entries = { e, e, e }
  T.eq(go("down", 1), 1, "one short row: DOWN has nowhere to go")
  T.eq(go("start", 1), 1, "nor has START")
  s.entries = {}
  T.eq(go("down", 0), 0, "and an empty list is left alone")
  pressed = {}
end

-- ------- a faded picture leaves the engine's canvas and transform alone
--
-- The engine draws screens into a canvas of its own, and Gold scales and moves
-- them on top of that. The fade goes through a second canvas.
do
  local G = love.graphics
  local real, fxShader, fxSend = {}, PaletteFX.shader, PaletteFX.sendColors
  for _, k in ipairs({ "push", "pop", "origin", "setCanvas", "draw" }) do real[k] = G[k] end
  local state, saved, drawn = { canvas = "engine", moved = true }, {}, {}
  G.push = function() saved[#saved + 1] = { canvas = state.canvas, moved = state.moved } end
  G.pop = function() state = table.remove(saved) end
  G.origin = function() state.moved = false end
  G.setCanvas = function(c) state.canvas = c end
  local broken = false
  G.draw = function(img)
    if broken and img == "pic" then error("no") end
    drawn[#drawn + 1] = { img = img, canvas = state.canvas, moved = state.moved }
  end
  PaletteFX.shader = function() return {} end
  PaletteFX.sendColors = function() end
  local colours = assert(loadfile(DIR .. "/lib/gen12/colours.lua"))()(function() return true end)
  local pic = { image = "pic", w = 56, h = 56 }
  colours.draw(pic, 0, 0, 1, { 1, 2, 3, 4 }, 0.3)
  local canvasAfter, first, second = state.canvas, drawn[1], drawn[2]
  broken = true
  colours.draw(pic, 0, 0, 1, { 1, 2, 3, 4 }, 0.3)
  local depth, canvasAfterError = #saved, state.canvas
  for k, fn in pairs(real) do G[k] = fn end
  PaletteFX.shader, PaletteFX.sendColors = fxShader, fxSend
  T.eq(first.moved, false, "the picture is drawn at the corner of its own canvas")
  T.eq(second.canvas, "engine", "and the faded one on the engine's")
  T.eq(second.moved, true, "where the screen put it")
  T.eq(canvasAfter, "engine", "which stays the target for the rest of the frame")
  T.eq(depth, 0, "a draw that fails leaves nothing pushed")
  T.eq(canvasAfterError, "engine", "nor another canvas")
end

-- ------- on Gold, AREA opens the nest map and DATA the entry
do
  local Screens = require("src.ui.Screens")
  local realPush = Screens.push
  local opened
  Screens.push = function(_, id, opts)
    opened = { id = id, opts = opts, view = "entry" }
    return opened
  end
  local g = fakeGame(3, 0)
  g.save.generation = 2
  local s = factory.new(g)
  local act = {}
  for _, c in ipairs(s.choices) do act[c.label] = c.act end
  act.AREA(ordered[1])
  T.eq(opened.id, "Gen2PokedexMenu", "AREA goes through Gold's Pokedex")
  T.eq(opened.view, "area", "and lands on its map")
  T.eq(opened.opts.entrySpecies, ordered[1], "for that species")
  act.DATA(ordered[1])
  T.eq(opened.view, "entry", "DATA stays on the entry")
  Screens.push = realPush
end

-- ------- on Gold, CLASSIC after BIG is not where BIG was
--
-- BIG scales itself and records how; CLASSIC is scaled by the engine, so the
-- record of a BIG frame must not be used to place a finger on it.
do
  local G = love.graphics
  local realDim = G.getDimensions
  G.getDimensions = function() return 960, 864 end
  local function gold()
    local g = fakeGame(3, 0)
    g.save.generation = 2
    return factory.new(g)
  end
  store.grid = "classic"
  local x, y = gold().toUI(300, 500)
  store.grid = "big"
  local s = gold()
  s:drawWidescreen(960, 864)
  store.grid = "classic"
  local x2, y2 = s.toUI(300, 500)
  T.check(x2 == x and y2 == y,
    ("a finger lands where CLASSIC is drawn (%s,%s, want %s,%s)"):format(x2, y2, x, y))
  store.grid = "big"
  G.getDimensions = realDim
end

-- ------- HERE: the wild species of the map underfoot, on both table shapes

for generation = 1, 2 do
  local label = "gen " .. generation .. ": "
  local D = T.fixtures.fresh()
  setmetatable(D, { __index = function(_, k)
    local v = Data[k]
    if type(v) == "function" then return v end
    return nil
  end })
  local hereRun = T.sdk.loadMod(DIR, { data = D, generation = generation })
  hereRun.loader.modOptions = { gen3_dex = { fullscreen = false, touch = false } }
  hereRun.loader.modSave = { gen3_dex = { newsSeen = NEWS_SEEN_FUTURE } }
  local A, C = "FIXMON_A", "FIXMON_C"
  if generation == 2 then
    D.gen2Encounters = {
      grass = { FIX_ROUTE = { rates = { MORN = 25, DAY = 25, NITE = 25 }, slots = {
        MORN = { { species = A, level = 2 } }, DAY = { { species = A, level = 2 } },
        NITE = { { species = C, level = 2 } } } } },
      water = {}, swarmGrass = {}, swarmWater = {},
    }
  end
  local g = fakeGame(0, 0)
  g.data = D
  g.save = { generation = generation, pokedex = { seen = { [A] = true }, owned = {} } }
  local world = { isOverworld = true, map = { id = "FIX_ROUTE" } }
  g.overworld, g.world = world, world
  hereRun.loader.game = g

  local function show(id)
    local s = D.screens.Gen3Dex.new(g)
    press("select"); s:update()
    local filters = hereRun.loader.exports.gen3_dex.filters
    for _ = 1, #filters do
      press("right"); s:update()
      if filters[s.filter].id == id then return s end
    end
    return nil
  end

  local s = show("here")
  T.check(s ~= nil, label .. "SHOW reaches HERE on a map with wild Pokemon")
  if s then
    local ids = {}
    for _, e in ipairs(s.entries) do ids[e.def.id] = e.state end
    T.eq(#s.entries, 2, label .. "HERE lists the map's species and no other")
    T.eq(ids[A], "seen", label .. "the one met")
    T.eq(ids[C], "unknown", label .. "and the one never met, still unknown")

    local drawn, text = {}, {}
    local realPicture, realIcon, realDraw = s.drawPicture, s.drawMenuIcon, Font.draw
    s.view = nil
    s.drawMenuIcon = function(def) drawn[def.id] = true; return true end
    s.drawPicture = function(e) drawn[e.def.id] = true end
    Font.draw = function(str) text[#text + 1] = tostring(str) end
    for i, e in ipairs(s.entries) do if e.def.id == C then s.index = i - 1 end end
    s:draw()
    s.drawPicture, s.drawMenuIcon, Font.draw = realPicture, realIcon, realDraw
    local all = table.concat(text, "|")
    T.check(drawn[A] and not drawn[C], label .. "the species never met is an empty cell")
    T.check(all:find("|-----|", 1, true) ~= nil, label .. "with neither name nor number (" .. all .. ")")
  end

  -- HERE FILTER: on by default (all of the above), and off it leaves nothing
  local options = hereRun.loader.modOptions.gen3_dex
  local live = show("here")
  live.index = 1
  options.here = false
  pressed = {}; live:update()
  T.eq(hereRun.loader.exports.gen3_dex.filters[live.filter].id, "all",
    label .. "HERE switched off while in use goes back to ALL")
  T.eq(#live.entries, 3, label .. "with the whole dex")
  T.eq(live.index, 0, label .. "from the first cell")
  T.eq(show("here"), nil, label .. "and SHOW no longer offers it")
  options.here = true
  T.check(show("here") ~= nil, label .. "switched on it is back")
  options.here = nil

  world.map.id = "FIX_TOWN"
  T.eq(show("here"), nil, label .. "HERE is stepped over on a map without wild Pokemon")
  world.map.id = "FIX_ROUTE"
  D.encounters, D.gen2Encounters = nil, nil
  T.eq(show("here"), nil, label .. "and where the game has no encounter data")
  hereRun.release()
end

-- ------- a small dex of our own, for TYPE, SORT and EVO

-- Eight species: a three-stage line, a branching one with a baby before it,
-- and one that evolves neither way. Numbers, names and types disagree on
-- purpose, so every order is its own.
local function smallDex(generation)
  local D = T.fixtures.fresh()
  setmetatable(D, { __index = function(_, k)
    local v = Data[k]
    if type(v) == "function" then return v end
    return nil
  end })
  local base = D.pokemon.FIXMON_A
  D.pokemon = {}
  local function add(id, n, name, types, into)
    local def = {}
    for k, v in pairs(base) do def[k] = v end
    def.id, def.dex, def.index, def.name, def.types = id, n, n, name, types
    def.evolutions = {}
    for i, target in ipairs(into or {}) do
      def.evolutions[i] = { method = "LEVEL", level = 16,
        [generation == 2 and "into" or "species"] = target }
    end
    D.pokemon[id] = def
  end
  add("LINE1", 1, "MOSS", { "GRASS", "POISON" }, { "LINE2" })
  add("LINE2", 2, "FERN", { "GRASS", "POISON" }, { "LINE3" })
  add("LINE3", 3, "TREE", { "GRASS", "POISON" })
  add("FORK", 4, "FOX", { "NORMAL" }, { "FORKA", "FORKB", "FORKC" })
  add("FORKA", 5, "WAVE", { "WATER" })
  add("FORKB", 6, "BOLT", { "FIRE" })
  add("FORKC", 7, "ASH", { "FIRE" })
  add("ALONE", 8, "ALOE", { "PSYCHIC_TYPE" })
  return D
end

-- `seen` and `owned` are lists of ids
local function smallGame(generation, seen, owned)
  local D = smallDex(generation)
  local r = T.sdk.loadMod(DIR, { data = D, generation = generation })
  local options = { fullscreen = false, touch = false }
  r.loader.modOptions = { gen3_dex = options }
  r.loader.modSave = { gen3_dex = { newsSeen = NEWS_SEEN_FUTURE } }
  local g = fakeGame(0, 0)
  g.data = D
  local dex = { seen = {}, owned = {} }
  for _, id in ipairs(seen) do dex.seen[id] = true end
  for _, id in ipairs(owned) do dex.seen[id], dex.owned[id] = true, true end
  g.save = { generation = generation, pokedex = dex }
  r.loader.game = g
  return D.screens.Gen3Dex.new(g), options, r, g
end

local function idsOf(s)
  local out = {}
  for i, e in ipairs(s.entries) do out[i] = e.def.id end
  return table.concat(out, " ")
end

local function rowOf(s, label)
  for _, row in ipairs(s.viewRows()) do if row.label == label then return row end end
  return nil
end

local function textOf(s)
  local text, real = {}, Font.draw
  Font.draw = function(str) text[#text + 1] = tostring(str) end
  local ok, err = pcall(s.draw, s)
  Font.draw = real
  T.check(ok, "the screen draws (" .. tostring(err) .. ")")
  return "|" .. table.concat(text, "|") .. "|"
end

-- the whole of a SHOW / TYPE / SORT wheel, back to where it started
local function pick(s, label, value)
  for _ = 1, 12 do
    local row = rowOf(s, label)
    if row.value() == value then return true end
    row.step(1)
  end
  return false
end

-- ------- TYPE: one type, among the species already met

for generation = 1, 2 do
  local label = "gen " .. generation .. " TYPE: "
  local s, options, r, g = smallGame(generation, { "FORKB", "FORKA" }, { "LINE1", "FORKC" })
  local wheel = {}
  for _ = 1, 6 do
    wheel[#wheel + 1] = rowOf(s, "TYPE").value()
    rowOf(s, "TYPE").step(1)
  end
  T.eq(table.concat(wheel, " "), "ANY FIRE GRASS POISON WATER ANY",
    label .. "the wheel has the types met and no other")
  s.type = nil; s.rebuild()

  s.index = 7
  T.check(pick(s, "TYPE", "GRASS"), label .. "GRASS can be picked")
  T.eq(idsOf(s), "LINE1", label .. "a species never met is not listed, though it is GRASS")
  T.eq(s.index, 0, label .. "and the cursor is on the first of the shorter list")
  T.check(textOf(s):find("GRASS", 1, true) ~= nil, label .. "the header says which type")
  pick(s, "TYPE", "POISON")
  T.eq(idsOf(s), "LINE1", label .. "the second type counts too")

  pick(s, "TYPE", "FIRE")
  T.eq(idsOf(s), "FORKB FORKC", label .. "both FIRE species met")
  pick(s, "SHOW", "OWNED")
  T.eq(idsOf(s), "FORKC", label .. "with OWNED, the caught one")
  pick(s, "SHOW", "MISSING")
  T.eq(idsOf(s), "FORKB", label .. "with MISSING, the one only seen")

  -- with HERE
  local here = { LINE2 = true, FORKB = true, FORKA = true }
  s.here = function() return here end
  pick(s, "SHOW", "HERE")
  T.eq(idsOf(s), "FORKB", label .. "with HERE, the FIRE one of this map")

  -- nothing left: every key and the drawing survive it
  pick(s, "SHOW", "SEEN ONLY")
  pick(s, "TYPE", "GRASS")
  T.eq(#s.entries, 0, label .. "SEEN ONLY and GRASS is empty")
  for _, k in ipairs({ "left", "right", "up", "down", "start", "a" }) do
    press(k); s:update()
    T.eq(s.index, 0, label .. k .. " on an empty list moves nothing")
  end
  T.check(s.choice == nil, label .. "and A opens nothing")
  T.eq(s.pageBy(1), false, label .. "a drag turns no page")
  T.eq(s.touchTap(0), false, label .. "a tap opens nothing")
  T.check(textOf(s):find("NOTHING HERE", 1, true) ~= nil, label .. "and it says so")

  -- off while in use, with the panel open on its last row
  pick(s, "SHOW", "ALL")
  press("select"); s:update()
  s.view.row = #s.viewRows()
  options.types = false
  pressed = {}; s:update()
  T.eq(#s.entries, 8, label .. "switched off, the whole dex is back")
  T.eq(rowOf(s, "TYPE"), nil, label .. "and the row is gone")
  T.check(textOf(s):find("GRASS", 1, true) == nil, label .. "and so is the header's type")
  options.types = nil
  T.check(rowOf(s, "TYPE") ~= nil, label .. "by default it is there")

  g.save.pokedex = { seen = {}, owned = {} }
  T.eq(rowOf(r.data.screens.Gen3Dex.new(g), "TYPE"), nil, label .. "with nobody met there is no type to pick")
  r.release()
end

-- ------- EVO: the evolution line, from the species menu

for generation = 1, 2 do
  local label = "gen " .. generation .. " EVO: "
  local s, options, r, g = smallGame(generation, { "LINE2", "ALONE" }, { "FORK", "FORKC" })
  local function open(id)
    s.evo, s.choice = nil, nil
    for i, e in ipairs(s.entries) do if e.def.id == id then s.index = i - 1 end end
    press("a"); s:update()
    for i, c in ipairs(s.choices) do if c.label == "EVO" then s.choice.index = i end end
    press("a"); s:update()
    return s.evo
  end
  local function line()
    local out = {}
    for i, node in ipairs(s.evo.nodes) do out[i] = node.y .. node.id end
    return table.concat(out, " ")
  end
  -- which species the panel draws, the grid behind it left out
  local function drawnOf()
    local drawn, real = {}, s.drawSpecies
    s.drawSpecies = function(e, x, y, cell) if e.state ~= "unknown" then
      drawn[#drawn + 1] = e.def.id end; return real(e, x, y, cell) end
    local text = textOf(s)
    s.drawSpecies = real
    return table.concat(drawn, " "), text
  end

  T.check(open("LINE2") ~= nil, label .. "the species menu opens it")
  T.eq(line(), "0LINE1 1LINE2 2LINE3", label .. "the whole line, from any stage of it")
  T.eq(s.evo.nodes[s.evo.at].id, "LINE2", label .. "the cursor on the species it was asked for")
  local drawn, text = drawnOf()
  T.eq(drawn, "LINE2", label .. "only the stage met has a picture")
  T.check(text:find("002 FERN", 1, true) ~= nil, label .. "and a name")
  press("right"); s:update()
  drawn, text = drawnOf()
  T.check(text:find("|-----|", 1, true) ~= nil and not text:find("TREE", 1, true)
    and not text:find("003", 1, true), label .. "a stage never met has neither name nor number")
  local index = s.index
  T.eq(s.touchTap(0), false, label .. "a tap does not reach the grid under it")
  press("b"); s:update()
  T.eq(s.evo, nil, label .. "B closes it")
  T.eq(s.index, index, label .. "with the grid where it was")

  -- branches: the ones met first, or the gap would name the missing one
  open("FORKC")
  T.eq(line(), "0FORK 1FORKC 1FORKA 1FORKB", label .. "every branch, side by side")
  T.eq(s.evo.nodes[2].x .. " " .. s.evo.nodes[3].x .. " " .. s.evo.nodes[4].x, "-1 0 1",
    label .. "centred under the species they come from")
  T.eq((drawnOf()), "FORK FORKC", label .. "the branches never met are empty")

  open("ALONE")
  T.eq(line(), "0ALONE", label .. "a species that does not evolve is alone")
  drawn, text = drawnOf()
  T.check(text:find("NO EVOLUTIONS", 1, true) ~= nil, label .. "and it says so")
  for _, k in ipairs({ "left", "right", "up", "down" }) do press(k); s:update() end
  T.eq(s.evo.at, 1, label .. "the cursor has nowhere to go")

  -- a mod can write a line that loops
  local fork = r.data.pokemon.FORKC
  fork.evolutions = { { method = "LEVEL", level = 1, into = "FORK", species = "FORK" } }
  T.check(open("FORKC") ~= nil and #s.evo.nodes == 4, label .. "a line that loops still ends")
  fork.evolutions = {}

  options.evo = false
  pressed = {}; s:update()
  T.eq(s.evo, nil, label .. "EVO LINE off closes it")
  T.eq(open("LINE2"), nil, label .. "and the menu cannot open it")
  T.eq(#s.choices, 3, label .. "its entry is gone")
  options.evo = nil
  T.check(open("LINE2") ~= nil, label .. "by default it is there")
  r.release()
end

-- ------- SORT: number, name, type; the species never met last

for generation = 1, 2 do
  local label = "gen " .. generation .. " SORT: "
  -- met: TREE 3 GRASS, FOX 4 NORMAL, BOLT 6 FIRE, ASH 7 FIRE
  local s, options, r = smallGame(generation, { "FORKB", "FORK" }, { "LINE3", "FORKC" })
  T.eq(rowOf(s, "SORT").value(), "NUMBER", label .. "it opens by number")
  T.eq(idsOf(s), "LINE1 LINE2 LINE3 FORK FORKA FORKB FORKC ALONE", label .. "with the gaps where they were")
  s.index = 7
  rowOf(s, "SORT").step(1)
  T.eq(rowOf(s, "SORT").value(), "NAME", label .. "then by name")
  T.eq(idsOf(s), "FORKC FORKB FORK LINE3 LINE1 LINE2 FORKA ALONE",
    label .. "the met by name, the others last in dex order")
  T.eq(s.index, 0, label .. "from the first cell")
  rowOf(s, "SORT").step(1)
  T.eq(rowOf(s, "SORT").value(), "TYPE", label .. "then by type")
  T.eq(idsOf(s), "FORKB FORKC LINE3 FORK LINE1 LINE2 FORKA ALONE",
    label .. "FIRE, GRASS, NORMAL, and by number inside a type")

  -- the name and the type of a species never met change nothing
  local before = idsOf(s)
  local hidden = r.data.pokemon.ALONE
  hidden.name, hidden.types = "AAAA", { "BUG" }
  s.rebuild()
  T.eq(idsOf(s), before, label .. "a species never met does not move by type")
  rowOf(s, "SORT").step(-1)
  T.check(idsOf(s):find("ALONE$") ~= nil, label .. "nor by name")

  -- on top of the filters
  pick(s, "SHOW", "MISSING")
  T.eq(idsOf(s), "FORKB FORK LINE1 LINE2 FORKA ALONE", label .. "MISSING is sorted too")
  pick(s, "TYPE", "FIRE")
  T.eq(idsOf(s), "FORKB", label .. "and TYPE")
  s.type = nil
  s.here = function() return { LINE1 = true, FORK = true, FORKA = true, FORKC = true } end
  pick(s, "SHOW", "HERE")
  T.eq(idsOf(s), "FORKC FORK LINE1 FORKA", label .. "and HERE")
  pick(s, "SORT", "NUMBER")
  T.eq(idsOf(s), "FORK FORKC LINE1 FORKA",
    label .. "in HERE the species never met are last by number too")

  pick(s, "SHOW", "ALL")
  pick(s, "SORT", "NAME")
  s.index = 3
  options.sort = false
  pressed = {}; s:update()
  T.eq(idsOf(s), "LINE1 LINE2 LINE3 FORK FORKA FORKB FORKC ALONE", label .. "off, it is by number again")
  T.eq(s.index, 0, label .. "from the first cell")
  T.eq(rowOf(s, "SORT"), nil, label .. "without its row")
  options.sort = nil
  T.check(rowOf(s, "SORT") ~= nil, label .. "by default it is there")
  r.release()
end

-- the panel stays on the surface, five branches included, on the smallest screen
do
  local s = smallGame(1, { "FORK" }, {})
  local data = s.game.data.pokemon
  data.FORK.evolutions, data.LINE2.evolutions = {}, {}
  for i, id in ipairs({ "FORKA", "FORKB", "FORKC", "LINE1", "ALONE" }) do
    data.FORK.evolutions[i] = { method = "LEVEL", level = 1, species = id }
  end
  s.openEvo("FORK")
  local L = s.layout()
  local G, worst, real = love.graphics, 0, love.graphics.rectangle
  G.rectangle = function(_, x, y, w, h)
    if x < 0 or y < 0 or x + w > L.w or y + h > L.h - 24 then worst = worst + 1 end
  end
  s.drawEvo(L)
  G.rectangle = real
  T.eq(L.w .. " " .. s.evo.rows, "160 3", "EVO: three rows on a 160-wide screen")
  T.eq(worst, 0, "EVO: and no cell off it")
end

T.finish("gen3_dex")
