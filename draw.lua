-- The cable below the floor, drawn by this mod: first the line it follows, then a tube around that line.
-- Only sums, no game objects. The cable itself keeps its corners on the floor: nothing of this is in the save.
local M = {}

local LANE = 20             -- corners below this height lie on the floor
local abs, min, max, sqrt = math.abs, math.min, math.max, math.sqrt
local ZERO = { X = 0, Y = 0, Z = 0 }

local function sub(a, b) return { X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z } end
local function add(a, b, t) return { X = a.X + b.X * t, Y = a.Y + b.Y * t, Z = a.Z + b.Z * t } end
local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local function cross(a, b) return { X = a.Y * b.Z - a.Z * b.Y, Y = a.Z * b.X - a.X * b.Z, Z = a.X * b.Y - a.Y * b.X } end
local function size(a) return sqrt(dot(a, a)) end
local function unit(a) local l = size(a); return { X = a.X / l, Y = a.Y / l, Z = a.Z / l } end
M.sub, M.dot, M.cross, M.size = sub, dot, cross, size

local function floor_level(p) return p.Z < LANE and p.Z > -5 end

local OUT = 12               -- cm a cable sticks out of its plug at least
-- At a plug (Geoffrey's sketch, 2026-12-23): an S-curve down onto the tiles like the game's own cable, a flat bit on the
-- tiles, a tight bend down into the floor, and below the floor an L to the cable's own way
local HANDLE = 12            -- cm the S-curve leaves the plug flat (its handle)
local LAND = 32              -- cm in front of the plug where the S-curve reaches the tiles
local DROP = 20              -- cm in front of the plug where it goes into the floor, unless the player chose a spot: within
                             -- one 25 cm cell of the game's grid (Geoffrey, 2026-12-24, like the Workshop version 1.0.0)

-- The two plugs in the order of the corners.
local function in_order(p, a, b)
  local n = #p
  if a and b and size(sub(p[1], b)) + size(sub(p[n], a)) < size(sub(p[1], a)) + size(sub(p[n], b)) then return b, a end
  return a, b
end

-- The parts of a cable that lie on the floor, each with the way seen from above: from its plug, or from where it comes
-- down, to the other plug, or to where it goes up again. at[k] is the cm along that way of point k, all its length;
-- a0 and b0 are the cm from either end to the first corner on the floor: the usual places to go through it.
function M.stretches(p, plug_a, plug_b)
  plug_a, plug_b = in_order(p, plug_a, plug_b)
  local list, n, i = {}, #p, 1
  while i <= n do
    local last = i
    if floor_level(p[i]) then while last < n and floor_level(p[last + 1]) do last = last + 1 end end
    if last > i or (n == 1 and plug_a and plug_b and floor_level(p[1])) then   -- a short cable: one corner between its plugs
      local s = { i = i, last = last, way = {}, at = {}, all = 0, a0 = 0, b0 = 0 }
      local function put(v)
        local w, b = { X = v.X, Y = v.Y, Z = 0 }, s.way[#s.way]
        if b then s.all = s.all + size(sub(w, b)) end
        s.way[#s.way + 1], s.at[#s.at + 1] = w, s.all
      end
      if i == 1 and plug_a then put(plug_a) end
      for k = i, last do put(p[k]); if k == i then s.a0 = s.all end end
      local corner = s.all
      if last == n and plug_b then put(plug_b) end
      s.b0 = s.all - corner
      s.plug_a, s.plug_b = i == 1 and plug_a ~= nil, last == n and plug_b ~= nil
      list[#list + 1] = s
    end
    i = last + 1
  end
  return list
end

-- The place t cm along a stretch.
function M.along(s, t)
  for k = 2, #s.way do
    local l = s.at[k] - s.at[k - 1]
    if t <= s.at[k] and l > 0 then return add(s.way[k - 1], sub(s.way[k], s.way[k - 1]), max(0, t - s.at[k - 1]) / l) end
  end
  return s.way[#s.way]
end

-- The cm from an end ("a" or "b") where the cable goes through the floor: the player's choice, as far as it is possible.
function M.through(s, side, chosen)
  if not chosen then
    if not s["plug_" .. side] then return s[side .. "0"] end
    chosen = DROP + 15                                  -- below the floor it joins its way past the ring (see corner)
  end
  local least = s["plug_" .. side] and OUT or 0
  local other = s.all - s[side == "a" and "b0" or "a0"]  -- never past the usual place of the other end
  return max(min(chosen, s.all / 2 - 10, other - 10), min(least, s[side .. "0"]))
end

-- The way a plug points, flat: its up points out of the machine; a plug that points up or down goes towards the cable.
local function plug_dir(pl, toward)
  local d = pl.D
  if d and d.X * d.X + d.Y * d.Y > 0.5 then return unit({ X = d.X, Y = d.Y, Z = 0 }) end
  local v = { X = toward.X - pl.X, Y = toward.Y - pl.Y, Z = 0 }
  return size(v) > 0.1 and unit(v) or { X = 1, Y = 0, Z = 0 }
end
local function out_of(pl, dir, t, z) return { X = pl.X + dir.X * t, Y = pl.Y + dir.Y * t, Z = z or 0 } end
-- The S from the plug down onto the tiles, points from the plug out: flat at both ends
-- A plug that points down first goes down. The handles shrink with the room, so a short S never folds back.
local function s_curve(pl, dir, z0, z1, land)
  local h = min(HANDLE, land * 0.4)
  local hu, hz = h, 0
  if pl.D and pl.D.Z < -0.7 then hu, hz = 0, min(land * 0.6, (z0 - z1) * 0.7) end
  local list = {}
  for k = 1, 12 do
    local t = k / 12
    local u = 3 * (1 - t) ^ 2 * t * hu + 3 * (1 - t) * t * t * (land - h) + t ^ 3 * land
    local z = (1 - t) ^ 3 * z0 + 3 * (1 - t) ^ 2 * t * (z0 - hz) + (3 * (1 - t) * t * t + t ^ 3) * z1
    list[k] = out_of(pl, dir, u, z)
  end
  return list
end
-- From the plug into a ring at h, t cm out: one smooth bend that leaves the plug level and ends pointing straight down,
-- 2 cm above the tiles in the middle of the ring (like the Workshop version). A plug that points down first goes down.
local function bend(pl, dir, z0, t)
  local h, hz = min(HANDLE, t * 0.4), max(0, min(t * 0.6, (z0 - 2) * 0.7))
  local hu, z1 = h, z0
  if pl.D and pl.D.Z < -0.7 then hu, z1 = 0, z0 - hz end
  local list = {}
  for k = 1, 12 do
    local u = k / 12
    local w = 1 - u
    list[k] = out_of(pl, dir, 3 * w * w * u * hu + 3 * w * u * u * t + u ^ 3 * t,
      w ^ 3 * z0 + 3 * w * w * u * z1 + 3 * w * u * u * (2 + hz) + u ^ 3 * 2)
  end
  return list
end
-- Where it goes into the floor in front of the plug: DROP cm out, a little further when that is on the steel between tiles
local function hole_at(pl, dir, far)
  local function clear(c) local m = c % 100; return min(m, 100 - m) >= 6 end
  local drop = max(OUT, min(DROP, far))                 -- a short cable: never past its middle
  for step = 0, 15 do
    local t = drop + (drop + step <= far and step or -step)
    local h = out_of(pl, dir, t)
    if t >= OUT and clear(h.X) and clear(h.Y) then return h, t end
  end
  return out_of(pl, dir, drop), drop
end
-- To a spot the player chose: how far it lies out in front of the plug, and the corner there (one right angle)
local function ahead(pl, dir, w) return (w.X - pl.X) * dir.X + (w.Y - pl.Y) * dir.Y end
-- Below the floor from the ring at h to the cable's own way at w: an L, first on the way the plug points
local function corner(h, w, dir)
  local d = (w.X - h.X) * dir.X + (w.Y - h.Y) * dir.Y
  if d > 0 then return { X = h.X + dir.X * d, Y = h.Y + dir.Y * d } end
  return { X = w.X - dir.X * d, Y = w.Y - dir.Y * d }
end

-- The line of a cable: from plug to plug, its floor stretches at height low, straight down and up at their ends.
-- plug_a, plug_b: where the two plugs are, or nil. lift: cm higher on wall shelves, where the cables of the game lie side
-- by side and these would lie inside each other. ends: the player's choices, "1a" = cm from the start of stretch 1.
-- Returns the line, how many stretches go below the floor, the places where it goes through the floor, and the parts
-- below the floor.
function M.line(p, plug_a, plug_b, low, lift, ends)
  local LAID = 2                                        -- cm: the middle of a cable that lies on the tiles
  local q, n, i, holes, runs = {}, #p, 1, {}, {}
  local function put(x, y, z)
    local v, b = { X = x, Y = y, Z = z }, q[#q]
    if not b or size(sub(v, b)) > 0.5 then q[#q + 1] = v end
  end
  local stretches = M.stretches(p, plug_a, plug_b)
  plug_a, plug_b = in_order(p, plug_a, plug_b)
  if plug_a then put(plug_a.X, plug_a.Y, plug_a.Z) end
  while i <= n do
    local s, nr
    for k, v in ipairs(stretches) do if v.i == i then s, nr = v, k end end
    if s then
      local from, to = q[#q], p[s.last + 1] or plug_b
      local high_a = from and max(from.Z, p[i].Z) or p[i].Z
      local high_b = to and max(to.Z, p[s.last].Z) or p[s.last].Z
      local a = M.through(s, "a", ends and ends[nr .. "a"])
      local b = s.all - M.through(s, "b", ends and ends[nr .. "b"])
      local pa, pb = M.along(s, a), M.along(s, b)
      local ca, cb = ends and ends[nr .. "a"], ends and ends[nr .. "b"]
      local da = s.plug_a and plug_dir(plug_a, s.way[2] or pb)
      local db = s.plug_b and plug_dir(plug_b, s.way[#s.way - 1] or pa)
      local ha, ta, hb, tb
      if da and not ca then ha, ta = hole_at(plug_a, da, s.all / 2 - 4) end
      if db and not cb then hb, tb = hole_at(plug_b, db, s.all / 2 - 4) end
      local ga, gb = ha or pa, hb or pb
      holes[#holes + 1] = { x = ga.X, y = ga.Y }
      holes[#holes + 1] = { x = gb.X, y = gb.Y }
      local run = { pa }
      if ha then table.insert(run, 1, corner(ha, pa, da)); table.insert(run, 1, { X = ha.X, Y = ha.Y }) end
      for k, v in ipairs(s.way) do if s.at[k] > a + 0.5 and s.at[k] < b - 0.5 then run[#run + 1] = v end end
      run[#run + 1] = pb
      if hb then run[#run + 1] = corner(hb, pb, db); run[#run + 1] = { X = hb.X, Y = hb.Y } end
      for _, v in ipairs(run) do v.Z = 0 end
      runs[#runs + 1] = run
      if da then                                        -- from a plug: the bend into the ring
        if ha then
          for _, v in ipairs(bend(plug_a, da, high_a, ta)) do put(v.X, v.Y, v.Z) end
        else                                            -- straight on to level with the chosen spot, one turn, to it
          local far = max(ahead(plug_a, da, pa), OUT)
          for _, v in ipairs(s_curve(plug_a, da, high_a, LAID, min(LAND, far * 2 / 3))) do put(v.X, v.Y, v.Z) end
          local k = out_of(plug_a, da, far)
          put(k.X, k.Y, LAID)
          if ahead(plug_a, da, pa) < far - 1 then         -- the spot is beside or behind the plug: sideways first
            local w = corner(pa, k, da); put(w.X, w.Y, LAID)
          end
          put(pa.X, pa.Y, LAID)
        end
      elseif a > s.a0 + 0.5 then                        -- first a part on the tiles
        local near = M.along(s, min(s.a0 / 2, OUT))
        put(near.X, near.Y, high_a); put(near.X, near.Y, LAID)
        for k, v in ipairs(s.way) do if s.at[k] > s.at[1] + OUT and s.at[k] < a - 0.5 then put(v.X, v.Y, LAID) end end
        put(pa.X, pa.Y, LAID)
      else put(pa.X, pa.Y, high_a) end                  -- at the height of the plug, or of the shelf it comes from
      for _, v in ipairs(run) do put(v.X, v.Y, low) end
      if db then
        local land
        if not hb then
          local far = max(ahead(plug_b, db, pb), OUT)
          local k = out_of(plug_b, db, far)
          put(pb.X, pb.Y, LAID)
          if ahead(plug_b, db, pb) < far - 1 then local w = corner(pb, k, db); put(w.X, w.Y, LAID) end
          put(k.X, k.Y, LAID); land = min(LAND, far * 2 / 3)
        end
        local sc = hb and bend(plug_b, db, high_b, tb) or s_curve(plug_b, db, high_b, LAID, land)
        for k = #sc, 1, -1 do put(sc[k].X, sc[k].Y, sc[k].Z) end
      elseif b < s.all - s.b0 - 0.5 then
        local near = M.along(s, s.all - min(s.b0 / 2, OUT))
        put(pb.X, pb.Y, LAID)
        for k, v in ipairs(s.way) do if s.at[k] > b + 0.5 and s.at[k] < s.all - OUT then put(v.X, v.Y, LAID) end end
        put(near.X, near.Y, LAID); put(near.X, near.Y, high_b)
      else put(pb.X, pb.Y, high_b) end
      i = s.last
    elseif p[i].Z > 50 and p[i].Z < 250 then put(p[i].X, p[i].Y, p[i].Z + (lift or 0))
    else put(p[i].X, p[i].Y, max(p[i].Z, 2)) end          -- a single corner stays on the floor
    i = i + 1
  end
  if plug_b then put(plug_b.X, plug_b.Y, plug_b.Z) end
  for k = #q - 1, 2, -1 do                              -- corners on a straight line are not needed
    if dot(unit(sub(q[k], q[k - 1])), unit(sub(q[k + 1], q[k]))) > 0.9999 then table.remove(q, k) end
  end
  return q, #stretches, holes, runs
end

-- The place on a cable nearest to x, y: the stretch, "a" or "b" for the end it is closest to, and the cm from there.
-- Moved a little where the steel between two tiles would be in the way.
function M.spot(p, plug_a, plug_b, x, y)
  local best, nr, at
  local here = { X = x, Y = y, Z = 0 }
  local list = M.stretches(p, plug_a, plug_b)
  for k, s in ipairs(list) do
    for j = 2, #s.way do
      local d = sub(s.way[j], s.way[j - 1])
      local l = dot(d, d)
      local t = l > 0 and min(1, max(0, dot(sub(here, s.way[j - 1]), d) / l)) or 0
      local off = size(sub(add(s.way[j - 1], d, t), here))
      if not best or off < best then best, nr, at = off, k, s.at[j - 1] + t * sqrt(l) end
    end
  end
  if not best or best > 15 then return nil end
  local s = list[nr]
  local side = at <= s.all / 2 and "a" or "b"
  local cm = side == "a" and at or s.all - at
  local function free(v)
    local w = M.through(s, side, v)
    local u = M.along(s, side == "a" and w or s.all - w)
    local function clear(c) local m = c % 100; return min(m, 100 - m) >= 6 end
    return abs(w - v) < 0.01 and clear(u.X) and clear(u.Y)
  end
  cm = M.through(s, side, cm)
  for step = 0, 15 do
    if free(cm + step) then return nr, side, cm + step end
    if free(cm - step) then return nr, side, cm - step end
  end
  return nr, side, cm
end

-- How close a look (from, unit direction dir) comes to the line from a to b: the distance, and how far away that is.
function M.near(from, dir, a, b)
  local d, r = sub(b, a), sub(from, a)
  local e, f, c, g = dot(d, d), dot(d, r), dot(dir, r), dot(dir, d)
  local t = e - g * g > 1e-6 and max(0, (g * f - c * e) / (e - g * g)) or 0
  local on = add(a, d, min(1, max(0, (g * t + f) / e)))
  t = max(0, dot(dir, sub(on, from)))
  return size(sub(add(from, dir, t), on)), t
end

-- The same line with round corners: a list of points, close together in the bends.
function M.round(line, bend, steps)
  local out = { line[1] }
  for i = 2, #line - 1 do
    local a, b, c = line[i - 1], line[i], line[i + 1]
    local u, v = unit(sub(a, b)), unit(sub(c, b))
    if dot(u, v) > 0.99 then out[#out + 1] = b           -- straight back: no bend possible
    else
      local d = min(bend, size(sub(a, b)) / 2, size(sub(c, b)) / 2)
      local from, to = add(b, u, d), add(b, v, d)
      for s = 0, steps do
        local t = s / steps
        local w = add(add(add(ZERO, from, (1 - t) ^ 2), b, 2 * t * (1 - t)), to, t * t)
        if size(sub(w, out[#out])) > 0.05 then out[#out + 1] = w end
      end
    end
  end
  if size(sub(line[#line], out[#out])) > 0.05 then out[#out + 1] = line[#line] end
  return out
end

-- A tube around the points. Triangles count from 0 and face outwards, the way the engine wants them.
function M.tube(points, radius, sides)
  local V, N, T, U, C = {}, {}, {}, {}, {}
  local n, side, far = #points, nil, 0
  for i = 1, n do
    local before = i > 1 and unit(sub(points[i], points[i - 1]))
    local after = i < n and unit(sub(points[i + 1], points[i]))
    local dir = before and after and add(before, after, 1) or before or after
    if size(dir) < 0.05 then dir = before end
    dir = unit(dir)
    -- the side of the ring before, turned along, so the tube does not twist
    local s = side and add(side, dir, -dot(side, dir))
    if not s or size(s) < 0.05 then
      s = cross(dir, abs(dir.Z) < 0.9 and { X = 0, Y = 0, Z = 1 } or { X = 1, Y = 0, Z = 0 })
    end
    side = unit(s)
    local other = cross(dir, side)
    if i > 1 then far = far + size(sub(points[i], points[i - 1])) end
    for k = 0, sides - 1 do
      local a = 2 * math.pi * k / sides
      local out = add(add(ZERO, side, math.cos(a)), other, math.sin(a))
      V[#V + 1] = add(points[i], out, radius)
      N[#N + 1] = out
      U[#U + 1] = { X = k / sides, Y = far / 100 }
      C[#C + 1] = { R = 1, G = 1, B = 1, A = 1 }
    end
    if i > 1 then
      local r0, r1 = (i - 2) * sides, (i - 1) * sides
      for k = 0, sides - 1 do
        local j = (k + 1) % sides
        for _, t in ipairs({ r0 + k, r1 + k, r0 + j, r0 + j, r1 + k, r1 + j }) do T[#T + 1] = t end
      end
    end
  end
  return { vertices = V, normals = N, triangles = T, uvs = U, colors = C }
end

-- The 25 cm cells a cable uses below the floor, as a list of names. runs: its parts below the floor, from M.line.
function M.cells(runs)
  local out, seen = {}, {}
  for _, p in ipairs(runs) do
    for i = 1, #p - 1 do
      local a, b = p[i], p[i + 1]
      local steps = max(1, math.ceil(sqrt((b.X - a.X) ^ 2 + (b.Y - a.Y) ^ 2) / 12.5))
      for s = 0, steps do
        local key = math.floor((a.X + (b.X - a.X) * s / steps) / 25) .. "," .. math.floor((a.Y + (b.Y - a.Y) * s / steps) / 25)
        if not seen[key] then seen[key] = true; out[#out + 1] = key end
      end
    end
  end
  return out
end

-- Cables on the same cells lie on top of each other: the lowest layer that is free everywhere. taken: shared by all.
function M.layer(cells, taken, most)
  for l = 1, most do
    local free = true
    for _, key in ipairs(cells) do if taken[key] and taken[key][l] then free = false break end end
    if free then
      for _, key in ipairs(cells) do taken[key] = taken[key] or {}; taken[key][l] = true end
      return l
    end
  end
  return most
end

return M
