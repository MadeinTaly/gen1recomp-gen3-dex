-- The way in: REPLACE DEX makes the game's POKeDEX row open the grid, otherwise
-- a DEX GRID row is added.
return function(mod, SCREEN, common)
  local option = common.option
  if not option("menu", true) then return end

  mod.hooks:wrap("ui.start_menu.items", function(next, game, items)
    local out = next(game, items)
    if type(out) ~= "table" then return out end
    local row = common.pokedexRow(out)
    if not row then return out end
    local function open() mod.ui.push(game, SCREEN) end
    if option("replace", true) then
      row.onSelect = open
      -- Gold's menu honours onSelect only on a row with no `value`
      row.value = nil
      return out
    end
    return mod.ui.insertBefore(out, "SAVE", { label = "DEX GRID", onSelect = open })
  end)
end
