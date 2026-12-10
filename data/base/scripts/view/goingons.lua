-- SPDX-License-Identifier: MIT
-- Going-ons, wonders and the Haven's light (endless plane Phase 6, OpenSpec add-wonders-coop). Render only, like
-- view/phenomena.lua: everything here is a pure function of the system (sim/goingons.lua), the clock and the eye.
-- No state, no collision, no harm. Billboards and a handful of shared meshes keep the draw count low.
local gon = require("sim.goingons")
local spr = require("view.sprites")
local vec = require("lib.vec")
local sm = saucer.math
local M = {}

local h01 = gon.h01
local cache = {}
local function meshes()
  if cache.rock then return cache end
  cache.rock = saucer.mesh.build({ parts = {
    { kind = "sphere", c = { 0, 0, 0 }, r = 1, h = 1, seg = 7, rings = 4, color = { 0.42, 0.38, 0.34 } },
    { kind = "ring", c = { 0, 0, 0 }, rin = 0.35, r = 0.55, h = 0.3, seg = 10, pos = { 0, 0, 0.9 }, pitch = math.pi / 2,
      color = { 1.0, 0.65, 0.3 }, emissive = 0.9 } } })
  cache.tug = saucer.mesh.build({ parts = {
    { kind = "box", min = { -0.5, -0.3, -1 }, max = { 0.5, 0.3, 1 }, color = { 0.55, 0.58, 0.62 } },
    { kind = "cylinder", c = { 0, 0, -1.2 }, r = 0.25, h = 0.3, seg = 8, pitch = math.pi / 2, color = { 0.4, 0.9, 1 },
      emissive = 1 } } })
  cache.eye = saucer.mesh.build({ parts = {
    { kind = "sphere", c = { 0, 0, 0 }, r = 1, h = 1, seg = 16, rings = 8, color = { 0.85, 0.82, 0.7 }, emissive = 0.2 },
    { kind = "ring", c = { 0, 0, 0 }, rin = 0.0, r = 0.42, h = 0.05, seg = 16, pos = { 0, 0, 0.97 }, pitch = math.pi / 2,
      color = { 0.95, 0.35, 0.1 }, emissive = 1 },
    { kind = "ring", c = { 0, 0, 0 }, rin = 0.0, r = 0.18, h = 0.06, seg = 12, pos = { 0, 0, 1.0 }, pitch = math.pi / 2,
      color = { 0.02, 0.02, 0.02 } } } })
  cache.sac = saucer.mesh.build({ parts = {
    { kind = "sphere", c = { 0, 0, 0 }, r = 1, h = 1, seg = 12, rings = 6, color = { 0.55, 0.85, 0.35 }, emissive = 0.8 } } })
  cache.slab = saucer.mesh.build({ parts = {
    { kind = "box", min = { -1, -0.08, -0.5 }, max = { 1, 0.08, 0.5 }, color = { 0.2, 0.16, 0.12 } } } })
  cache.globe = saucer.mesh.build({ parts = {
    { kind = "sphere", c = { 0, 0, 0 }, r = 1, h = 1, seg = 20, rings = 10, color = { 1, 1, 1 }, emissive = 0.9 } } })
  cache.hull = saucer.mesh.build({ parts = {
    { kind = "box", min = { -0.25, -0.2, -1 }, max = { 0.25, 0.2, 1 }, color = { 0.5, 0.55, 0.6 }, emissive = 0.3 },
    { kind = "cone", c = { 0, 0, 1 }, r = 0.25, r1 = 0, h = 0.6, seg = 6, pitch = math.pi / 2, color = { 0.5, 0.55, 0.6 } },
    { kind = "box", min = { -0.7, -0.05, -0.6 }, max = { 0.7, 0.05, -0.2 }, color = { 0.45, 0.5, 0.55 } } } })
  cache.ice = saucer.mesh.build({ parts = {
    { kind = "box", min = { -1, -0.12, -1 }, max = { 1, 0.12, 1 }, color = { 0.7, 0.88, 1.0 }, emissive = 0.7 } } })
  cache.crystal = saucer.mesh.build({ parts = {
    { kind = "cone", c = { 0, 0, 0 }, r = 0.5, r1 = 0, h = 1.6, seg = 6, color = { 0.8, 0.95, 1.0 }, emissive = 0.9 },
    { kind = "cone", c = { 0, 0, 0 }, r = 0.5, r1 = 0, h = 1.0, seg = 6, roll = math.pi, color = { 0.6, 0.8, 1.0 },
      emissive = 0.9 } } })
  cache.tower = saucer.mesh.build({ parts = {
    { kind = "cylinder", c = { 0, 0, 0 }, r = 0.12, h = 1, seg = 6, color = { 0.65, 0.65, 0.7 } },
    { kind = "sphere", c = { 0, 1.05, 0 }, r = 0.14, h = 1, seg = 8, rings = 4, color = { 1, 0.9, 0.6 }, emissive = 1 } } })
  cache.ring = spr.ring_mesh()
  return cache
