-- Colours and the few primitives everything on the Gen 3 screen is drawn with.
local FrlgFont = require("src.ui.game3.frlg_font")

-- Dark, so a species' own colours are the brightest thing on the screen.
local COLOURS = {
  background = { 0.07, 0.09, 0.13 },
  header = { 0.13, 0.18, 0.25 },
  footer = { 0.05, 0.07, 0.10 },
  picked = { 0.18, 0.26, 0.36 },
  line = { 0.85, 0.72, 0.32 },
  button = { 0.16, 0.22, 0.31 },
  silhouette = { 0.33, 0.38, 0.45 },
}
local TEXT = { fg = { 0.95, 0.97, 0.90, 1 }, shadow = { 0.06, 0.08, 0.11, 1 } }
local DIM = { fg = { 0.62, 0.70, 0.76, 1 }, shadow = { 0.06, 0.08, 0.11, 1 } }
-- on a skin's coloured panels the grey is lost, so the second voice is paler
local DIM_SKIN = { fg = { 0.84, 0.88, 0.90, 1 }, shadow = { 0.06, 0.08, 0.11, 1 } }

local paint = { colours = COLOURS, text = TEXT, dim = DIM, dimOnSkin = DIM_SKIN }

function paint.fill(x, y, w, h, c, a)
  love.graphics.setColor(c[1], c[2], c[3], a or 1)
  love.graphics.rectangle("fill", x, y, w, h)
end

function paint.label(text, x, y, colors, small)
  pcall(FrlgFont.draw, text, x, y, { small = small ~= false, colors = colors or TEXT })
end

function paint.measure(text)
  local ok, w = pcall(FrlgFont.measure, text, { small = true })
  if ok and type(w) == "number" then return w end
  return #tostring(text) * 6
end

return paint
