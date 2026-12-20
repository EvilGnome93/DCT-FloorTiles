-- The shapes of the raised floor: tiles, steel frame, yellow cable trays and rubber rings. Only sums, no game objects,
-- so they can be tested outside the game. All sizes in cm.
-- A shape is a list of sections, one per colour: { color, vertices, triangles, normals, uvs, colors }.
local M = {}

M.TOP = 0.5            -- top of a tile: just under the halls' floor (0.6), where the machines stand
M.THICK = 3
M.BOTTOM = -45         -- the concrete below
M.SIZE = 100           -- a tile
M.CHUNK = 5            -- tiles are drawn in pieces of 5 x 5, so lifting one is quick
M.CELL = 25            -- a cell of the game's build grid, as wide as a cable tray
local AROUND = 2       -- tiles around an open one where frame and trays are drawn

-- The looks of the tiles, in the order the button on the card goes through them. (A perforated look with drawn air
-- holes was tried in 0.4.0 and dropped: too busy for the eyes.)
local LOOKS = {
  light = { tile = { { 0.56, 0.55, 0.51 }, { 0.60, 0.59, 0.55 }, { 0.53, 0.52, 0.485 } }, speck = { 0.33, 0.32, 0.30 }, gap = { 0.10, 0.10, 0.10 } },
  grey = { tile = { { 0.20, 0.20, 0.20 }, { 0.22, 0.22, 0.215 }, { 0.185, 0.185, 0.18 } }, speck = { 0.10, 0.10, 0.10 }, gap = { 0.04, 0.04, 0.04 } },
  dark = { tile = { { 0.024, 0.029, 0.041 }, { 0.027, 0.033, 0.046 }, { 0.021, 0.026, 0.037 } }, speck = { 0.06, 0.07, 0.09 }, gap = { 0.006, 0.007, 0.01 } },
  blue = { tile = { { 0.075, 0.105, 0.15 }, { 0.082, 0.114, 0.16 }, { 0.07, 0.098, 0.14 } }, speck = { 0.035, 0.05, 0.075 }, gap = { 0.015, 0.02, 0.03 } },
}
M.LOOKS = { "light", "grey", "dark", "blue" }
function M.look_after(look)
  for i, l in ipairs(M.LOOKS) do if l == look then return M.LOOKS[i % #M.LOOKS + 1] end end
  return M.LOOKS[1]
end
local EDGE, CONCRETE, STEEL = { 0.30, 0.30, 0.29 }, { 0.15, 0.15, 0.16 }, { 0.42, 0.44, 0.47 }
local YELLOW, RUBBER = { 0.9, 0.62, 0.02 }, { 0.012, 0.012, 0.014 }

local floor, min, max = math.floor, math.min, math.max

-- Building blocks ---------------------------------------------------------------------------------------------------

local Shape = {}
Shape.__index = Shape
function M.shape() return setmetatable({ sections = {}, by = {} }, Shape) end

function Shape:section(color)
  local s = self.by[color]
  if not s then
    s = { color = color, vertices = {}, triangles = {}, normals = {}, uvs = {}, colors = {} }
    self.by[color] = s
    self.sections[#self.sections + 1] = s
  end
  return s
end

local function corner(s, x, y, z, n)
  local i = #s.vertices + 1
  s.vertices[i] = { X = x, Y = y, Z = z }
  s.normals[i] = n
  s.uvs[i] = { X = x / 100, Y = y / 100 }
  s.colors[i] = { R = 1, G = 1, B = 1, A = 1 }
  return i - 1
end

-- A triangle that faces n: the engine sees (c - a) x (b - a) as its front.
local function triangle(s, a, b, c, n)
  local A, B, C = s.vertices[a + 1], s.vertices[b + 1], s.vertices[c + 1]
  local ux, uy, uz, vx, vy, vz = C.X - A.X, C.Y - A.Y, C.Z - A.Z, B.X - A.X, B.Y - A.Y, B.Z - A.Z
  local front = (uy * vz - uz * vy) * n.X + (uz * vx - ux * vz) * n.Y + (ux * vy - uy * vx) * n.Z
  if front < 0 then b, c = c, b end
  local t = s.triangles
  t[#t + 1], t[#t + 2], t[#t + 3] = a, b, c
end

local UP = { X = 0, Y = 0, Z = 1 }
local SIDES = { { X = -1, Y = 0, Z = 0 }, { X = 1, Y = 0, Z = 0 }, { X = 0, Y = -1, Z = 0 }, { X = 0, Y = 1, Z = 0 } }

function Shape:flat(color, x1, y1, x2, y2, z)
  local s = self:section(color)
  local a, b, c, d = corner(s, x1, y1, z, UP), corner(s, x2, y1, z, UP), corner(s, x2, y2, z, UP), corner(s, x1, y2, z, UP)
  triangle(s, a, b, c, UP)
  triangle(s, a, c, d, UP)
end

-- An upright side of a box. side: 1 = -X, 2 = +X, 3 = -Y, 4 = +Y
function Shape:side(color, side, x1, y1, z1, x2, y2, z2)
  local s, n = self:section(color), SIDES[side]
  if side == 1 then x2 = x1 elseif side == 2 then x1 = x2 elseif side == 3 then y2 = y1 else y1 = y2 end
  local a, b, c, d = corner(s, x1, y1, z1, n), corner(s, x2, y2, z1, n), corner(s, x2, y2, z2, n), corner(s, x1, y1, z2, n)
  triangle(s, a, b, c, n)
  triangle(s, a, c, d, n)
end

-- A box without its underside, which nobody sees.
function Shape:box(color, x1, y1, z1, x2, y2, z2)
  self:flat(color, x1, y1, x2, y2, z2)
  for k = 1, 4 do self:side(color, k, x1, y1, z1, x2, y2, z2) end
end

function Shape:disc(color, x, y, z1, z2, r, n)
  local s = self:section(color)
  local mid, ring = corner(s, x, y, z2, UP), {}
  for k = 0, n - 1 do
    local a = 2 * math.pi * k / n
    ring[k] = corner(s, x + r * math.cos(a), y + r * math.sin(a), z2, UP)
  end
  for k = 0, n - 1 do
    triangle(s, mid, ring[k], ring[(k + 1) % n], UP)
    local a, b = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
    local m = { X = math.cos((a + b) / 2), Y = math.sin((a + b) / 2), Z = 0 }
    local x1, y1, x2, y2 = x + r * math.cos(a), y + r * math.sin(a), x + r * math.cos(b), y + r * math.sin(b)
    local p, q, u, v = corner(s, x1, y1, z1, m), corner(s, x2, y2, z1, m), corner(s, x2, y2, z2, m), corner(s, x1, y1, z2, m)
    triangle(s, p, q, u, m)
    triangle(s, p, u, v, m)
  end
end

-- The grid of tiles ---------------------------------------------------------------------------------------------------
-- area: { x1, y1, x2, y2 } of the hall. Tiles count from 0; open: set of "i,j".

function M.key(i, j) return i .. "," .. j end
function M.count(area) return floor((area.x2 - area.x1) / M.SIZE + 0.5), floor((area.y2 - area.y1) / M.SIZE + 0.5) end

-- The tile at x, y, or nil outside the hall.
function M.tile_at(area, x, y)
  local i, j = floor((x - area.x1) / M.SIZE), floor((y - area.y1) / M.SIZE)
  local nx, ny = M.count(area)
  if i < 0 or j < 0 or i >= nx or j >= ny then return nil end
  return i, j
end

function M.chunk_of(i, j) return floor(i / M.CHUNK), floor(j / M.CHUNK) end
function M.chunks(area)
  local nx, ny = M.count(area)
  local list = {}
  for a = 0, math.ceil(nx / M.CHUNK) - 1 do for b = 0, math.ceil(ny / M.CHUNK) - 1 do list[#list + 1] = { a, b } end end
  return list
end

-- The pieces that look different when tile i, j is lifted: its own, and those of the tiles beside it.
function M.touched(area, i, j)
  local list, seen = {}, {}
  local nx, ny = M.count(area)
  for _, d in ipairs({ { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
    local x, y = i + d[1], j + d[2]
    if x >= 0 and y >= 0 and x < nx and y < ny then
      local a, b = M.chunk_of(x, y)
      if not seen[M.key(a, b)] then seen[M.key(a, b)] = true; list[#list + 1] = { a, b } end
    end
  end
  return list
end

-- The same "random" number from 0 to 1 for the same tile every time, so every player sees the same floor.
local function noise(i, j, k)
  local v = math.sin(i * 127.1 + j * 311.7 + k * 74.7) * 43758.5453
  return v - floor(v)
end

function M.chunk(area, a, b, open, look)
  local g, L = M.shape(), LOOKS[look] or LOOKS.light
  local nx, ny = M.count(area)
  for i = a * M.CHUNK, min(nx, (a + 1) * M.CHUNK) - 1 do
    for j = b * M.CHUNK, min(ny, (b + 1) * M.CHUNK) - 1 do
      if not open[M.key(i, j)] then
        local x, y = area.x1 + i * M.SIZE, area.y1 + j * M.SIZE
        local x2, y2 = x + M.SIZE, y + M.SIZE
        g:flat(L.gap, x, y, x2, y2, M.TOP - 0.5)                           -- seen in the seams
        g:flat(L.tile[floor(noise(i, j, 0) * #L.tile) + 1], x + 0.5, y + 0.5, x2 - 0.5, y2 - 0.5, M.TOP)
        for k = 1, 7 do
          local w, h = 0.7 + 1.3 * noise(i, j, k * 4), 0.7 + 1.3 * noise(i, j, k * 4 + 1)
          local sx, sy = x + 4 + 90 * noise(i, j, k * 4 + 2), y + 4 + 90 * noise(i, j, k * 4 + 3)
          g:flat(L.speck, sx, sy, sx + w, sy + h, M.TOP + 0.06)
        end
        for side, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
          if open[M.key(i + d[1], j + d[2])] then g:side(EDGE, side, x, y, M.TOP - M.THICK, x2, y2, M.TOP) end
        end
      end
    end
  end
  return g
end

-- The bottom and the walls of the space below, once for the whole hall. The walls reach up to the top of the tiles:
-- the hall's own walls start at the floor, and an open tile beside a wall showed the slit in between (0.4.1).
function M.basement(area)
  local g = M.shape()
  g:flat(CONCRETE, area.x1, area.y1, area.x2, area.y2, M.BOTTOM)
  local z1, z2 = M.BOTTOM, M.TOP
  g:side(CONCRETE, 2, area.x1, area.y1, z1, area.x1, area.y2, z2)
  g:side(CONCRETE, 1, area.x2, area.y1, z1, area.x2, area.y2, z2)
  g:side(CONCRETE, 4, area.x1, area.y1, z1, area.x2, area.y1, z2)
  g:side(CONCRETE, 3, area.x1, area.y2, z1, area.x2, area.y2, z2)
  return g
end

-- Steel frame, feet and cable trays, only around open tiles: nobody sees the rest.
-- cells: set of "cx,cy" of the 25 cm cells with a cable below the floor.
function M.frame(area, open, cells)
  local g = M.shape()
  local nx, ny = M.count(area)
  local near = {}
  for key in pairs(open) do
    local i, j = key:match("^(%-?%d+),(%-?%d+)$")
    i, j = tonumber(i), tonumber(j)
    for x = max(0, i - AROUND), min(nx - 1, i + AROUND) do
      for y = max(0, j - AROUND), min(ny - 1, j + AROUND) do near[M.key(x, y)] = { x, y } end
    end
  end
  local done = {}
  local function once(key) if done[key] then return false end; done[key] = true; return true end
  local top, under = M.TOP - M.THICK - 0.1, M.TOP - M.THICK - 3.5
  for _, t in pairs(near) do
    local x, y = area.x1 + t[1] * M.SIZE, area.y1 + t[2] * M.SIZE
    for d = 0, 1 do
      if once("x" .. t[1] + d .. "," .. t[2]) then g:box(STEEL, x + d * 100 - 2, y, under, x + d * 100 + 2, y + 100, top) end
      if once("y" .. t[1] .. "," .. t[2] + d) then g:box(STEEL, x, y + d * 100 - 2, under - 0.1, x + 100, y + d * 100 + 2, top - 0.1) end
      for e = 0, 1 do
        if once("p" .. t[1] + d .. "," .. t[2] + e) then
          local px, py = x + d * 100, y + e * 100
          g:box(STEEL, px - 1.5, py - 1.5, M.BOTTOM, px + 1.5, py + 1.5, under)
          g:box(STEEL, px - 5, py - 5, M.BOTTOM, px + 5, py + 5, M.BOTTOM + 0.6)
        end
      end
    end
    -- the trays in this tile: two wires across the bottom of a cell, two rails with a post where the tray ends
    local c1, c2 = floor((x + 1) / M.CELL), floor((y + 1) / M.CELL)
    for cx = c1, c1 + 3 do
      for cy = c2, c2 + 3 do
        if cells[M.key(cx, cy)] then
          local l, f = cx * M.CELL, cy * M.CELL
          local r, b = l + M.CELL, f + M.CELL
          local z = M.BOTTOM + 0.1
          for _, w in ipairs({ 6.25, 18.75 }) do
            g:box(YELLOW, l + w - 0.25, f, z, l + w + 0.25, b, z + 0.4)
            g:box(YELLOW, l, f + w - 0.25, z, r, f + w + 0.25, z + 0.4)
          end
          for side, d in ipairs({ { -1, 0, l, f, l + 0.5, b }, { 1, 0, r - 0.5, f, r, b }, { 0, -1, l, f, r, f + 0.5 }, { 0, 1, l, b - 0.5, r, b } }) do
            if not cells[M.key(cx + d[1], cy + d[2])] then
              g:box(YELLOW, d[3], d[4], z + 3, d[5], d[6], z + 3.5)
              g:box(YELLOW, d[3], d[4], z + 7, d[5], d[6], z + 7.6)
              for _, w in ipairs({ 6.25, 18.75 }) do
                if side <= 2 then g:side(YELLOW, side, d[3], f + w - 0.25, z, d[5], f + w + 0.25, z + 7); g:side(YELLOW, 3 - side, d[3], f + w - 0.25, z, d[5], f + w + 0.25, z + 7)
                else g:side(YELLOW, side, l + w - 0.25, d[4], z, l + w + 0.25, d[6], z + 7); g:side(YELLOW, 7 - side, l + w - 0.25, d[4], z, l + w + 0.25, d[6], z + 7) end
              end
            end
          end
        end
      end
    end
  end
  return g
end

-- A rubber ring where a cable goes through a closed tile. holes: list of { x, y, r }
function M.rings(area, open, holes)
  local g = M.shape()
  for _, h in ipairs(holes) do
    local i, j = M.tile_at(area, h.x, h.y)
    if i and not open[M.key(i, j)] then g:disc(RUBBER, h.x, h.y, M.TOP - 0.5, M.TOP + 0.7, h.r + 1.6, 12) end
  end
  return g
end

-- Saving: the set of open tiles as a sorted list and back. Anything else in the list is left out.
function M.to_list(open)
  local list = {}
  for key in pairs(open) do list[#list + 1] = key end
  table.sort(list)
  return list
end
function M.from_list(area, list)
  local open, nx, ny = {}, M.count(area)
  for _, key in ipairs(type(list) == "table" and list or {}) do
    local i, j = tostring(key):match("^(%d+),(%d+)$")
    i, j = tonumber(i), tonumber(j)
    if i and i < nx and j < ny then open[M.key(i, j)] = true end
  end
  return open
end

return M