end
M.meshes = meshes

local function P(c, x, y, z) return { c[1] + x, c[2] + y, c[3] + z } end

-- the parts of one going-on of kind k round centre c (radius r), seed sd, at time t, for the eye at `eye`:
-- -> { { form | mesh | ring, pos, size, tint, yaw, pitch, roll } ... }. Pure.
function M.pose(k, c, r, sd, t, eye)
  local out = {}
  local function bb(form, pos, size, tint) out[#out + 1] = { form = form, pos = pos, size = size, tint = tint } end
  local function mesh(name, pos, size, yaw, pitch, roll, tint)
    out[#out + 1] = { mesh = name, pos = pos, size = size, yaw = yaw or 0, pitch = pitch or 0, roll = roll or 0, tint = tint }
  end
  local R = r * 1.25
  local u = math.max(1, r / 400) -- sizes below are for a 400 m station; bigger hulls scale them up
  if k == "lava_tide" then
    -- a band of embers rolling round the station, brightest at its crest
    for i = 0, 23 do
      local a = i / 24 * sm.tau + t * 0.05
      local crest = 0.5 + 0.5 * sm.sin(a * 2 - t * 0.6)
      bb("flare", P(c, sm.cos(a) * R, -r * 0.3 + crest * r * 0.25, sm.sin(a) * R), (30 + 50 * crest) * u,
        { 1, 0.35 + 0.3 * crest, 0.1, 0.35 + 0.5 * crest })
    end
  elseif k == "tugs" then
    for i = 0, 3 do
      local a = i / 4 * sm.tau + t * 0.012 + h01(sd, i)
      local pos = P(c, sm.cos(a) * R * 1.3, r * (0.2 * sm.sin(a * 2)), sm.sin(a) * R * 1.3)
      mesh("tug", pos, 14 * u, sm.atan2(-sm.sin(a), sm.cos(a)))
      mesh("rock", { pos[1] - sm.sin(a) * -70 * u, pos[2], pos[3] + sm.cos(a) * -70 * u }, 45 * u, t * 0.05 + i, 0.3, 0)
      bb("streak", pos, 18 * u, { 0.4, 0.9, 1, 0.6 })
    end
  elseif k == "slow_clocks" then
    for i = 0, 11 do
      local a = i / 12 * sm.tau + t * (0.15 / (1 + i))
      bb("flare", P(c, sm.cos(a) * R, r * 0.55, sm.sin(a) * R), 34 * u, { 0.95, 0.85, 0.55, 0.75 })
    end
  elseif k == "lights_out" then
    local n = 16
    local b = h01(sd, 1) * sm.tau
    local on = math.floor(t / 1.5) % (n + 6)
    for i = 0, n - 1 do
      local d = R * (0.8 + i * 0.35)
      if i >= on or on >= n then
        bb("flare", P(c, sm.cos(b) * d, r * 0.1, sm.sin(b) * d), 40 * u, { 0.7, 0.8, 1, 0.8 })
      end
    end
  elseif k == "aurora" then
    for i = 0, 17 do
      local a = i / 18 * sm.tau * 0.6 + h01(sd, 2) * sm.tau
      local sway = sm.sin(t * 0.3 + i * 0.7) * r * 0.12
      local g = 0.5 + 0.5 * sm.sin(t * 0.5 + i * 0.4)
      bb("slit", P(c, sm.cos(a) * R + sway, r * 0.9, sm.sin(a) * R), r * 0.55, { 0.3, 1, 0.6 + 0.3 * g, 0.18 + 0.25 * g })
    end
  elseif k == "beams" then
    for i = 0, 2 do
      local a = t * 0.25 + i * sm.tau / 3
      local base = P(c, 0, r * 0.7, 0)
      for q = 1, 10 do
        local d = q * r * 0.35
        bb("streak", { base[1] + sm.cos(a) * d, base[2], base[3] + sm.sin(a) * d }, (26 + q * 6) * u,
          { 0.85, 0.95, 1, 0.55 * (1 - q / 11) })
      end
      bb("flare", base, 60 * u, { 0.9, 0.95, 1, 0.9 })
    end
  elseif k == "assemble" then
    local q = 0.5 + 0.5 * sm.sin(t * 0.2 + h01(sd, 3) * sm.tau)
    local cc = P(c, 0, r * 0.8, 0)
    for i = 0, 15 do
      local a = i / 16 * sm.tau + t * 0.04
      local scatter = (1 - q) * r * 0.9
      local pos = { cc[1] + sm.cos(a) * r * 0.5 + (h01(sd, i + 5) - 0.5) * scatter,
                    cc[2] + (h01(sd, i + 25) - 0.5) * scatter, cc[3] + sm.sin(a) * r * 0.5 + (h01(sd, i + 45) - 0.5) * scatter }
      mesh("crystal", pos, 22 * u, a + t * 0.3, 0, (1 - q) * 2)
    end
  elseif k == "storm_bands" then
    for band = 0, 2 do
      local y = r * (0.4 + 0.45 * band)
      local off = (t * (18 + 8 * band)) % (R * 2)
      for i = 0, 9 do
        local x = -R * 1.5 + ((i * R * 0.35 + off) % (R * 3))
        bb("streak", P(c, x, y, (band - 1) * r * 0.5), 60 * u, { 0.55, 0.65, 0.8, 0.35 })
      end
    end
  elseif k == "pods" then
    local b = h01(sd, 4) * sm.tau
    for i = 0, 9 do
      local q = ((t * 0.02 + i / 10) % 1)
      local d = R + q * r * 4
      local w = sm.sin(t * 0.4 + i) * r * 0.1
      mesh("sac", P(c, sm.cos(b) * d + w, r * 0.2 + sm.sin(i + t * 0.3) * 30, sm.sin(b) * d - w), (16 + 8 * h01(sd, i)) * u)
      bb("flare", P(c, sm.cos(b) * d + w, r * 0.2, sm.sin(b) * d - w), 30 * u, { 0.6, 1, 0.4, 0.35 * (1 - q) })
    end
  elseif k == "procession" then
    local b = h01(sd, 5) * sm.tau
    for i = 0, 11 do
      local q = ((t * 0.03 + i / 12) % 1)
      local d = r * 0.5 + q * r * 5
      bb("flare", P(c, sm.cos(b) * d, r * 0.15 + q * r * 0.6, sm.sin(b) * d), 36 * u, { 1, 0.9, 0.7, 0.8 * (1 - q) })
    end
  elseif k == "sacs" then
    for i = 0, 5 do
      local a = i / 6 * sm.tau + h01(sd, i)
      local br = 0.6 + 0.4 * sm.sin(t * 0.5 + i)
      mesh("sac", P(c, sm.cos(a) * r * 0.95, (h01(sd, i + 9) - 0.5) * r * 0.8, sm.sin(a) * r * 0.95), 30 * br * u)
    end
    for i = 0, 13 do
      local rise = (t * 6 * u + h01(sd, i + 20) * 400 * u) % (400 * u)
      local a = h01(sd, i + 40) * sm.tau
      bb("spark", P(c, sm.cos(a) * R, -r * 0.3 + rise, sm.sin(a) * R), 14 * u, { 0.7, 1, 0.5, 0.6 * (1 - rise / (400 * u)) })
    end
  elseif k == "shadows" then
    for i = 0, 3 do
      local a = i / 4 * sm.tau + h01(sd, i) + t * 0.01
      local pos = P(c, sm.cos(a) * R * 1.4, 0, sm.sin(a) * R * 1.4)
      local d = vec.dist(eye, pos)
      local al = math.max(0, math.min(1, (d - 500) / 700))
      if al > 0 then out[#out + 1] = { dark = true, pos = pos, size = r * 0.5, alpha = 0.65 * al } end
    end
  elseif k == "halos" then
    for i = 0, 3 do
      local q = ((t * 0.04 + i / 4) % 1)
      out[#out + 1] = { ring = true, pos = P(c, 0, r * 0.5 + q * r * 1.5, 0), size = r * (0.4 + 0.6 * q),
                        tint = { 1, 0.95, 0.7, 0.6 * (1 - q) } }
    end
  elseif k == "watchers" then
    for i = 0, 2 do
      local a = i / 3 * sm.tau + h01(sd, i + 3)
      local pos = P(c, sm.cos(a) * R * 1.1, r * 0.3, sm.sin(a) * R * 1.1)
      local look = vec.sub(eye, pos)
      local yaw = sm.atan2(look[1], look[3])
      local pitch = -sm.atan2(look[2], sm.sqrt(look[1] ^ 2 + look[3] ^ 2))
      local blink = (t + i * 3.7) % 9 < 0.25 and 0.15 or 1
      mesh("eye", pos, 40 * u, yaw, pitch, 0, { blink, blink, blink, 1 })
    end
  elseif k == "veil" then
    -- add-civ-cohorts: the Veil's curtains: nine upright rings, one per aspect hue, standing round the station and
    -- slowly turning, sparks drifting along them, and rings of colour rising through (over-bright, so the fog
    -- cannot grey them)
    local hues = M.VEIL_HUES
    local G = 1
    for i = 0, 8 do
      local a = i / 9 * sm.tau + t * 0.015
      local hue = hues[i + 1]
      local g = 0.6 + 0.4 * sm.sin(t * 0.3 + i * 0.7)
      local d = R * 1.5
      out[#out + 1] = { ring = true, pos = P(c, sm.cos(a) * d, r * 0.3, sm.sin(a) * d), size = r * (0.9 + 0.15 * sm.sin(i * 1.7)),
                        yaw = -a, pitch = math.pi / 2, tint = { hue[1] * G, hue[2] * G, hue[3] * G, 0.9 * g } }
      bb("flare", P(c, sm.cos(a) * d, r * (0.3 + 0.8 * sm.sin(t * 0.2 + i)), sm.sin(a) * d), r * 0.25,
        { hue[1], hue[2], hue[3], 0.8 })
    end
    for i = 0, 2 do
      local q = ((t * 0.03 + i / 3) % 1)
      local hue = hues[(i * 3 + math.floor(t * 0.1)) % #hues + 1]
      out[#out + 1] = { ring = true, pos = P(c, 0, -r * 0.5 + q * r * 2.5, 0), size = R * (1.6 + 0.4 * q), yaw = t * 0.05,
                        tint = { hue[1] * G, hue[2] * G, hue[3] * G, 0.95 * (1 - q) } }
    end
  elseif k == "double_orbit" then
    for i = 0, 9 do
      local a = i / 10 * sm.tau + t * 0.12
      bb("flare", P(c, sm.cos(a) * R, r * 0.35, sm.sin(a) * R), 30 * u, { 1, 0.4, 0.4, 0.8 })
      local b = i / 10 * sm.tau - t * 0.12
      bb("flare", P(c, sm.cos(b) * R * 0.85, r * 0.25, sm.sin(b) * R * 0.85), 30 * u, { 0.4, 0.6, 1, 0.8 })
    end
  end
  return out
end

-- the parts of a wonder (sim/goingons.lua M.wonder) at time t. Pure.
function M.wonder_pose(w, t, eye)
  local out = {}
  local c, s, sd, k = w.pos, w.size, w.seed, w.kind
  local function bb(form, pos, size, tint)
    -- a glow sits on the near side of what it lights, so the body does not hide it
    if eye then
      local d = vec.sub(eye, pos)
      local l = vec.len(d)
      if l > s then pos = vec.add(pos, vec.scale(d, s * 0.7 / l)) end
    end
    out[#out + 1] = { form = form, pos = pos, size = size, tint = tint }
  end
  local function mesh(name, pos, size, yaw, pitch, roll, tint)
    out[#out + 1] = { mesh = name, pos = pos, size = size, yaw = yaw or 0, pitch = pitch or 0, roll = roll or 0, tint = tint }
    -- a self-lit glaze over the body: the space fog swallows a lit surface kilometres off, a ghost glaze reads
    -- (add-civ-cohorts: over-bright in the wonder's hue, so the fog's grey cannot wash it out)
    local g = tint or M.HUE[k] or { 1, 1, 1, 1 }
    out[#out + 1] = { mesh = name, pos = pos, size = size * 1.01, yaw = yaw or 0, pitch = pitch or 0, roll = roll or 0, ghost = true,
                      tint = { g[1] * M.GLOW, g[2] * M.GLOW, g[3] * M.GLOW, tint and 0.7 or 0.45 } }
  end
  if k == "ember" then
    mesh("globe", c, s * 0.55, 0, 0, 0, { 1.6, 0.6, 0.2, 1 })
    bb("flare", c, s * 2.2, { 1, 0.5, 0.15, 0.8 })
    for i = 0, 5 do
      local a = i / 6 * sm.tau + t * 0.03
      mesh("slab", P(c, sm.cos(a) * s * 0.75, 0, sm.sin(a) * s * 0.75), s * 0.45, -a + math.pi / 2, 0,
        math.pi / 2 + 0.6 * sm.sin(t * 0.1 + i))
    end
  elseif k == "stone" then
    -- rocks on a glyph: a ring, a bar and two hooks, turning very slowly
    local yaw = t * 0.01
    local pts = {}
    for i = 0, 11 do local a = i / 12 * sm.tau pts[#pts + 1] = { sm.cos(a), sm.sin(a) } end
    for i = -2, 2 do pts[#pts + 1] = { i * 0.35, 0 } end
    pts[#pts + 1], pts[#pts + 2] = { 0.7, 0.7 }, { -0.7, -0.7 }
    for i, q in ipairs(pts) do
      local x, y = q[1] * s, q[2] * s
      local rp = { c[1] + sm.cos(yaw) * x, c[2] + y, c[3] + sm.sin(yaw) * x }
      mesh("rock", rp, s * (0.1 + 0.05 * h01(sd, i)), i + t * 0.02, i * 0.7, 0)
      out[#out + 1] = { form = "flare", pos = rp, size = s * 0.12, tint = { 1, 0.7, 0.35, 0.35 + 0.3 * sm.sin(t * 0.4 + i) ^ 2 } }
    end
  elseif k == "weight" then
    mesh("globe", c, s * 0.35, 0, 0, 0, { 0.02, 0.02, 0.03, 1 })
    out[#out + 1] = { ring = true, pos = c, size = s * 0.8, tint = { 1, 0.7, 0.35, 0.8 }, yaw = t * 0.2, pitch = 0.25 }
    out[#out + 1] = { ring = true, pos = c, size = s * 0.6, tint = { 1, 0.85, 0.5, 0.7 }, yaw = -t * 0.3, pitch = 0.2 }
    local top = P(c, 0, s * 1.3 + 15 * sm.sin(t * 0.3), 0)
    for q = 1, 8 do bb("spark", P(c, 0, s * 0.35 + (top[2] - c[2] - s * 0.35) * q / 9, 0), 14, { 0.8, 0.9, 1, 0.8 }) end
    mesh("tug", top, s * 0.2, t * 0.02)
    bb("flare", top, s * 0.3, { 0.6, 0.9, 1, 0.7 })
  elseif k == "hush" then
    mesh("tower", P(c, 0, -s * 0.5, 0), s, 0)
    local period = 6
    for i = 0, 2 do
      local q = ((t + i * period / 3) % period) / period
      out[#out + 1] = { ring = true, pos = P(c, 0, s * 0.55, 0), size = s * (0.2 + 2.2 * q), tint = { 0.6, 0.7, 1, 0.5 * (1 - q) } }
    end
    bb("flare", P(c, 0, s * 0.55, 0), s * 0.3 * (0.6 + 0.4 * sm.sin(t * 0.8)), { 0.7, 0.8, 1, 0.9 })
  elseif k == "frost" then
    mesh("ice", c, s * 1.2, h01(sd, 1) * sm.tau, 0.05, 0, { 0.7, 1.3, 1.8, 1 })
    for i = 0, 6 do
      local x, z = (h01(sd, i + 2) - 0.5) * s * 1.6, (h01(sd, i + 12) - 0.5) * s * 1.6
      mesh("hull", P(c, x, s * 0.05, z), s * (0.18 + 0.1 * h01(sd, i + 30)), h01(sd, i + 40) * sm.tau, 0.3 * (h01(sd, i) - 0.5),
        0.5 * (h01(sd, i + 50) - 0.5))
    end
    bb("flare", c, s * 1.5, { 0.45, 0.85, 1, 0.7 })
  elseif k == "prism" then
    mesh("crystal", c, s * 0.6, t * 0.04, 0, 0)
    for i = 0, 3 do
      local a = t * 0.2 + i * sm.tau / 4
      for q = 1, 12 do
        local d = q * s * 0.35
        bb("streak", P(c, sm.cos(a) * d, 0, sm.sin(a) * d), s * 0.12 + q * 5, { 0.85, 0.95, 1, 0.5 * (1 - q / 13) })
      end
    end
    bb("flare", c, s * 1.2, { 0.8, 0.9, 1, 0.6 })
  elseif k == "abstract" then
    mesh("globe", c, s * 0.3, 0, 0, 0, { 2, 1.5, 0.35, 1 })
    bb("flare", c, s * 0.9, { 1, 0.8, 0.3, 0.9 })
    for i = 1, 3 do
      local a = t * 0.12 / i + h01(sd, i) * sm.tau
      local rr = s * (0.5 + 0.35 * i)
      mesh("globe", P(c, sm.cos(a) * rr, 0, sm.sin(a) * rr), s * (0.07 + 0.03 * i), 0, 0, 0,
        ({ { 0.4, 0.7, 1, 1 }, { 1, 0.5, 0.4, 1 }, { 0.6, 1, 0.6, 1 } })[i])
      local oc = ({ { 0.4, 0.7, 1 }, { 1, 0.5, 0.4 }, { 0.6, 1, 0.6 } })[i]
      out[#out + 1] = { ring = true, pos = c, size = rr, tint = { oc[1] * M.GLOW, oc[2] * M.GLOW, oc[3] * M.GLOW, 0.75 } }
    end
  elseif k == "tide" then
    for i = 0, 2 do
      out[#out + 1] = { ring = true, pos = P(c, 0, -s * 0.1 * i, 0), size = s * (0.7 + 0.25 * i), yaw = t * (0.1 + 0.05 * i),
                        tint = { 0.55, 0.65, 0.8, 0.5 } }
    end
    for i = 0, 23 do
      local a = i / 24 * sm.tau + t * 0.15
      bb("streak", P(c, sm.cos(a) * s * 0.9, (h01(sd, i) - 0.5) * s * 0.3, sm.sin(a) * s * 0.9), 40, { 0.6, 0.7, 0.85, 0.5 })
    end
    for i = 0, 6 do
      local a = i / 7 * sm.tau
      mesh("tower", P(c, sm.cos(a) * s * 0.15, -s * 0.2, sm.sin(a) * s * 0.15), s * (0.25 + 0.2 * h01(sd, i)), 0)
    end
  elseif k == "verdant" then
    mesh("globe", c, s * 0.45, t * 0.01, 0, 0, { 0.3, 0.55, 0.25, 1 })
    for i = 0, 9 do
      local a = i / 10 * sm.tau
      mesh("tower", P(c, sm.cos(a) * s * 0.4, s * 0.25, sm.sin(a) * s * 0.4), s * 0.3, a, 0.4 * sm.cos(a), 0.4 * sm.sin(a))
    end
    local b = w.bearing or 0
    for i = 0, 11 do
      local q = ((t * 0.015 + i / 12) % 1)
      local d = s * 0.6 + q * s * 4
      mesh("sac", P(c, sm.sin(b + math.pi) * d, sm.sin(t * 0.3 + i) * 20, sm.cos(b + math.pi) * d), s * 0.04)
    end
  end
  -- every wonder wears two slow halos in its aspect's hue: rings read through the space fog kilometres off
  local hue = M.HUE[k] or { 1, 1, 1 }
  local G = M.GLOW
  out[#out + 1] = { ring = true, pos = c, size = s * 1.35, yaw = t * 0.03, pitch = 0.35 + 0.1 * sm.sin(t * 0.05),
                    tint = { hue[1] * G, hue[2] * G, hue[3] * G, 0.9 } }
  out[#out + 1] = { ring = true, pos = c, size = s * 1.7, yaw = -t * 0.02, pitch = -0.25, roll = 0.4,
                    tint = { hue[1] * G, hue[2] * G, hue[3] * G, 0.7 } }
  -- and a soft hue-tinted glow at its heart, on the near side
  bb("flare", c, s * 1.8, { hue[1], hue[2], hue[3], 0.75 })
  return out
end
-- the Veil's nine curtain colours: the aspect hues pushed to full saturation (a ring's tint is clamped, so an
-- over-bright pale hue would read white)
M.VEIL_HUES = { { 1, 0.35, 0.05 }, { 1, 0.75, 0.2 }, { 0.6, 0.2, 1 }, { 0.2, 0.45, 1 }, { 0.1, 1, 0.9 },
                { 0.3, 1, 0.2 }, { 1, 0.15, 0.6 }, { 0.15, 0.8, 1 }, { 1, 1, 0.3 } }
M.GLOW = 2.6 -- add-civ-cohorts: how far over white a wonder's glaze and halos go (the fog greys anything dimmer)
M.HUE = { ember = { 1, 0.5, 0.15 }, stone = { 1, 0.75, 0.45 }, weight = { 1, 0.8, 0.4 }, hush = { 0.6, 0.7, 1 },
          frost = { 0.6, 0.9, 1 }, prism = { 0.75, 0.55, 1 }, abstract = { 1, 0.75, 0.25 }, tide = { 0.5, 0.75, 1 },
          verdant = { 0.5, 1, 0.45 } }

local function draw_parts(v, A, parts, palette)
  local ms = meshes()
  local n = 0
  for _, o in ipairs(parts) do
    if o.mesh then
      v:mesh(ms[o.mesh], { pos = o.pos, scale = o.size, yaw = o.yaw or 0, pitch = o.pitch or 0, roll = o.roll or 0,
                           tint = o.tint, palette = palette, ghost = o.ghost })
    elseif o.dark then
      spr.shade(v, A, o.pos, o.size, o.alpha)
    elseif o.ring then
      v:mesh(ms.ring, { pos = o.pos, scale = o.size, yaw = o.yaw or 0, pitch = o.pitch or 0, roll = o.roll or 0, ghost = true,
                        tint = o.tint })
    else
      spr.draw(v, A, o.form, o.pos, o.size, { palette = palette, tint = o.tint })
    end
    n = n + 1
  end
  return n
end

-- the Haven's light: a green mast over the station with a slow halo of lamps round it and a ring on the approach
-- (white once its Relay beacon is lit) so a Haven reads as one from far off
function M.haven_pose(c, r, t, lit)
  local col = lit and { 1, 1, 1 } or { 0.35, 1, 0.55 }
  local out = {}
  local top = { c[1], c[2] + r * 0.9, c[3] }
  local pulse = 0.6 + 0.4 * sm.sin(t * 1.6)
  for q = 1, 6 do
    out[#out + 1] = { form = "streak", pos = { c[1], c[2] + r * 0.45 + r * 0.45 * q / 6, c[3] }, size = r * 0.05,
                      tint = { col[1], col[2], col[3], 0.8 } }
  end
  out[#out + 1] = { form = "flare", pos = top, size = r * 0.6 * pulse, tint = { col[1], col[2], col[3], 0.95 } }
  out[#out + 1] = { ring = true, pos = top, size = r * 0.25, yaw = t * 0.2, tint = { col[1], col[2], col[3], 0.8 } }
  out[#out + 1] = { ring = true, pos = { c[1], c[2], c[3] }, size = r * 1.35, yaw = -t * 0.05,
                    tint = { col[1], col[2], col[3], 0.35 } }
  for i = 0, 7 do
    local a = i / 8 * sm.tau + t * 0.08
    out[#out + 1] = { form = "flare", pos = { c[1] + sm.cos(a) * r * 1.35, c[2], c[3] + sm.sin(a) * r * 1.35 }, size = r * 0.1,
                      tint = { col[1], col[2], col[3], 0.9 } }
  end
  return out
end

-- draw the system's going-ons, its wonder and (at a Haven) the Haven's light -> how many parts drew
function M.draw(v, A, state, cam, t)
  if not state.sector or not state.sector.trader then return 0 end
  local L = require("sim.stationhull").for_trader(state, 1)
  local ext = L and L.info and L.info.extent
  local n = 0
  local sid = state.sector_id or 1
  for _, g in ipairs(gon.all(state)) do
    local c, r = gon.anchor(state, g, g.anchor == "station" and ext or nil)
    n = n + draw_parts(v, A, M.pose(g.kind, c, r, g.seed, t, cam.pos))
  end
  local w = gon.wonder(state)
  if w then n = n + draw_parts(v, A, M.wonder_pose(w, t, cam.pos)) end
  local haven = require("sim.haven")
  if sid ~= 1 and haven.is_haven(state.seed, sid) then
    local c, r = gon.anchor(state, { anchor = "station" }, ext)
    n = n + draw_parts(v, A, M.haven_pose(c, r, t, haven.lit(state, sid)))
  end
  M.last = n
  return n
end

return M
