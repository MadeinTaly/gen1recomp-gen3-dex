-- The cart's own Pokedex has no touch. A finger dragged on it is the d-pad,
-- through the official mod.input: content up is DOWN. A tap is left alone.
local SCREENS = { pokedex = true, rse_pokedex = true }
local ROW, SLOP = 16, 6
-- A press HELD for a few frames per row: Ruby, Sapphire and Emerald scroll on
-- the held key, and a press and release in one frame moves nothing.
local HOLD_FRAMES = 8

return function(mod, cartFrame)
  local cartDrag = {}
  local finger
  local held -- { btn, token, frames }

  local function letGo()
    if held then pcall(function() mod.input:release(held.token) end) end
    held = nil
  end

  local function holdPad(game, btn)
    if held and held.btn == btn then held.frames = HOLD_FRAMES; return end
    letGo()
    local ok, token = pcall(function() return mod.input:press(game, btn) end)
    if ok and token then held = { btn = btn, token = token, frames = HOLD_FRAMES } end
  end

  -- once a frame, whatever is on top
  function cartDrag.tick()
    if not held then return end
    held.frames = held.frames - 1
    if held.frames <= 0 then letGo() end
  end

  function cartDrag.owns(layer)
    return layer ~= nil and SCREENS[layer.id] == true
  end

  -- true when the event was a drag, and so no tap for the cart
  function cartDrag.pointer(game, ev)
    if ev.phase == "pressed" then
      local x, y = cartFrame(ev)
      finger = x and { id = ev.id, x0 = x, y0 = y, ax = x, ay = y } or nil
      return false
    end
    local f = finger
    if not (f and f.id == ev.id) then return false end
    if ev.phase ~= "moved" then
      finger = nil
      return f.moved == true
    end
    local x, y = cartFrame(ev)
    if not x then return true end
    if math.abs(x - f.x0) > SLOP or math.abs(y - f.y0) > SLOP then f.moved = true end
    local dx, dy = x - f.ax, y - f.ay
    local vertical = math.abs(dy) > math.abs(dx)
    local travel = vertical and dy or dx
    if f.moved and math.abs(travel) >= ROW then
      f.ax, f.ay = x, y
      if vertical then holdPad(game, travel < 0 and "down" or "up")
      else holdPad(game, travel < 0 and "right" or "left") end
    end
    return true
  end

  return cartDrag
end
