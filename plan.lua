-- The sums of the test, without any game objects, so they can be tested outside the game. All sizes in cm.
local M = {}

M.FLOOR = 0.6        -- the halls' floor; corners of a cable on the floor lie at this height
M.LANE = 20          -- corners below this height lie on the floor
M.LOW = -30          -- where the test lays the cable
M.BOTTOM = -45       -- bottom of the space below the floor
M.BELOW = -5         -- corners below this height were laid by this mod

local abs, min, max, floor = math.abs, math.min, math.max, math.floor

local function point(p, z) return { X = p.X, Y = p.Y, Z = z or p.Z } end
local function on_floor(p) return p.Z < M.LANE and p.Z > M.BELOW end

-- Corners with every stretch over the floor laid at height low. The cable first reaches the floor as before and
-- then goes straight down, so it never goes slanted through the machine it ends in. The game keeps a corner for every
-- 25 cm cell or so, and the two ends are floor cells in front of the sockets: those stay, the cable dips after them.
-- Returns the new corners and the number of stretches, 0 when there is nothing to lower.
function M.lower(p, low)
  local q, stretches, i, n = {}, 0, 1, #p
  while i <= n do
    local last = i
    if on_floor(p[i]) then
      while last < n and on_floor(p[last + 1]) do last = last + 1 end
    end
    if last > i then
      stretches = stretches + 1
      q[#q + 1] = point(p[i])
      for k = i, last do q[#q + 1] = point(p[k], low) end
      q[#q + 1] = point(p[last])
    else q[#q + 1] = point(p[i]) end
    i = last + 1
  end
  return q, stretches
end

-- The way back, for a cable that was loaded from a save: lowered corners go to the floor, double ones go out.
function M.raise(p)
  local q, n = {}, 0
  for _, v in ipairs(p) do
    local w = point(v)
    if w.Z < M.BELOW then w.Z = M.FLOOR; n = n + 1 end
    local b = q[#q]
    if not (b and abs(b.X - w.X) < 0.1 and abs(b.Y - w.Y) < 0.1 and abs(b.Z - w.Z) < 0.1) then q[#q + 1] = w end
  end
  return q, n
end

-- The spot on the cable's floor stretches nearest to x, y: { x, y, distance }. A stretch is all corners on the floor in
-- a row; those shorter than shortest don't count.
function M.nearest(p, x, y, shortest)
  local best, i, n = nil, 1, #p
  while i < n do
    local last, length, here = i, 0, nil
    while last < n and on_floor(p[last]) and on_floor(p[last + 1]) do
      local a, b = p[last], p[last + 1]
      local dx, dy = b.X - a.X, b.Y - a.Y
      local len = math.sqrt(dx * dx + dy * dy)
      local t = len > 0 and max(0, min(1, ((x - a.X) * dx + (y - a.Y) * dy) / (len * len))) or 0
      local sx, sy = a.X + dx * t, a.Y + dy * t
      local d = math.sqrt((sx - x) ^ 2 + (sy - y) ^ 2)
      if not here or d < here.distance then here = { x = sx, y = sy, distance = d } end
      length, last = length + len, last + 1
    end
    if here and length >= shortest and (not best or here.distance < best.distance) then best = here end
    i = max(last, i + 1)
  end
  return best
end

-- A hole of 2 x 2 tiles of 1 m around x, y, on the halls' tile lines (whole metres).
function M.hole(x, y)
  local cx, cy = floor(x / 100 + 0.5) * 100, floor(y / 100 + 0.5) * 100
  return { x1 = cx - 100, y1 = cy - 100, x2 = cx + 100, y2 = cy + 100 }
end

function M.overlaps(a, b) return a.x1 < b.x2 and a.x2 > b.x1 and a.y1 < b.y2 and a.y2 > b.y1 end

-- Rectangle r without hole h, as at most four rectangles.
function M.cut(r, h)
  if not M.overlaps(r, h) then return { r } end
  local out = {}
  local function add(x1, y1, x2, y2)
    if x2 - x1 > 0.01 and y2 - y1 > 0.01 then out[#out + 1] = { x1 = x1, y1 = y1, x2 = x2, y2 = y2 } end
  end
  local y1, y2 = max(r.y1, h.y1), min(r.y2, h.y2)
  add(r.x1, r.y1, r.x2, y1)
  add(r.x1, y2, r.x2, r.y2)
  add(r.x1, y1, max(r.x1, h.x1), y2)
  add(min(r.x2, h.x2), y1, r.x2, y2)
  return out
end

function M.same(p, q, ease)
  if #p ~= #q then return false end
  for i, v in ipairs(p) do
    local w = q[i]
    if abs(v.X - w.X) > ease or abs(v.Y - w.Y) > ease or abs(v.Z - w.Z) > ease then return false end
  end
  return true
end

function M.heights(p)
  local lo, hi = math.huge, -math.huge
  for _, v in ipairs(p) do lo, hi = min(lo, v.Z), max(hi, v.Z) end
  return lo, hi
end

function M.str(p)
  local s = {}
  for i, v in ipairs(p) do s[i] = string.format("(%.1f,%.1f,%.1f)", v.X, v.Y, v.Z) end
  return #p .. ": " .. table.concat(s, " ")
end

return M
