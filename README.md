# gen1recomp-gen3-dex

![Gen 3 Dex title card: a grid of abstract pixel figures, each in its own colours, some still greyed out](docs/cover.png)

The Pokédex as a **grid of pictures** instead of a list of names, for
[Gen1Recomp](https://github.com/bryanthaboi/gen1recomp) — and every species
you own wearing **its own colours**.

## On Gold

Runs on Pokémon Gold as well as Red, Blue and Yellow. The dex covers Johto
rather than stopping at Mew, the caught half is read where Gold actually keeps
it, and **DATA** and **AREA** both open Gold's own dex entry — its AREA view is
the nest map, so the map is one button further in.

`GRID BIG` draws its full 320×288 grid there too, the same size as on Red —
Gold has no `uiSize()` a screen can ask for, so it gets there through Gold's
own **widescreen contract** instead: the same `drawsWidescreen()` /
`drawWidescreen(w, h)` pair the PC, the summary screen and the Pokédex's own
menu already use to fill the window instead of sitting in a small letterboxed
box. It falls back to `CLASSIC` only if the window itself is too small to fit
320×288 at a whole-number scale. It draws **without** the per-species
palettes described below — Gold is a Game Boy Color game and colours its own
pictures, so that half of `BIG` is a Super Game Boy trick that does not
apply there.

## On Ruby, Sapphire, Emerald, FireRed and LeafGreen

![The Gen 3 skins: TEAL, CRIMSON, POCKET, NEON, SAKURA and DEX](docs/gen3-skins.png)

Checked in the suite and driven in the real game on Emerald and LeafGreen; Ruby,
Sapphire and FireRed untested. The Gen 3 half of the mod is a screen of its own, on Gen 3's stack,
beside the cart's Pokedex -- so a Gen 3 boot is never left without a Pokedex
if this build does something wrong.

| | |
| --- | --- |
| **START -> POKeDEX** | the grid, when `REPLACE DEX` is on |
| **START -> DEX GRID** | the grid, when it is off -- the cart's own row keeps its own screen |
| D-pad | move the cursor; held directions repeat |
| **A** | the cart's Pokedex on that species (`DATA`, `AREA`, `CRY`, `SIZE` all live there) |
| **SELECT** | step the filter: `ALL`, `OWNED`, `MISSING`, `SEEN ONLY` |
| **L / R** | a page |
| **B** | out |
| **START**, or a finger on the header | a small menu: `SKIN` (TEAL, CRIMSON, POCKET, NEON, SAKURA, DEX, PLAIN; with `FULL SCREEN`), `TYPE` on FireRed and LeafGreen (only one type, among the species already met, on top of the filter; Ruby, Sapphire and Emerald have it in their own Pokedex's SEARCH), `EVO LINE` for the species under the cursor and WHAT'S NEW, which also opens by itself once per version |
| a finger | pick a cell; a second tap on the same cell opens it; a drag scrolls row by row, and scrolls the cart's own Pokedex too |
| pinch / wheel | zoom: 24 and 32 are party icons, 64 and 128 the cart's own Pokedex pictures at scale 1 and 2; it sticks |

With `FULL SCREEN` (on by default) the grid fills the whole window -- a phone
held upright gets a tall grid, a desktop a wide one -- and, with `TOUCH` on,
the on-screen pad steps aside for PAGE, FILTER and CLOSE buttons. A DATA
CARD (above the grid upright, beside it wide) shows the species under the
cursor with its front picture -- on Emerald playing its own animation -- and
a tap on it opens the species. `DATA CARD` off gives the grid its room. Off, it
sits in the cart's 240x160. Species are drawn from the cart's own party icons in their own
colours. A species you have **met but not caught** is a silhouette in its own
shape, and one you have never met is a `?`. The header counts what the cart
counted -- `SEEN` and `OWNED` -- over the same list the cart's dex covers:
the Hoenn dex on Ruby, Sapphire and Emerald until the national dex is
unlocked, and all 386 after.

The cart's Pokedex is untouched: its entry pages, its list, its AREA map, its
CRY player and its SEARCH are all still one press from a cell. On FireRed and
LeafGreen **A** lands on the species' page; on Ruby, Sapphire and Emerald the
cart's own Pokedex opens on its list with the species selected, because that
screen is a state machine the engine drives and a mod cannot enter it
half-way.

Options on Gen 3 are the Gen 1/2 ones that mean something there, with the
same names and defaults -- `GRID`, `FULL SCREEN`, `TOUCH`, `ANIMATE` -- plus
`FIRST FILTER`, `REPLACE DEX`, `START MENU`, `CRY ON CURSOR`, `EVO LINE` and, on FireRed and
LeafGreen, `TYPE FILTER`; any of them
turns its feature off. `MENU ICONS`, `A OPENS` and `OW SPRITES` are not
offered: Gen 3's icons are all per-species, A can only open the cart's own
Pokedex, and Wilds of Kanto is a Gen 1 mod. Caught Pokemon step their two
party-icon frames (`ANIMATE` ALL / ONE / OFF).

`tools/render_screen.lua` draws this screen too, without a ROM:

```
GEN3=1 OUT=/tmp/dex3 SHOTS=ALL,OWNED,MISSING \
  POKEPORT_DATA_DIR=tests/fixture_data luajit mods/gen3_dex/tools/render_screen.lua
python3 mods/gen3_dex/tools/rgb_to_png.py /tmp/dex3 240 160
```

The layout, the counts, the filters and the paging are real; the pictures and
the font are stand-ins, because those come out of the ROM.

## Install

Download `gen3_dex-<version>.zip` from [Releases](../../releases), then
**Launcher → MODS → Import mod .zip**. The launcher keeps it updated on its
own, and it can be installed from the **Find mods** tab without touching a
file.

## Use

**START → POKéDEX.**

| | |
| --- | --- |
| D-pad | move the cursor |
| **A** | `DATA` / `CRY` / `AREA` / `EVO` — see below |
| **START** | jump a page |
| **SELECT** | open the `VIEW` panel: the filter, the order, the type, the backdrop chooser and `WHAT'S NEW` |
| `SHOW` → `HERE` | in that panel, only the species in the grass and water of the map you are on (on Gold, at any hour); one you have never met is an empty cell. Skipped where the map has none to show. Not on Gen 3. `HERE FILTER` off takes it out |
| `TYPE` | in that panel, only one type, among the species you have already met. It adds to `SHOW`, `HERE` included |
| `SORT` | in that panel, `NUMBER`, `NAME` or `TYPE`. By name and by type the species you have never met come last, in dex order, so their place gives nothing away; in `HERE` they always do. It opens by `NUMBER`. Not on Gen 3, whose own Pokedexes sort by themselves |
| **B** | out |

## WHAT'S NEW

Most of what this mod does lives behind a menu or an option — the backdrops,
`FULL SCREEN`, the filter — and a screen that looks the same as last week is a
screen where nothing happened. So the first time the Pokédex opens after an
update, or after you install it, a **WHAT'S NEW** popup says what changed and
**where the thing is**: which panel, which option row, which keys. The newest
features come first, with the accent colour on the line
that names it. `A` turns the page, `B` closes, and it does not come back until
the next version — `SELECT → WHAT'S NEW` reopens it whenever you like.

**START → MODS → Gen 3 Dex → OPTIONS..**

| Row | Values | Meaning |
| --- | --- | --- |
| `GRID` | `BIG` / `CLASSIC` | 320×288 with colour, or the Game Boy screen |
| `REPLACE DEX` | on / off | off leaves the vanilla list and adds a separate `DEX GRID` row |
| `START MENU` | on / off | whether either row is added at all |
| `A OPENS` | `MENU` / `DATA` | the three-way menu, or straight to the species page |
| `OW SPRITES` | on / off | draw Wilds of Kanto's overworld sprites in the `CLASSIC` grid (on by default; does nothing without that mod — see below) |
| `HERE FILTER` | on / off | whether `SHOW` offers `HERE` (on by default; Gen 1 and Gold) |
| `TYPE FILTER` | on / off | whether the `VIEW` panel has the `TYPE` row (on by default) |
| `EVO LINE` | on / off | whether the species menu has `EVO` (on by default) |
| `SORT` | on / off | whether the `VIEW` panel has the `SORT` row (on by default; Gen 1 and Gold) |
| `FULL SCREEN` | on / off | takes the shape of the device instead of a Game Boy screen and spends the room on **more rows** — as many as fit at whatever cell `GRID` picked (`CLASSIC` fits about four times as many entries as `BIG`). Works on Gold too |
| `BACKDROP` | `SCENE` / `SOFT` / `PAPER` / `MINT` / `PEACH` / `WHITE` | what is behind the list. `SCENE` (the default) is one of **fourteen**: six drawn here, and eight CC0 tiles by Kenney, cron, Gabottles, caeles and ZaninDevelopers. Chosen in game with **SELECT → A on THEME**: up and down pick the place, left and right the artist, `A` keeps it. Your own can ship here too — [CONTEST.md](CONTEST.md) says how. With [gen3_box](https://github.com/MadeinTaly/gen1recomp-gen3-boxes) 1.15.0+ installed its wallpapers join the same chooser — 26 places and 103 backdrops between the two |

## Where does it live

**A → AREA** puts the species on the town map, blinking on every place it
can be found.

That is not new code: it is the engine's own `LoadTownMap_Nest` — `TownMap`
with `nestSpecies` — which walks `data.encounters` and marks every map
whose wild slots hold the species. It is the Gen 3 *where does this live*
screen, and it has been in the engine the whole time; the vanilla dex list
reached it through the same DATA / CRY / AREA menu this one now offers.

0.1.0 went straight to the species page and quietly lost both `CRY` and
`AREA`. That was a regression against the list this grid replaces, not a
simplification.

## The evolution line

**A → EVO** shows the whole line of the species, a row per stage, branches side
by side. The D-pad moves over it and the caption names the stage; one you have
never met is an empty box, with no name and no number. A species that does not
evolve is alone. It is in the species menu, so not with `A OPENS` on `DATA`.
On Gen 3 it is **START → EVO LINE**, on the species under the cursor.
`EVO LINE` in the options takes it away.

## Twenty-one colours

The Game Boy could show **four palettes** on a screen. This shows
twenty-one.

Each owned species is drawn through the engine's shade-remap shader with its
own palette, the same table the summary screen and the battle use — so the
number of them is a loop, not a hardware limit. The colours go to the
picture and not to a rectangle around it, so a backdrop shows through.

Species you have **seen but not caught** are drawn dimmed, on the base
palette: one you have met but never owned should not be advertising its
colours. Ones you have never met are blanks.

## The one number this is built on

**56.**

A Gen 1 battle picture is 56×56, and in `BIG` the cell is 56 — so the
picture draws at **scale 1**. Not halved, not stretched: every pixel of the
sprite is one pixel of the canvas.

`CLASSIC`'s 28-pixel cell halves the picture to fit more rows, in the same
colours.

On Red, Blue and Yellow, `BIG` asks the renderer for its surface through the
engine's own `uiSize()` hook, which `Game:draw` reads from the top state
every frame — so the moment this screen is not on top the game is back on
160×144, with nothing to restore. Gold has no such hook to ask; it grants a
bigger surface only to a screen that paints its own through
`drawWidescreen()`, and this screen does exactly that when `BIG` is picked
there, at the same 320×288.

## What it does not do

**It does not replace the species page.** Pressing A opens the engine's own
`DexEntryMenu`, which is where
[Useful Dex](https://github.com/ShaneMcGovernIE/useful_dex) hangs its base
stats, BST, evolutions and movelist. That is deliberate: the two mods stack
instead of fighting, and if you have both, those pages are one press
further in.

**It does not make the Pokémon sharper.** The pictures are the ROM's own
art and cannot be redrawn. The larger surface buys room and colour, never
detail.

**It does not change what you have caught.** It reads `save.pokedex` and
writes nothing.

## OW SPRITES

**On by default, and it does nothing without that mod.** `CLASSIC` halves a 56×56 battle picture into a 28-pixel
cell, which is the best Gen 1 offers on its own — its four generic party
icons are unreadable in a grid, so there was never a third option.
[Wilds of Kanto](https://github.com/YoDrehDenSwagAuf/overworld-spawn-mod)
(`overworld_wild_spawns`) changes that: it builds a per-species 16×16
overworld sprite, and 16 is a whole sprite in a 28-pixel cell rather than a
halved one.

With that mod installed and enabled and the layout set to `CLASSIC`, the
grid draws its sprites instead of the halved pictures. Without that mod, or
in `BIG`, nothing changes at all.

It is asked the same way that mod already draws the icons you see in the
vanilla party menu: through its follower sprite service, which honours
whatever **Sprite Style** you picked over there. Its general
`spriteProviders` seam is tried second, so the feature survives if that
party-menu path is ever retired.

`BIG` keeps the battle pictures for the reason the whole screen is built on:
at 56 they draw at scale 1, and a 16-pixel sprite would have to be blown up
four times to fill the cell.

**A never-met species stays a blank.** The other mod is never even asked
about one, because its sprite would reveal a Pokémon you have not
encountered. Seen-but-not-caught keeps its dimming.

It reaches that mod through the engine's own `mod.find`, not a manifest
dependency, and every call into it is wrapped — it is someone else's code on
someone else's release cycle, and a throw in a draw loop takes the frame
down. If it answers with the black silhouette it falls back to when it has
nothing better, that counts as a miss and the battle picture is drawn
instead: a silhouette in a dex grid hides which Pokémon it is, and the
halved picture does not.

It is **on by default** because it cannot change anything for anyone who
does not have Wilds of Kanto installed — without it the whole feature is one
`nil` check and the picture this grid always drew. If it ever misbehaves
against a future release of that mod, turning it off restores exactly that.

## Ideas, and help building them

**Got an idea for something this should do?** Open an issue — there is a
template for it. You do not need to know any Lua, and you do not need to
have worked out how it would be built. Describe what you want and why.

**Want to build it yourself?** Open a pull request. Collaboration is welcome
on any part of this.

Anything you send that includes art has to be your own work — nothing
traced, edited or recoloured from a ROM, a fan game, a wiki or another mod.

## Requirements and legal

Lua source only: **no ROM, no ROM-derived data, and no game assets** —
`modkit lint` reports `no ROM-derived content`. The pictures in the grid are
read at runtime from the cache the engine builds from *your own* legally
obtained cartridge dump, and a sprite pack that shadows `Assets.image` is
honoured rather than overridden.

You need Gen1Recomp and your own legally obtained Pokémon Red or Blue ROM.
Neither is provided here, and no help obtaining one will be given.

Not affiliated with, endorsed by, or connected to Nintendo, Game Freak, or
The Pokémon Company. Pokémon and all related names are trademarks of their
respective owners, used here only to describe what this software does.


## Licence

[MIT](LICENSE)
