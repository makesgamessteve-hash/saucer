-- SPDX-License-Identifier: MIT
-- add-station-settings: drawing a sector's setting (sim/settings.lua). Render only, nothing saved.
-- The bodies are sky meshes: they ride with the eye (like the stars and the nebulae) so a world kilometres across
-- costs one draw and never clips; each globe is a lathe of bands shaded toward the system's star, so its day side,
-- terminator and night side read without lighting. Rings come in two halves, the far half behind the globe and
-- the near half in front. Belts, Trojan clusters, ring particles and debris are real rocks round the station
-- (one shared low-poly mesh, culled by distance), so you fly through them. Fog tints the air of a nebula lane, a
-- comet's coma or a hot Jupiter's haze. Cheap enough for the web build: a handful of sky draws plus <= 120 rocks.
-- add-aspects: a plane system's aspect tints all of it (sim/settings.lua M.tint) and adds its going-on (M.aura).
local settings = require("sim.settings")
local spr = require("view.sprites")
local sm = saucer.math
local M = {}

M.BANDS = 14       -- shading bands of a globe
M.SEG = 32
M.ROCK_DRAW = 3200 -- m: rocks farther from the eye than this are not drawn (the fog has them)

local meshes = {}
local function mesh(key, build)
  if not meshes[key] then meshes[key] = saucer.mesh.build({ parts = build() }) end
  return meshes[key]
end
M.mesh = mesh

local function mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end

-- the light a band of a globe gets: theta from the lit pole (0) to the night pole (pi) -> 0..1
function M.band_light(theta)
  local c = sm.cos(theta)
  if c <= 0 then return 0 end
  return c ^ 0.7
end

-- a unit globe, its lit pole on local +y: -> the parts
function M.globe_parts(color, night, craters)
  night = night or { color[1] * 0.04, color[2] * 0.04, color[3] * 0.07 }
  local parts = {}
  for k = 0, M.BANDS - 1 do
    local t0, t1 = sm.pi * k / M.BANDS, sm.pi * (k + 1) / M.BANDS
    local l = M.band_light((t0 + t1) / 2)
    local c = mix(night, color, 0.06 + 0.94 * l)
    -- a moon's bands alternate a touch, as maria and highlands
    if craters and k % 3 == 1 then c = { c[1] * 0.86, c[2] * 0.86, c[3] * 0.86 } end
    parts[#parts + 1] = { kind = "lathe", seg = M.SEG, open = true, color = c,
                          points = { sm.sin(t0), sm.cos(t0), sm.sin(t1), sm.cos(t1) } }
  end
  return parts
end

-- a flat ring (local xz plane) from rin to rout: half = "near" keeps azimuth 0 (+z), "far" keeps azimuth pi
function M.ring_parts(rin, rout, color, half)
  local gap = half == "near" and { sm.pi, sm.pi / 2 } or { 0, sm.pi / 2 }
  return {
    { kind = "lathe", seg = 48, open = true, color = color, gap = gap, points = { rin, 0, rout, 0 } },
    { kind = "lathe", seg = 48, open = true, color = color, gap = gap, points = { rout, 0, rin, 0 } },
  }
end

-- the pose that turns local +y toward unit direction d
function M.up_to(d)
  local p = sm.acos and sm.acos(math.max(-1, math.min(1, d[2]))) or (sm.pi / 2 - sm.atan2(d[2], sm.sqrt(d[1] * d[1] + d[3] * d[3])))
  return sm.atan2(-d[1], -d[3]), p
end
-- the pose that turns local +z toward the eye from a body in direction d, tilted by pitch
function M.face_eye(d) return sm.atan2(-d[1], -d[3]) end

