-- The grid on the cart's stack: registered as a screen, drawn over the window
-- from render.hud, and handed the fingers and the wheel while it is on top.
return function(mod, SCREEN, Grid, settings, touch, cartDrag)
  local live = nil

  local function warn(what, err)
    if mod.log then pcall(function() mod.log:warn("%s: %s", what, tostring(err)) end) end
  end

  -- The cart's Pokedex opens above this one, so what is on top is asked of the
  -- cart's stack, never kept as a flag.
  local function topLayer()
    local okS, Stack3 = pcall(require, "src.ui.game3.stack")
    if not okS then return nil end
    local ok, top = pcall(Stack3.top)
    return ok and type(top) == "table" and top or nil
  end

  local function showing()
    if not (live and live.open) then return false end
    local top = topLayer()
    return top ~= nil and type(top.mod) == "table" and top.mod.state == live
  end

  -- The engine's on-screen pad would sit over the lower half of a portrait
  -- screen, so FULL SCREEN with TOUCH hides it and puts it back as it was.
  -- With TOUCH off it stays: a phone with neither would have no way out.
  local padGame, padWas
  local function hidePad(game, hide)
    local tc = (game or padGame) and (game or padGame).touchControls
    if not tc then return end
    if hide then
      padGame = game or padGame
      if padWas == nil then padWas = tc.enabled == nil and "nil" or tc.enabled end
      tc.enabled = false
      pcall(function() tc:reset() end)
    elseif padWas ~= nil then
      if padWas == "nil" then tc.enabled = nil else tc.enabled = padWas end
      padWas = nil
    end
  end

  mod.hooks:wrap("render.hud", function(next, game, vp)
    next(game, vp)
    local full = showing() and settings.fullOn()
    hidePad(game, full and settings.touchOn())
    if not full then return end
    local ok, err = pcall(live.drawFull, live, vp)
    if not ok then
      pcall(love.graphics.setScissor)
      warn("dex grid", err)
    end
  end)

  mod.hooks:wrap("render.hud", function(next, game, vp)
    cartDrag.tick()
    return next(game, vp)
  end)

  mod.hooks:wrap("input.pointer", function(next, game, ev)
    if not ev then return next(game, ev) end
    -- under FULL SCREEN the grid covers the window and takes every finger; on
    -- the small frame, only the ones that land on it
    local ours = settings.touchOn() and showing()
      and (settings.fullOn() or ev.insideGame ~= false)
    if not ours then touch.missed(ev) end
    if settings.touchOn() and cartDrag.owns(topLayer()) then
      local ok, used = pcall(cartDrag.pointer, game, ev)
      if ok and used then return true end
      return next(game, ev)
    end
    if not ours then return next(game, ev) end
    local ok, used = pcall(live.pointer, live, ev)
    if not ok then warn("dex tap", used) end
    if (ok and used) or settings.fullOn() then return true end
    return next(game, ev)
  end)

  mod.hooks:wrap("input.wheel", function(next, game, dy)
    if not (settings.touchOn() and showing() and type(dy) == "number" and dy ~= 0) then
      return next(game, dy)
    end
    live:zoom(dy > 0 and 1 or -1)
    return true
  end)

  mod.content.screens:register(SCREEN, { new = function(game)
    live = Grid.new(game)
    return live
  end })
end
