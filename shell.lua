-- From Area Extension by MajinBarx (MIT License, see LICENSE-AreaExtension.txt), without its floor.
-- A copy of the Datacenter Hall's shell made of plain blocks, with real holes where doors are. The game's shell is
-- one model whose data can't be read, so it can't be cut: it is hidden while this copy stands, and shown again after.
-- Prototype: sizes come from the hall's collision boxes, looks from screenshots of the game's shell.
local Shell = {}

-- The hall in world coordinates (BP_DCT_Location_Datacenter at x 1000, y -200).
local IN = { x1 = -2000, x2 = 1000, y1 = -1900, y2 = 1500, z = 900 }   -- inner faces
local OUT = { x1 = -2030, x2 = 1030, y1 = -1930, y2 = 1530, z = 930 }  -- outer faces

local INNER, OUTER = { 0.60, 0.62, 0.66 }, { 0.95, 1.0, 1.08 }
local JOINT, BASE, CEIL = { 0.32, 0.33, 0.35 }, { 0.015, 0.018, 0.025 }, { 0.010, 0.012, 0.018 }
local ROOF, PANEL, RAIL = { 0.01, 0.01, 0.012 }, { 0.012, 0.025, 0.06 }, { 0.35, 0.02, 0.02 }
local TRAY, BLUE, GREEN, HANGER = { 0.9, 0.55, 0.02 }, { 0.02, 0.12, 0.6 }, { 0.03, 0.45, 0.08 }, { 0.05, 0.05, 0.06 }
local CYAN, WHITE = { 0.12, 1.1, 1.0 }, { 4, 4, 4 }
local FLOOR, TILE, WALK = { 0.022, 0.027, 0.038 }, { 0.012, 0.014, 0.02 }, { 0.07, 0.085, 0.115 }                  -- glowing

local BAND, TOP = 60, 836                                                -- dark band at the floor, dark edge from here up
local PANEL_W = 125                                                     -- wall panels, laid out from the middle of each wall
local JOINTS_Z = { 330, 620 }
local SCREEN = { a = -886, b = 486, top = 842 }                         -- the dark part of the east wall
local GATE = { a = -326, b = -74, top = 255 }                           -- the steel double door in the west wall
local STEEL_D, LEAF, BAR, MAT, HAZARD = { 0.02, 0.024, 0.032 }, { 0.09, 0.115, 0.15 }, { 0.55, 0.57, 0.6 }, { 0.03, 0.033, 0.04 }, { 0.75, 0.6, 0.02 }