-- a part list moved, turned and scaled as a whole (sky meshes are drawn round the eye, their translation dropped
-- by the renderer, so a body's offset, its turn toward the star and its size are baked into its own mesh)
function M.place(parts, pos, yaw, pitch, roll, scale)
  local out = {}
  for _, p in ipairs(parts) do
    local q = {}
    for k, x in pairs(p) do q[k] = x end
    q.pos, q.yaw, q.pitch, q.roll, q.scale = pos, yaw, pitch, roll, { scale, scale, scale }
    out[#out + 1] = q
  end
  return out
end

-- one sky globe (with its rings and atmosphere); key names this body's meshes -> draws
function M.globe(v, A, eye, b, star, key)
  local D = settings.SKY_DIST
  local pos = { b.dir[1] * D, b.dir[2] * D, b.dir[3] * D }
  local n = 0
  local rings = b.rings or {}
  local ry, rp, rr = M.face_eye(b.dir), b.tilt or 0.3, b.bank or 0
  local function ring(i, r, half)
    local m = mesh(key .. ":ring" .. half .. i, function() return M.place(M.ring_parts(r[1], r[2], r[3], half), pos, ry, rp, rr, b.size) end)
    v:mesh(m, { pos = eye, sky = true, ghost = true, tint = { 1, 1, 1, r[4] or 0.7 } })
    n = n + 1
  end
  for i, r in ipairs(rings) do ring(i, r, "far") end
  if b.atmo and not b.ice then
    local am = mesh(key .. ":atmo", function()
      return M.place({ { kind = "sphere", c = { 0, 0, 0 }, r = 1, h = 1, seg = 24, rings = 12, color = { 1, 1, 1 } } }, pos, 0, 0, 0, b.size * 1.045)
    end)
    v:mesh(am, { pos = eye, sky = true, ghost = true, tint = { b.atmo[1], b.atmo[2], b.atmo[3], 0.35 } })
    n = n + 1
  end
  local dark = (star.size or 1) <= 0
  -- no star: the rogue world's ice catches only starlight, from high above, so a dim crescent shows its shape
  local gy, gp = M.up_to(dark and settings.norm({ b.dir[3] * 0.6, 1, -b.dir[1] * 0.6 }) or star.dir)
  local gm = mesh(key .. ":globe", function() return M.place(M.globe_parts(b.color, b.night, b.craters), pos, gy, gp, 0, b.size) end)
  local k = dark and 0.8 or 1
  v:mesh(gm, { pos = eye, sky = true, tint = { k, k, k, 1 } })
  n = n + 1
  if b.glow and A.tex and A.tex.glow then
    local c = b.atmo or { 1, 0.6, 0.3 }
    spr.light(v, A, { eye[1] + pos[1], eye[2] + pos[2], eye[3] + pos[3] }, b.size * 2.6, { tint = { c[1], c[2], c[3], b.glow }, sky = true })
    n = n + 1
  end
  for i, r in ipairs(rings) do ring(i, r, "near") end
  return n
end

-- add-aspects: an aspect's going-on, a slow moving shape in the sky in its tint (render only, no state):
-- flare (Ember: the star swells and spits), dust (Stone: a lane of dull glows), lens (Weight: a ring of light bent
-- round the main world), hush (lights going out one by one), aurora (Frost: curtains waving over the worlds),
-- beams (Prism: lighthouse spokes sweeping), lattice (Abstract: two polygons turning against each other), storm
-- (Tide: bands crossing the sky), pods (Verdant: green pods drifting). t = seconds. -> draws
M.AURA_DIST = 1200
function M.aura(v, A, eye, set, star, t)
  local a = set.aspect
  if not (a and A.tex and A.tex.glow) then return 0 end
  t = t or 0
  local n, s, c = 0, a.s, a.tint
  local md, sd = set.main, (star and star.dir) or set.main
  local side = settings.norm({ md[3], 0, -md[1] })
  local up = { 0, 1, 0 }
  local D = M.AURA_DIST
  local function at(dir, dist) return { eye[1] + dir[1] * dist, eye[2] + dir[2] * dist, eye[3] + dir[3] * dist } end
  local function off(base, x, y) return settings.norm({ base[1] + side[1] * x + up[1] * y, base[2] + up[2] * y, base[3] + side[3] * x + up[3] * y }) end
  local function glow(pos, size, col, al) spr.light(v, A, pos, size, { tint = { col[1], col[2], col[3], al * s }, sky = true }) n = n + 1 end
  local function spark(pos, size, col, al) spr.spark(v, A, pos, size, { tint = { col[1], col[2], col[3], al * s }, sky = true }) n = n + 1 end
  local kind = a.aura
  if kind == "flare" then
    local p = at(sd, D * 1.3)
    glow(p, 1100 * (1 + 0.12 * sm.sin(t * 0.7)), c, 0.55)
    for i = 1, 6 do
      local ph = (t * 0.08 + i / 6) % 1
      glow(at(off(sd, sm.sin(i * 2.1) * ph * 0.5, sm.cos(i * 2.1) * ph * 0.5), D * 1.3), 140, { 1, 0.5, 0.2 }, 0.8 * (1 - ph))
    end
  elseif kind == "dust" then
    for i = -5, 5 do glow(at(off(md, i * 0.16, 0.12 + 0.02 * sm.sin(i + t * 0.05)), D), 260, c, 0.35) end
  elseif kind == "lens" then
    local b = set.bodies[1] and set.bodies[1].dir or md
    for i = 0, 11 do
      local ang = i / 12 * sm.tau + t * 0.05
      spark(at(off(b, sm.cos(ang) * 0.32, sm.sin(ang) * 0.32), D), 70, c, 0.9)
    end
    glow(at(b, D), 520, c, 0.25)
  elseif kind == "hush" then
    for i = 0, 9 do
      local on = ((t * 0.25 + i * 0.37) % 4) < 2.6 - i * 0.2
      if on then spark(at(off(md, -0.9 + i * 0.2, 0.25), D), 26, { 0.9, 0.85, 0.7 }, 0.9) end
    end
  elseif kind == "aurora" then
    for row = 0, 2 do
      for i = -6, 6 do
        local y = 0.42 + row * 0.1 + 0.06 * sm.sin(i * 0.7 + t * 0.4 + row)
        local col = row == 0 and { 0.4, 1, 0.7 } or (row == 1 and c or { 0.6, 0.6, 1 })
        glow(at(off(md, i * 0.14, y), D), 300, col, 0.42 - row * 0.1)
      end
    end
  elseif kind == "beams" then
    local hues = { { 1, 0.5, 0.6 }, { 0.6, 0.8, 1 }, { 0.8, 1, 0.6 } }
    for k = 0, 2 do
      local ang = t * 0.2 + k * sm.tau / 3
      for j = 1, 10 do
        spark(at(off(md, sm.cos(ang) * j * 0.07, 0.15 + sm.sin(ang) * j * 0.07), D), 60 - j * 3, hues[k + 1], 0.95 - j * 0.06)
      end
    end
    glow(at(off(md, 0, 0.15), D), 260, c, 0.6)
  elseif kind == "lattice" then
    for ring = 1, 2 do
      local sides = ring == 1 and 6 or 3
      local r = ring == 1 and 0.34 or 0.2
      local turn = (ring == 1 and 1 or -1) * t * 0.06
      for i = 0, sides - 1 do
        for f = 0, 3 do
          local a0, a1 = turn + i / sides * sm.tau, turn + (i + 1) / sides * sm.tau
          local u = f / 4
          local x = sm.cos(a0) * (1 - u) + sm.cos(a1) * u
          local y = sm.sin(a0) * (1 - u) + sm.sin(a1) * u
          spark(at(off(md, x * r, 0.3 + y * r), D), 40, c, 0.85)
        end
      end
    end
  elseif kind == "storm" then
    for b = 0, 2 do
      for i = 0, 7 do
        local x = ((i / 8 + t * 0.01 * (b + 1)) % 1) * 2 - 1
        glow(at(off(md, x * 1.1, -0.05 + b * 0.12), D), 420, b == 1 and c or { 0.55, 0.62, 0.75 }, 0.3)
      end
    end
  elseif kind == "pods" then
    for i = 0, 13 do
      local ph = (t * 0.015 + i * 0.071) % 1
      spark(at(off(md, -1 + ph * 2, -0.2 + ((i * 0.37) % 1) * 0.7 + 0.04 * sm.sin(t * 0.3 + i)), D), 34, c, 0.9)
    end
  end
  return n
end

-- the whole sky of a setting (drawn with the sky, before the world) -> draws
function M.sky(v, A, eye, set, star, t)
  local n = 0
  local D = settings.SKY_DIST
  local md = set.main
  if set.lane and A.tex then
    -- a nebula's dusty lane: glowing walls either side, a dark band between
    local side = { md[3], 0, -md[1] }
    for i, c in ipairs(set.lane) do
      local s = i == 1 and 1 or -1
      local tex = A.tex[i == 1 and "nebula" or "nebula_b"]
      if tex then
        v:billboard(tex, { eye[1] + (md[1] + side[1] * 0.55 * s) * 900, eye[2] + (md[2] + 0.25 * s) * 900,
                           eye[3] + (md[3] + side[3] * 0.55 * s) * 900 }, 1300,
                    { palette = A.pal and A.pal.base, tint = { c[1], c[2], c[3], 0.95 }, sky = true })
        n = n + 1
      end
    end
  end
  if set.band and A.stars then
    -- the belt seen edge-on: a band of grains across the sky
    local bm = mesh("band", function() return { { kind = "stars", count = 1800, r = 900, size = 2.6, seed = 11 } } end)
    v:mesh(bm, { pos = eye, yaw = set.yaw, scale = { 1, 0.06, 1 }, sky = true,
                 tint = { set.band[1], set.band[2], set.band[3], 1 } })
    n = n + 1
  end
  if set.disk then
    -- a young star's debris disk round the star itself
    local sd = star.dir
    local pos = { sd[1] * 1700, sd[2] * 1700, sd[3] * 1700 }
    local c = set.disk.color
    for _, half in ipairs({ "far", "near" }) do
      local m = mesh(set.key .. ":disk" .. half, function() return M.place(M.ring_parts(0.35, 1.0, c, half), pos, M.face_eye(sd), 0.28, 0.12, 820) end)
      v:mesh(m, { pos = eye, sky = true, ghost = true, tint = { 1, 1, 1, half == "far" and 0.45 or 0.6 } })
      n = n + 1
    end
  end
  for i, b in ipairs(set.bodies) do n = n + M.globe(v, A, eye, b, star, set.key .. ":" .. i) end
  if set.coma and A.tex and A.tex.glow then
    -- the comet: its nucleus ahead, the coma all round, the tail streaming away from the star
    local c = set.coma.color
    local side = settings.norm({ md[3], 0.15, -md[1] })
    local nd = settings.norm({ md[1] + side[1] * 0.35, md[2] + 0.05, md[3] + side[3] * 0.35 })
    local nuc = { eye[1] + nd[1] * D * 0.5, eye[2] + nd[2] * D * 0.5, eye[3] + nd[3] * D * 0.5 }
    spr.light(v, A, nuc, 1300, { tint = { c[1], c[2], c[3], 0.7 }, sky = true })
    spr.light(v, A, nuc, 420, { tint = { 0.9, 1, 0.95, 0.9 }, sky = true })
    spr.spark(v, A, nuc, 160, { tint = { 1, 1, 1, 1 }, sky = true })
    -- the tail streams away from the star, widening and fading
    local sd = star.dir
    for j = 1, set.coma.tail do
      local p = { nuc[1] - sd[1] * j * 110, nuc[2] - sd[2] * j * 110, nuc[3] - sd[3] * j * 110 }
      spr.light(v, A, p, 380 + j * 30, { tint = { c[1] * 0.8, c[2], c[3] * 1.05, math.max(0.12, 0.6 - j * 0.035) }, sky = true })
    end
    n = n + 2 + set.coma.tail
  end
  n = n + M.aura(v, A, eye, set, star, t)
  return n
end

-- the rocks round the station (world space, lit) -> draws
-- (a rock is a small banded globe shaded toward the star and drawn unlit, so its lit face reads against the
-- dark however little ambient there is; the bands are baked, so one mesh serves every rock)
M.ROCK_BANDS = 6
function M.rock_parts()
  local parts = {}
  for k = 0, M.ROCK_BANDS - 1 do
    local t0, t1 = sm.pi * k / M.ROCK_BANDS, sm.pi * (k + 1) / M.ROCK_BANDS
    local l = 0.1 + 0.9 * M.band_light((t0 + t1) / 2)
    parts[#parts + 1] = { kind = "lathe", seg = 7, open = true, color = { l, l, l },
                          points = { sm.sin(t0), sm.cos(t0), sm.sin(t1), sm.cos(t1) } }
  end
  return parts
end

function M.rocks(v, A, cam, set, star)
  local f = set.field
  if not f then return 0 end
  local rm = mesh("rock", M.rock_parts)
  local ry, rp = M.up_to(star and (star.size or 1) > 0 and star.dir or { 0, 1, 0 })
  local n = 0
  local e = cam.pos
  local lim = M.ROCK_DRAW * M.ROCK_DRAW
  local c = f.color
  for _, r in ipairs(f.rocks) do
    local dx, dy, dz = r.pos[1] - e[1], r.pos[2] - e[2], r.pos[3] - e[3]
    local d2 = dx * dx + dy * dy + dz * dz
    -- (rocks have no collision: one you fly into fades out rather than showing its inside)
    if d2 < lim and d2 > (r.r * 1.3) * (r.r * 1.3) then
      v:mesh(rm, { pos = r.pos, yaw = ry, pitch = rp, roll = r.yaw * 0.2, scale = { r.r, r.r * (0.6 + 0.1 * (r.pitch + 1)), r.r * 0.85 },
                   tint = { c[1] * 1.3, c[2] * 1.3, c[3] * 1.3, 1 }, unlit = true, noshadow = true })
      n = n + 1
    end
  end
  return n
end

-- the setting of the sector being drawn (nil before a sector exists)
function M.current(state)
  if not state.seed then return nil end
  return settings.of(state.seed, state.sector_id or 1)
end

-- the fog of a setting's air over the usual space fog { color, density } -> the fog table to use
function M.fog(set, base)
  if not set or not set.fog then return base end
  local f = {}
  for k, x in pairs(base) do f[k] = x end
  f.color = set.fog.color
  f.density = base.density * set.fog.k
  return f
end

return M
