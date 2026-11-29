-- SPDX-License-Identifier: MIT
-- Fold Annex corridor segment (add-fold-annex). A hulldress-style recipe: one
-- empty 8 m segment, ribs and bay frames, sealed slabs unless that side is open.
-- params.part = "segment" (left/right = "open" or "sealed") or "shimmer".
local P = {
  floor = { 0.45, 0.48, 0.58 },
  wall = { 0.62, 0.66, 0.74 },
  trim = { 0.35, 0.62, 0.95 },
  seal = { 0.55, 0.82, 1.0 },
  rib = { 0.28, 0.34, 0.48 },
}

local function box(out, x0, y0, z0, x1, y1, z1, color, mat)
  out[#out + 1] = { kind = "box", min = { x0, y0, z0 }, max = { x1, y1, z1 }, color = color, mat = mat or "panel" }
end

-- one segment in local space: x = -1.6..1.6, z = 0..8, floor at y = 0
local function segment(left, right)
  local out = {}
  local H, W = 3.1, 1.6
  box(out, -W, 0, 0, W, 0.12, 8, P.floor, "floor")
  box(out, -W, H - 0.1, 0, W, H, 8, P.wall, "panel")
  box(out, -W - 0.12, 0, 0, -W, H, 8, P.wall, "panel")
  box(out, W, 0, 0, W + 0.12, H, 8, P.wall, "panel")
  for z = 0, 8, 2 do
    box(out, -W - 0.04, 0, z, W + 0.04, H, z + 0.08, P.rib, "metal")
  end
  local function bay(sign, mode)
    local x = sign * W
    local z0, z1 = 3.2, 4.8
    box(out, x - sign * 0.08, 0, z0 - 0.12, x + sign * 0.16, H, z0, P.trim, "metal")
    box(out, x - sign * 0.08, 0, z1, x + sign * 0.16, H, z1 + 0.12, P.trim, "metal")
    box(out, x - sign * 0.08, H - 0.16, z0, x + sign * 0.16, H, z1, P.trim, "metal")
    if mode ~= "open" then
      box(out, x - 0.04, 0.2, z0 + 0.08, x + 0.04, H - 0.28, z1 - 0.08, P.seal, "panel")
    end
  end
  bay(-1, left)
  bay(1, right)
  return out
end

local function shimmer()
  return {
    { kind = "box", min = { -1.55, 0.15, -0.04 }, max = { 1.55, 2.9, 0.04 },
      color = { 0.55, 0.85, 1.0 }, mat = "panel" },
  }
end

return function(params)
  params = params or {}
  if params.part == "shimmer" then return { parts = shimmer() } end
  return { parts = segment(params.left or "sealed", params.right or "sealed") }
end
