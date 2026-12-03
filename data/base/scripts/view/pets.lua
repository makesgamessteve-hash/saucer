-- SPDX-License-Identifier: MIT
-- add-pets: procedural low-poly bodies. Bob, hop and flutter are view-only
-- offsets derived from the sim tick and the pet's gait.
local pets = require("sim.pets")
local sm = saucer.math
local M = {}

local function gait_motion(spec, pet, tick)
  local g = spec and spec.gait or "bob"
  local t = (tick or 0) + (pet.id or 1) * 17
  local y, stretch, flap = 0, 1, 0
  if pet.ai == "sleep" then
    -- lying flat on a nest or cushion; almost no bob
    y = 0.01 * sm.sin(t * 0.02)
    return y, 0.58, 0
  end
  if pet.ai == "hide" then
    -- tucked low, wings stay folded (flap = 0)
    y = -0.10 + 0.006 * sm.sin(t * 0.04)
    return y, 0.70, 0
  end
  if g == "flutter" then
    y = 0.10 + 0.08 * sm.sin(t * 0.21)
    flap = 0.55 * sm.sin(t * 0.45)
  elseif g == "hop" then
    local phase = (t * 0.15) % (sm.pi * 2)
    local up = sm.sin(phase)
    y = up > 0 and up * 0.16 or 0
    stretch = up > 0 and (1 + y * 0.8) or 0.92
  else -- bob
    y = 0.04 * sm.sin(t * 0.13)
  end
  if pet.ai == "perch" then y = y * 0.4 end
  return y, stretch, flap
end

-- emit(mesh, opt). The caller usually passes A.unit; puffball uses A.sphere.
local function box(emit, mesh, pos, scale, tint, yaw, roll)
  emit(mesh, {
    pos = pos, scale = scale, tint = tint,
    yaw = yaw or 0, roll = roll, ghost = tint and tint[4] and tint[4] < 0.99 or nil,
  })
end

-- a unit sphere, built once, so the puffball is a soft blob not a cube
local function sphere_mesh(fallback)
  if M._sphere then return M._sphere end
  if saucer.mesh and saucer.mesh.build then
    M._sphere = saucer.mesh.build({ parts = { { kind = "sphere", c = { 0, 0, 0 }, r = 0.5, h = 0.5,
      seg = 10, rings = 5, color = { 1, 1, 1 }, emissive = 1 } } })
    return M._sphere
  end
  return fallback
end

