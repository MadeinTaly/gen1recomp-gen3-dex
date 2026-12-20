-- Standalone: luajit mods/gen3_dex/tests/gen3_libs_test.lua
--
-- The mod is main.lua plus lib/. `require` does not resolve a mod's own files
-- in game, so this checks that every lib really arrives through the loader, and
-- that a missing or broken one is an error and not a silently inert mod.
package.path = "./?.lua;./?/init.lua;" .. package.path
if not _G.love then _G.love = require("tests.love_stub") end

local T = require("tests.modkit")
local FsIo = require("tests.fs_io")
local Data = require("src.core.Data")
Data:load()

local DIR = os.getenv("GEN3_DEX_DIR") or "mods/gen3_dex"
local disk = FsIo.new(".")

-- The mod as mods/<folder>, recording the files read; `replaced` maps a path
-- inside the mod to other content, or to false for a file that is not there.
local function fsFor(folder, replaced)
  local prefix = "mods/" .. folder
  local reads = {}
  local function inside(path)
    if path == prefix then return "" end
    return path:sub(1, #prefix + 1) == prefix .. "/" and path:sub(#prefix + 2) or nil
  end
  local function real(path)
    local rel = inside(path)
    return rel and (rel == "" and DIR or DIR .. "/" .. rel) or path
  end
  local fs = {}
  function fs.read(path)
    local rel = inside(path)
    if rel then reads[rel] = true end
    local other = replaced and rel and replaced[rel]
    if other ~= nil then return other or nil end
    return disk.read(real(path))
  end
  function fs.write() return true end
  function fs.load(path) return disk.load(real(path)) end
  function fs.getInfo(path)
    if path == "mods" then return { type = "directory" } end
    return disk.getInfo(real(path))
  end
  function fs.getDirectoryItems(path)
    if path == "mods" then return { folder } end
    return disk.getDirectoryItems(real(path))
  end
  return fs, reads
end

local function load(generation, folder, replaced)
  local fs, reads = fsFor(folder or "gen3_dex", replaced)
  -- a fresh table per load: the screens registry refuses an id twice
  local data = generation == 3 and T.sdk.gen3Data() or T.fixtures.fresh()
  local run = T.sdk.loadMods({ "mods/" .. (folder or "gen3_dex") },
    { fs = fs, generation = generation, data = data })
  run.mod = run.loader.mods.gen3_dex
  return run, reads
end

local libs = {}
local function collect(dir)
  for _, name in ipairs(disk.getDirectoryItems(DIR .. "/" .. dir)) do
    local rel = dir .. "/" .. name
    if name:find("%.lua$") then libs[#libs + 1] = rel else collect(rel) end
  end
end
collect("lib")
T.check(#libs > 20, "the libs are found on disk (" .. #libs .. ")")

-- ------- every lib is loaded by the generation it is for
do
  local run1, reads1 = load(1)
  T.eq(run1.mod and run1.mod.state, "loaded", "Gen 1 loads (" .. tostring(run1.errors[1]) .. ")")
  run1.release()
  local run3, reads3 = load(3)
  T.eq(run3.mod and run3.mod.state, "loaded", "Gen 3 loads (" .. tostring(run3.errors[1]) .. ")")
  run3.release()
  for _, rel in ipairs(libs) do
    local in1, in3 = reads1[rel] == true, reads3[rel] == true
    if rel:find("^lib/gen12/") then
      T.check(in1 and not in3, rel .. " is loaded on Gen 1 and not on Gen 3")
    elseif rel:find("^lib/gen3/") then
      T.check(in3 and not in1, rel .. " is loaded on Gen 3 and not on Gen 1")
    else
      T.check(in1 and in3, rel .. " is loaded on both")
    end
  end
end

-- ------- no file requires another file of the mod
do
  local files = { "main.lua" }
  for _, rel in ipairs(libs) do files[#files + 1] = rel end
  for _, rel in ipairs(files) do
    local source = disk.read(DIR .. "/" .. rel)
    local bad = {}
    for name in source:gmatch("require%s*%(?%s*[\"\']([^\"\']+)[\"\']") do
      if not name:find("^src%.") then bad[#bad + 1] = name end
    end
    for name in source:gmatch("pcall%(require,%s*[\"\']([^\"\']+)[\"\']") do
      if not name:find("^src%.") then bad[#bad + 1] = name end
    end
    T.eq(#bad, 0, rel .. " requires engine modules only (" .. table.concat(bad, ", ") .. ")")
  end
end

-- ------- a lib that is missing or does not compile fails the mod, by name
for _, case in ipairs({ { 1, "lib/gen12/tiles.lua" }, { 3, "lib/gen3/touch.lua" } }) do
  for what, content in pairs({ missing = false, broken = "return function(" }) do
    local run = load(case[1], nil, { [case[2]] = content })
    T.check(run.mod.state ~= "loaded", "a " .. what .. " " .. case[2] .. " fails the mod")
    T.check(tostring(run.errors[1]):find(case[2], 1, true) ~= nil,
      "and the error names it (" .. tostring(run.errors[1]) .. ")")
    run.release()
  end
end

-- ------- the folder a mod sits in is not always its id
--
-- The loader goes by the manifest, so a checkout in mods/<anything> runs: the
-- backdrop pictures have to be asked for where the mod is.
do
  local Assets = require("src.render.Assets")
  local run = load(1, "my-dex-checkout")
  T.eq(run.mod.state, "loaded", "the mod loads from a folder with another name")
  run.loader.modOptions.gen3_dex = { fullscreen = false }
  run.loader.modSave = run.loader.modSave or {}
  run.loader.modSave.gen3_dex = { newsSeen = "99999.0.0", scene = "BRICKS" }
  local asked = {}
  local realImage = Assets.image
  Assets.image = function(path)
    asked[#asked + 1] = tostring(path)
    return realImage(path)
  end
  local screen = run.data.screens.Gen3Dex.new({
    data = run.data, save = { pokedex = { seen = {}, owned = {} } },
    stack = {}, input = { wasPressed = function() return false end },
  })
  screen:draw()
  Assets.image = realImage
  T.eq(asked[1], "mods/my-dex-checkout/assets/backdrops/bricks_kenney.png",
    "and its backdrops are read from that folder")
  run.release()
end

T.finish("gen3_libs")
