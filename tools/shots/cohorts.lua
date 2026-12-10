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
-- live engine meshes (the engine holds at most 4096), printed per system so a leak shows
local live = 0
local mb, mf = saucer.mesh.build, saucer.mesh.free
local hist = {}
saucer.mesh.build = function(def, ...)
  live = live + 1
  local q = def and def.parts and def.parts[1]
  local key = (q and q.kind or "?") .. "#" .. (def and def.parts and #def.parts or 0)
  hist[key] = (hist[key] or 0) + 1
  return mb(def, ...)
end
saucer.mesh.free = function(id, ...) live = live - 1 return mf(id, ...) end
local function go(id)
  game.enter_sector(T.state(), id)
  T.wait(5)
  print("SHOT meshes live", live)
  local top = {}
  for k2, v in pairs(hist) do top[#top + 1] = { k2, v } end
  table.sort(top, function(a, b) return a[2] > b[2] end)
  for i = 1, math.min(6, #top) do print("SHOT  kind", top[i][1], top[i][2]) end
  return T.state()
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
local seed = st.seed
-- 1. far-cohort stations: walk out along a few bearings, one shot per new cohort civ (up to five)
local seen, n = {}, 1
for _, dir in ipairs({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, 1 }, { 0, -1 } }) do
  for d = 33, 150, 3 do
    if n > 5 then break end
    local s = galaxy.sector(seed, galaxy.id_of(seed, dir[1] * d, dir[2] * d))
    if s and s.plane and not s.veil and (s.ring or 0) >= 6 and (s.civs or {})[1] and s.civs[1] > 16
      and not seen[s.civs[1]] then
      seen[s.civs[1]] = true
      st = go(s.id)
      local civ = hull.civ_for(st, 1)
      if civ and civ.cohort and not seen[civ.id] then
        seen[civ.id] = true
        local c, r = centre(st)
        print("SHOT cohort", s.name, "ring", s.ring, civ.name, civ.id, civ.look, civ.shape, civ.axes.biology, civ.axes.era)
        look_at({ c[1] - r * 2.4, c[2] + r * 0.7, c[3] - r * 2.0 }, c)
        shoot(string.format("%02d_cohort%d_%s.png", n, civ.cohort, civ.name:lower()), 80)
        n = n + 1
        break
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
    look_at({ c[1] - r * 3.2, c[2] + r * 1.0, c[3] - r * 2.8 }, c)
    shoot("06_veil_system.png", 160)
    break
  end
end
-- 3. the wonders, brightened: every wonder kind found within 420 ly
local wk = {}
local k = 7
for _, s in ipairs(galaxy.reach(seed, 1, 420)) do
  if s.wonder and not wk[s.wonder] and k <= 12 then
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