local function draw_species(emit, unit, spec, pet, x, y, z, yaw, tick, sphere)
  local col = spec.colors or {}
  local dim = (pet.ai == "hide" and 0.40) or (pet.ai == "sleep" and 0.85) or 1
  local function shade(c)
    return { (c[1] or 0.7) * dim, (c[2] or 0.7) * dim, (c[3] or 0.7) * dim }
  end
  local body = shade(col.body or { 0.7, 0.7, 0.7 })
  local acc = shade(col.accent or { 0.9, 0.7, 0.3 })
  local eye = shade(col.eye or { 0.1, 0.1, 0.1 })
  local s = spec.size or 0.3
  local bob, stretch, flap = gait_motion(spec, pet, tick)
  y = y + (spec.y_off or 0.2) + bob
  if pet.ai == "sleep" then
    y = y - s * 0.22  -- settle onto the cushion
  end
  if pet.ai == "hide" then
    -- fluttering species (the moth's y_off is 0.48) drop to the floor
    y = y - math.max(0, (spec.y_off or 0) - 0.10)
  end
  local id = spec.id
  local function C(c, a) return { c[1], c[2], c[3], a or 1 } end
  local by, bz, bx = y, z, x
  -- yaw 0 looks +z, matching vec.fwd: rotate part offsets into the pet's facing
  local sy, cy = sm.sin(yaw or 0), sm.cos(yaw or 0)
  local function P(lx, ly, lz)
    return { bx + lx * cy + lz * sy, by + ly, bz - lx * sy + lz * cy }
  end

  if id == "glow_moth" then
    box(emit, unit, P(0, 0, 0), { s * 0.35, s * 0.28, s * 0.55 }, C(body), yaw)
    box(emit, unit, P(0, 0, -s * 0.25), { s * 0.22, s * 0.22, s * 0.35 }, C(acc, 1), yaw)
    if pet.ai == "hide" then
      -- wings folded / drooped along the sides, not spread
      -- vertical slabs hanging at the sides, no roll: folded / drooped wings
      box(emit, unit, P(-s * 0.22, -s * 0.18, -s * 0.02), { s * 0.06, s * 0.52, s * 0.50 }, C(acc, 0.8), yaw)
      box(emit, unit, P( s * 0.22, -s * 0.18, -s * 0.02), { s * 0.06, s * 0.52, s * 0.50 }, C(acc, 0.8), yaw)
    else
      local wr = flap * 0.6
      box(emit, unit, P(-s * 0.45, s * 0.05, 0), { s * 0.7, s * 0.05, s * 0.55 }, C(acc, 0.85), yaw, wr)
      box(emit, unit, P( s * 0.45, s * 0.05, 0), { s * 0.7, s * 0.05, s * 0.55 }, C(acc, 0.85), yaw, -wr)
    end
    box(emit, unit, P(-s * 0.08, s * 0.1, s * 0.28), { s * 0.08, s * 0.08, s * 0.08 }, C(eye), yaw)
    box(emit, unit, P( s * 0.08, s * 0.1, s * 0.28), { s * 0.08, s * 0.08, s * 0.08 }, C(eye), yaw)
  elseif id == "puffball" then
    -- soft overlapping spheres, not a cream cube
    local sph = sphere or sphere_mesh(unit)
    local st = stretch or 1
    box(emit, sph, P(0, 0, 0), { s * 0.98, s * 0.90 * st, s * 0.98 }, C(body), yaw)
    box(emit, sph, P(-s * 0.28, -s * 0.06, s * 0.08), { s * 0.58, s * 0.55 * st, s * 0.58 }, C(body), yaw)
    box(emit, sph, P( s * 0.28, -s * 0.06, s * 0.08), { s * 0.58, s * 0.55 * st, s * 0.58 }, C(body), yaw)
    box(emit, sph, P(0, s * 0.12, -s * 0.22), { s * 0.62, s * 0.58 * st, s * 0.62 }, C(body), yaw)
    -- pink ear tufts sitting on the round body
    box(emit, sph, P(-s * 0.26, s * 0.62, s * 0.04), { s * 0.22, s * 0.30, s * 0.20 }, C(acc), yaw)
    box(emit, sph, P( s * 0.26, s * 0.62, s * 0.04), { s * 0.22, s * 0.30, s * 0.20 }, C(acc), yaw)
    -- face and little feet, so it isn't a bare sphere
    box(emit, unit, P(-s * 0.14, s * 0.10, s * 0.62), { s * 0.09, s * 0.11, s * 0.09 }, C(eye), yaw)
    box(emit, unit, P( s * 0.14, s * 0.10, s * 0.62), { s * 0.09, s * 0.11, s * 0.09 }, C(eye), yaw)
    box(emit, sph, P(0, -s * 0.02, s * 0.70), { s * 0.10, s * 0.08, s * 0.08 }, C(acc), yaw)
    box(emit, sph, P(-s * 0.22, -s * 0.52, s * 0.18), { s * 0.20, s * 0.16, s * 0.22 }, C(acc), yaw)
    box(emit, sph, P( s * 0.22, -s * 0.52, s * 0.18), { s * 0.20, s * 0.16, s * 0.22 }, C(acc), yaw)
  elseif id == "shell_crab" then
    box(emit, unit, P(0, 0, 0), { s * 0.7, s * 0.28, s * 0.55 }, C(body), yaw)
    box(emit, unit, P(0, s * 0.28, 0), { s * 0.85, s * 0.38, s * 0.7 }, C(acc), yaw)
    box(emit, unit, P(-s * 0.55, 0, s * 0.35), { s * 0.28, s * 0.16, s * 0.32 }, C(body), yaw)
    box(emit, unit, P( s * 0.55, 0, s * 0.35), { s * 0.28, s * 0.16, s * 0.32 }, C(body), yaw)
    box(emit, unit, P(-s * 0.16, s * 0.42, s * 0.28), { s * 0.08, s * 0.22, s * 0.08 }, C(body), yaw)
    box(emit, unit, P( s * 0.16, s * 0.42, s * 0.28), { s * 0.08, s * 0.22, s * 0.08 }, C(body), yaw)
    box(emit, unit, P(-s * 0.16, s * 0.55, s * 0.28), { s * 0.10, s * 0.10, s * 0.10 }, C(eye), yaw)
    box(emit, unit, P( s * 0.16, s * 0.55, s * 0.28), { s * 0.10, s * 0.10, s * 0.10 }, C(eye), yaw)
  elseif id == "float_jelly" then
    box(emit, unit, P(0, 0, 0), { s * 0.75, s * 0.45, s * 0.75 }, C(body, 0.72), yaw)
    box(emit, unit, P(0, s * 0.15, 0), { s * 0.5, s * 0.22, s * 0.5 }, C(acc, 0.8), yaw)
    for i = -2, 2 do
      box(emit, unit, P(i * s * 0.14, -s * 0.45, (i % 2) * s * 0.08),
        { s * 0.07, s * 0.55, s * 0.07 }, C(acc, 0.55), yaw)
    end
  elseif id == "dust_fox" then
    box(emit, unit, P(0, 0, 0), { s * 0.42, s * 0.38 * stretch, s * 0.75 }, C(body), yaw)
    box(emit, unit, P(0, s * 0.18, s * 0.48), { s * 0.38, s * 0.32, s * 0.32 }, C(body), yaw)
    box(emit, unit, P(0, s * 0.08, s * 0.72), { s * 0.18, s * 0.14, s * 0.28 }, C(acc), yaw)
    box(emit, unit, P(-s * 0.16, s * 0.48, s * 0.40), { s * 0.10, s * 0.28, s * 0.12 }, C(acc), yaw)
    box(emit, unit, P( s * 0.16, s * 0.48, s * 0.40), { s * 0.10, s * 0.28, s * 0.12 }, C(acc), yaw)
    box(emit, unit, P(0, s * 0.12, -s * 0.58), { s * 0.16, s * 0.16, s * 0.5 }, C(acc), yaw)
    box(emit, unit, P(-s * 0.16, -s * 0.32, s * 0.22), { s * 0.10, s * 0.28, s * 0.10 }, C(body), yaw)
    box(emit, unit, P( s * 0.16, -s * 0.32, s * 0.22), { s * 0.10, s * 0.28, s * 0.10 }, C(body), yaw)
    box(emit, unit, P(-s * 0.16, -s * 0.32, -s * 0.22), { s * 0.10, s * 0.28, s * 0.10 }, C(body), yaw)
    box(emit, unit, P( s * 0.16, -s * 0.32, -s * 0.22), { s * 0.10, s * 0.28, s * 0.10 }, C(body), yaw)
    box(emit, unit, P(-s * 0.08, s * 0.22, s * 0.58), { s * 0.07, s * 0.07, s * 0.07 }, C(eye), yaw)
    box(emit, unit, P( s * 0.08, s * 0.22, s * 0.58), { s * 0.07, s * 0.07, s * 0.07 }, C(eye), yaw)
  elseif id == "moss_hopper" then
    box(emit, unit, P(0, 0, 0), { s * 0.7, s * 0.5 * stretch, s * 0.6 }, C(body), yaw)
    box(emit, unit, P(-s * 0.18, s * 0.32, s * 0.18), { s * 0.18, s * 0.16, s * 0.18 }, C(eye), yaw)
    box(emit, unit, P( s * 0.18, s * 0.32, s * 0.18), { s * 0.18, s * 0.16, s * 0.18 }, C(eye), yaw)
    box(emit, unit, P(-s * 0.32, -s * 0.15, -s * 0.15), { s * 0.14, s * 0.14, s * 0.55 }, C(acc), yaw)
    box(emit, unit, P( s * 0.32, -s * 0.15, -s * 0.15), { s * 0.14, s * 0.14, s * 0.55 }, C(acc), yaw)
    box(emit, unit, P(-s * 0.18, -s * 0.32, s * 0.25), { s * 0.10, s * 0.16, s * 0.16 }, C(acc), yaw)
    box(emit, unit, P( s * 0.18, -s * 0.32, s * 0.25), { s * 0.10, s * 0.16, s * 0.16 }, C(acc), yaw)
  elseif id == "ember_newt" then
    -- lizard silhouette: long body, raised head, four planted legs, glowing tapering tail
    local st = stretch or 1
    box(emit, unit, P(0, 0, 0), { s * 0.36, s * 0.30 * st, s * 1.05 }, C(body), yaw)
    box(emit, unit, P(0, s * 0.14, s * 0.58), { s * 0.32, s * 0.28, s * 0.36 }, C(body), yaw)
    box(emit, unit, P(0, s * 0.08, s * 0.82), { s * 0.20, s * 0.16, s * 0.28 }, C(body), yaw) -- snout
    box(emit, unit, P(0, s * 0.06, -s * 0.70), { s * 0.20, s * 0.16, s * 0.55 }, C(acc), yaw)
    box(emit, unit, P(0, s * 0.08, -s * 1.05), { s * 0.12, s * 0.12, s * 0.32 }, C(acc), yaw)
    box(emit, unit, P(0, s * 0.08, -s * 1.28), { s * 0.08, s * 0.08, s * 0.20 }, C(acc), yaw)
    -- legs out and down, with small feet
    box(emit, unit, P(-s * 0.22, -s * 0.22, s * 0.28), { s * 0.12, s * 0.28, s * 0.12 }, C(body), yaw)
    box(emit, unit, P( s * 0.22, -s * 0.22, s * 0.28), { s * 0.12, s * 0.28, s * 0.12 }, C(body), yaw)
    box(emit, unit, P(-s * 0.22, -s * 0.22, -s * 0.28), { s * 0.12, s * 0.28, s * 0.12 }, C(body), yaw)
    box(emit, unit, P( s * 0.22, -s * 0.22, -s * 0.28), { s * 0.12, s * 0.28, s * 0.12 }, C(body), yaw)
    box(emit, unit, P(-s * 0.22, -s * 0.38, s * 0.36), { s * 0.14, s * 0.08, s * 0.20 }, C(body), yaw)
    box(emit, unit, P( s * 0.22, -s * 0.38, s * 0.36), { s * 0.14, s * 0.08, s * 0.20 }, C(body), yaw)
    box(emit, unit, P(-s * 0.22, -s * 0.38, -s * 0.20), { s * 0.14, s * 0.08, s * 0.20 }, C(body), yaw)
    box(emit, unit, P( s * 0.22, -s * 0.38, -s * 0.20), { s * 0.14, s * 0.08, s * 0.20 }, C(body), yaw)
    box(emit, unit, P(-s * 0.10, s * 0.22, s * 0.68), { s * 0.08, s * 0.08, s * 0.08 }, C(eye), yaw)
    box(emit, unit, P( s * 0.10, s * 0.22, s * 0.68), { s * 0.08, s * 0.08, s * 0.08 }, C(eye), yaw)
  else -- glass_wisp and fallback
    box(emit, unit, P(0, 0, 0), { s * 0.28, s * 0.7 * stretch, s * 0.28 }, C(body, 0.7), yaw)
    box(emit, unit, P(0, s * 0.25, 0), { s * 0.38, s * 0.38, s * 0.38 }, C(acc, 0.75), yaw)
    local wr = flap * 0.5
    box(emit, unit, P(-s * 0.35, 0, 0), { s * 0.4, s * 0.05, s * 0.4 }, C(acc, 0.55), yaw, wr)
    box(emit, unit, P( s * 0.35, 0, 0), { s * 0.4, s * 0.05, s * 0.4 }, C(acc, 0.55), yaw, -wr)
    box(emit, unit, P(0, s * 0.28, s * 0.18), { s * 0.08, s * 0.08, s * 0.08 }, C(eye), yaw)
  end
  if id == "glow_moth" or id == "float_jelly" or id == "glass_wisp" or id == "ember_newt" then
    local pulse = 0.45 + 0.25 * sm.sin((tick or 0) * 0.08 + (pet.id or 1))
    -- hide: almost no glow; a sulking moth shouldn't still shine
    local g = (pet.ai == "hide" and 0.04 or 0.18) * pulse
    box(emit, unit, P(0, 0, 0), { s * 1.15, s * 1.15, s * 1.15 }, C(acc, g), yaw)
  end
end

function M.world_pos(host, pet)
  if pet.area == "annex" then
    return pet.ax or 0, pet.ay or 0, pet.az or 0, pet.ayaw or 0
  end
  return pet.x or 0, 0, pet.z or 0, pet.yaw or 0
end

function M.draw_one(emit, unit, host, pet, tick, sphere)
  local spec = pets.species(pet.species)
  if not spec then return 0 end
  -- hide/sleep lowering and dimming live in draw_species / gait_motion
  local x, y, z, yaw = M.world_pos(host, pet)
  if pet.perch == "helm" then
    y = 1.02
  else
    -- villa deck floor comes from the caller (y already floor-relative 0) or annex 0
    if pet.area == "villa" then
      local L = require("sim.layout").of(host)
      local d = pet.deck or 1
      if L.decks and L.decks[d] then y = L.decks[d].floor end
    end
  end
  draw_species(emit, unit, spec, pet, x, y, z, yaw, tick, sphere)
  return 1
end

function M.draw_home(v, A, host, d, tick, at)
  if not (host and host.home and host.home.pets) then return 0 end
  local n = 0
  local function emit(mesh, opt)
    local p = opt.pos
    opt.pos = at(d, p)
    opt.yaw = (d.yaw or 0) + (opt.yaw or 0)
    v:mesh(mesh, opt)
  end
  for pet in pets.each(host) do
    if pet.area ~= "annex" then
      n = n + M.draw_one(emit, A.unit, host, pet, tick, A.sphere)
    end
  end
  return n
end

function M.draw_annex(v, A, host, emit, tick)
  if not (host and host.home and host.home.pets) then return 0 end
  local n = 0
  local function wrap(mesh, opt)
    emit(mesh, opt)
  end
  for pet in pets.each(host) do
    if pet.area == "annex" then
      n = n + M.draw_one(wrap, A.unit, host, pet, tick, A.sphere)
    end
  end
  return n
end

return M
