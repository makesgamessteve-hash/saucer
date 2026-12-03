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

local function box(out, x0, y0, z0, x1, y1, z1, color, mat, emissive)
  out[#out + 1] = { kind = "box", min = { x0, y0, z0 }, max = { x1, y1, z1 },
                    color = color, mat = mat or "panel", emissive = emissive }
end

-- one segment in local space: x = -1.6..1.6, z = 0..8, floor at y = 0
local function segment(left, right)
  local out = {}
  local H, W = 3.1, 1.6
  box(out, -W, 0, 0, W, 0.12, 8, P.floor, "floor")
  box(out, -W, H - 0.1, 0, W, H, 8, P.wall, "panel")
  box(out, -W - 0.12, 0, 0, -W, H, 8, P.wall, "panel")
  box(out, W, 0, 0, W + 0.12, H, 8, P.wall, "panel")
  -- hoop ribs (not solid bulkheads that close the corridor)
  for z = 0, 8, 2 do
    box(out, -W - 0.04, 0, z, -W + 0.10, H, z + 0.10, P.rib, "metal")
    box(out,  W - 0.10, 0, z,  W + 0.04, H, z + 0.10, P.rib, "metal")
    -- no floor rib at z=0: it sat on the portal clip and read as a thick threshold
    if z > 0.01 then
      box(out, -W, 0, z, W, 0.16, z + 0.10, P.rib, "metal")
    end
    box(out, -W, H - 0.16, z, W, H, z + 0.10, P.rib, "metal")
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

-- a unit-X/Z water slab or pool floor, material slot 1 (the water kind)
local function water(part)
  if part == "pool_floor" then
    return {
      { kind = "box", min = { -0.5, -0.04, -0.5 }, max = { 0.5, 0.04, 0.5 },
        color = { 0.12, 0.28, 0.38 }, mat = 0 },
    }
  end
  -- a single thin surface. A tessellated grid of boxes added vertical faces that
  -- stacked opaque when looking across the water at a shallow angle.
  return {
    { kind = "box", min = { -0.5, -0.008, -0.5 }, max = { 0.5, 0.008, 0.5 },
      color = { 0.18, 0.42, 0.62 }, mat = 1 }
  }
end

local function cyl(out, x, y, z, r, h, seg, color, mat, emissive)
  out[#out + 1] = { kind = "cylinder", c = { x, y, z }, r = r, h = h, seg = seg or 8,
                    color = color, mat = mat or 0, emissive = emissive }
end

local function sphere(out, x, y, z, r, color, emissive, seg)
  out[#out + 1] = { kind = "sphere", c = { x, y, z }, r = r, h = r, seg = seg or 8, rings = 4,
                    color = color, emissive = emissive }
end

-- room-local space: origin at the floor centre, +x toward the far wall (away
-- from the corridor), z along the corridor, y up. `hw`, `hd` are half-width
-- (x) and half-depth (z). `side` is unused here; the view yaws the mesh.
local function shell(out, hw, hd, h, wall, floor, ceil, door, opts)
  opts = opts or {}
  -- floor and ceiling
  if floor and not opts.nofloor then
    box(out, -hw, -0.04, -hd, hw, 0.04, hd, floor, "floor")
  end
  if ceil then
    box(out, -hw, h - 0.08, -hd, hw, h, hd, ceil, "panel")
  end
  -- far wall, two z walls, and the corridor wall with a bay mouth
  box(out, hw - 0.08, 0, -hd, hw, h, hd, wall, "panel")
  box(out, -hw, 0, -hd, hw, h, -hd + 0.08, wall, "panel")
  box(out, -hw, 0, hd - 0.08, hw, h, hd, wall, "panel")
  local mz = 0.8
  box(out, -hw, 2.35, -mz, -hw + 0.08, h, mz, wall, "panel")
  if hd > mz + 0.05 then
    box(out, -hw, 0, -hd, -hw + 0.08, h, -mz, wall, "panel")
    box(out, -hw, 0, mz, -hw + 0.08, h, hd, wall, "panel")
  end
  if door then
    box(out, -hw - 0.02, 0, -mz - 0.06, -hw + 0.12, 2.4, -mz, door, "metal")
    box(out, -hw - 0.02, 0, mz, -hw + 0.12, 2.4, mz + 0.06, door, "metal")
    box(out, -hw - 0.02, 2.3, -mz, -hw + 0.12, 2.45, mz, door, "metal")
  end
end

