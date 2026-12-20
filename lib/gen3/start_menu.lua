-- The way in: REPLACE DEX wraps the cart's POKeDEX row, otherwise a DEX GRID
-- row is added beside it.
return function(mod, SCREEN, common)
  local option = common.option
  if not option("menu", true) then return end

  -- Through the Gen 3 bridge: an api 2 mod's `mod.ui` gets the legacy push,
  -- which has no `game.stack` to push into here.
  local function openGrid(game)
    local okB, Bridge = pcall(require, "src.ui.game3.mod_ui")
    if not (okB and Bridge and Bridge.push) then return false end
    local ok, pushed = pcall(Bridge.push, game, SCREEN)
    if ok and pushed ~= nil and pushed ~= false then return true end
    if mod.log then pcall(function() mod.log:warn("dex grid: %s", tostring(pushed)) end) end
    return false
  end

  mod.hooks:wrap("ui.start_menu.items", function(next, game, items)
    local out = next(game, items)
    if type(out) ~= "table" then return out end
    local row = common.pokedexRow(out)
    if not row then return out end
    if option("replace", true) then
      local vanilla = row.onSelect
      row.onSelect = function(g, session)
        if openGrid(g or game) then return end
        if type(vanilla) == "function" then return vanilla(g, session) end
      end
      return out
    end
    out[#out + 1] = {
      id = "dex_grid",
      label = "DEX GRID",
      onSelect = function(g) openGrid(g or game) end,
    }
    return out
  end)
end
