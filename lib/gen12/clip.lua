-- Cuts a text to a width, measured in the game's own font.
local Font = require("src.render.Font")

return function(text, width)
  text = tostring(text or "")
  while #text > 1 and Font.width(text) > width do
    text = text:sub(1, #text - 1)
  end
  return text
end