local WOOD, WOOD2, DARK, STEEL = { 0.48, 0.30, 0.16 }, { 0.36, 0.22, 0.12 }, { 0.16, 0.16, 0.2 }, { 0.62, 0.66, 0.72 }
local TILE, TILE2, GROUT = { 0.72, 0.88, 0.90 }, { 0.22, 0.48, 0.52 }, { 0.20, 0.24, 0.26 }
local LEAF, DIRT, POT = { 0.22, 0.62, 0.22 }, { 0.28, 0.18, 0.08 }, { 0.55, 0.32, 0.18 }

local function greenhouse(hw, hd)
  local out = {}
  local h = 3.4
  shell(out, hw, hd, h, { 0.45, 0.62, 0.42 }, { 0.32, 0.28, 0.16 }, { 0.55, 0.78, 0.72 }, { 0.35, 0.7, 0.45 })
  -- glass roof ribs
  for i = -2, 2 do
    local z = i * (hd * 0.36)
    box(out, -hw + 0.2, h - 0.16, z - 0.04, hw - 0.2, h + 0.08, z + 0.04, STEEL, "metal")
  end
  -- three soil beds with plants and a brick path
  for i = -1, 1 do
    local x = i * math.min(3.2, hw * 0.55)
    box(out, x - 1.15, 0.04, -hd * 0.55, x + 1.15, 0.42, hd * 0.55, { 0.42, 0.28, 0.14 }, "wood")
    box(out, x - 1.05, 0.42, -hd * 0.5, x + 1.05, 0.55, hd * 0.5, DIRT, "organic")
    for k = -2, 2 do
      local z = k * (hd * 0.18)
      local col = ({ LEAF, { 0.15, 0.7, 0.3 }, { 0.7, 0.25, 0.2 }, { 0.9, 0.75, 0.2 }, LEAF })[k + 3]
      cyl(out, x - 0.35, 0.55, z, 0.12, 0.55 + (k % 2) * 0.25, 8, col, 0)
      sphere(out, x - 0.35, 1.15 + (k % 2) * 0.2, z, 0.28, col, nil, 8)
      cyl(out, x + 0.4, 0.55, z, 0.16, 0.2, 8, POT, 0)
      sphere(out, x + 0.4, 0.95, z, 0.32, { 0.2, 0.55 + (k % 3) * 0.1, 0.2 }, nil, 8)
    end
  end
  -- grow lamps over the beds
  for i = -1, 1 do
    local x = i * math.min(3.2, hw * 0.55)
    box(out, x - 0.9, 2.85, -0.35, x + 0.9, 3.05, 0.35, DARK, "metal")
    box(out, x - 0.8, 2.78, -0.28, x + 0.8, 2.86, 0.28, { 0.95, 0.7, 1.0 }, 0, 0.9)
  end
  return out
end

local function workshop(hw, hd)
  local out = {}
  shell(out, hw, hd, 3.1, { 0.42, 0.38, 0.32 }, { 0.28, 0.26, 0.24 }, { 0.5, 0.5, 0.48 }, STEEL)
  -- bench along the far wall
  box(out, hw - 1.7, 0.04, -hd * 0.7, hw - 0.25, 0.92, hd * 0.7, { 0.4, 0.32, 0.24 }, "wood")
  box(out, hw - 1.7, 0.92, -hd * 0.7, hw - 0.25, 1.0, hd * 0.7, STEEL, "metal")
  -- vise and tools
  box(out, hw - 1.1, 1.0, -0.4, hw - 0.6, 1.22, 0.05, DARK, "metal")
  box(out, hw - 1.6, 1.0, 0.5, hw - 0.5, 1.08, 0.62, { 0.55, 0.55, 0.58 }, "metal")
  for k = 0, 4 do
    box(out, hw - 0.22, 1.2 + k * 0.28, -hd * 0.5 + k * 0.15, hw - 0.08, 1.28 + k * 0.28,
        -hd * 0.5 + k * 0.15 + 0.5, STEEL, "metal")
  end
  -- pegboard
  box(out, hw - 0.16, 1.15, -hd * 0.65, hw - 0.08, 2.4, hd * 0.65, { 0.35, 0.28, 0.2 }, "wood")
  -- crates and a stool
  box(out, -0.2, 0.04, -hd * 0.55, 0.7, 0.7, -hd * 0.25, { 0.5, 0.38, 0.2 }, "wood")
  box(out, 0.9, 0.04, -hd * 0.55, 1.5, 0.55, -hd * 0.2, { 0.45, 0.34, 0.18 }, "wood")
  cyl(out, -0.8, 0.04, 0.6, 0.22, 0.48, 10, DARK, "metal")
  box(out, -1.05, 0.48, 0.35, -0.55, 0.56, 0.85, { 0.3, 0.3, 0.32 }, "metal")
  -- hanging lamp
  cyl(out, 0, 2.7, 0, 0.06, 0.25, 8, STEEL, "metal")
  cyl(out, 0, 2.45, 0, 0.28, 0.12, 10, { 1.0, 0.9, 0.65 }, 0, 0.85)
  return out
