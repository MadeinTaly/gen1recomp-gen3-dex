-- WHAT'S NEW on Gen 1/2: opens by itself on a first install and after an update
-- that changed what the mod does, and again from the VIEW panel.
local Font = require("src.render.Font")
local PaletteFX = require("src.render.PaletteFX")
local Strings = require("src.core.Strings")

-- NOT the manifest's version: bump it when a page describes something a player
-- can now do and could not before. A release that only fixes bugs leaves it.
local VERSION = "0.24.0"
local ACCENT = { 32, 96, 208 }

-- a line is { text, highlighted }
local PAGES = {
  {
    title = "HERE",
    lines = {
      { "SELECT, then SHOW", true },
      { "until HERE.", true },
      { "The wild Pokemon" },
      { "of the map you" },
      { "are on." },
      { "" },
      { "To turn it off:" },
      { "START - MODS -" },
      { "OPTIONS -" },
      { "HERE FILTER" },
    },
  },
  {
    title = "TYPE",
    lines = {
      { "SELECT, then TYPE", true },
      { "Only one type, of" },
      { "those you met." },
      { "SHOW still works" },
      { "with it." },
      { "" },
      { "To turn it off:" },
      { "START - MODS -" },
      { "OPTIONS -" },
      { "TYPE FILTER" },
    },
  },
  {
    title = "EVO LINE",
    lines = {
      { "A on a Pokemon,", true },
      { "then EVO.", true },
      { "Every stage. One" },
      { "you never met is" },
      { "an empty box." },
      { "" },
      { "To turn it off:" },
      { "START - MODS -" },
      { "OPTIONS -" },
      { "EVO LINE" },
    },
  },
  {
    title = "SORT",
    lines = {
      { "SELECT, then SORT", true },
      { "By number, name" },
      { "or type. Those" },
      { "never met go last" },
      { "by name and type." },
      { "" },
      { "To turn it off:" },
      { "START - MODS -" },
      { "OPTIONS - SORT" },
    },
  },
  {
    title = "TOUCH",
    lines = {
      { "Read it with", true },
      { "your fingers.", true },
      { "" },
      { "Tap to point," },
      { "tap again to" },
      { "open." },
      { "" },
      { "Drag: page." },
      { "Pinch: zoom." },
    },
  },
  {
    title = "TURN IT OFF",
    lines = {
      { "It is on from" },
      { "the start. To" },
      { "change it:" },
      { "" },
      { "START - MODS -", true },
      { "OPTIONS - TOUCH", true },
      { "" },
      { "Made for" },
      { "phones." },
    },
  },
  {
    title = "THEY MOVE NOW",
    lines = {
      { "Caught Pokemon", true },
      { "animate.", true },
      { "" },
      { "Seen ones stay" },
      { "still and pale." },
      { "" },
      { "Needs a sprite" },
      { "pack that draws" },
      { "frames." },
    },
  },
  {
    title = "BACKDROPS",
    lines = {
      { "103 backdrops", true },
      { "behind the list.", true },
      { "" },
      { "Scenes drawn here" },
      { "and tiles by nine" },
      { "artists." },
      { "" },
      { "Next page: how" },
      { "to change one." },
    },
  },
  {
    title = "SET A BACKDROP",
    lines = {
      { "SELECT opens the" },
      { "VIEW panel." },
      { "" },
      { "A on THEME opens", true },
      { "the chooser.", true },
      { "" },
      { "Up, down: scene" },
      { "Left, right: who" },
      { "A: keep it" },
    },
  },
  {
    title = "FULL SCREEN",
    lines = {
      { "The list fills", true },
      { "your whole", true },
      { "device, many more", true },
      { "rows at once.", true },
      { "" },
      { "It is on until" },
      { "you turn it off." },
      { "" },
      { "Next page: where" },
    },
  },
  {
    title = "CHANGE IT",
    lines = {
      { "OPTIONS, then" },
      { "MODS, then" },
      { "GEN 3 DEX, then", true },
      { "FULL SCREEN.", true },
      { "" },
      { "GRID is there" },
      { "too: CLASSIC fits" },
      { "more rows, BIG" },
      { "draws them whole." },
    },
  },
  {
    title = "THE PICTURES",
    lines = {
      { "No more white", true },
      { "card under the", true },
      { "caught ones: the", true },
      { "scene shows.", true },
      { "" },
      { "A sprite pack is" },
      { "used here now," },
      { "Crystal art and" },
      { "the rest." },
    },
  },
  {
    title = "THE CONTEST",
    lines = {
      { "Your backdrop can", true },
      { "ship with the", true },
      { "mod.", true },
      { "" },
      { "A tile of 64x64" },
      { "that repeats, or" },
      { "a 160x144 scene." },
      { "" },
      { "See CONTEST.md", true },
      { "on the mod page." },
    },
  },
}