-- make(x1, y1, z1, x2, y2, z2, color, glow): builds one block and returns it.
-- holes: { { wall = "east"|"west"|"north"|"south", a = from, b = to, top = height }, ... } along the wall (y for
-- east/west, x for north/south), from the floor up.
-- gate_open: the steel double door is open (its leaves are made elsewhere), so only its frame is drawn here.
function Shell.build(make, holes, gate_open)
  local n = 0
  local function put(x1, y1, z1, x2, y2, z2, color, glow)
    if x2 - x1 < 0.05 or y2 - y1 < 0.05 or z2 - z1 < 0.05 then return end
    make(x1, y1, z1, x2, y2, z2, color, glow)
    n = n + 1
  end

  -- Walls: a box through the wall's thickness is cut around the holes of that wall.
  local WALLS = {
    east = { along = "y", d1 = IN.x2, d2 = OUT.x2, inward = -1 },
    west = { along = "y", d1 = OUT.x1, d2 = IN.x1, inward = 1 },
    north = { along = "x", d1 = IN.y2, d2 = OUT.y2, inward = -1 },
    south = { along = "x", d1 = OUT.y1, d2 = IN.y1, inward = 1 },
  }
  local function cut(wall, a, b, z1, z2, d1, d2, color, glow)
    local parts = { { a, b, z1, z2 } }
    for _, h in ipairs(holes or {}) do
      if h.wall == wall then
        local next_parts = {}
        for _, p in ipairs(parts) do
          local pa, pb, pz1, pz2 = p[1], p[2], p[3], p[4]
          if h.b <= pa or h.a >= pb or h.top <= pz1 or 0 >= pz2 then
            next_parts[#next_parts + 1] = p
          else
            if h.a > pa then next_parts[#next_parts + 1] = { pa, h.a, pz1, pz2 } end
            if h.b < pb then next_parts[#next_parts + 1] = { h.b, pb, pz1, pz2 } end
            local ca, cb = math.max(pa, h.a), math.min(pb, h.b)
            if h.top < pz2 then next_parts[#next_parts + 1] = { ca, cb, h.top, pz2 } end
          end
        end
        parts = next_parts
      end
    end
    local w = WALLS[wall]
    for _, p in ipairs(parts) do
      if w.along == "y" then put(d1, p[1], p[3], d2, p[2], p[4], color, glow)
      else put(p[1], d1, p[3], p[2], d2, p[4], color, glow) end
    end
  end

  -- what lies on the inner face of a wall, from depth d (0 = the face) to d + t into the hall
  local function on_face(wall, a, b, z1, z2, d, t, color, glow)
    local w = WALLS[wall]
    local face = w.inward > 0 and w.d2 or w.d1
    local f1, f2 = face + w.inward * d, face + w.inward * (d + t)
    cut(wall, a, b, z1, z2, math.min(f1, f2), math.max(f1, f2), color, glow)
  end

  local spans = { east = { OUT.y1, OUT.y2 }, west = { OUT.y1, OUT.y2 }, north = { IN.x1, IN.x2 }, south = { IN.x1, IN.x2 } }
  local inner = { east = { IN.y1, IN.y2 }, west = { IN.y1, IN.y2 }, north = { IN.x1, IN.x2 }, south = { IN.x1, IN.x2 } }
  for name, w in pairs(WALLS) do
    local a, b = spans[name][1], spans[name][2]
    local ia, ib = inner[name][1], inner[name][2]
    local t = math.abs(w.d2 - w.d1)
    -- the wall itself: outer skin and inner skin, so each side has its own colour
    on_face(name, a, b, 0, IN.z, -t, 2, OUTER)
    on_face(name, a, b, 0, IN.z, -(t - 2), t - 2, INNER)
    -- dark band at the floor
    on_face(name, ia, ib, 0, BAND, 0, 0.6, BASE)
    on_face(name, ia, ib, TOP, IN.z, 0, 0.6, CEIL)               -- the dark edge under the ceiling
    -- joints between the panels, and a light strip in every few
    local mid = (ia + ib) / 2
    local k = -math.floor((mid - ia) / PANEL_W)
    while mid + k * PANEL_W < ib - 5 do
      local u = mid + k * PANEL_W
      local free = not (name == "east" and u > SCREEN.a - 10 and u < SCREEN.b + 10)
        and not (name == "west" and u > GATE.a - 15 and u < GATE.b + 15)
      if u > ia + 5 and free then
        if k % 4 == 2 then on_face(name, u - 6, u + 6, BAND + 15, TOP - 10, 0, 0.8, CYAN, true)   -- 2.5 m from the middle, every 5 m
        else on_face(name, u - 0.4, u + 0.4, BAND, TOP, 0, 0.3, JOINT) end
      end
      k = k + 1
    end
    for _, z in ipairs(JOINTS_Z) do
      if name == "east" then
        on_face(name, ia, SCREEN.a, z - 0.6, z + 0.6, 0, 0.3, JOINT)
        on_face(name, SCREEN.b, ib, z - 0.6, z + 0.6, 0, 0.3, JOINT)
      else on_face(name, ia, ib, z - 0.6, z + 0.6, 0, 0.3, JOINT) end
    end
  end

  -- The dark wall behind the operations screen.
  on_face("east", SCREEN.a, SCREEN.b, BAND, SCREEN.top, 0, 0.5, PANEL)

  -- The steel double door in the west wall, with its key pad and the mat in front of it.
  on_face("west", GATE.a - 10, GATE.b + 10, 0, GATE.top + 10, 0, 2, STEEL_D)
  if not gate_open then
    on_face("west", GATE.a, (GATE.a + GATE.b) / 2 - 1, 0, GATE.top, 2, 1.5, LEAF)
    on_face("west", (GATE.a + GATE.b) / 2 + 1, GATE.b, 0, GATE.top, 2, 1.5, LEAF)
    on_face("west", GATE.a + 25, GATE.a + 105, 118, 123, 3.5, 2.5, BAR)
    on_face("west", GATE.b - 105, GATE.b - 25, 118, 123, 3.5, 2.5, BAR)
  end
  on_face("west", GATE.b + 35, GATE.b + 48, 112, 132, 0, 2, STEEL_D)
  local m1, m2 = IN.x1, IN.x1 + 110
  put(m1, GATE.a - 15, 0.5, m2, GATE.b + 15, 0.7, MAT)
  for _, e in ipairs({ { GATE.a - 15, GATE.a - 9 }, { GATE.b + 9, GATE.b + 15 } }) do put(m1, e[1], 0.7, m2, e[2], 0.8, HAZARD) end
  put(m2 - 6, GATE.a - 15, 0.7, m2, GATE.b + 15, 0.8, HAZARD)
  for i = 0, 2 do put(m1 + 25 + i * 18, -225, 0.7, m1 + 31 + i * 18, -175, 0.8, HAZARD) end

  -- Roof and ceiling.
  put(OUT.x1, OUT.y1, IN.z, OUT.x2, OUT.y2, OUT.z, ROOF)
  put(IN.x1, IN.y1, IN.z - 1, IN.x2, IN.y2, IN.z, CEIL)

  -- A red rail with brackets along the top of the long walls.
  for _, s in ipairs({ { IN.y1, IN.y1 + 36, 1 }, { IN.y2 - 36, IN.y2, -1 } }) do
    put(IN.x1, s[1], 790, IN.x2, s[2], 818, RAIL)
    local edge = s[3] > 0 and s[2] or s[1]
    for x = IN.x1 + 150, IN.x2 - 100, 300 do
      put(x - 6, math.min(edge, edge + s[3] * 6), 780, x + 6, math.max(edge, edge + s[3] * 6), 792, HANGER)
    end
  end

  -- Light strips under the ceiling, on rods.
  for _, y in ipairs({ -1560, -880, -200, 480, 1160 }) do
    put(-1900, y - 12, 768, 900, y + 12, 780, WHITE, true)
    for x = -1800, 900, 450 do put(x - 1, y - 1, 780, x + 1, y + 1, IN.z - 1, HANGER) end
  end

  -- Cable trays: two rails, rungs, cables, and rods to the ceiling.
  for _, y in ipairs({ -1220, -540, 140, 820 }) do
    local y1, y2 = y - 31.5, y + 31.5
    put(-1900, y1, 700, 900, y1 + 3, 712, TRAY)
    put(-1900, y2 - 3, 700, 900, y2, 712, TRAY)
    for x = -1890, 900, 60 do put(x - 2, y1 + 3, 700, x + 2, y2 - 3, 703, TRAY) end
    put(-1900, y1 + 8, 703, 900, y1 + 22, 707, BLUE)
    put(-1900, y1 + 26, 703, 900, y1 + 38, 707, GREEN)
    put(-1900, y1 + 42, 703, 900, y1 + 55, 707, BLUE)
    for x = -1800, 900, 450 do
      put(x - 1, y1 - 1, 712, x + 1, y1 + 1, IN.z - 1, HANGER)
      put(x - 1, y2 - 1, 712, x + 1, y2 + 1, IN.z - 1, HANGER)
    end
  end
  return n
end

-- The game's shell of a hall, or nil.
function Shell.of(hall)
  local ok, c = pcall(function() return hall.Shell end)
  if ok and c and c:IsValid() then return c end
end

return Shell