end

local function trophy(hw, hd)
  local out = {}
  shell(out, hw, hd, 3.1, { 0.38, 0.32, 0.24 }, { 0.18, 0.14, 0.10 }, { 0.28, 0.24, 0.18 }, { 0.7, 0.55, 0.3 })
  -- runner
  box(out, -hw + 0.6, 0.04, -0.45, hw - 0.8, 0.07, 0.45, { 0.55, 0.12, 0.12 }, "fabric")
  -- plinths and trophies
  local n = 6
  for i = 0, n - 1 do
    local z = -hd * 0.55 + (i % 3) * (hd * 0.55)
    local x = (i < 3) and (-0.4) or (1.3)
    box(out, x - 0.35, 0.04, z - 0.35, x + 0.35, 0.85, z + 0.35, { 0.22, 0.20, 0.18 }, "stone")
    box(out, x - 0.38, 0.85, z - 0.38, x + 0.38, 0.95, z + 0.38, { 0.75, 0.7, 0.45 }, "metal")
    local kind = i % 3
    if kind == 0 then
      cyl(out, x, 0.95, z, 0.08, 0.55, 8, { 0.85, 0.75, 0.3 }, "metal")
      sphere(out, x, 1.6, z, 0.16, { 0.95, 0.85, 0.35 }, 0.4, 8)
    elseif kind == 1 then
      out[#out + 1] = { kind = "cone", c = { x, 0.95, z }, r = 0.16, r1 = 0.02, h = 0.7, seg = 6,
                        color = { 0.55, 0.85, 1.0 }, emissive = 0.5 }
    else
      box(out, x - 0.12, 0.95, z - 0.08, x + 0.12, 1.55, z + 0.08, { 0.8, 0.82, 0.88 }, "metal")
      cyl(out, x, 1.55, z, 0.14, 0.08, 8, { 0.9, 0.7, 0.2 }, "metal", 0.35)
    end
  end
  -- wall plaques
  for i = -1, 1 do
    box(out, hw - 0.14, 1.3, i * 1.4 - 0.35, hw - 0.04, 1.9, i * 1.4 + 0.35, { 0.7, 0.55, 0.25 }, "wood")
  end
  return out
end

