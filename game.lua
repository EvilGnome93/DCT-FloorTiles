-- Small helpers around game objects, used by the other files.
local M = {}

local PMC = "/Script/ProceduralMeshComponent.ProceduralMeshComponent"
local MATERIAL = "/Game/DCT/Art/Materials/M_DCT_LowPoly.M_DCT_LowPoly"
local PLACE = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end
local function try(fn) local ok, r = pcall(fn) if ok then return r end end
M.valid, M.try = valid, try

function M.name(o) return try(function() return o:GetFName():ToString() end) or "?" end

-- The space a component takes, in world coordinates, or nil.
function M.bounds(c)
  local lib, o, e = DCT.object("/Script/Engine.Default__KismetSystemLibrary"), {}, {}
  if not pcall(function() lib:GetComponentBounds(c, o, e, {}) end) then return nil end
  o, e = o.Origin or o, e.BoxExtent or e
  if type(o.X) ~= "number" or type(e.X) ~= "number" then return nil end
  return { x1 = o.X - e.X, y1 = o.Y - e.Y, z1 = o.Z - e.Z, x2 = o.X + e.X, y2 = o.Y + e.Y, z2 = o.Z + e.Z }
end

-- Hides only the picture of a component; collision stays. The game switches "visible" back on now and then, but leaves
-- this flag alone (found by Area Extension). Returns true if it was shown before.
function M.hide(c)
  if try(function() return c.bHiddenInGame end) ~= false then return false end
  c:SetHiddenInGame(true, false)
  return true
end
function M.show(c) if valid(c) then pcall(function() c:SetHiddenInGame(false, false) end) end end

-- True while this mod makes something: then a new actor in the level is no news.
M.busy = false
local function own(fn, ...)
  M.busy = true
  local ok, r = pcall(fn, ...)
  M.busy = false
  if not ok then error(r, 0) end
  return r
end
function M.block(...) return own(DCT.block, ...) end

-- A mesh of this mod: sections as in tiles.lua, or one with a material of its own. Only a picture, without collision.
-- Returns an object with destroy(). Each mesh has a group of its own ("frame#12"), so destroy() can let the ModKit
-- remove it. Never destroy the actor directly: it would stay in the ModKit's list of blocks, and the ModKit reads that
-- whole list when a mod sets a staff area, also the ones that are gone. That stopped the game on 20-12-2026.
local meshes = 0
function M.mesh(sections, group)
  meshes = meshes + 1
  group = group .. "#" .. meshes
  local a = own(DCT.shape, "Cube", { 0, 0, 0 }, { 100, 100, 100 }, { solid = false, group = group })     -- only holds the mesh
  a.StaticMeshComponent:SetHiddenInGame(true, false)
  local ok, comp = pcall(function()
    local c = a:AddComponentByClass(DCT.object(PMC), false, PLACE, false)
    if not valid(c) then error("no mesh component", 0) end
    c:SetCollisionEnabled(0)
    for i, s in ipairs(sections) do
      c:CreateMeshSection_LinearColor(i - 1, s.vertices, s.triangles, s.normals, s.uvs, {}, {}, {}, s.colors, {}, false, false)
      if s.material then c:SetMaterial(i - 1, s.material)
      else
        local m = c:CreateDynamicMaterialInstance(i - 1, DCT.object(MATERIAL), FName("None"))
        m:SetVectorParameterValue(FName("Color"), { R = s.color[1], G = s.color[2], B = s.color[3], A = 1 })
      end
    end
    return c
  end)
  if not ok then
    DCT.blocks_clear(group)
    error(comp, 0)
  end
  return { comp = comp, destroy = function() DCT.blocks_clear(group) end }
end

return M