-- Older-than, not different-from: somebody who went back from a prerelease must
-- not be told about features this build does not have.
local function olderThan(seen, target)
  if seen == nil or seen == "" then return true end -- first install
  if seen == target then return false end
  local function parts(v)
    local out = {}
    for n in tostring(v):gmatch("%d+") do out[#out + 1] = tonumber(n) end
    return out
  end
  local a, b = parts(seen), parts(target)
  for i = 1, math.max(#a, #b) do
    local x, y = a[i] or 0, b[i] or 0
    if x ~= y then return x < y end
  end
  return false
end

return function(self, common, clip)
  local game = self.game
  self.newsPages, self.newsVersion, self.newsOlderThan = PAGES, VERSION, olderThan

  function self.openNews() self.news = { page = 1 } end

  function self.closeNews()
    self.news = nil
    common.remember("newsSeen", VERSION)
  end

  -- laid out in CLASSIC pixels and drawn at a whole scale `k`
  function self.newsRect()
    local L = self.layout()
    local k = math.max(1, math.floor(L.cell / 28))
    local w = math.min(L.w - 8, 152 * k)
    local h = math.min(L.h - 8, 136 * k)
    local x = math.floor((L.w - w) / 2)
    local y = math.floor((L.h - h) / 2)
    return x - x % 8, y - y % 8, w, h, k
  end

  function self.newsInner()
    local _, _, w, _, k = self.newsRect()
    return math.floor((w - 16 * k) / k)
  end

  function self.wrapNews(text, maxW)
    local out, line = {}, nil
    for word in tostring(text or ""):gmatch("%S+") do
      local try = line and (line .. " " .. word) or word
      if Font.width(try) <= maxW or not line then
        line = try
      else
        out[#out + 1] = line
        line = word
      end
    end
    out[#out + 1] = line or ""
    return out
  end

  local function drawPage(page, x, y, h)
    local g = love.graphics
    local inner = self.newsInner()
    local tx, ty, bottom = x + 8, y + 8, y + h
    g.setColor(0, 0, 0, 1)
    Font.draw(clip(Strings("%s %s", page.title, VERSION), inner), tx, ty)
    ty = ty + 14
    for _, entry in ipairs(page.lines) do
      for _, line in ipairs(self.wrapNews(entry[1], inner)) do
        if ty + 8 <= bottom - 14 then
          if entry[2] then
            g.setColor(ACCENT[1] / 255, ACCENT[2] / 255, ACCENT[3] / 255, 1)
          else
            g.setColor(0, 0, 0, 1)
          end
          Font.draw(line, tx, ty)
          ty = ty + 10
        end
      end
    end
    g.setColor(0, 0, 0, 1)
    local last = self.news.page >= #PAGES
    Font.draw(clip(Strings("%d/%d %s", self.news.page, #PAGES,
      last and "A:CLOSE" or "A:NEXT B:EXIT"), inner), tx, bottom - 12)
  end

  function self.drawNews()
    local page = PAGES[self.news and self.news.page or 1]
    if not page then return end
    local x, y, w, h, k = self.newsRect()
    local g = love.graphics
    g.setColor(1, 1, 1, 1)
    g.rectangle("fill", x, y, w, h)
    g.setColor(0, 0, 0, 1)
    g.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
    g.rectangle("line", x + 2.5, y + 2.5, w - 5, h - 5)
    if k > 1 then
      g.push(); g.translate(x, y); g.scale(k, k)
      drawPage(page, 0, 0, h / k)
      g.pop()
    else
      drawPage(page, x, y, h)
    end
    -- or the frame's shade remap turns the accent into one of four greys
    pcall(PaletteFX.markTrueColor, x, y, w, h)
    g.setColor(0, 0, 0, 1)
  end

  function self.updateNews()
    local input = game.input
    if input:wasPressed("b") then
      self.closeNews()
    elseif input:wasPressed("a") or input:wasPressed("right")
           or input:wasPressed("start") then
      if self.news.page >= #PAGES then
        self.closeNews()
      else
        self.news.page = self.news.page + 1
      end
    elseif input:wasPressed("left") then
      self.news.page = math.max(1, self.news.page - 1)
    end
  end

  if olderThan(common.saved("newsSeen"), VERSION) then self.openNews() end
end