local function pool(hw, hd)
  local out = {}
  local h = 3.1
  local walk = 1.1
  -- no full floor: a tiled deck around a basin
  -- no full floor: the basin is open so the water and tiles are visible
  shell(out, hw, hd, h, { 0.62, 0.78, 0.82 }, { 0.62, 0.64, 0.58 }, { 0.78, 0.86, 0.90 }, { 0.35, 0.7, 0.85 },
        { nofloor = true })
  local ix, iz = hw - walk, hd - walk
  -- deck (overwrite the centre floor look with tiles + grout)
  local tile = TILE
  -- basin walls (down to y = -2.8)
  local y0, y1 = -2.8, 0.02
  box(out, -ix - 0.12, y0, -iz, -ix, y1, iz, TILE2, "tile")
  box(out, ix, y0, -iz, ix + 0.12, y1, iz, TILE2, "tile")
  box(out, -ix, y0, -iz - 0.12, ix, y1, -iz, TILE2, "tile")
  box(out, -ix, y0, iz, ix, y1, iz + 0.12, TILE2, "tile")
  -- tile bands on the walls
  for b = 0, 4 do
    local y = y0 + 0.15 + b * 0.52
    box(out, -ix - 0.14, y, -iz, -ix - 0.12, y + 0.08, iz, TILE, "tile")
    box(out, ix + 0.12, y, -iz, ix + 0.14, y + 0.08, iz, TILE, "tile")
  end
  -- pool floor: chequered tiles so the basin reads under the water
  local ts = 1.5
  local i, j = 0, 0
  while -ix + i * ts < ix - 0.01 do
    j = 0
    while -iz + j * ts < iz - 0.01 do
      local xa, za = -ix + i * ts, -iz + j * ts
      local xb, zb = math.min(xa + ts - 0.08, ix), math.min(za + ts - 0.08, iz)
      local col = ((i + j) % 2 == 0) and { 0.20, 0.46, 0.52 } or { 0.10, 0.24, 0.30 }
      box(out, xa, y0, za, xb, y0 + 0.08, zb, col, "tile")
      j = j + 1
    end
    i = i + 1
  end
  -- lane line (raised, slightly lit so it reads through the water)
  box(out, -ix + 0.2, y0 + 0.08, -0.14, ix - 0.2, y0 + 0.15, 0.14, { 0.95, 0.95, 0.92 }, "tile", 0.35)
  -- deck tiles: a ring of lighter slabs around the water, with grout seams
  box(out, -hw + 0.1, 0.04, -hd + 0.1, -ix, 0.1, hd - 0.1, TILE, "tile")
  box(out, ix, 0.04, -hd + 0.1, hw - 0.1, 0.1, hd - 0.1, TILE, "tile")
  box(out, -ix, 0.04, -hd + 0.1, ix, 0.1, -iz, TILE, "tile")
  box(out, -ix, 0.04, iz, ix, 0.1, hd - 0.1, TILE, "tile")
  for n = -4, 4 do
    box(out, -hw + 0.1, 0.10, n * 1.15 - 0.025, -ix, 0.115, n * 1.15 + 0.025, GROUT, "tile")
    box(out, ix, 0.10, n * 1.15 - 0.025, hw - 0.1, 0.115, n * 1.15 + 0.025, GROUT, "tile")
  end
  -- ladder at the corridor end, with handrails above the deck so it reads from a corner
  for k = 0, 7 do
    box(out, -hw + walk + 0.12, y0 + k * 0.38, -0.28, -hw + walk + 0.22, y0 + 0.08 + k * 0.38, 0.28, STEEL, "metal")
  end
  box(out, -hw + walk + 0.10, y0, -0.34, -hw + walk + 0.20, 1.15, -0.26, STEEL, "metal")
  box(out, -hw + walk + 0.10, y0, 0.26, -hw + walk + 0.20, 1.15, 0.34, STEEL, "metal")
  box(out, -hw + walk + 0.10, 1.08, -0.34, -hw + walk + 0.20, 1.16, 0.34, STEEL, "metal")
  -- a bench on the far deck
  box(out, hw - 0.85, 0.1, -1.2, hw - 0.25, 0.48, 1.2, { 0.7, 0.72, 0.7 }, "tile")
  box(out, hw - 0.80, 0.48, -1.15, hw - 0.30, 0.58, 1.15, { 0.55, 0.58, 0.55 }, "tile")
  return out
end

local function aquarium(hw, hd)
  local out = {}
  shell(out, hw, hd, 3.1, { 0.14, 0.22, 0.30 }, { 0.10, 0.12, 0.16 }, { 0.08, 0.12, 0.18 }, { 0.3, 0.7, 0.85 })
  -- two large tanks along the far wall and one along +z
  -- metal frame only: the old "frame" was four solid faces, which read as a
  -- featureless panel and hid gravel, seaweed and fish.
  local function tank(x0, z0, x1, z1, h0, h1, back)
    box(out, x0, 0.04, z0, x1, 0.22, z1, DARK, "metal")
    box(out, x0, h1 - 0.08, z0, x1, h1, z1, DARK, "metal")
    local t = 0.08
    for _, x in ipairs({ x0, x1 - t }) do
      for _, z in ipairs({ z0, z1 - t }) do
        box(out, x, 0.22, z, x + t, h1 - 0.08, z + t, STEEL, "metal")
      end
    end
    -- thin rails along the open edges (not a solid pane)
    box(out, x0, h1 - 0.14, z0 + t, x0 + 0.05, h1 - 0.08, z1 - t, STEEL, "metal")
    box(out, x1 - 0.05, h1 - 0.14, z0 + t, x1, h1 - 0.08, z1 - t, STEEL, "metal")
    box(out, x0 + t, h1 - 0.14, z0, x1 - t, h1 - 0.08, z0 + 0.05, STEEL, "metal")
    box(out, x0 + t, h1 - 0.14, z1 - 0.05, x1 - t, h1 - 0.08, z1, STEEL, "metal")
    -- an opaque back (against the room wall) so the tank is a 3D box, not an empty frame
    if back == "x1" then
      box(out, x1 - 0.04, 0.22, z0 + t, x1, h1 - 0.08, z1 - t, { 0.10, 0.18, 0.24 }, "panel")
    elseif back == "z1" then
      box(out, x0 + t, 0.22, z1 - 0.04, x1 - t, h1 - 0.08, z1, { 0.10, 0.18, 0.24 }, "panel")
    end
    -- thin water surface at the top only (no solid near face)
    box(out, x0 + 0.12, h1 - 0.22, z0 + 0.12, x1 - 0.12, h1 - 0.16, z1 - 0.12, { 0.15, 0.40, 0.58 }, 1)
    -- gravel and a few pebbles
    box(out, x0 + 0.1, 0.22, z0 + 0.08, x1 - 0.1, 0.40, z1 - 0.08, { 0.50, 0.40, 0.22 }, 0)
    for i = 0, 5 do
      local gx = x0 + 0.25 + i * ((x1 - x0 - 0.5) / 5)
      local gz = (z0 + z1) / 2 + ((i % 2) - 0.5) * 0.35
      sphere(out, gx, 0.44, gz, 0.07, { 0.42, 0.32, 0.18 }, nil, 6)
    end
    -- seaweed
    for i = 0, 4 do
      local gx = x0 + 0.28 + i * ((x1 - x0 - 0.56) / 4)
      local gz = (z0 + z1) / 2 + ((i % 2) - 0.5) * 0.30
      cyl(out, gx, 0.40, gz, 0.07, 0.72 + (i % 2) * 0.28, 6, { 0.12, 0.58, 0.22 }, 0)
    end
  end
  tank(hw - 2.6, -hd * 0.7, hw - 0.3, hd * 0.15, 0.22, 2.3, "x1")
  tank(hw - 2.6, hd * 0.22, hw - 0.3, hd * 0.7, 0.22, 2.0, "x1")
  tank(-1.4, hd - 2.2, 1.6, hd - 0.3, 0.22, 1.8, "z1")
  -- a floor lamp
  cyl(out, -hw + 1.2, 0.04, -hd + 1.0, 0.18, 2.4, 8, DARK, "metal")
  cyl(out, -hw + 1.2, 2.44, -hd + 1.0, 0.22, 0.08, 8, { 0.6, 0.85, 1.0 }, 0, 0.8)
  return out
