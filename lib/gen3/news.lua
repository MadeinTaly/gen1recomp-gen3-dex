-- WHAT'S NEW on Gen 3: opens by itself once per VERSION, and again from START.
-- Its own version and its own "seen" key, so the generations never mark each
-- other read. Bump VERSION when a page changes.
local VERSION = "0.24.0"
local TYPE_PAGE = { title = "TYPE FILTER", lines = {
  "START, or a tap on the",
  "header, then TYPE: only one",
  "type, of the POKeMON met.",
  "SELECT still filters too.",
  "Off: START > MODS >",
  "Gen 3 Dex > OPTIONS." } }
local PAGES = {
  { title = "EVO LINE", lines = {
    "START, or a tap on the",
    "header, then EVO LINE: every",
    "stage of the POKeMON you are",
    "on. Never met: an empty box.",
    "Off: START > MODS >",
    "Gen 3 Dex > OPTIONS." } },
  { title = "THE DEX GRID", lines = {
    "POKeDEX on the START menu",
    "opens every species as a",
    "grid. A opens the game's",
    "own POKeDEX on it.",
    "SELECT filters, L/R pages." } },
  { title = "SKINS", lines = {
    "START, or a tap on the",
    "header: pick a SKIN. It",
    "changes as you step through.",
    "TEAL, CRIMSON, POCKET, NEON,",
    "SAKURA, DEX or PLAIN." } },
  { title = "FULL SCREEN", lines = {
    "The grid fills the whole",
    "window, a phone held",
    "upright too: more rows,",
    "the same pictures." } },
  { title = "ZOOM IN", lines = {
    "Pinch or the wheel zooms.",
    "Close in, the cells show",
    "the POKeDEX's own pictures.",
    "Tap to point, tap again to",
    "open. Drag to scroll, here",
    "and in the POKeDEX too." } },
  { title = "THEY MOVE", lines = {
    "Caught POKeMON move like",
    "in the party, and the card",
    "plays the one you are on.",
    "ANIMATE: ALL, ONE, OFF." } },
  { title = "OPTIONS", lines = {
    "START here, or a tap on the",
    "header: the SKIN, and this.",
    "START > MODS > Gen 3 Dex >",
    "OPTIONS turns the rest off:",
    "FULL SCREEN, TOUCH, ANIMATE." } },
}

return function(common, settings)
  if settings.hasTypes then table.insert(PAGES, 2, TYPE_PAGE) end
  return {
    version = VERSION,
    pages = PAGES,
    seen = function() return common.saved("newsSeen3") == VERSION end,
    markSeen = function() common.remember("newsSeen3", VERSION) end,
  }
end
