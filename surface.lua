-- The raised floor in the Datacenter hall: hides the hall's own floor, lays the tiles and draws what is below them.
-- Nothing has collision and the collision of the hall's floor stays, so players, staff, machines and the game's build
-- grid notice nothing, also above an open tile.
local T, G = require("tiles"), require("game")
local Cables, Plan, Shell = require("cables"), require("plan"), require("shell")
local M = {}

local HALL = "BP_DCT_Location_Datacenter_C"
local LONG = 2900                     -- cm: floor pieces go through the whole hall; shorter ones are mats and markings
local valid, try = G.valid, G.try

-- The Datacenter hall when the company works there, or nil.
function M.hall()
  for _, l in pairs(DCT.find_all("DCTLocation") or {}) do
    if valid(l) and try(function() return l:IsActive() end) == true then
      return G.name(l):find(HALL, 1, true) and valid(l.Shell) and l or nil
    end
  end
end

local function shown(c)
  return try(function() return c:IsVisible() and not c.bHiddenInGame and not c:GetOwner().bHidden end) == true
end

-- opt: look = one of tiles.LOOKS, open = list of open tiles from the save, saved = fn(list) when a tile was lifted or laid,
-- on_floor = true when cables usually lie on the floor, cables = list of the player's choices from the save
function M.new(hall, opt)
  local S = {}
  local shell = hall.Shell
  local b = G.bounds(shell)
  if not b then error("the hall has no size", 0) end
  local function metre(v) return math.floor(v / 100 + 0.5) * 100 end            -- the walls are 30 cm thick
  local area = { x1 = metre(b.x1 + 30), y1 = metre(b.y1 + 30), x2 = metre(b.x2 - 30), y2 = metre(b.y2 - 30) }
  local open = T.from_list(area, opt.open)
  local hidden, own_hall = {}, false
  local chunks, parts, todo = {}, {}, {}
  local running, look_at = true, 0

  -- The hall's own floor -------------------------------------------------------------------------------------------

  -- The game's hall is one model with its walls, so without another mod that already replaced it, this mod hides it and
  -- draws a copy without a floor.
  local function build_hall()
    own_hall = true
    Shell.build(function(x1, y1, z1, x2, y2, z2, color, glow)
      G.block(x1, y1, z1, x2, y2, z2, { color = color, glow = glow, solid = false, group = "hall" })
    end, {}, false)
    DCT.log("the hall is drawn by this mod, %d blocks", DCT.blocks_count("hall"))
  end

  local function hide_floor()
    local found, slab = {}, false
    for _, c in pairs(DCT.find_all("StaticMeshComponent") or {}) do
      if valid(c) and shown(c) then
        local p = G.bounds(c)
        if p and p.z2 < 3 and p.z2 > T.BOTTOM + 1 and Plan.overlaps(p, area) and math.max(p.x2 - p.x1, p.y2 - p.y1) >= LONG then
          found[#found + 1] = { c = c, p = p }
        end
      end
    end
    for _, f in ipairs(found) do
      local p, material = f.p, try(function() return f.c:GetMaterial(0) end)
      if G.hide(f.c) then hidden[#hidden + 1] = f.c end
      if p.z2 > 0.1 and p.x2 - p.x1 >= LONG and p.y2 - p.y1 >= LONG then slab = true end
      for _, r in ipairs(Plan.cut(p, area)) do           -- the part outside the hall stays
        local a = G.block(r.x1, r.y1, math.max(p.z1, p.z2 - 20), r.x2, r.y2, p.z2, { solid = false, group = "outside" })
        if a and valid(material) then a.StaticMeshComponent:SetMaterial(0, material) end
      end
    end
    if slab and own_hall then                           -- another mod draws the hall now
      DCT.blocks_clear("hall")
      own_hall = false
    end
    if shown(shell) then
      shell:SetHiddenInGame(true, false)
      if not own_hall then build_hall() end
    end
    if #found > 0 then DCT.log("%d pieces of the hall's floor hidden", #found) end
  end

  -- What this mod draws --------------------------------------------------------------------------------------------

  local function replace(list, key, sections, group)
    local old = list[key]
    list[key] = #sections > 0 and G.mesh(sections, group) or nil
    if old then old.destroy() end
  end
  local function chunk(a, c) replace(chunks, T.key(a, c), T.chunk(area, a, c, open, opt.look).sections, "tiles") end

  local cables                        -- below
  local function frame() replace(parts, "frame", T.frame(area, open, cables.cells()).sections, "frame") end
  local function rings() replace(parts, "rings", T.rings(area, open, cables.holes()).sections, "frame") end

  cables = Cables.new(function() todo[#todo + 1] = frame; todo[#todo + 1] = rings end, opt.on_floor, opt.cables)

  -- The cable the player looks at: "switch" lays it on the floor or below it, "enter" lets it go through the floor at that
  -- spot. See cables.lua. Returns what came of it and all choices.
  local function gap(x, y)                              -- an open tile at x, y: the look goes through the floor there
    local i, j = T.tile_at(area, x, y)
    return i ~= nil and open[T.key(i, j)] == true
  end
  function S.cable(what, from, dir, far)
    local to = cables[what](from, dir, far, gap)
    return to, cables.choices()
  end
  -- For the hint, changes nothing: the cable the player looks at (see cables.lua), and whether the tile at x, y is open
  -- (nil: no tile there).
  function S.peek(from, dir, far) return cables.peek(from, dir, far, gap) end
  function S.tile(x, y)
    local i, j = T.tile_at(area, x, y)
    if not i then return nil end
    return open[T.key(i, j)] == true
  end

  -- Lifts or lays the tile at x, y. Returns true when there is one.
  function S.toggle(x, y)
    local i, j = T.tile_at(area, x, y)
    if not i then return false end
    local key = T.key(i, j)
    open[key] = not open[key] or nil
    for _, c in ipairs(T.touched(area, i, j)) do chunk(c[1], c[2]) end
    frame(); rings()
    opt.saved(T.to_list(open))
    return true, open[key] == true
  end

  -- Another look: all tiles are drawn again, a piece at a time.
  function S.set_look(look)
    if look == opt.look then return end
    opt.look = look
    for _, c in ipairs(T.chunks(area)) do todo[#todo + 1] = function() chunk(c[1], c[2]) end end
  end
  function S.look() return opt.look end

  -- Other open tiles, when a save loads after the floor was laid.
  function S.set_open(list, choices)
    cables.set_choices(choices)
    open = T.from_list(area, list)
    for _, c in ipairs(T.chunks(area)) do todo[#todo + 1] = function() chunk(c[1], c[2]) end end
    todo[#todo + 1] = frame; todo[#todo + 1] = rings
  end

  -- Something new in the level: maybe another mod laid a floor of its own.
  function S.look_soon() if not G.busy then look_at = os.clock() + 2 end end

  local failed = 0
  function S.tick()
    if not running then return end
    local job = table.remove(todo, 1)
    if job then
      local ok, e = pcall(job)
      if not ok then
        failed = failed + 1
        if failed <= 3 then DCT.warn("a part of the floor can't be drawn: %s", tostring(e)) end
      end
      return
    end
    if look_at and os.clock() >= look_at then
      look_at = nil
      hide_floor()
    end
    cables.tick()
  end

  -- Once every few seconds: has another mod changed the hall?
  function S.check()
    local again = shown(shell)
    for i = #hidden, 1, -1 do if not valid(hidden[i]) then table.remove(hidden, i); again = true end end
    if again then look_at = look_at or os.clock() end
  end

  function S.stop()
    running = false
    cables.stop()
    DCT.blocks_clear()
    if own_hall then G.show(shell) end
    for _, c in ipairs(hidden) do G.show(c) end
  end

  -- The world this floor lay in is gone: never touch its objects again.
  function S.forget() running = false end
  function S.there() return running and DCT.valid(hall) end

  function S.report()
    DCT.log("area x %.0f..%.0f y %.0f..%.0f, %d open tiles, %d jobs waiting, hall drawn by %s", area.x1, area.x2, area.y1, area.y2,
      #T.to_list(open), #todo, own_hall and "this mod" or "the game or another mod")
    DCT.log("%d cables below the floor, %d times drawn, %d failed, %d rounds, %d places through the floor, %d floor pieces hidden",
      cables.count(), cables.built, cables.failed, cables.rounds or 0, #cables.holes(), #hidden)
    DCT.log("cables are %s the floor unless chosen otherwise, %d chosen otherwise", opt.on_floor and "on" or "below", #cables.choices())
  end

  replace(parts, "basement", T.basement(area).sections, "frame")
  for _, c in ipairs(T.chunks(area)) do todo[#todo + 1] = function() chunk(c[1], c[2]) end end
  return S
end

return M