end

local function observatory(hw, hd)
  local out = {}
  local h = 3.1
  shell(out, hw, hd, h, { 0.10, 0.10, 0.16 }, { 0.12, 0.12, 0.16 }, nil, { 0.4, 0.55, 0.8 })
  -- a stepped dome of dark ribs and glass, then stars
  for i, r in ipairs({ 1.0, 0.86, 0.68, 0.48, 0.28 }) do
    local y = 3.0 + (i - 1) * 0.55
    local rr, rz = hw * r, hd * r
    -- rib ring
    box(out, -rr, y, -rz, rr, y + 0.1, -rz + 0.1, { 0.2, 0.22, 0.3 }, "metal")
    box(out, -rr, y, rz - 0.1, rr, y + 0.1, rz, { 0.2, 0.22, 0.3 }, "metal")
    box(out, -rr, y, -rz, -rr + 0.1, y + 0.1, rz, { 0.2, 0.22, 0.3 }, "metal")
    box(out, rr - 0.1, y, -rz, rr, y + 0.1, rz, { 0.2, 0.22, 0.3 }, "metal")
    -- thin glass shell between this ring and the last (not a solid fill)
    if i > 1 then
      local glass = { 0.08, 0.10, 0.22 }
      box(out, -rr, y - 0.55, -rz, rr, y + 0.02, -rz + 0.07, glass, 0, 0.35)
      box(out, -rr, y - 0.55, rz - 0.07, rr, y + 0.02, rz, glass, 0, 0.35)
      box(out, -rr, y - 0.55, -rz, -rr + 0.07, y + 0.02, rz, glass, 0, 0.35)
      box(out, rr - 0.07, y - 0.55, -rz, rr, y + 0.02, rz, glass, 0, 0.35)
    end
  end
  -- cap
  sphere(out, 0, 5.3, 0, 0.55, { 0.08, 0.08, 0.14 }, nil, 8)
  -- stars on the inner dome
  for i = 1, 28 do
    local a = i * 0.85
    local el = 0.4 + (i % 5) * 0.18
    local rr = hw * (0.35 + (i % 4) * 0.1)
    sphere(out, math.cos(a) * rr, 3.6 + el, math.sin(a) * hd * (0.3 + (i % 3) * 0.08),
           0.07 + (i % 3) * 0.03, { 1, 1, 1 }, 1, 5)
  end
  -- raised floor ring and a chair
  cyl(out, 0, 0.04, 0, 1.6, 0.12, 16, { 0.18, 0.18, 0.22 }, "metal")
  -- telescope: tripod + tube aimed at the dome
  for k = 0, 2 do
    local a = k * 2.0944
    local lx, lz = math.sin(a) * 0.45, math.cos(a) * 0.45
    box(out, lx - 0.03, 0.16, lz - 0.03, lx + 0.03, 1.15, lz + 0.03, DARK, "metal")
  end
  cyl(out, 0, 1.15, 0, 0.16, 0.12, 10, STEEL, "metal")
  -- tube (a long box, pitched toward +x,+y)
  box(out, -0.15, 1.2, -0.15, 1.6, 1.48, 0.15, { 0.18, 0.18, 0.22 }, "metal")
  cyl(out, 1.65, 1.28, 0, 0.12, 0.18, 10, { 0.55, 0.8, 1.0 }, 0, 0.5)
  box(out, -0.35, 1.22, -0.12, -0.15, 1.42, 0.12, DARK, "metal")
  return out
