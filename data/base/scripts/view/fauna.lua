-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F3 (design.md §10): the station's creatures and plants, drawn from a lit unit box and a
-- lit sphere (shaded by the room's lights) plus the emissive unit box and sphere for eyes, beaks and glow spots, so
-- nothing heavy is built. Every species has its own silhouette and colours so it reads at 480x270: legs, wings,
-- shells, tails, fringes, eyes. Gait, flapping, wagging, coiling and pulsing come from the tick only. Far creatures
-- drop their detail parts (LOD), the nearest are drawn first and a creature is drawn whole or not at all under the
-- per-viewport cap. Flora is render-only: it reacts to the eye (closes, curls, parts) and never touches the state.
local fauna = require("sim.fauna")
local ai = require("sim.faunaai")
local sm = saucer.math
local M = {}

M.CULL = { tiny = 30, small = 30, medium = 60, big = 120, giant = 400 }
M.DETAIL = { tiny = 8, small = 10, medium = 25, big = 60, giant = 1e9 } -- beyond: core parts only
M.FLORA_CULL = 60
M.CAP = 120         -- fauna draw calls per viewport
M.FLORA_CAP = 60
M.SWARM = 16        -- sprites or bodies per swarm

local lit = {}
-- the lit (shaded) unit box and unit sphere, built once
function M.meshes()
  if not lit.box then
    lit.box = saucer.mesh.build({ parts = { { kind = "box", min = { -0.5, -0.5, -0.5 }, max = { 0.5, 0.5, 0.5 },
                                              color = { 1, 1, 1 } } } })
    lit.sphere = saucer.mesh.build({ parts = { { kind = "sphere", c = { 0, 0, 0 }, r = 0.5, h = 0.5, seg = 12, rings = 6,
                                                 color = { 1, 1, 1 } } } })
  end
  return lit
end

local function mix(c, t, k)
  if not t then return c end
  return { c[1] * (1 - k) + c[1] * t[1] * k, c[2] * (1 - k) + c[2] * t[2] * k, c[3] * (1 - k) + c[3] * t[3] * k }
end

local function tinted(c, dim, a) return { c[1] * dim, c[2] * dim, c[3] * dim, a or 1 } end
local DARK = { 0.08, 0.07, 0.07 }
local WHITE = { 1, 1, 0.92 }

-- the parts of one creature at tick `tick` -> list of { mesh, pos, scale, tint, yaw, roll, pitch }
--   mesh: "body" (lit sphere) | "box" (lit box) | "glow" (emissive sphere) | "lamp" (emissive box) | "spark"
--   lod: core parts only (silhouette and eyes), for far creatures
function M.parts(c, sp, tick, family, lod)
  local out = {}
  local fam = family and fauna.catalog().families[family]
  local col = mix(sp.color or { 0.7, 0.7, 0.7 }, fam and fam.tint, 0.5)
  local acc = sp.accent or { 1, 1, 0.8 }
  local s = (c.scale or 1) * sp.size
  local yaw = c.yaw or 0
  local fx, fz = sm.sin(yaw), sm.cos(yaw)
  local t = (tick or 0) + (c.phase or 0)
  local hide = c.mode == "hide"
  local dim = hide and 0.45 or 1
  local x0, y0, z0 = c.pos[1], c.pos[2], c.pos[3]
  -- a local offset (right, up, forward) -> world
  local function at(r, u, f) return { x0 + fz * r + fx * f, y0 + u, z0 - fx * r + fz * f } end
  local function add(mesh, pos, scale, tint, roll, pitch, dyaw)
    out[#out + 1] = { mesh = mesh, pos = pos, scale = scale, tint = tint, yaw = yaw + (dyaw or 0), roll = roll,
                      pitch = pitch }
  end
  -- a detail part, dropped at a distance
  local function det(...) if not lod then add(...) end end
  -- a wing (or fin, or arm) of length len from the pivot (r, u, f), lifted by angle a; side -1 left, 1 right
  local function wing(mesh, side, r, u, f, a, len, thick, depth, tint, core)
    local cr, sr = sm.cos(a), sm.sin(a)
    local fn = core and add or det
    fn(mesh, at(r + side * cr * len / 2, u + sr * len / 2, f), { len, thick, depth }, tint, side * a)
    return r + side * cr * len, u + sr * len
  end
  local moving = not (c.mode == "idle" or c.mode == "hide" or c.mode == "block")
  local step = moving and sm.sin(t * 0.3) or 0
  local q = sp.quirk
  local body = tinted(col, dim)
  local shade = tinted(col, dim * 0.65)
  local light = { math.min(1, col[1] * 1.35 + 0.1) * dim, math.min(1, col[2] * 1.35 + 0.1) * dim,
                  math.min(1, col[3] * 1.35 + 0.1) * dim, 1 }
  local glow = tinted(acc, hide and 0.4 or 1)

  if q == "swarm" or q == "scatter" then
    -- lint motes / lantern moths: a cloud of glinting sprites, each blinking on its own beat
    local n = math.min(sp.swarm or 20, lod and 6 or M.SWARM)
    local spread = 1.2 * (c.mode == "flee" and 2 or 1) * (q == "scatter" and 2 or 1)
    for i = 1, n do
      local a = t * 0.03 * (1 + (i % 3) * 0.3) + i * 2.399
      local r = spread * (0.4 + ((i * 37) % 10) / 16)
      local blink = 0.6 + 0.4 * sm.sin(t * 0.15 + i * 1.7)
      local hue = (i % 3 == 0) and acc or col
      add("spark", { x0 + sm.cos(a) * r, y0 + sm.sin(a * 1.7) * spread * 0.4, z0 + sm.sin(a) * r },
          (q == "scatter" and 0.3 or 0.09) + sp.size, { hue[1] * blink, hue[2] * blink, hue[3] * blink, 0.95 })
    end
    return out
  end
  if q == "part" then
    -- a trunk shoal: little silver fish with a bright tail, swimming one way, splitting around the eye
    local n = lod and 6 or M.SWARM
    local spread = 3.5 * (c.mode == "flee" and 2 or 1)
    for i = 1, n do
      local a = t * 0.02 + i * 2.399
      local r = spread * (0.4 + ((i * 37) % 10) / 16)
      local p = { x0 + sm.cos(a) * r, y0 + sm.sin(a * 1.7) * spread * 0.3, z0 + sm.sin(a) * r }
      local wig = sm.sin(t * 0.5 + i) * 0.4
      out[#out + 1] = { mesh = "body", pos = p, scale = { 0.1, 0.16, 0.45 }, tint = body, yaw = a + sm.pi / 2 + wig * 0.3 }
      if not lod then
        out[#out + 1] = { mesh = "lamp", pos = { p[1] - sm.sin(a + sm.pi / 2) * 0.25, p[2], p[3] - sm.cos(a + sm.pi / 2) * 0.25 },
                          scale = { 0.03, 0.14, 0.12 }, tint = glow, yaw = a + sm.pi / 2 + wig }
      end
    end
    return out
  end
  if q == "coil" then
    -- a spire eel: a long banded body spiralling up the shaft, glowing spots along it, a big-jawed head
    local n = lod and 8 or 14
    local rr = 3 + s * 0.04
    local hx, hy, hz
    for i = 0, n - 1 do
      local k = i / (n - 1)
      local a = k * 5 + t * 0.004
      local seg = (1.0 + (1 - k) * 0.9) * (1 + 0.08 * sm.sin(t * 0.05 - i))
      local px, py, pz = x0 + sm.cos(a) * rr, y0 - (1 - k) * s * 0.45, z0 + sm.sin(a) * rr
      add("body", { px, py, pz }, { seg * 1.3, seg, seg * 1.3 }, (i % 2 == 0) and body or shade)
      if i % 2 == 1 then det("glow", { px - sm.sin(a) * seg * 0.55, py + seg * 0.2, pz + sm.cos(a) * seg * 0.55 }, seg * 0.3, glow) end
      hx, hy, hz = px, py, pz
    end
    -- the head, its lower jaw, two eyes
    local ha = 5 + t * 0.004
    local tx, tz = -sm.sin(ha), sm.cos(ha)
    add("body", { hx + tx * 1.4, hy + 0.5, hz + tz * 1.4 }, { 1.6, 1.3, 2.4 }, light, 0, 0, sm.atan2(tx, tz) - yaw)
    det("box", { hx + tx * 1.9, hy - 0.1 - 0.2 * math.abs(sm.sin(t * 0.03)), hz + tz * 1.9 }, { 1.0, 0.25, 1.6 }, shade, 0, 0,
        sm.atan2(tx, tz) - yaw)
    add("glow", { hx + tx * 2.2 + tz * 0.6, hy + 0.9, hz + tz * 2.2 - tx * 0.6 }, 0.45, glow)
    add("glow", { hx + tx * 2.2 - tz * 0.6, hy + 0.9, hz + tz * 2.2 + tx * 0.6 }, 0.45, glow)
    return out
  end
  if q == "glide" then
    -- a hangar ray: a flat body, wide flapping wings with bright tips, head fins, a whip tail, a spotted back
    local flap = sm.sin(t * 0.05) * 0.3
    add("body", at(0, 0, 0), { s * 0.3, s * 0.07, s * 0.45 }, body)
    local wl = s * 0.42
    -- (wings: the second part is the left wing, wide; the view spec checks the size of a giant here)
    local lx, ly = wing("box", -1, -s * 0.12, 0, 0, flap, wl, s * 0.025, s * 0.3, body, true)
    local rx, ry = wing("box", 1, s * 0.12, 0, 0, flap, wl, s * 0.025, s * 0.3, body, true)
    add("lamp", at(lx, ly, -s * 0.02), { s * 0.06, s * 0.03, s * 0.12 }, glow, -flap)
    add("lamp", at(rx, ry, -s * 0.02), { s * 0.06, s * 0.03, s * 0.12 }, glow, flap)
    add("box", at(0, 0, -s * 0.5), { s * 0.025, s * 0.025, s * 0.6 }, shade, 0, 0.1 * sm.sin(t * 0.03))
    det("box", at(-s * 0.09, -s * 0.01, s * 0.26), { s * 0.04, s * 0.03, s * 0.14 }, shade, 0.3)
    det("box", at(s * 0.09, -s * 0.01, s * 0.26), { s * 0.04, s * 0.03, s * 0.14 }, shade, -0.3)
    det("body", at(0, -s * 0.03, 0.02 * s), { s * 0.24, s * 0.04, s * 0.36 }, light)
    for i = 1, 3 do
      det("glow", at(-s * 0.05 * i, s * 0.035, -s * 0.06 * i + s * 0.1), s * 0.025, glow)
      det("glow", at(s * 0.05 * i, s * 0.035, -s * 0.06 * i + s * 0.1), s * 0.025, glow)
    end
    add("glow", at(-s * 0.07, s * 0.03, s * 0.2), s * 0.035, glow)
    add("glow", at(s * 0.07, s * 0.03, s * 0.2), s * 0.035, glow)
    return out
  end
  if q == "swim" then
    -- a hall leviathan: a long whale body that undulates, pectoral fins, a wide tail fluke, rows of lit portholes
    -- (a smooth spindle of overlapping segments, a glowing dorsal ridge and big portholes so it reads as one whale)
    local n = lod and 6 or 10
    local tail
    for i = 0, n - 1 do
      local k = i / (n - 1)
      local sway = sm.sin(t * 0.01 - k * 2) * s * 0.04 * k
      local w = s * (0.24 * (1 - k) ^ 0.6 + 0.045) * (i == 0 and 0.95 or 1)
      local f = s * (0.38 - k * 0.85)
      add("body", at(sway, -k * s * 0.03, f), { w, w * 0.8, s * 0.2 }, (i % 3 == 1) and shade or body)
      det("glow", at(sway - w * 0.5, -w * 0.05, f), s * 0.018, glow)
      det("glow", at(sway + w * 0.5, -w * 0.05, f), s * 0.018, glow)
      det("glow", at(sway, w * 0.4 - k * s * 0.03, f), s * 0.014, glow)
      tail = { sway, -k * s * 0.03, f }
    end
    det("body", at(0, -s * 0.06, s * 0.15), { s * 0.3, s * 0.08, s * 0.5 }, light)
    -- the head: a blunt brow, a pale jaw with a dark mouth line, big lit eyes, a tall dorsal fin (readable head-on)
    add("body", at(0, s * 0.02, s * 0.44), { s * 0.2, s * 0.15, s * 0.14 }, light)
    det("box", at(0, -s * 0.05, s * 0.478), { s * 0.1, s * 0.008, s * 0.01 }, { 0.03, 0.03, 0.05, 1 })
    add("box", at(0, s * 0.14, s * 0.06), { s * 0.012, s * 0.11, s * 0.14 }, shade, 0, -0.35)
    local fin = sm.sin(t * 0.012) * 0.25
    wing("box", -1, -s * 0.15, -s * 0.05, s * 0.12, -0.3 + fin, s * 0.3, s * 0.02, s * 0.12, shade, true)
    wing("box", 1, s * 0.15, -s * 0.05, s * 0.12, -0.3 + fin, s * 0.3, s * 0.02, s * 0.12, shade, true)
    add("box", at(tail[1], tail[2] + sm.sin(t * 0.01) * s * 0.03, tail[3] - s * 0.12), { s * 0.4, s * 0.015, s * 0.1 }, shade,
        0, 0.2 * sm.sin(t * 0.01))
    add("glow", at(-s * 0.085, s * 0.035, s * 0.465), s * 0.026, glow)
    add("glow", at(s * 0.085, s * 0.035, s * 0.465), s * 0.026, glow)
    return out
  end
  if q == "drift" then
    -- a bale drifter: a pulsing jelly bell with a glowing heart, a ring of rim lights and swaying tentacles
    local pulse = 1 + 0.08 * sm.sin(t * 0.03)
    add("body", at(0, 0, 0), { s * 0.8 * pulse, s * 0.55 / pulse, s * 0.8 * pulse }, tinted(col, dim, 0.85))
    add("glow", at(0, -s * 0.05, 0), s * 0.3, tinted(acc, hide and 0.3 or 0.7 + 0.3 * sm.sin(t * 0.03)))
    for i = 1, 6 do
      local a = i * 1.047
      local on = (math.floor(t / 10) % 6) + 1 == i and 1 or 0.6
      det("glow", at(sm.cos(a) * s * 0.38, -s * 0.12, sm.sin(a) * s * 0.38), s * 0.07, tinted(acc, on))
      local sw = 0.25 * sm.sin(t * 0.04 + i)
      add("box", at(sm.cos(a) * s * 0.22, -s * 0.5, sm.sin(a) * s * 0.22), { 0.12, s * 0.65, 0.12 }, shade, sw, sw * 0.5)
    end
    return out
  end
  if q == "ride" then
    -- a dome limpet: a ribbed cone shell, a ring of glowing breathing pores, a single eye at the tip
    local breathe = 1 + 0.05 * sm.sin(t * 0.06)
    add("body", at(0, s * 0.12, 0), { s * 1.0, s * 0.28, s * 1.0 }, body)
    add("body", at(0, s * 0.3, 0), { s * 0.68 * breathe, s * 0.26, s * 0.68 * breathe }, shade)
    add("body", at(0, s * 0.46, 0), { s * 0.36, s * 0.22, s * 0.36 }, light)
    add("glow", at(0, s * 0.6, s * 0.05), s * 0.12, glow)
    for i = 1, 6 do
      local a = i * 1.047 + t * 0.01
      det("glow", at(sm.cos(a) * s * 0.46, s * 0.1, sm.sin(a) * s * 0.46), s * 0.07, tinted(acc, 0.5 + 0.5 * sm.sin(t * 0.08 + i)))
    end
    return out
  end
  if q == "follow" then
    -- a vent gull: white body, grey wings with black tips, an orange beak, a fan tail, dark eyes
    local flap = sm.sin(t * 0.4) * 0.6
    add("body", at(0, 0, 0), { s * 0.28, s * 0.26, s * 0.55 }, body)
    add("body", at(0, s * 0.14, s * 0.27), s * 0.2, light)
    add("lamp", at(0, s * 0.12, s * 0.42), { s * 0.06, s * 0.05, s * 0.16 }, glow)
    local grey = tinted({ col[1] * 0.75, col[2] * 0.78, col[3] * 0.82 }, dim)
    local lx, ly = wing("box", -1, -s * 0.1, s * 0.05, 0, flap, s * 0.35, s * 0.04, s * 0.22, grey, true)
    local rx, ry = wing("box", 1, s * 0.1, s * 0.05, 0, flap, s * 0.35, s * 0.04, s * 0.22, grey, true)
    wing("box", -1, lx, ly, -s * 0.02, flap * 1.3, s * 0.18, s * 0.035, s * 0.16, tinted(DARK, 1), true)
    wing("box", 1, rx, ry, -s * 0.02, flap * 1.3, s * 0.18, s * 0.035, s * 0.16, tinted(DARK, 1), true)
    det("box", at(0, s * 0.02, -s * 0.34), { s * 0.2, s * 0.03, s * 0.16 }, light, 0, 0.15)
    det("glow", at(-s * 0.08, s * 0.18, s * 0.33), s * 0.04, tinted(DARK, 1))
    det("glow", at(s * 0.08, s * 0.18, s * 0.33), s * 0.04, tinted(DARK, 1))
    return out
  end
  if q == "flee" then
    -- a stilt wader: two long jointed legs, a plump body, an S neck, a long yellow beak, a glowing crest
    local leg = s * 0.55
    for side = -1, 1, 2 do
      local sw = step * 0.35 * side
      -- (thin lit legs read nearly black in the shade colour: the legs take the light tint, the feet the accent)
      add("box", at(side * 0.1 * s, leg * 0.25, sm.sin(sw) * leg * 0.25), { 0.04 * s, leg * 0.5, 0.04 * s }, light, 0, sw)
      add("box", at(side * 0.1 * s, leg * 0.75, 0), { 0.05 * s, leg * 0.5, 0.05 * s }, light, 0, -sw * 0.5)
      det("box", at(side * 0.1 * s, 0.02 * s, sm.sin(sw) * leg * 0.5 + 0.06 * s), { 0.1 * s, 0.02 * s, 0.14 * s }, glow)
    end
    add("body", at(0, leg + 0.1 * s, 0), { 0.32 * s, 0.24 * s, 0.45 * s }, light)
    det("box", at(0, leg + 0.12 * s, -0.25 * s), { 0.22 * s, 0.06 * s, 0.18 * s }, light, 0, 0.5)
    local bob = moving and 0.03 * s * sm.sin(t * 0.6) or 0
    add("body", at(0, leg + 0.28 * s, 0.17 * s), 0.09 * s, body)
    add("body", at(0, leg + 0.42 * s + bob, 0.13 * s), 0.08 * s, body)
    add("body", at(0, leg + 0.55 * s + bob, 0.18 * s), 0.11 * s, light)
    add("lamp", at(0, leg + 0.54 * s + bob, 0.33 * s), { 0.03 * s, 0.03 * s, 0.24 * s }, glow, 0, -0.15)
    det("glow", at(0, leg + 0.63 * s + bob, 0.15 * s), 0.05 * s, tinted({ 1, 0.4, 0.6 }, hide and 0.4 or 1))
    det("glow", at(-0.045 * s, leg + 0.57 * s + bob, 0.22 * s), 0.025 * s, tinted(DARK, 1))
    det("glow", at(0.045 * s, leg + 0.57 * s + bob, 0.22 * s), 0.025 * s, tinted(DARK, 1))
    return out
  end
  if q == "block" then
    -- a ledge sloth: a great slumped striped body, a pale masked face with dark eye patches, long arms with hooks
    local slump = c.mode == "block" and 0.8 or 1
    local breathe = 1 + 0.04 * sm.sin(t * 0.02)
    add("body", at(0, s * 0.3 * slump, 0), { s * 0.7 * breathe, s * 0.6 * slump * breathe, s * 0.55 }, body)
    for i = -1, 1 do det("box", at(i * s * 0.18, s * 0.55 * slump, -s * 0.05), { s * 0.06, s * 0.08, s * 0.5 }, shade) end
    add("body", at(0, s * 0.64 * slump, s * 0.2), { s * 0.3, s * 0.26, s * 0.24 }, light)
    add("body", at(-s * 0.06, s * 0.66 * slump, s * 0.31), s * 0.08, tinted(DARK, 1))
    add("body", at(s * 0.06, s * 0.66 * slump, s * 0.31), s * 0.08, tinted(DARK, 1))
    add("glow", at(-s * 0.06, s * 0.665 * slump, s * 0.35), s * 0.03, glow)
    add("glow", at(s * 0.06, s * 0.665 * slump, s * 0.35), s * 0.03, glow)
    det("body", at(0, s * 0.6 * slump, s * 0.34), s * 0.05, tinted(DARK, 1))
    local swing = sm.sin(t * 0.02) * 0.15
    for side = -1, 1, 2 do
      add("box", at(side * s * 0.38, s * 0.3, s * 0.12), { s * 0.11, s * 0.5, s * 0.11 }, shade, side * 0.15, swing * side)
      for k = -1, 1 do
        det("lamp", at(side * s * 0.4 + k * s * 0.035, s * 0.04, s * 0.2), { s * 0.02, s * 0.06, s * 0.08 }, glow, 0, 0.5)
      end
    end
    return out
  end
  if q == "nudge" then
    -- a mop hound: a shaggy ginger body under a swinging fringe, eyes peeking through, a black nose, a wagging tail
    local bob = 0.04 * s * math.abs(step)
    add("body", at(0, s * 0.42 + bob, 0), { s * 0.6, s * 0.5, s * 0.85 }, body)
    for i = 1, 4 do
      local fr, ff = (i % 2 == 0) and s * 0.2 or -s * 0.2, (i <= 2) and s * 0.25 or -s * 0.25
      add("box", at(fr, s * 0.1, ff), { s * 0.12, s * 0.2, s * 0.12 }, shade, 0, step * 0.4 * ((i % 2 == 0) and 1 or -1))
    end
    for i = 1, 8 do
      local a = i * 0.785
      local sw = 0.2 * sm.sin(t * 0.2 + i) + step * 0.15
      det("box", at(sm.cos(a) * s * 0.3, s * 0.25 + bob, sm.sin(a) * s * 0.4), { s * 0.08, s * 0.32, s * 0.08 },
          (i % 2 == 0) and light or shade, sw, sw)
    end
    add("body", at(0, s * 0.62 + bob, s * 0.38), { s * 0.38, s * 0.32, s * 0.3 }, light)
    det("box", at(0, s * 0.72 + bob, s * 0.5), { s * 0.4, s * 0.1, s * 0.1 }, shade, 0.1 * sm.sin(t * 0.1))
    add("glow", at(-s * 0.08, s * 0.66 + bob, s * 0.53), s * 0.06, tinted(WHITE, 1))
    add("glow", at(s * 0.08, s * 0.66 + bob, s * 0.53), s * 0.06, tinted(WHITE, 1))
    add("body", at(0, s * 0.56 + bob, s * 0.55), s * 0.1, tinted(DARK, 1))
    if c.mode == "approach" or c.mode == "follow" or c.mode == "nudge" then
      det("lamp", at(0, s * 0.47 + bob, s * 0.5), { s * 0.07, s * 0.02, s * 0.1 }, glow, 0, -0.3)
    end
    local wag = sm.sin(t * (moving and 0.5 or 0.15)) * 0.6
    add("box", at(sm.sin(wag) * s * 0.1, s * 0.6 + bob, -s * 0.45), { s * 0.08, s * 0.08, s * 0.3 }, light, 0, 0.6, wag)
    return out
  end
  if q == "perch" then
    -- a bulb snail: a soft foot, a glowing spiral shell (three whorls), two eye stalks that pull in when it hides
    local breathe = hide and 0.3 or 0.85 + 0.15 * sm.sin(t * 0.05)
    add("body", at(0, s * 0.12, s * 0.1), { s * 0.4, s * 0.22, s * 1.1 }, body)
    add("glow", at(0, s * 0.45, -s * 0.12), s * 0.55, tinted(acc, breathe))
    add("glow", at(s * 0.12, s * 0.6, -s * 0.02), s * 0.34, tinted(light, breathe))
    det("glow", at(s * 0.18, s * 0.7, s * 0.05), s * 0.17, tinted(acc, breathe))
    local stalk = hide and 0.05 or 0.25
    for side = -1, 1, 2 do
      det("box", at(side * s * 0.08, s * 0.2 + stalk * s * 0.5, s * 0.6), { s * 0.04, stalk * s, s * 0.04 }, body, side * 0.25)
      add("glow", at(side * s * (0.08 + stalk * 0.12), s * 0.22 + stalk * s, s * 0.6), s * 0.07, tinted(DARK, 1))
    end
    return out
  end
  if q == "flee_vent" then
    -- a pipe skitter: a flat beetle shell with a bright stripe, six scuttling legs, feelers, ember eyes
    add("body", at(0, s * 0.22, 0), { s * 0.6, s * 0.3, s * 0.95 }, body)
    add("lamp", at(0, s * 0.36, -s * 0.05), { s * 0.08, s * 0.03, s * 0.7 }, glow)
    add("body", at(0, s * 0.22, s * 0.5), { s * 0.38, s * 0.26, s * 0.32 }, shade)
    for i = -1, 1 do
      local ph = ((i % 2 == 0) and 1 or -1) * step
      det("box", at(-s * 0.42, s * 0.1, i * s * 0.28 + ph * 0.06 * s), { s * 0.4, s * 0.05, s * 0.05 }, shade, -0.4, 0, ph * 0.3)
      det("box", at(s * 0.42, s * 0.1, i * s * 0.28 - ph * 0.06 * s), { s * 0.4, s * 0.05, s * 0.05 }, shade, 0.4, 0, -ph * 0.3)
    end
    for side = -1, 1, 2 do
      det("box", at(side * s * 0.14, s * 0.4, s * 0.85), { s * 0.03, s * 0.03, s * 0.5 }, shade, 0, 0.5 + 0.2 * sm.sin(t * 0.3 + side), side * 0.3)
      add("glow", at(side * s * 0.12, s * 0.3, s * 0.64), s * 0.1, glow)
    end
    return out
  end
  -- a glint pip (snatch): a round dark hopper with a gold beak, big gold eyes, a crest and a fanned tail; a glinting
  -- coin in the beak when it carries one
  local hop = math.max(0, sm.sin(t * 0.25)) * 0.25 * s
  if not moving then hop = 0 end
  add("body", at(0, s * 0.4 + hop, 0), { s * 0.7, s * 0.65, s * 0.8 }, body)
  add("body", at(0, s * 0.72 + hop, s * 0.25), s * 0.42, light)
  add("lamp", at(0, s * 0.68 + hop, s * 0.5), { s * 0.1, s * 0.08, s * 0.22 }, glow)
  add("glow", at(-s * 0.13, s * 0.8 + hop, s * 0.4), s * 0.12, glow)
  add("glow", at(s * 0.13, s * 0.8 + hop, s * 0.4), s * 0.12, glow)
  det("glow", at(0, s * 1.0 + hop, s * 0.2), s * 0.1, tinted(acc, 0.8))
  for k = -1, 1 do
    det("box", at(k * s * 0.15, s * 0.6 + hop, -s * 0.45), { s * 0.12, s * 0.04, s * 0.4 }, shade, 0, 0.7, k * 0.4)
  end
  det("box", at(-s * 0.12, s * 0.06, 0), { s * 0.04, s * 0.14 + hop, s * 0.04 }, tinted(acc, 0.7))
  det("box", at(s * 0.12, s * 0.06, 0), { s * 0.04, s * 0.14 + hop, s * 0.04 }, tinted(acc, 0.7))
  if c.carry then add("spark", at(0, s * 0.65 + hop, s * 0.65), 0.25, { 1, 0.9, 0.3, 1 }) end
  return out
end

-- the parts of one plant for the eye at `eye`
function M.flora_parts(f, sp, tick, eye)
  local out = {}
  local x0, z0 = f.pos[1], f.pos[3]
  local s = sp.size * (f.scale or 1)
  local t = (tick or 0) + (f.phase or 0)
  local dx, dz = eye[1] - x0, eye[3] - z0
  local d = sm.sqrt(dx * dx + dz * dz)
  local near = math.max(0, math.min(1, 1 - (d - 1) / 3))
  local function add(mesh, pos, scale, tint, roll) out[#out + 1] = { mesh = mesh, pos = pos, scale = scale, tint = tint, roll = roll } end
  local r = sp.react
  if r == "close" then
    add("unit", { x0, s * 0.35, z0 }, { 0.04, s * 0.7, 0.04 }, { 0.3, 0.6, 0.3, 1 })
    local open = 1 - near * 0.7
    add("sphere", { x0, s * 0.75, z0 }, { s * 0.5 * open, s * 0.4, s * 0.5 * open }, { 1, 0.9 * open + 0.1, 0.5, 1 })
  elseif r == "curl" then
    local k = near > 0 and 0.5 or 0
    local ux, uz = d > 0.01 and dx / d or 0, d > 0.01 and dz / d or 0
    for i = 1, 6 do
      local h = i / 6
      local lean = (sm.sin(t * 0.02 + i) * 0.15 + k * h) * s * 0.4
      add("sphere", { x0 + ux * lean, h * s, z0 + uz * lean }, 0.25, { 0.35, 0.75, 0.4, 1 })
    end
  elseif r == "part" then
    for i = -2, 2 do
      local push = near * 0.6 * (i == 0 and 1 or i / math.abs(i))
      add("unit", { x0 + i * 0.4 + push, 6 - s * 0.5, z0 }, { 0.08, s, 0.08 }, { 0.3, 0.45, 0.25, 1 })
    end
  elseif r == "puff" then
    for i = 1, 3 do add("sphere", { x0 + (i - 2) * 0.3, s * 0.4, z0 + (i % 2) * 0.2 }, { s, s * 0.5, s }, { 0.8, 0.5, 0.6, 1 }) end
    if near > 0.5 then add("spark", { x0, s + 0.5 + (t % 60) / 60, z0 }, 0.4, { 1, 0.9, 0.9, 0.8 }) end
  elseif r == "sway" then
    local sw = sm.sin(t * 0.008) * 0.5
    add("unit", { x0, s * 0.45, z0 }, { 0.6, s * 0.9, 0.6 }, { 0.4, 0.3, 0.2, 1 })
    for i = 1, 6 do
      local a = i * 1.047
      add("unit", { x0 + sm.cos(a) * s * 0.25 + sw, s * 0.85, z0 + sm.sin(a) * s * 0.25 }, { s * 0.45, 0.1, s * 0.12 },
          { 0.3, 0.7, 0.45, 1 }, sw * 0.2)
    end
  else -- wake: glass kelp strands
    for i = 1, 3 do
      add("unit", { x0 + (i - 2) * 0.5 + sm.sin(t * 0.02 + i) * 0.3, s * 0.5, z0 }, { 0.1, s, 0.1 }, { 0.6, 0.9, 1.0, 0.6 })
    end
  end
  return out
end

-- emit one part; "body"/"sphere" and "box"/"unit" are lit, "glow" and "lamp" emissive
function M.emit(v, A, part)
  if part.mesh == "spark" then
    require("view.sprites").spark(v, A, part.pos, part.scale, { tint = part.tint })
    return
  end
  local sc = part.scale
  if type(sc) == "number" then sc = { sc, sc, sc } end
  local L = M.meshes()
  local m = part.mesh
  local mesh = (m == "glow" and (A.sphere or A.unit)) or (m == "lamp" and A.unit)
               or ((m == "body" or m == "sphere") and L.sphere) or L.box
  v:mesh(mesh, { pos = part.pos, scale = sc, tint = part.tint, yaw = part.yaw, roll = part.roll, pitch = part.pitch,
                 ghost = part.tint and part.tint[4] and part.tint[4] < 0.99 or nil })
end

-- draw a list of { c, sp, d2, family } nearest first, each creature whole (detail dropped far off) under `cap`,
-- with `parts(c, sp, lod)` -> parts -> number of draw calls
function M.draw_herd(v, A, list, cap, parts)
  table.sort(list, function(a, b) return a.d2 < b.d2 end)
  local n = 0
  for _, e in ipairs(list) do
    local det = M.DETAIL[e.sp.class] or 25
    local lod = e.d2 > det * det
    local ps = parts(e.c, e.sp, lod)
    if n + #ps > cap and not lod then ps = parts(e.c, e.sp, true) end
    if n + #ps <= cap then
      for _, part in ipairs(ps) do M.emit(v, A, part) end
      n = n + #ps
    end
  end
  return n
end

-- draw the station's creatures and plants for the eye -> number of draw calls
function M.draw(v, A, state, p, L, eye)
  local h = ai.herd(state, p)
  local base = fauna.of(L)
  local herd = h and h.herd or base.herd
  local list = {}
  for _, c in ipairs(herd) do
    local sp = fauna.species(c.sp)
    local dx, dy, dz = c.pos[1] - eye[1], c.pos[2] - eye[2], c.pos[3] - eye[3]
    local lim = M.CULL[sp.class] or 60
    if dx * dx + dz * dz <= lim * lim then list[#list + 1] = { c = c, sp = sp, d2 = dx * dx + dy * dy + dz * dz } end
  end
  local n = M.draw_herd(v, A, list, M.CAP, function(c, sp, lod) return M.parts(c, sp, state.tick, L.family, lod) end)
  local nf = 0
  for _, d in ipairs(h and h.drops or {}) do
    require("view.sprites").spark(v, A, { d.pos[1], 0.15, d.pos[2] }, 0.3, { tint = { 1, 0.85, 0.3, 1 } })
    n = n + 1
  end
  for _, f in ipairs(base.flora) do
    local dx, dz = f.pos[1] - eye[1], f.pos[3] - eye[3]
    if dx * dx + dz * dz <= M.FLORA_CULL * M.FLORA_CULL and nf < M.FLORA_CAP then
      for _, part in ipairs(M.flora_parts(f, fauna.flora(f.sp), state.tick, eye)) do
        if nf < M.FLORA_CAP then
          M.emit(v, A, part)
          nf = nf + 1
        end
      end
    end
  end
  return n + nf
end

return M
