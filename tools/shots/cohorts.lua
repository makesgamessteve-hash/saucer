-- SPDX-License-Identifier: MIT
-- add-civ-cohorts: a screenshot tour. Run from the folder that should receive shots_cohorts/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/cohorts.lua
-- Stations of far-cohort civs (rings 6 to 20), a Veil system, and the brightened wonders.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local gon = require("sim.goingons")
local hull = require("sim.stationhull")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_cohorts/"
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 20000 }
end
local function centre(st)
  local L = hull.for_trader(st, 1)
  return gon.anchor(st, { anchor = "station" }, L.info.extent)
end
local function shoot(name, wait)
  T.wait(wait or 40)
  T.screenshot(D .. name)
  T.wait(2)
end
local function go(id)
  game.enter_sector(T.state(), id)
  T.wait(5)
  return T.state()
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
local seed = st.seed
-- 1. far-cohort stations: walk out along a few bearings, one shot per new civ, from cohorts 1, 2 and 3
local seen, n = {}, 1
local want = { { 1, 33, 110, 3 }, { 2, 118, 255, 3 }, { 3, 262, 440, 2 } } -- cohort, cells from, to, shots
for _, w in ipairs(want) do
  local got = 0
  for _, dir in ipairs({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 } }) do
    for d = w[2], w[3], 3 do
      if got >= w[4] then break end
      local s = galaxy.sector(seed, galaxy.id_of(seed, dir[1] * d, dir[2] * d))
      local c1 = s and (s.civs or {})[1]
      if s and s.plane and not s.veil and c1 and c1 // 16 == w[1] and not seen[c1] then
        seen[c1] = true
        st = go(s.id)
        local civ = hull.civ_for(st, 1)
        if civ and civ.cohort and not seen[civ.id] then
          seen[civ.id] = true
          local c, r = centre(st)
          print("SHOT cohort", s.name, "ring", s.ring, civ.name, civ.id, civ.look, civ.shape, civ.axes.biology, civ.axes.era,
            civ.language.materials.dominant.id, civ.language.materials.accent.id)
          look_at({ c[1] - r * 1.3, c[2] + r * 0.45, c[3] - r * 1.1 }, c)
          shoot(string.format("%02d_cohort%d_%s.png", n, civ.cohort, civ.name:lower()), 80)
          n, got = n + 1, got + 1
          break
        end
      end
    end
  end
end
-- 2. a Veil system (ring 7)
for d = 40, 70 do
  local s = galaxy.sector(seed, galaxy.id_of(seed, d, 3))
  if s and s.veil then
    st = go(s.id)
    local c, r = centre(st)
    print("SHOT veil", s.name, "ring", s.ring)
    for _, g in ipairs(gon.all(st)) do print("SHOT going-on", g.kind) end
    look_at({ c[1] - r * 1.75, c[2] + r * 0.5, c[3] - r * 1.5 }, c)
    shoot("20_veil_system.png", 160)
    break
  end
end
-- 3. the wonders, brightened: every wonder kind found within 420 ly
local wk = {}
local k = 21
for _, s in ipairs(galaxy.reach(seed, 1, 700)) do
  if s.wonder and not wk[s.wonder] then
    wk[s.wonder] = true
    st = go(s.id)
    local w = gon.wonder(st)
    local a = st.sector.arrival
    print("SHOT wonder", s.name, w.kind, w.name)
    look_at({ a[1], a[2] + 60, a[3] }, w.pos)
    shoot(string.format("%02d_wonder_%s.png", k, w.kind), 120)
    k = k + 1
  end
end
print("SHOT done")