end

local function larder(hw, hd)
  local out = {}
  shell(out, hw, hd, 3.1, { 0.48, 0.34, 0.20 }, { 0.28, 0.20, 0.12 }, { 0.40, 0.28, 0.16 }, WOOD)
  -- three shelf units
  local function shelves(x, z)
    -- back against +x (far wall); shelves and jars face the door (-x)
    box(out, x, 0.04, z - 0.9, x + 0.15, 2.35, z + 0.9, WOOD2, "wood")
    for s = 0, 3 do
      local y = 0.35 + s * 0.5
      box(out, x - 0.45, y, z - 0.9, x, y + 0.05, z + 0.9, WOOD, "wood")
      for j = -2, 2 do
        local col = ({ { 0.7, 0.45, 0.2 }, { 0.55, 0.2, 0.15 }, { 0.85, 0.8, 0.6 },
                       { 0.3, 0.5, 0.25 }, { 0.6, 0.4, 0.15 } })[(j + s) % 5 + 1]
        cyl(out, x - 0.22, y + 0.05, z + j * 0.32, 0.08, 0.22 + (j % 2) * 0.08, 8, col, 0)
      end
    end
  end
  shelves(hw - 0.7, -0.2)
  shelves(0.6, -hd * 0.45)
  shelves(-0.2, hd * 0.4)
  -- sacks and a crock
  sphere(out, -1.4, 0.35, 0.2, 0.38, { 0.7, 0.62, 0.4 }, nil, 8)
  sphere(out, -0.8, 0.28, 0.5, 0.3, { 0.62, 0.52, 0.3 }, nil, 8)
  cyl(out, 0.2, 0.04, 1.1, 0.28, 0.7, 10, { 0.5, 0.35, 0.2 }, "clay")
  -- hanging bunches
  for i = 0, 3 do
    cyl(out, -hw + 1.2 + i * 0.4, 2.0, -hd + 0.5, 0.06, 0.45, 6, { 0.3, 0.55, 0.2 }, 0)
  end
  return out
end

