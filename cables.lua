-- The power and network cables below the floor. The game draws no cable lower than the floor, so the game's picture of a
-- cable is hidden and this mod draws its own. The cable itself is never changed: its corners stay on the floor, in the
-- save too, and the game's cable tools keep working on them.
-- The player chooses per cable: below the floor, or on it as the game draws it.
local D, G = require("draw"), require("game")
local T = require("tiles")
local M = {}

local LAYER, LAYERS = 3.4, 10         -- cm per layer of cables that lie on top of each other
local BEND, STEPS, SIDES = 8, 4, 10
local LOOK_AGAIN = 2                  -- seconds between two rounds past all cables
local PER_TICK = 3                    -- cables looked at per tick, at most one of them is drawn
local GROUP = "cables"

local DIST = { { prop = "InputCablePoints", src = "InputSource", route = "InputRoute" } }
local RACK = {
  { prop = "PowerCablePoints", src = "PowerSource", route = "PowerRoute", kind = 0 },
  { prop = "DataCablePoints", src = "DataSource", route = "DataRoute", kind = 2 },
}
-- EDCTUtilityKind: 0 power, 2 network, 3 water, 4 drain (1 cooling is the rack's air duct, 5 and 6 are high voltage: not below)
local RADIUS = { [0] = { "PowerRadius", 1.4 }, [2] = { "DataRadius", 0.9 }, [3] = { "WaterRadius", 1.6 }, [4] = { "DrainRadius", 2.0 } }

local valid, try = G.valid, G.try

local function read(c)
  local p, arr = {}, c.o[c.l.prop]
  for i = 1, #arr do local v = arr[i]; p[i] = { X = v.X, Y = v.Y, Z = v.Z } end
  return p
end

local function plug(route, i)
  return try(function()
    local v = route.Plugs[i]:K2_GetComponentLocation()
    local up = try(function() local u = route.Plugs[i]:GetUpVector(); return { X = u.X, Y = u.Y, Z = u.Z } end)   -- points out of the machine
    return type(v.X) == "number" and { X = v.X, Y = v.Y, Z = v.Z, D = up } or nil
  end)
end

local function signature(p, a, b)
  local s = {}
  local function add(v) s[#s + 1] = v and string.format("%.1f,%.1f,%.1f", v.X, v.Y, v.Z) or "-" end
  for _, v in ipairs(p) do add(v) end
  add(a); add(b)
  return table.concat(s, " ")
end

-- A name for a cable that is the same after loading: its kind and where its plug sits on the machine it feeds. Nothing
-- else can be plugged in there, and it stays the same when the player lays the cable in another way.
local function name_of(kind, b)
  local function r(v) return math.floor(v * 10 + 0.5) end
  return b and string.format("%d:%d,%d,%d", kind, r(b.X), r(b.Y), r(b.Z)) or nil
end

-- changed(): called when cables below the floor are new, gone or lie in another way.
-- on_floor: true when cables lie on the floor unless the player chose otherwise. choices: list from the save.
function M.new(changed, on_floor, choices)
  local S = { built = 0, failed = 0 }
  local choice = {}                   -- name -> "floor" or "below", only where it is not the usual place
  local ends = {}                     -- name -> { "1a" = cm }: where the player lets it go through the floor, see draw.lua
  local all = {}                      -- key -> { sig, layer, cells, holes, mesh, hidden = list, path = line, low = has a part on the floor }
  local taken = {}                    -- "cx,cy" -> set of layers in use
  local round, at, seen, next_round = {}, 0, {}, 0

  local function release(d)
    for _, key in ipairs(d.cells or {}) do
      local t = taken[key]
      if t then
        t[d.layer] = nil
        if next(t) == nil then taken[key] = nil end
      end
    end
    d.cells, d.layer, d.holes = nil, nil, nil
  end

  local function lies_on_floor(d)
    local c = d.name and choice[d.name]
    if c then return c == "floor" end
    return on_floor == true
  end

  -- Back to the cable of the game.
  local function undo(d)
    release(d)
    if d.mesh then d.mesh.destroy(); d.mesh = nil end
    for _, c in ipairs(d.hidden) do G.show(c) end
    d.hidden = {}
  end

  local function hide_game_cable(c, d)
    local tube, clips = c.route.Tube, c.route.Clips
    if G.hide(tube) then d.hidden[#d.hidden + 1] = tube end
    for i = 1, #clips do if valid(clips[i]) and G.hide(clips[i]) then d.hidden[#d.hidden + 1] = clips[i] end end
  end

  local function draw(c, d, p, a, b)
    local path, parts = D.line(p, a, b, 1, 0)
    d.path, d.low, d.r = path, parts > 0, RADIUS[c.kind][2]
    if lies_on_floor(d) or not d.low then undo(d) return end     -- the game draws it: on the floor, or all on shelves
    release(d)
    local mine = d.name and ends[d.name]
    local _, _, _, runs = D.line(p, a, b, 1, 0, mine)
    d.cells = D.cells(runs)
    d.layer = D.layer(d.cells, taken, LAYERS)
    local low = T.BOTTOM + 2.4 + (d.layer - 1) * LAYER
    local r = try(function() return c.route[RADIUS[c.kind][1]] end)
    if type(r) ~= "number" or r <= 0 then r = RADIUS[c.kind][2] end                -- water and drain: the size of their pipe
    local line, _, holes = D.line(p, a, b, low, (d.layer - 1) * 2 * r, mine)
    local tube = D.tube(D.round(line, BEND, STEPS), r, SIDES)
    tube.material = c.route.Tube:GetMaterial(0)
    local mesh = G.mesh({ tube }, GROUP)
    if d.mesh then d.mesh.destroy() end
    d.mesh = mesh
    for _, h in ipairs(holes) do h.r = r end
    d.holes, d.path = holes, line
    hide_game_cable(c, d)
    S.built = S.built + 1
  end

  -- One cable. Returns true when it was drawn again.
  local function look(c)
    if not DCT.valid(c.o) or not valid(c.o[c.l.src]) or not valid(c.route) or not valid(c.route.Tube) then return false end
    if c.route.Tube.bVisible == false then return false end                      -- hidden by another mod: runs inside a wall
    local p = read(c)
    local a, b = plug(c.route, 1), plug(c.route, 2)
    -- A short cable has 0 or 1 corners (a switch right next to a rack). With none, draw it with one in the middle.
    if #p == 0 and a and b then p = { { X = (a.X + b.X) / 2, Y = (a.Y + b.Y) / 2, Z = 1 } } end
    if #p < 1 or (#p < 2 and not (a and b)) then return false end
    seen[c.key] = true
    local d = all[c.key]
    if not d then d = { hidden = {} }; all[c.key] = d end
    d.c, d.name = c, name_of(c.kind, b)
    d.p, d.a, d.b = p, a, b
    local sig = signature(p, a, b) .. (lies_on_floor(d) and " floor" or "")
    for key, cm in pairs(d.name and ends[d.name] or {}) do sig = sig .. " " .. key .. cm end
    if d.sig == sig then
      if d.mesh then hide_game_cable(c, d) end                                   -- the game makes new clips now and then
      return false
    end
    d.sig = sig
    local ok, e = pcall(draw, c, d, p, a, b)
    if not ok then
      undo(d)
      d.path = nil
      S.failed = S.failed + 1
      if S.failed <= 3 then DCT.warn("%s can't be drawn below the floor: %s", c.key, tostring(e)) end
    end
    return true
  end

  local function start_round()
    round, at, seen = {}, 0, {}
    local had = {}
    local function add(class, lines)
      for _, o in pairs(DCT.find_all(class) or {}) do
        local id = G.name(o)
        if not had[id] then had[id] = true
        for _, l in ipairs(lines) do
          local kind = l.kind or tonumber(try(function() return o.Kind end))
          if RADIUS[kind] then round[#round + 1] = { o = o, l = l, kind = kind, route = try(function() return o[l.route] end), key = id .. "." .. l.prop } end
        end
        end
      end
    end
    add("DCTServerRack", RACK)
    -- Distributors, and also repeaters and junctions after a water manifold: every utility machine with an input line
    add("DCTDistributor", DIST)
    add("DCTUtilityActor", DIST)
  end

  function S.tick()
    if at >= #round then
      if os.clock() < next_round then return end
      if S.rounds then                                   -- sold or unplugged since the last round
        local gone = false
        for key, d in pairs(all) do if not seen[key] then undo(d); all[key] = nil; gone = true end end
        if S.dirty or gone then S.dirty = nil; changed() end
      end
      S.rounds = (S.rounds or 0) + 1
      next_round = os.clock() + LOOK_AGAIN
      start_round()
      return
    end
    for _ = 1, PER_TICK do
      at = at + 1
      if at > #round then return end
      local ok, drawn = pcall(look, round[at])
      if not ok then seen[round[at].key] = true end      -- could not be read just now: keep what there is
      if ok and drawn then S.dirty = true return end
    end
  end

  -- The cable the player looks at, or nil. far: cm to the first solid thing. gap(x, y): true when the tile there is open;
  -- only through such a tile can a cable below the floor be seen.
  local function looked_at(from, dir, far, gap)
    local best, score, spot
    for _, d in pairs(all) do
      local line = d.low and d.name and d.path
      for i = 1, line and #line - 1 or 0 do
        local off, t = D.near(from, dir, line[i], line[i + 1])
        off = math.max(0, off - d.r)
        local s = off * 20 + t
        if off < 1 + t * 0.012 and (not score or s < score) then
          local free
          if from.Z + dir.Z * t < -1 then
            local k = -from.Z / dir.Z
            free = k <= far + 5 and gap(from.X + dir.X * k, from.Y + dir.Y * k)
          else free = t <= far + 30 end
          if free then best, score, spot = d, s, { X = from.X + dir.X * t, Y = from.Y + dir.Y * t, Z = from.Z + dir.Z * t } end
        end
      end
    end
    return best, spot
  end

  -- The cable the player looks at, for the hint: { kind = 0 power, 2 network, 3 water, 4 drain, floor = lies on the floor }, or nil.
  -- Changes nothing.
  function S.peek(from, dir, far, gap)
    local d = looked_at(from, dir, far, gap)
    if not d then return nil end
    return { kind = tonumber(d.name:match("^(%d+):")), floor = lies_on_floor(d) }
  end

  -- Lays the cable the player looks at on the floor or below it. Returns where it is now, or nil without a cable.
  function S.switch(from, dir, far, gap)
    local d = looked_at(from, dir, far, gap)
    if not d then return nil end
    local to = lies_on_floor(d) and "below" or "floor"
    choice[d.name] = to ~= (on_floor and "floor" or "below") and to or nil
    look(d.c)
    changed()
    return to
  end

  -- Lets the cable the player looks at go through the floor at that spot. Returns true, or nil without a cable there.
  function S.enter(from, dir, far, gap)
    local d, at = looked_at(from, dir, far, gap)
    if not d or at.Z > 60 then return nil end            -- higher up it hangs on a wall or a shelf
    local nr, side, cm = D.spot(d.p, d.a, d.b, at.X, at.Y)
    if not nr then return nil end
    ends[d.name] = ends[d.name] or {}
    ends[d.name][nr .. side] = math.floor(cm * 10 + 0.5) / 10
    choice[d.name] = on_floor and "below" or nil
    look(d.c)
    changed()
    return true
  end

  function S.choices()
    local list = {}
    for name, e in pairs(ends) do for key, cm in pairs(e) do list[#list + 1] = string.format("%s@%s=%.1f", name, key, cm) end end
    for name, c in pairs(choice) do list[#list + 1] = name .. "=" .. c end
    table.sort(list)
    return list
  end
  -- The choices of a save. Cables that have to move do so in the next round.
  function S.set_choices(list)
    choice, ends = {}, {}
    for _, v in ipairs(type(list) == "table" and list or {}) do
      local name, c = tostring(v):match("^(%d:%-?%d+,%-?%d+,%-?%d+)=(%l+)$")
      if c == "floor" or c == "below" then choice[name] = c end
      local who, key, cm = tostring(v):match("^(%d:%-?%d+,%-?%d+,%-?%d+)@(%d+[ab])=(%d+%.?%d*)$")
      if who then ends[who] = ends[who] or {}; ends[who][key] = tonumber(cm) end
    end
  end

  function S.cells() local set = {}; for key in pairs(taken) do set[key] = true end return set end
  function S.holes()
    local list = {}
    for _, d in pairs(all) do for _, h in ipairs(d.holes or {}) do list[#list + 1] = h end end
    return list
  end
  function S.count() local n = 0; for _, d in pairs(all) do if d.mesh then n = n + 1 end end return n end
  function S.stop() for key, d in pairs(all) do undo(d); all[key] = nil end end
  S.set_choices(choices)
  return S
end

return M
