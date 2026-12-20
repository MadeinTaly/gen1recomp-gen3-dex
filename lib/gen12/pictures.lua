-- The battle picture of a species, and its animation where there is one.
local Assets = require("src.render.Assets")

local ANIM_MAX = 64       -- a bad match stops here rather than never
local ANIM_EVERY = 6      -- logic steps per frame of a sprite pack
local CRYSTAL_EVERY = 10  -- and of Crystal's own animation

local pictures = {}

-- Whole steps only: two-bit art survives halving and doubling and smears at
-- 0.6. The size is read off the image, because a sprite pack can replace it.
function pictures.scale(w, h, cell)
  local m = math.max(w, h)
  if m <= 0 then return 1 end
  if m <= cell then return math.max(1, math.floor(cell / m)) end
  return 1 / math.ceil(m / cell)
end

-- Assets.image can also answer nil without raising
local function tryImage(path)
  if type(path) ~= "string" or path == "" then return nil end
  local ok, img = pcall(Assets.image, path)
  return ok and img or nil
end

local function unownOf(def)
  local ok, Unown = pcall(require, "src.core.gen2.Unown")
  if ok and type(Unown) == "table" and def.id == Unown.SPECIES then return Unown end
  return nil
end

-- A dex row has no DVs to spell a letter, so UNOWN shows the form the player
-- met first, as the cart does. nil when none was met, or this dataset carries
-- no letters (formSprite would quietly answer letter A).
local function unownLetter(game, def)
  local Unown = unownOf(def)
  local first = Unown and game.save and tonumber(game.save.firstUnownSeen) or 0
  if first == 0 then return nil end
  local record = game.data and game.data.pokemon and game.data.pokemon[def.id]
  local name = Unown.name(Unown.index(first))
  if not (name and record and record.letters and record.letters[name]) then return nil end
  return record.letters[name], Unown.formSprite(game.data.pokemon, first, false)
end

-- Adds picOf, animOf, crystalAnim and drawPicture to a screen. The caches live
-- as long as the screen, so art changed mid-session shows on the next open.
function pictures.attach(self, settings, colours)
  local game = self.game

  function self.picScale(img, cell)
    return pictures.scale(img:getWidth(), img:getHeight(), cell)
  end

  -- Through `pokemon.sprite`, the seam a sprite pack answers on. It can answer
  -- with something that is not a plain image, so the record is tried next. The
  -- Unown form beats the pack, which has one picture for all of them.
  local picCache = {}
  function self.picOf(def)
    local hit = picCache[def.id]
    if hit ~= nil then
      if not hit then return nil end
      return hit.img, hit.trueColor
    end
    local ok, path, trueColor = pcall(function()
      return require("src.pokemon.Sprites").path(
        game.data, def.id, "front", { kind = "dex" })
    end)
    local _, form = unownLetter(game, def)
    if form then path, trueColor, ok = form, false, true end
    local img = ok and tryImage(path) or nil
    if not img then
      path, trueColor = def.spriteFront, false
      img = tryImage(path)
    end
    picCache[def.id] = img
      and { img = img, trueColor = trueColor and true or false, path = path } or false
    if not img then return nil end
    return img, picCache[def.id].trueColor
  end

  -- A pack that animates numbers its frames (.../25/001.png) and the hook
  -- answers the first. The rest are asked for until there is none. The run must
  -- start at 1, or a picture named 025.png would walk into the next species'.
  local animCache = {}
  function self.animOf(def)
    if animCache[def.id] ~= nil then return animCache[def.id] or nil end
    animCache[def.id] = false
    local entry = picCache[def.id]
    if not entry then return nil end
    local dir, num, ext = entry.path:match("^(.*[/\\])(%d+)(%.[%a%d]+)$")
    if not dir or tonumber(num) ~= 1 then return nil end
    local pattern = "%s%0" .. #num .. "d%s"
    local frames = { entry.img }
    for i = 2, ANIM_MAX do
      local img = tryImage(pattern:format(dir, i, ext))
      if not img then break end
      frames[#frames + 1] = img
    end
    if #frames < 2 then return nil end
    animCache[def.id] = frames
    return frames
  end

  -- Crystal's own animation: a column of whole pictures, the still one on top
  -- and `count` frames below. Answers image, quad and frame size.
  local sheets = {}
  function self.crystalAnim(def, isCursor)
    if not def then return nil end
    local mode = settings.animMode()
    if mode == "off" or (mode == "one" and not isCursor) then return nil end
    local letter = unownLetter(game, def)
    local rec = (letter and letter.anim) or def.anim
    if not (rec and rec.sheet and rec.count and rec.count > 0) then return nil end
    if sheets[rec.sheet] == nil then sheets[rec.sheet] = tryImage(rec.sheet) or false end
    local img = sheets[rec.sheet]
    if not img then return nil end
    local size = img:getWidth()
    local at = math.floor((self.sceneTick or 0) / CRYSTAL_EVERY) % (rec.count + 1)
    local ok, quad = pcall(love.graphics.newQuad, 0, at * size,
      size, size, img:getWidth(), img:getHeight())
    if not (ok and quad) then return nil end
    return img, quad, size
  end

  -- Caught ones move, seen ones hold still.
  function self.drawPicture(e, x, y, cell, isCursor, alpha)
    local img, trueColor = self.picOf(e.def)
    if not img then return end
    local frames = e.state == "owned" and self.animOf(e.def)
    if frames then
      img = frames[1 + math.floor(self.sceneTick / ANIM_EVERY) % #frames]
    end
    local pic
    if not trueColor then
      local sheet, quad, size = self.crystalAnim(e.def, isCursor)
      if sheet then pic = { image = sheet, quad = quad, w = size, h = size } end
    end
    local k
    if pic then
      k = math.max(1, math.floor(cell / pic.w))
    else
      pic = { image = img, w = img:getWidth(), h = img:getHeight() }
      k = self.picScale(img, cell)
    end
    -- full-colour art is drawn as it is: the shade remap would ruin it
    local four = not trueColor and colours.of(game, e.def.id) or nil
    colours.draw(pic, x + (cell - pic.w * k) / 2, y + (cell - pic.h * k) / 2, k, four, alpha)
  end
end

return pictures