local function sauna(hw, hd)
  local out = {}
  -- wood slat walls instead of a plain shell
  box(out, -hw, -0.02, -hd, hw, 0.06, hd, WOOD2, "wood")
  box(out, -hw, 3.0, -hd, hw, 3.12, hd, WOOD, "wood")
  -- opaque wood behind the slats so the annex sky does not show through the gaps
  box(out, hw - 0.02, 0.06, -hd, hw + 0.04, 3.0, hd, WOOD2, "wood")
  box(out, -hw, 0.06, -hd - 0.04, hw, 3.0, -hd, WOOD2, "wood")
  box(out, -hw, 0.06, hd, hw, 3.0, hd + 0.04, WOOD2, "wood")
  box(out, -hw - 0.04, 0.06, -hd, -hw, 3.0, -0.8, WOOD2, "wood")
  box(out, -hw - 0.04, 0.06, 0.8, -hw, 3.0, hd, WOOD2, "wood")
  box(out, -hw - 0.04, 2.35, -0.8, -hw, 3.0, 0.8, WOOD2, "wood")
  for z = -hd, hd, 0.28 do
    box(out, hw - 0.08, 0.06, z, hw, 3.0, math.min(z + 0.12, hd), WOOD, "wood")
    local z1 = math.min(z + 0.12, hd)
    -- leave a doorway on the corridor side
    if z1 < -0.8 or z > 0.8 then
      box(out, -hw, 0.06, z, -hw + 0.08, 3.0, z1, WOOD, "wood")
    else
      box(out, -hw, 2.35, z, -hw + 0.08, 3.0, z1, WOOD, "wood")
    end
  end
  -- door gap on -x
  for x = -hw, hw, 0.28 do
    box(out, x, 0.06, -hd, math.min(x + 0.12, hw), 3.0, -hd + 0.08, WOOD, "wood")
    box(out, x, 0.06, hd - 0.08, math.min(x + 0.12, hw), 3.0, hd, WOOD, "wood")
  end
  -- two-tier benches along +z and the far wall
  box(out, -hw + 0.3, 0.06, hd - 1.15, hw - 0.3, 0.48, hd - 0.2, WOOD, "wood")
  box(out, -hw + 0.3, 0.48, hd - 0.85, hw - 0.3, 0.90, hd - 0.2, WOOD, "wood")
  box(out, hw - 1.1, 0.06, -hd + 0.4, hw - 0.2, 0.48, hd - 1.3, WOOD, "wood")
  box(out, hw - 0.85, 0.48, -hd + 0.4, hw - 0.2, 0.90, hd - 1.3, WOOD, "wood")
  -- heater and rocks
  box(out, -0.45, 0.06, -hd + 0.35, 0.45, 0.7, -hd + 1.15, DARK, "metal")
  box(out, -0.5, 0.7, -hd + 0.3, 0.5, 0.82, -hd + 1.2, { 0.3, 0.22, 0.18 }, "metal")
  for i = -2, 2 do
    for j = 0, 2 do
      sphere(out, i * 0.14, 0.88 + (j % 2) * 0.08, -hd + 0.75 + j * 0.12, 0.09,
             { 0.35, 0.3, 0.28 }, 0.15, 6)
    end
  end
  -- glow
  box(out, -0.2, 0.2, -hd + 0.5, 0.2, 0.65, -hd + 0.95, { 1.0, 0.45, 0.12 }, 0, 0.9)
  -- bucket
  cyl(out, -1.1, 0.06, -hd + 0.8, 0.16, 0.28, 8, { 0.7, 0.55, 0.25 }, "wood")
  return out
end


local MOSS, BARK, NEST, CLAY = { 0.22, 0.42, 0.20 }, { 0.38, 0.24, 0.12 }, { 0.62, 0.42, 0.22 }, { 0.70, 0.48, 0.32 }
local FERN, SHROOM, WARM, SKY = { 0.18, 0.55, 0.28 }, { 0.72, 0.25, 0.22 }, { 1.0, 0.78, 0.40 }, { 0.45, 0.72, 0.95 }

