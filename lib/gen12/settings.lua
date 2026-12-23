-- The options of the Gen 1/2 screen, and the grid size a pinch writes back.

return function(mod, common)
  local option = common.option

  -- Which BACKDROP and which scene are not rows here: they are chosen on the
  -- screen itself, where the choice can be seen.
  --
  -- MENU ICONS: UNIQUE draws only an icon made for that species (an icon mod's
  -- art), ALWAYS accepts Gen 1's nine shared shapes too, OFF draws the halved
  -- battle picture.
  mod.options:define({
    { key = "grid", label = "GRID", type = "choice", default = "big",
      choices = { { "BIG", "big" }, { "CLASSIC", "classic" } } },
    { key = "replace", label = "REPLACE DEX", type = "toggle", default = true },
    { key = "menu", label = "START MENU", type = "toggle", default = true },
    { key = "action", label = "A OPENS", type = "choice", default = "menu",
      choices = { { "MENU", "menu" }, { "DATA", "data" } } },
    { key = "ow_sprites", label = "OW SPRITES", type = "toggle", default = true },
    { key = "fullscreen", label = "FULL SCREEN", type = "toggle",
      default = true },
    { key = "touch", label = "TOUCH", type = "toggle", default = true },
    { key = "anim", label = "ANIMATE", type = "choice", default = "all",
      choices = {
        { "ALL", "all" },
        { "ONE", "one" },
        { "OFF", "off" },
      } },
    { key = "menu_icons", label = "MENU ICONS", type = "choice", default = "unique",
      choices = {
        { "UNIQUE", "unique" },
        { "ALWAYS", "always" },
        { "OFF", "off" },
      } },
    { key = "here", label = "HERE FILTER", type = "toggle", default = true },
    { key = "types", label = "TYPE FILTER", type = "toggle", default = true },
    { key = "evo", label = "EVO LINE", type = "toggle", default = true },
    { key = "sort", label = "SORT", type = "toggle", default = true },
  })

  local settings = {}

  -- The save first, the option second: a pinch has to stick, and `mod.options`
  -- is read-only.
  function settings.gridChoice()
    local saved = common.saved("grid")
    if saved == "big" or saved == "classic" then return saved end
    return option("grid", "big") or "big"
  end

  function settings.setGridChoice(value)
    if value ~= "big" and value ~= "classic" then return false end
    if settings.gridChoice() == value then return false end
    return common.remember("grid", value) and settings.gridChoice() == value
  end

  function settings.fullOn() return option("fullscreen", false) == true end
  function settings.touchOn() return option("touch", false) == true end

  function settings.hereOn() return option("here", true) == true end

  function settings.typesOn() return option("types", true) == true end

  function settings.evoOn() return option("evo", true) == true end

  function settings.sortOn() return option("sort", true) == true end

  function settings.animMode() return option("anim", "all") or "all" end

  -- UNIQUE / ALWAYS / OFF, tolerant of the boolean an early beta stored here
  function settings.iconMode()
    local value = option("menu_icons", "unique")
    if value == false or value == "off" then return "off" end
    if value == "always" then return "always" end
    return "unique"
  end

  return settings
end
