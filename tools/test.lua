-- The mod outside the game: a made-up hall, floor and cables. The parts after "--## part" do not need each other.
-- Run with any Lua 5.3+, DIR = the mod's folder: lua -e "DIR=[[path/to/FloorTiles]]" tools/test.lua
package.path = DIR .. "/?.lua;" .. package.path
local P = require("plan")
local fails, count = 0, 0
local function check(ok, what) count = count + 1; if not ok then fails = fails + 1; print("FAIL " .. what) end end
local function V(x, y, z) return { X = x, Y = y, Z = z } end

-- plan.lua
-- A real cable of TestCompany (19-12-2026): floor, over a ceiling shelf, floor again
local cable = { V(-212, 262, .6), V(-312, 262, .6), V(-312, 211, .6), V(-312, 211, 261.6), V(-489, 211, 261.6),
  V(-489, 388, 261.6), V(-489, 388, .6), V(-538, 388, .6) }
local low, n = P.lower(cable, -30)
check(n == 2 and #low == 12, "two stretches, four corners more: " .. #low)
check(P.same({ low[1], low[5], low[6], low[7], low[8], low[9], low[12] },
  { cable[1], cable[3], cable[4], cable[5], cable[6], cable[7], cable[8] }, 0), "ends and shelf stay")
for _, i in ipairs({ 2, 3, 4, 10, 11 }) do check(low[i].Z == -30, "lowered " .. i) end
for i = 2, #low do
  if math.abs(low[i].Z - low[i - 1].Z) > 1 then check(low[i].X == low[i - 1].X and low[i].Y == low[i - 1].Y, "straight up or down " .. i) end
end
local up, k = P.raise(low)
check(k == 5 and P.same(up, cable, 0), "raise is the way back: " .. P.str(up))
local short = P.lower({ V(0, 0, .6), V(100, 0, .6), V(200, 0, .6) }, -30)
check(#short == 5 and short[1].Z == .6 and short[5].Z == .6 and short[3].Z == -30, "floor only: the ends stay")
check(select(2, P.lower(low, -30)) == 0, "never lowered twice")
check(select(2, P.lower({ V(0,0,30), V(0,10,.6), V(200,10,.6), V(200,10,90), V(400,10,90), V(400,10,.6), V(600,10,.6), V(600,0,30) }, -30)) == 2, "two stretches")
local s = P.nearest(cable, -238, 394, 100)                  -- where the player stood
check(s and s.x == -238 and s.y == 262 and s.distance == 132, "nearest")
s = P.nearest(cable, -538, 388, 100)
check(s and s.x == -312, "the last piece is too short")
check(P.nearest(cable, -538, 388, 40).x == -538, "unless short ones count")
check(P.nearest(low, -238, 394, 100) == nil, "a lowered cable is not on the floor")
check(P.nearest(cable, 0, 0, 5000) == nil, "too short")
local h = P.hole(130, -1149)
check(h.x1 == 0 and h.x2 == 200 and h.y1 == -1200 and h.y2 == -1000, "hole on the tile lines")
local function area(l) local a = 0; for _, r in ipairs(l) do a = a + (r.x2 - r.x1) * (r.y2 - r.y1) end return a end
for _, r in ipairs({ { x1 = -2000, y1 = -1900, x2 = 1000, y2 = 1500 }, { x1 = 99, y1 = -1900, x2 = 101, y2 = 1500 },
  { x1 = 100, y1 = -1100, x2 = 900, y2 = 0 }, { x1 = 50, y1 = -1150, x2 = 60, y2 = -1100 }, { x1 = 300, y1 = 0, x2 = 400, y2 = 9 } }) do
  local parts = P.cut(r, h)
  local ox, oy = math.max(0, math.min(r.x2, h.x2) - math.max(r.x1, h.x1)), math.max(0, math.min(r.y2, h.y2) - math.max(r.y1, h.y1))
  check(math.abs(area(parts) - (area({ r }) - ox * oy)) < 1e-6, "cut: area")
  for i, a in ipairs(parts) do
    check(not P.overlaps(a, h), "cut: outside the hole")
    for j = i + 1, #parts do check(not P.overlaps(a, parts[j]), "cut: no overlap") end
  end
end

-- draw.lua
local D = require("draw")
local line, down = D.line(cable, V(-206, 262, 7.6), V(-544, 388, 7.6), -43)
check(down == 2, "line: two stretches")
check(P.same(line, { V(-206, 262, 7.6), V(-212, 262, 7.6), V(-212, 262, -43), V(-312, 262, -43), V(-312, 211, -43), V(-312, 211, 261.6),
  V(-489, 211, 261.6), V(-489, 388, 261.6), V(-489, 388, -43), V(-538, 388, -43), V(-538, 388, 7.6), V(-544, 388, 7.6) }, 1e-6), "line: " .. P.str(line))
check(P.same(line, (D.line(cable, V(-544, 388, 7.6), V(-206, 262, 7.6), -43)), 1e-6), "line: plugs the other way round")
check(#D.line(cable, nil, nil, -43) > 5, "line: without plugs")
-- A real network cable that goes up to a shelf and straight back down
local back_down = { V(-738, -162, .6), V(-712, -162, .6), V(-712, -162, 260.6), V(-712, -162, .6), V(-712, -138, .6) }
for _, c in ipairs({ { cable, V(-206, 262, 7.6), V(-544, 388, 7.6) }, { back_down, V(-745, -162, 30), V(-712, -130, 30) } }) do
  local points = D.round((D.line(c[1], c[2], c[3], -43)), 8, 4)
  local t = D.tube(points, 1.4, 10)
  check(#t.vertices == #points * 10 and #t.normals == #t.vertices and #t.uvs == #t.vertices and #t.colors == #t.vertices, "tube: lists")
  check(#t.triangles == (#points - 1) * 60, "tube: triangles")
  local bad, wrong, off = 0, 0, 0
  for i, v in ipairs(t.vertices) do
    if v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z or math.abs(D.size(t.normals[i]) - 1) > 1e-6 then bad = bad + 1 end
    if math.abs(D.size(D.sub(v, points[(i - 1) // 10 + 1])) - 1.4) > 1e-6 then off = off + 1 end
  end
  for i = 1, #t.triangles, 3 do
    local a, b, d = t.triangles[i] + 1, t.triangles[i + 1] + 1, t.triangles[i + 2] + 1
    local A = t.vertices[a]
    local face = D.cross(D.sub(t.vertices[d], A), D.sub(t.vertices[b], A))      -- the engine's outside
    if D.dot(face, t.normals[a]) < -1e-6 then wrong = wrong + 1 end
  end
  check(bad == 0 and off == 0, "tube: numbers " .. bad .. " " .. off)
  check(wrong <= (c[1] == back_down and 20 or 0), "tube: inside out " .. wrong)
end
local taken = {}
local _, _, _, parts = D.line(cable, nil, nil, -43)
check(D.layer(D.cells(parts), taken, 3) == 1 and D.layer(D.cells(parts), taken, 3) == 2 and D.layer({ "900,900" }, taken, 3) == 1, "layers")

-- tiles.lua
local T = require("tiles")
local AREA = { x1 = -2000, y1 = -1900, x2 = 1000, y2 = 1500 }
local function sound(g, what)
  local quads = 0
  for _, s in ipairs(g.sections) do
    local n = #s.vertices
    check(#s.normals == n and #s.uvs == n and #s.colors == n and #s.triangles % 3 == 0, what .. ": lists")
    local bad = 0
    for i = 1, #s.triangles, 3 do
      local A, B, C = s.vertices[s.triangles[i] + 1], s.vertices[s.triangles[i + 1] + 1], s.vertices[s.triangles[i + 2] + 1]
      local f = A and B and C and D.cross(D.sub(C, A), D.sub(B, A))
      if not f or D.size(f) < 1e-6 or D.dot(f, s.normals[s.triangles[i] + 1]) < 0 then bad = bad + 1 end
    end
    check(bad == 0, what .. ": faces " .. bad)
    quads = quads + n / 4
  end
  return quads
end
local function tops(g, z) local a = 0
  for _, s in ipairs(g.sections) do for i = 1, #s.vertices, 4 do
    local p, q = s.vertices[i], s.vertices[i + 2]
    if s.normals[i].Z == 1 and math.abs(p.Z - z) < 1e-9 then a = a + (q.X - p.X) * (q.Y - p.Y) end
  end end
  return a
end
local nx, ny = T.count(AREA)
check(nx == 30 and ny == 34 and #T.chunks(AREA) == 42, "1020 tiles in 42 pieces: " .. #T.chunks(AREA))
local all, most = 0, 0
for _, c in ipairs(T.chunks(AREA)) do
  local g = T.chunk(AREA, c[1], c[2], {}, "light")
  most = math.max(most, sound(g, "chunk"))
  all = all + tops(g, T.TOP)
end
check(math.abs(all - 1020 * 99 * 99) < 1, "every tile is there once")
check(most < 400, "a piece stays small: " .. most)
check(T.tile_at(AREA, -2000, -1900) == 0 and T.tile_at(AREA, 999, 1499) == 29 and T.tile_at(AREA, 1000, 0) == nil, "tile at a spot")
local opened = { ["4,4"] = true }
check(math.abs(tops(T.chunk(AREA, 0, 0, opened, "light"), T.TOP) - 24 * 99 * 99) < 1, "an open tile is gone")
check(#T.touched(AREA, 4, 4) == 3 and #T.touched(AREA, 2, 2) == 1 and #T.touched(AREA, 0, 0) == 1, "pieces to draw again")
check(sound(T.basement(AREA), "basement") == 5, "basement")
do local top = -99
  for _, s in ipairs(T.basement(AREA).sections) do for i, v in ipairs(s.vertices) do if s.normals[i].Z == 0 then top = math.max(top, v.Z) end end end
  check(top == T.TOP, "the walls below reach the top of the tiles, no slit to the hall's walls: " .. top)
end
check(#T.frame(AREA, {}, {}).sections == 0, "no open tile, no frame")
local lots = {}
for x = -80, 39 do for y = -76, 59 do lots[x .. "," .. y] = true end end
check(sound(T.frame(AREA, opened, { ["-64,-60"] = true, ["-63,-60"] = true }), "frame") < 1500, "frame stays small")
check(sound(T.frame(AREA, { ["0,0"] = true, ["29,33"] = true }, lots), "frame at the edge") > 0, "frame at the edge")
local ring = T.rings(AREA, opened, { { x = -1550, y = -1450, r = 1.4 }, { x = 0, y = 0, r = 1.4 }, { x = 5000, y = 0, r = 1.4 } })
check(#ring.sections == 1 and #ring.sections[1].vertices == 13 + 48, "a ring in closed tiles only")
sound(ring, "ring")
check(T.look_after("blue") == "light" and T.look_after("grey") == "dark" and T.look_after("x") == "light", "the next look")
check(#T.to_list(T.from_list(AREA, { "3,4", "30,0", "x", 5, "3,4" })) == 1 and #T.to_list(T.from_list(AREA, nil)) == 0, "saved tiles")
local _, _, holes = D.line(cable, nil, nil, -43)
check(#holes == 4 and holes[1].x == -212 and holes[4].x == -538, "places through the floor")
check(D.line({ V(0, 0, .6), V(50, 0, .6), V(50, 0, 226.6), V(150, 0, 226.6) }, nil, nil, -43, 2.8)[4].Z == 229.4, "lift")

-- The mod with a made-up game. Each file sees DCT the way the ModKit gives it.
local W, keys, events, timers, logs, toasts, blocks
local now = 0
os.clock = function() return now end
FName = function(s) return s end
local function obj(nm, t)
  t = t or {}
  t.IsValid = function() return not t.gone end
  t.GetFName = function() return { ToString = function() return nm end } end
  return t
end
local function mesh(nm, b, hidden)
  local c = obj(nm, { b = b, bHiddenInGame = hidden or false, bVisible = true, owner = obj(nm .. "_owner", { bHidden = false }) })
  c.IsVisible = function() return c.bVisible and not c.bHiddenInGame end
  c.GetOwner = function() return c.owner end
  c.SetHiddenInGame = function(_, v) c.bHiddenInGame = v end
  c.GetMaterial = function() return obj("material of " .. nm) end
  c.K2_GetComponentLocation = function() return V(b[1], b[2], b[3]) end
  return c
end
local function copy(p) local q = {}; for i, v in ipairs(p) do q[i] = V(v.X, v.Y, v.Z) end return q end
local function small(nm) return mesh(nm, { 0, 0, 0, 1, 1, 1 }) end
local function cable_to(nm, points, kind, loose)
  local r = obj("route", { Tube = small("tube"), Clips = { small("clip") }, PowerRadius = 1.4, DataRadius = 0.9,
    Plugs = { mesh("p1", { -206, 262, 7.6, 0, 0, 0 }), mesh("p2", { -544, 388, 7.6, 0, 0, 0 }) } })
  return obj(nm, { Kind = kind or 0, InputSource = not loose and obj("source") or nil, InputCablePoints = copy(points), InputRoute = r })
end
local function load(opt)
  W = { marks = {}, money = opt.money or 884000000, tweaks = 0, data = opt.data or {}, aim = nil, hall = "BP_DCT_Location_Datacenter_C_0" }
  keys, events, timers, logs, toasts, blocks = {}, {}, {}, {}, {}, {}
  if opt.bought then W.marks.bought = true end
  W.box, W.twin, W.water = cable_to("box", cable), cable_to("twin", cable, 2), cable_to("water", cable, 3)
  W.loose, W.shelf = cable_to("loose", cable, 0, true), cable_to("shelf", { V(0, 0, 226), V(300, 0, 226) })
  W.inwall = cable_to("inwall", cable)
  W.inwall.InputRoute.Tube.bVisible = false
  W.cables = { W.loose, W.water, W.shelf, W.inwall, W.box, W.twin }
  W.shell = mesh("shell", { -2031, -1931, 0, 1031, 1531, 930 }, not opt.whole)
  W.ground = mesh("ground", { -3000, -3000, -400, 3000, 3000, 0 })
  W.slab, W.line = mesh("slab", { -2000, -1900, -1, 1000, 1500, .5 }), mesh("line", { -200.6, -1900, .5, -199.4, 1500, .55 })
  W.mat, W.wall = mesh("mat", { -2000, -340, .5, -1890, -60, .7 }), mesh("wall", { -2000, -1900, 0, 1000, -1880, 900 })
  W.meshes = opt.whole and { W.ground, W.mat, W.shell } or { W.ground, W.slab, W.line, W.mat, W.wall, W.shell }
  local function made(group, box)
    local a = obj("block", { box = box, group = group })
    a.StaticMeshComponent = mesh("cube", box and { box[1], box[2], box[3], box[4], box[5], box[6] } or { 0, 0, 0, 1, 1, 1 })
    a.StaticMeshComponent.SetMaterial = function() end
    a.K2_DestroyActor = function() a.gone, a.StaticMeshComponent.gone = true, true end
    a.AddComponentByClass = function()
      local c = small("pmc")
      c.SetCollisionEnabled = function(_, v) check(v == 0, "no collision") end
      c.CreateMeshSection_LinearColor = function(_, i, v) if opt.broken and group:find("^cables") then error("no mesh") end; a.drawn = #v end
      c.SetMaterial = function() end
      c.CreateDynamicMaterialInstance = function() return obj("mid", { SetVectorParameterValue = function() end }) end
      return c
    end
    blocks[#blocks + 1] = a
    if W.spawned then W.spawned(a) end
    return a
  end
  local function lists(c)
    if c == "StaticMeshComponent" then
      local l = {}
      for _, m in ipairs(W.meshes) do l[#l + 1] = m end
      for _, b in ipairs(blocks) do if not b.gone then l[#l + 1] = b.StaticMeshComponent end end
      W.scans = (W.scans or 0) + 1
      return l
    end
    return ({ DCTDistributor = W.cables, DCTServerRack = {}, DCTLocation = { obj(W.hall, { gone = W.menu or nil, Shell = W.shell, IsActive = function() return true end }) } })[c]
  end
  local DCT
  DCT = { mod = { dir = DIR, version = "test" }, config = function(t) for k, v in pairs(opt.cfg or {}) do t[k] = v end return t end,
    log = function(f, ...) logs[#logs + 1] = select("#", ...) > 0 and string.format(f, ...) or f end,
    toast = function(t) toasts[#toasts + 1] = t end, language = function() return opt.lang end,
    key = function(a, m, fn) keys[fn and #m == 1 and m[1] .. "+" .. a or a] = fn or m end, on = function(e, fn) events[e] = fn end,
    on_spawn = function(_, fn) W.spawned = fn end, every = function(ms, fn) timers[#timers + 1] = { ms = ms, at = 0, fn = fn } end,
    after = function() end, valid = function(o) return o ~= nil and o:IsValid() end,
    has_authority = function() return not opt.guest end, find_all = lists, aim = function() return W.aim and obj("floor") or nil, W.aim and { location = W.aim, distance = W.far } end,
    game_state = function() if W.menu then return nil end return obj("gs", { GetProgression = function() return { XPMarks = { ForEach = function(_, fn)
      for i, m in ipairs(opt.save_marks or {}) do fn(i, { get = function() return { ToString = function() return m end } end }) end end } } end }) end, save_data = function() return W.data end, json = { array = function(t) return t end },
    has_mark = function(m) return W.marks[m] == true end, mark = function(m) if opt.nomark then return false end; W.marks[m] = true return true end,
    money = function() return W.money end, spend_money = function(n) if W.money < n then return false end; W.money = W.money - n return true end,
    add_money = function(n) W.money = W.money + n return true end,
    tweak = function(t) W.tweaks = W.tweaks + 1; W.tweak = t end, untweak = function() W.tweaks = W.tweaks - 1 return 1 end,
    settings = function() return { TripChance = 0.35, InterferenceOutagePerCell = .25, TidyFloorLength = 300 } end,
    object = function() return { GetComponentBounds = function(_, c, o, e)
      local b = c.b
      o.X, o.Y, o.Z = (b[1] + b[4]) / 2, (b[2] + b[5]) / 2, (b[3] + b[6]) / 2
      e.X, e.Y, e.Z = (b[4] - b[1]) / 2, (b[5] - b[2]) / 2, (b[6] - b[3]) / 2
    end } end,
    player = function() return obj("pc", { bShowMouseCursor = false, PlayerCameraManager = { GetCameraLocation = function() return W.eye end, GetCameraRotation = function() return W.rot end }, Builder = obj("builder", { IsSessionActive = function() return W.building == true end }) }) end,
    block = function(x1, y1, z1, x2, y2, z2, o) check(o.solid == false, "no collision"); return made(o.group, { x1, y1, z1, x2, y2, z2 }) end,
    shape = function(_, at, size, o) check(o.solid == false, "no collision"); return made(o.group) end,
    blocks_count = function(g) local n = 0; for _, b in ipairs(blocks) do if b.group == g and not b.gone then n = n + 1 end end return n end,
    blocks_clear = function(g) for i = #blocks, 1, -1 do local b = blocks[i]; if g == nil or b.group == g then b:K2_DestroyActor(); table.remove(blocks, i) end end end }
  DCT.warn = function(f, ...) DCT.log("WARN " .. f, ...) end
  W.DCT = DCT
  local env, cache = setmetatable({ DCT = DCT }, { __index = _G }), {}
  env.require = function(n)
    if n == "card" then return { new = function() return { reset = function() end, update = function(_, s) W.card = s end, button_hovered = function() return W.card and W.card.enabled end } end } end
    if not cache[n] then cache[n] = assert(loadfile(DIR .. "/" .. n .. ".lua", "t", env))() end
    return cache[n]
  end
  W.req = env.require                       -- the mod's own modules, e.g. the hint
  assert(loadfile(DIR .. "/main.lua", "t", env))()
  events.game_ready()
end
local function run(seconds)
  for _ = 1, seconds * 25 do
    now = now + 0.04
    for _, t in ipairs(timers) do if now - t.at >= t.ms / 1000 - 1e-6 then t.at = now; t.fn() end end
  end
end
-- A mesh has a group of its own: "frame#12" counts as "frame".
local function n_of(g) local n = 0; for _, b in ipairs(blocks) do if not b.gone and b.group:match("^[^#]+") == g then n = n + 1 end end return n end
-- The ModKit reads its whole list of blocks when a mod sets a staff area, without a look whether they still exist: one
-- that is gone stops the game (crash of 20-12-2026).
local function dead() local n = 0; for _, b in ipairs(blocks) do if b.gone then n = n + 1 end end return n end
local function has(t) for _, l in ipairs(logs) do if l:find(t, 1, true) then return true end end return false end
local function quiet(what) for _, l in ipairs(logs) do check(not l:find("WARN", 1, true), what .. ": " .. l) end end
local function hid(c) return c.InputRoute.Tube.bHiddenInGame end

local function look_at(x, y, z, fx, fy, fz)
  local d = V(x - fx, y - fy, z - fz)
  W.eye, W.rot = V(fx, fy, fz), { Pitch = math.deg(math.atan(d.Z, math.sqrt(d.X ^ 2 + d.Y ^ 2))), Yaw = math.deg(math.atan(d.Y, d.X)) }
  W.aim = V(x, y, .6)                       -- the floor: where the look gets to z 0
  local k = z < 0 and -fz / d.Z or 1
  W.far = k * D.size(d)
end
local function only_box() W.cables[6] = nil end        -- without the cable that lies in the same place

local L2 = { V(0, 50, .6), V(50, 50, .6), V(350, 50, .6), V(400, 50, .6) }
local PA, PB = V(-50, 50, 7.6), V(450, 50, 7.6)
local function lowest_at(q, x) for i = 1, #q - 1 do
  local a, b = q[i], q[i + 1]
  if math.abs(a.Z - b.Z) < .01 and math.min(a.X, b.X) <= x and math.max(a.X, b.X) >= x then return a.Z end end end

--## part
-- Every look of the tiles
for _, look in ipairs(T.LOOKS) do
  local n, top = 0, 0
  for _, c in ipairs(T.chunks(AREA)) do
    local g = T.chunk(AREA, c[1], c[2], opened, look)
    n = math.max(n, sound(g, look)); top = top + tops(g, T.TOP)
  end
  check(math.abs(top - 1019 * 99 * 99) < 1 and n < 2000, look .. ": every closed tile once, pieces small enough: " .. n)
end
--## part
-- Buying
load({}); run(3)
check(#blocks == 0 and W.tweaks == 0 and not W.ground.bHiddenInGame, "not bought: nothing happens")
check(W.card.button == "Buy $750,000" and W.card.enabled, "card: " .. tostring(W.card.button))
keys.LEFT_MOUSE_BUTTON(); run(1)
check(W.card.button == "Confirm $750,000" and W.money == 884000000, "asks first")
keys.LEFT_MOUSE_BUTTON()
check(W.money == 883250000 and W.marks.bought, "paid once")
run(8)
check(W.card.button == "Tiles: Light" and W.card.enabled, "owned: the button is for the tiles now")
keys.LEFT_MOUSE_BUTTON(); keys.LEFT_MOUSE_BUTTON()
check(W.money == 883250000, "never paid twice")
run(3); check(W.card.button == "Tiles: Dark" and W.data.look == "dark", "two clicks: light, grey, dark")
keys.LEFT_MOUSE_BUTTON(); keys.LEFT_MOUSE_BUTTON(); run(3)
check(W.card.button == "Tiles: Light" and W.data.look == "light", "round and round")
check(n_of("tiles") == 42 and dead() == 0, "every piece drawn again once, nothing left over: " .. n_of("tiles"))
check(W.tweaks == 1 and W.tweak.set.TripChance == 0, "rules on")
check(n_of("tiles") == 42, "all tiles: " .. n_of("tiles"))
check(W.ground.bHiddenInGame and W.slab.bHiddenInGame and W.line.bHiddenInGame and not W.mat.bHiddenInGame and not W.wall.bHiddenInGame, "floor hidden, mat and wall not")
check(n_of("outside") == 4 and n_of("hall") == 0, "outside stays")
check(n_of("cables") == 2 and hid(W.box) and hid(W.twin) and W.twin.InputRoute.Clips[1].bHiddenInGame, "two cables below")
check(not hid(W.water) and not hid(W.shelf) and not hid(W.loose) and not hid(W.inwall), "the others stay")
check(P.same(W.box.InputCablePoints, cable, 0), "the cable itself never changes")
local scans = W.scans
run(20)
check(W.scans == scans, "no more scans of the level: " .. W.scans - scans)
check(n_of("tiles") == 42 and n_of("cables") == 2 and n_of("frame") == 2, "nothing piles up")

-- Tiles
W.aim = V(-250, 262, .6); keys.T(); run(1)
check(W.data.open and W.data.open[1] == "17,21" and #W.data.open == 1, "tile lifted and saved")
check(n_of("tiles") == 42 and n_of("frame") == 3, "frame drawn")
W.building = true; keys.T(); check(#W.data.open == 1, "not while building"); W.building = false
W.aim = V(-250, 262, 90); keys.T(); check(#W.data.open == 1, "not through a machine")
W.aim = V(5000, 0, .6); keys.T(); check(#W.data.open == 1, "not outside")
W.aim = V(-250, 262, .6); keys.T(); check(#W.data.open == 0 and n_of("frame") == 2, "laid back")

-- Cables that change
W.box.InputCablePoints = { V(-212, 262, .6), V(-500, 262, .6) }; run(4)
check(n_of("cables") == 2 and has("raised floor laid"), "drawn again")
W.box.InputRoute.Clips[2] = small("clip2"); run(4)
check(W.box.InputRoute.Clips[2].bHiddenInGame, "new clips hidden")
W.twin.gone = true; run(5); check(n_of("cables") == 1, "sold")
W.twin.gone = nil; W.twin.InputSource.gone = true; run(5); check(n_of("cables") == 1 and not hid(W.twin), "unplugged")
W.twin.InputSource.gone = nil; run(5); check(n_of("cables") == 2 and hid(W.twin), "plugged in")
W.cables[#W.cables + 1] = cable_to("new", cable); run(5); check(n_of("cables") == 3, "a new cable")
W.box.InputCablePoints = { V(0, 0, 226), V(300, 0, 226) }; run(5); check(n_of("cables") == 2 and not hid(W.box), "now on a shelf")
-- Another mod builds its hall again
W.slab.gone = true; W.slab = mesh("slab", { -2000, -1900, -1, 1000, 1500, .5 }); W.meshes[2] = W.slab; run(6)
check(W.slab.bHiddenInGame, "a new floor of another mod is hidden")
keys.F8(); check(has("trip chance"), "report")
quiet("no warnings")
-- Moving away and back
W.hall = "BP_DCT_Location_Garage_C_0"; run(2)
check(n_of("tiles") + n_of("cables") + n_of("frame") + n_of("outside") == 0 and W.tweaks == 0, "moved: all gone")
check(not W.ground.bHiddenInGame and not W.slab.bHiddenInGame and not hid(W.twin) and W.card.button == "Owned" and not W.card.enabled, "moved: all shown")
W.hall = "BP_DCT_Location_Datacenter_C_0"; run(8)
check(n_of("tiles") == 42 and n_of("cables") == 2, "back again")

--## part
-- Without another mod the hall is one model
load({ bought = true, whole = true, data = { open = { "17,21" } } }); run(8)
check(W.shell.bHiddenInGame and n_of("hall") > 100 and n_of("tiles") == 42 and n_of("frame") == 3, "own hall, open tile from the save")
W.slab.gone, W.slab = true, mesh("slab", { -2000, -1900, -1, 1000, 1500, .5 })
W.meshes[#W.meshes + 1] = W.slab; W.spawned(obj("x")); run(4)
check(n_of("hall") == 0 and W.slab.bHiddenInGame and W.shell.bHiddenInGame, "another mod takes over the hall")
W.hall = "BP_DCT_Location_Garage_C_0"; run(2)
check(W.shell.bHiddenInGame, "the hall of the other mod is left to it")
load({ bought = true, whole = true }); run(8); W.hall = "BP_DCT_Location_Garage_C_0"; run(2)
check(not W.shell.bHiddenInGame and n_of("hall") == 0, "own hall: given back")

--## part
-- The player chooses per cable
local off, t = D.near(V(0, 0, 100), V(0, 0, -1), V(-50, 3, 0), V(50, 3, 0))
check(math.abs(off - 3) < 1e-9 and math.abs(t - 100) < 1e-9, "how close a look comes")
off, t = D.near(V(0, 0, 0), V(1, 0, 0), V(-50, 3, 0), V(-20, 3, 0))
check(t == 0 and off > 20, "not behind the player")
load({ bought = true }); only_box(); run(8)
check(hid(W.box) and n_of("cables") == 1, "usually below")
look_at(-208, 262, 7, -208, 100, 160); keys["SHIFT+T"](); run(1)
check(not hid(W.box) and not W.box.InputRoute.Clips[1].bHiddenInGame and n_of("cables") == 0, "on the floor")
check(#W.data.cables == 1 and W.data.cables[1] == "0:-5440,3880,76=floor", "choice saved: " .. tostring(W.data.cables[1]))
run(10); check(not hid(W.box) and n_of("cables") == 0 and n_of("frame") == 1, "stays on the floor, no tray or ring")
check(P.same(W.box.InputCablePoints, cable, 0), "choosing never changes the cable")

W.box.InputCablePoints = { V(-212, 262, .6), V(-500, 262, .6) }; run(5)
check(not hid(W.box), "laid in another way: still on the floor")
look_at(-350, 262, .6, -350, 100, 160); keys["SHIFT+T"](); run(5)
check(hid(W.box) and n_of("cables") == 1 and #W.data.cables == 0, "below again")
look_at(-350, 262, -42, -350, 200, 160); keys["SHIFT+T"](); run(1)
check(hid(W.box) and toasts[#toasts]:find("Look at", 1, true), "not through a closed tile")
W.aim = V(-350, 246, .6); keys.T(); run(1)
check(#W.data.open == 1, "tile above it open")
look_at(-350, 262, -42, -350, 200, 160); keys["SHIFT+T"](); run(1)
check(not hid(W.box) and n_of("cables") == 0, "through an open tile")
look_at(-350, 262, .6, -350, 100, 160); W.far = 60; keys["SHIFT+T"](); run(1)
check(not hid(W.box), "not behind a machine")
W.building = true; look_at(-350, 262, .6, -350, 100, 160); keys["SHIFT+T"](); check(not hid(W.box), "not while building"); W.building = false
look_at(-350, 600, .6, -350, 500, 160); keys["SHIFT+T"](); check(not hid(W.box), "not beside it")
keys.F8(); check(has("1 chosen otherwise"), "report with choices")
quiet("choosing")
load({ bought = true, data = { cables = { "0:-5440,3880,76=floor", "x", 5, "0:1,2,3=up" } } }); run(8)
check(not hid(W.box) and hid(W.twin) and n_of("cables") == 1, "choice from the save, the other one below")
events.save_loaded(); W.data = {}; events.save_loaded(); run(6)
check(hid(W.box) and n_of("cables") == 2, "another save without choices")
load({ bought = true, cfg = { cables = "floor" } }); only_box(); run(8)
check(not hid(W.box) and n_of("cables") == 0, "setting: usually on the floor")
look_at(-208, 262, 7, -208, 100, 160); keys["SHIFT+T"](); run(1)
check(hid(W.box) and W.data.cables[1]:find("=below", 1, true), "this one below")
--## part
-- Where a cable goes through the floor. Its way: plug -206,262, first corner -212,262; last corner -538,388, plug -544,388.
local q, c, h, runs = D.line(L2, PA, PB, -43, 0)
check(c == 1 and h[1].x == 0 and h[2].x == 400 and #runs == 1, "usual places: the first and the last corner")
q, c, h = D.line(L2, PA, PB, -43, 0, { ["1a"] = 20 })
check(math.abs(h[1].x + 30) < 1e-6 and h[2].x == 400 and lowest_at(q, -20) == -43 and lowest_at(q, -40) == 7.6, "closer to the machine")
q, c, h, runs = D.line(L2, PA, PB, -43, 0, { ["1a"] = 150, ["1b"] = 120 })
check(math.abs(h[1].x - 100) < 1e-6 and math.abs(h[2].x - 330) < 1e-6, "further away, both ends")
check(lowest_at(q, 60) == 2 and lowest_at(q, 200) == -43 and lowest_at(q, 360) == 2, "on the tiles up to there")
check(q[1].X == -50 and q[1].Z == 7.6 and q[#q].X == 450 and q[#q].Z == 7.6, "still from plug to plug")
for _, k in ipairs(D.cells(runs)) do local x = tonumber(k:match("^(-?%d+)")); check(x >= 4 and x <= 13, "trays only below: " .. k) end
q, c, h = D.line(L2, PA, PB, -43, 0, { ["1a"] = 0, ["1b"] = 9999 })
check(math.abs(h[1].x + 38) < 1e-6 and h[2].x > h[1].x + 10, "never in the plug, never past the other end")
for cm = 0, 500, 7 do for _, e in ipairs({ "1a", "1b" }) do
  local l = D.line(L2, PA, PB, -43, 0, { [e] = cm })
  local good = true
  for _, v in ipairs(D.tube(D.round(l, 8, 4), 1.4, 10).vertices) do if v.X ~= v.X or v.Z < -45 then good = false end end
  check(good, "every place can be drawn " .. e .. cm)
end end
--## part
for _, seed in ipairs({ 7 }) do
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed // 65536 % n end
local wrong, usual = 0, 0
for _ = 1, 500 do
  local x, y, p = 12.5 + 25 * rnd(40), 12.5 + 25 * rnd(40), {}
  for k = 1, 2 + rnd(6) do
    p[k] = V(x, y, .6)
    local step = 25 * (1 + rnd(6)) * (rnd(2) == 0 and 1 or -1)
    if k % 2 == 0 then x = x + step else y = y + step end
  end
  local a, b = V(p[1].X - 5 - rnd(80), p[1].Y, 7.6 + rnd(3) * 15), V(p[#p].X, p[#p].Y + 5 + rnd(80), 7.6)
  local e = { ["1a"] = rnd(3) > 0 and rnd(400) or nil, ["1b"] = rnd(3) > 0 and rnd(400) or nil }
  local l, n, h, r = D.line(p, a, b, -43, 0, e)
  local s = D.stretches(p, a, b)[1]
  local good = n == 1 and #h == 2 and s.all - D.through(s, "b", e["1b"]) - D.through(s, "a", e["1a"]) > 4
  for k = 2, #l do if D.size(D.sub(l[k], l[k - 1])) < .4 then good = false end end
  for _, v in ipairs(D.tube(D.round(l, 8, 4), 1.4, 6).vertices) do if v.X ~= v.X or v.Z ~= v.Z or v.Z < -45 then good = false end end
  if not good then wrong = wrong + 1 end
end
check(wrong == 0, "500 random cables: " .. wrong .. " wrong")
end
--## part
for _, seed in ipairs({ 1234 }) do
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed // 65536 % n end
local wrong, usual = 0, 0
for _ = 1, 500 do
  local x, y, p = 12.5 + 25 * rnd(40), 12.5 + 25 * rnd(40), {}
  for k = 1, 2 + rnd(6) do
    p[k] = V(x, y, .6)
    local step = 25 * (1 + rnd(6)) * (rnd(2) == 0 and 1 or -1)
    if k % 2 == 0 then x = x + step else y = y + step end
  end
  local a, b = V(p[1].X - 5 - rnd(80), p[1].Y, 7.6 + rnd(3) * 15), V(p[#p].X, p[#p].Y + 5 + rnd(80), 7.6)
  local e = { ["1a"] = rnd(3) > 0 and rnd(400) or nil, ["1b"] = rnd(3) > 0 and rnd(400) or nil }
  local l, n, h, r = D.line(p, a, b, -43, 0, e)
  local s = D.stretches(p, a, b)[1]
  local good = n == 1 and #h == 2 and s.all - D.through(s, "b", e["1b"]) - D.through(s, "a", e["1a"]) > 4
  for k = 2, #l do if D.size(D.sub(l[k], l[k - 1])) < .4 then good = false end end
  for _, v in ipairs(D.tube(D.round(l, 8, 4), 1.4, 6).vertices) do if v.X ~= v.X or v.Z ~= v.Z or v.Z < -45 then good = false end end
  if not good then wrong = wrong + 1 end
end
check(wrong == 0, "500 random cables: " .. wrong .. " wrong")
end
--## part
for _, seed in ipairs({ 98765 }) do
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed // 65536 % n end
local wrong, usual = 0, 0
for _ = 1, 500 do
  local x, y, p = 12.5 + 25 * rnd(40), 12.5 + 25 * rnd(40), {}
  for k = 1, 2 + rnd(6) do
    p[k] = V(x, y, .6)
    local step = 25 * (1 + rnd(6)) * (rnd(2) == 0 and 1 or -1)
    if k % 2 == 0 then x = x + step else y = y + step end
  end
  local a, b = V(p[1].X - 5 - rnd(80), p[1].Y, 7.6 + rnd(3) * 15), V(p[#p].X, p[#p].Y + 5 + rnd(80), 7.6)
  local e = { ["1a"] = rnd(3) > 0 and rnd(400) or nil, ["1b"] = rnd(3) > 0 and rnd(400) or nil }
  local l, n, h, r = D.line(p, a, b, -43, 0, e)
  local s = D.stretches(p, a, b)[1]
  local good = n == 1 and #h == 2 and s.all - D.through(s, "b", e["1b"]) - D.through(s, "a", e["1a"]) > 4
  for k = 2, #l do if D.size(D.sub(l[k], l[k - 1])) < .4 then good = false end end
  for _, v in ipairs(D.tube(D.round(l, 8, 4), 1.4, 6).vertices) do if v.X ~= v.X or v.Z ~= v.Z or v.Z < -45 then good = false end end
  if not good then wrong = wrong + 1 end
end
check(wrong == 0, "500 random cables: " .. wrong .. " wrong")
end
--## part
local q, c, h
local nr, side, cm = D.spot(L2, PA, PB, 130, 52)
check(nr == 1 and side == "a" and math.abs(cm - 180) < 1e-6, "the spot looked at")
nr, side, cm = D.spot(L2, PA, PB, 301, 50)
check(side == "b" and math.abs(math.abs(400 - (450 - cm)) - 94) < 1.01, "not through the steel: " .. cm)
check(D.spot(L2, PA, PB, 100, 90) == nil, "no cable there")
local up = { V(0, 50, .6), V(300, 50, .6), V(300, 50, 226), V(500, 50, 226), V(500, 50, .6), V(800, 50, .6) }
check(#D.stretches(up, nil, nil) == 2, "two parts on the floor")
nr, side = D.spot(up, nil, nil, 560, 50); check(nr == 2 and side == "a", "second part")
q, c, h = D.line(up, nil, nil, -43, 0, { ["2a"] = 60 })
check(h[1].x == 0 and h[2].x == 300 and h[3].x == 560 and h[4].x == 800 and lowest_at(q, 530) == 2, "only there")

--## part
load({ bought = true }); only_box(); run(8)
W.box.InputCablePoints = { V(-225, 262, .6), V(-480, 262, .6), V(-538, 388, .6) }; run(5)
look_at(-350, 262, .6, -350, 100, 160); keys["CONTROL+T"](); run(1)
check(toasts[#toasts]:find("Look at", 1, true), "a cable below a closed tile can't be seen")
look_at(-215, 262, 7, -215, 100, 160); keys["SHIFT+T"](); run(1); check(not hid(W.box), "first on the floor")
look_at(-330, 262, .6, -330, 100, 160); keys["CONTROL+T"](); run(1)
check(hid(W.box) and n_of("cables") == 1 and #W.data.cables == 1 and W.data.cables[1] == "0:-5440,3880,76@1a=124.0", "goes down there: " .. tostring(W.data.cables[1]))
check(toasts[#toasts]:find("goes into", 1, true), "said so")
look_at(-280, 262, 2, -280, 100, 160); keys["CONTROL+T"](); run(1)
check(W.data.cables[1] == "0:-5440,3880,76@1a=74.0" and #W.data.cables == 1, "moved: " .. tostring(W.data.cables[1]))
local before = W.data.cables
keys["SHIFT+T"](); check(not hid(W.box) and #W.data.cables == 2, "on the floor, spot kept")
keys["SHIFT+T"](); check(hid(W.box) and #W.data.cables == 1, "and below again at that spot")
run(10); check(n_of("cables") == 1, "nothing piles up there")
check(W.box.InputCablePoints[1].X == -225 and #W.box.InputCablePoints == 3, "the cable itself never changes")
quiet("a spot")
load({ bought = true, data = { cables = before }, cfg = {} }); only_box(); run(8); keys.F8()
check(n_of("cables") == 1 and hid(W.box) and has("1 chosen otherwise"), "spot from the save")
load({ bought = true, cfg = { cables = "floor" } }); only_box(); run(8)
look_at(-208, 262, 7, -208, 100, 160); keys["CONTROL+T"](); run(1)
check(hid(W.box) and #W.data.cables == 2, "usually on the floor: this one goes down")

load({}); run(1); keys["SHIFT+T"](); keys["CONTROL+T"](); check(#toasts == 0, "no floor: the key does nothing")
for _, l in ipairs({ "en", "nl", "de" }) do load({ bought = true, lang = l }); run(8); check(W.card.meta:find("+T", 1, true), "card text " .. l) end

--## part
-- Loading a save: first the main menu, without a company, then the new world. The old one is gone with all it had.
for _, hook in ipairs({ true, false }) do                 -- the ModKit empties its list, or misses the change of level
  load({ bought = true, data = { open = { "17,21", "18,22" } } }); run(8)
  check(dead() == 0, "nothing dead in the ModKit's list: " .. dead())
  W.aim = V(-250, 262, .6); keys.T(); keys.T(); run(1)
  check(dead() == 0, "nor after lifting a tile: " .. dead())
  local function leave()
    for _, b in ipairs(blocks) do b.gone, b.StaticMeshComponent.gone = true, true end
    for _, m in ipairs(W.meshes) do m.gone = true end
    for _, c in ipairs(W.cables) do c.gone = true; c.InputRoute.gone = true; c.InputRoute.Tube.gone = true end
    if hook then for i = #blocks, 1, -1 do table.remove(blocks, i) end end
  end
  W.menu = true; leave(); run(5)
  check(#blocks == 0, "nothing is drawn in the main menu: " .. #blocks)
  local old = W
  hook = false                                          -- seen in the log: not for the change from menu to game
  W.menu = false; leave(); run(0.4)
  for _, m in ipairs(W.meshes) do m.gone = false end
  run(0.8); check(n_of("tiles") + n_of("frame") == 0, "nothing is laid before the save is there")
  for _, c in ipairs(W.cables) do c.gone = nil; c.InputRoute.gone = nil; c.InputRoute.Tube.gone = nil end
  events.game_ready(); run(8)
  check(dead() == 0, "after loading nothing dead is left: " .. dead())
  check(n_of("tiles") == 42 and n_of("frame") == 3 and n_of("cables") == 2, "the floor is back after loading")
  keys.F8(); check(has("2 open tiles"), "open tiles are back after loading")
  quiet("loading")
end

--## part
-- A save loads while the floor is there
load({ bought = true }); run(8); W.data = { open = { "1,1" } }; events.save_loaded(); run(4)
check(n_of("frame") == 3, "open tiles of the save")
events.game_ready(); for _, b in ipairs(blocks) do b:K2_DestroyActor() end; run(8)
check(n_of("tiles") == 42, "a new world")

load({ money = 5 }); run(1); keys.LEFT_MOUSE_BUTTON(); keys.LEFT_MOUSE_BUTTON(); run(1)
check(W.money == 5 and not W.marks.bought and #toasts == 1, "too poor")
load({ nomark = true }); run(1); keys.LEFT_MOUSE_BUTTON(); keys.LEFT_MOUSE_BUTTON()
check(W.money == 884000000 and not W.marks.bought, "no mark: money back")
load({ guest = true }); run(1); check(W.card.button == "Host only" and not W.card.enabled, "guest can't buy")
load({ guest = true, bought = true }); run(8); check(n_of("tiles") == 42, "guest sees the floor")
load({ bought = true, data = { look = "blue" } }); run(8); check(W.card.button == "Tiles: Blue-grey", "look from the save")
load({ bought = true, data = { look = "holes" }, cfg = { look = "grey" } }); run(8); check(W.card.button == "Tiles: Grey", "perforated is gone: the setting")
load({ bought = true, data = { look = "nonsense" }, cfg = { look = "holes" } }); run(8); check(W.card.button == "Tiles: Light", "an old setting: light")
W.data = { look = "grey" }; events.save_loaded(); run(3); check(W.card.button == "Tiles: Grey", "another save, its own look")
load({ bought = true, guest = true }); run(8); keys.LEFT_MOUSE_BUTTON(); run(1); check(W.card.button == "Tiles: Grey", "a guest chooses too")
load({ lang = "nl", bought = true }); run(8); check(W.card.button == "Tegels: Licht", "Dutch button")
load({ lang = "nl" }); run(1); check(W.card.title == "Floor Tiles" and W.card.button:find("Kopen", 1, true), "Dutch")
load({ bought = true, broken = true }); run(8); check(has("can't be drawn below") and not hid(W.box) and n_of("cables") == 0, "broken: the game's cable stays")
check(DCT == nil, "DCT is no global")
--## part
-- The hint: which key does what where the player looks
local function hint() local h = W.req("hint").last; if not h then return "-" end
  local t = { h.title }; for _, k in ipairs(h.keys) do t[#t + 1] = k[1] .. " " .. k[2] end return table.concat(t, " | ") end
load({ bought = true }); only_box(); run(8)
W.box.InputCablePoints = { V(-212, 262, .6), V(-500, 262, .6) }; run(5)   -- along the tiles looked at
look_at(-350, 262, .6, -350, 100, 160); run(1)
check(hint() == "Floor tile | T Lift", "a cable below a closed tile can't be seen: " .. hint())
W.aim = V(-350, 246, .6); keys.T(); look_at(-350, 262, -42, -350, 200, 160); run(1)
check(hint() == "Power cable | T Lay | Shift+T On the floor | Ctrl+T Into the floor here", "a cable below an open tile: " .. hint())
W.aim = V(-350, 246, .6); keys.T(); run(1)
look_at(-350, 600, .6, -350, 500, 160); run(1)
check(hint() == "Floor tile | T Lift", "only a tile: " .. hint())
keys.T(); run(1); check(hint() == "Floor tile | T Lay", "an open tile: " .. hint())
keys.T(); run(1)
W.aim = V(-350, 600, 90); run(1); check(hint() == "-", "a machine in the way: " .. hint())
look_at(5000, 0, .6, 5000, -100, 160); run(1); check(hint() == "-", "outside the hall: " .. hint())
look_at(-208, 262, 7, -208, 100, 160); keys["SHIFT+T"](); run(1)
check(hint():find("Shift+T Below the floor", 1, true), "a cable on the floor: " .. hint())
W.building = true; run(1); check(hint() == "-", "not while building"); W.building = false
run(1); check(hint() ~= "-", "back after building")
local n = #W.data.cables; run(10); check(#W.data.cables == n and #W.data.open == 0, "looking changes nothing")
quiet("hint")
load({ bought = true, cfg = { key = "G", cables = "floor" }, lang = "de" }); only_box(); run(8)
look_at(-208, 262, 7, -208, 100, 160); run(1)
check(hint() == "Stromkabel | G Anheben | Umschalt+G Unter den Boden | Strg+G Hier in den Boden", "German, another key: " .. hint())
load({ bought = true, cfg = { hints = false } }); only_box(); run(8)
look_at(-350, 262, .6, -350, 100, 160); run(1); check(hint() == "-", "setting: no hints")
load({}); run(8); look_at(-350, 262, .6, -350, 100, 160); run(1); check(hint() == "-", "not bought: no hints")
W.menu = true; run(2); check(hint() == "-", "main menu: no hint")
--## end
print(string.format("%d checks, %d failed", count, fails))