local function habitat(hw, hd)
  local out = {}
  local h = 3.2
  -- a den, not a grey vault: mossy floor, warm wood walls, a leafy ceiling
  shell(out, hw, hd, h, WOOD, MOSS, { 0.28, 0.45, 0.30 }, { 0.40, 0.28, 0.14 })
  -- packed-earth path down the middle
  box(out, -hw + 0.4, 0.04, -0.45, hw - 0.6, 0.08, 0.45, { 0.42, 0.30, 0.16 }, "floor")
  -- living wall on the far end
  box(out, hw - 0.22, 0.08, -hd + 0.2, hw - 0.08, h - 0.2, hd - 0.2, { 0.16, 0.38, 0.18 }, "organic")
  for i = -4, 4 do
    for j = 0, 3 do
      local z = i * (hd * 0.18)
      local y = 0.45 + j * 0.65
      local col = ({ FERN, LEAF, { 0.12, 0.62, 0.28 }, { 0.55, 0.70, 0.25 } })[((i + j) % 4) + 1]
      sphere(out, hw - 0.35, y, z, 0.22 + (j % 2) * 0.08, col, nil, 6)
    end
  end
  -- hanging moss from the ceiling
  for i = -2, 2 do
    local z = i * (hd * 0.32)
    box(out, -0.6, h - 0.55, z - 0.08, 0.6, h - 0.08, z + 0.08, FERN, "organic")
    cyl(out, 0.15 * i, h - 0.7, z, 0.05, 0.35, 6, LEAF, 0)
  end
  -- woven nest beds along the sides (sleep)
  local function nest(x, z, r, col)
    cyl(out, x, 0.08, z, r, 0.16, 10, col or NEST, "wood")
    cyl(out, x, 0.18, z, r * 0.72, 0.10, 10, { 0.75, 0.62, 0.40 }, "organic")
  end
  nest(-hw * 0.15, -hd * 0.62, 0.70, NEST)
  nest(hw * 0.25, -hd * 0.55, 0.55, { 0.50, 0.32, 0.16 })
  nest(-hw * 0.05, hd * 0.58, 0.62, { 0.58, 0.38, 0.20 })
  -- a raised alcove bed against the far wall
  box(out, hw - 2.2, 0.08, -0.55, hw - 0.35, 0.55, 0.55, WOOD, "wood")
  nest(hw - 1.15, 0, 0.48, { 0.68, 0.48, 0.28 })
  -- climbing / play frame in the middle
  for _, sx in ipairs({ -0.85, 0.85 }) do
    cyl(out, sx, 0.08, 0.15, 0.08, 2.15, 8, BARK, "wood")
  end
  box(out, -0.95, 0.85, -0.15, 0.95, 0.98, 0.45, WOOD2, "wood")
  box(out, -0.95, 1.55, -0.15, 0.95, 1.68, 0.45, WOOD2, "wood")
  -- a slanted plank
  box(out, -0.15, 0.20, -1.35, 0.15, 0.32, 0.20, WOOD, "wood")
  -- hanging play ring
  cyl(out, 0, 1.85, 0.15, 0.28, 0.06, 10, { 0.75, 0.55, 0.25 }, "wood")
  -- food bowls near the door
  cyl(out, -hw + 1.3, 0.08, 0.55, 0.22, 0.10, 8, CLAY, 0)
  cyl(out, -hw + 1.3, 0.14, 0.55, 0.16, 0.06, 8, { 0.55, 0.38, 0.18 }, 0)
  cyl(out, -hw + 1.3, 0.08, 0.05, 0.22, 0.10, 8, STEEL, "metal")
  cyl(out, -hw + 1.3, 0.14, 0.05, 0.16, 0.05, 8, { 0.35, 0.55, 0.75 }, 0)
  -- a fallen log and mushrooms
  cyl(out, hw * 0.15, 0.16, hd * 0.35, 0.18, 1.6, 8, BARK, "wood")
  -- rotate-free stand-in: a long box log along z
  box(out, 0.8, 0.08, hd * 0.20, 1.15, 0.32, hd * 0.72, BARK, "wood")
  sphere(out, 0.75, 0.28, hd * 0.32, 0.12, SHROOM, nil, 6)
  sphere(out, 0.95, 0.30, hd * 0.40, 0.09, { 0.85, 0.75, 0.35 }, nil, 6)
  sphere(out, 0.70, 0.26, hd * 0.50, 0.10, SHROOM, nil, 6)
  -- a small tree in the far left corner
  cyl(out, -hw + 1.6, 0.08, -hd + 1.3, 0.14, 1.35, 8, BARK, "wood")
  sphere(out, -hw + 1.6, 1.7, -hd + 1.3, 0.65, LEAF, nil, 8)
  sphere(out, -hw + 1.35, 1.55, -hd + 1.55, 0.40, FERN, nil, 8)
  -- warm lanterns (biome lighting read)
  for _, p in ipairs({
    { -hw + 1.8, 2.15, -hd * 0.4 }, { hw * 0.3, 2.25, hd * 0.45 },
    { hw * 0.2, 2.25, -hd * 0.45 }, { -hw + 2.2, 2.15, hd * 0.35 },
  }) do
    cyl(out, p[1], p[2], p[3], 0.08, 0.18, 6, DARK, "metal")
    sphere(out, p[1], p[2] - 0.12, p[3], 0.14, WARM, 0.85, 6)
  end
  -- a "sky" window on the +z wall so the den is not a closed box
  box(out, -0.9, 1.15, hd - 0.16, 0.9, 2.35, hd - 0.02, SKY, "panel", 0.35)
  box(out, -0.98, 1.08, hd - 0.18, -0.88, 2.42, hd, WOOD, "wood")
  box(out, 0.88, 1.08, hd - 0.18, 0.98, 2.42, hd, WOOD, "wood")
  box(out, -0.98, 1.08, hd - 0.18, 0.98, 1.16, hd, WOOD, "wood")
  box(out, -0.98, 2.34, hd - 0.18, 0.98, 2.42, hd, WOOD, "wood")
  return out
end

local ROOMS = {
  greenhouse = greenhouse, workshop = workshop, trophy = trophy,
  pool = pool, aquarium = aquarium, observatory = observatory,
  larder = larder, sauna = sauna, habitat = habitat,
}


return function(params)
  params = params or {}
  if params.part == "shimmer" then return { parts = shimmer() } end
  if params.part == "water" or params.part == "pool_floor" then return { parts = water(params.part) } end
  local fn = ROOMS[params.part]
  if fn then
    local w, d = params.w or 10, params.d or 8
    local parts = fn(w / 2, d / 2)
    return { parts = parts, budget = { tris = 6000, ms = 30, ms_web = 100 } }
  end
  return { parts = segment(params.left or "sealed", params.right or "sealed") }
end
