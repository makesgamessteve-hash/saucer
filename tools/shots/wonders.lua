-- SPDX-License-Identifier: MIT
-- add-wonders-coop: a screenshot tour. Run from the folder that should receive shots_wonders/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/wonders.lua
-- A Haven station from outside (its green light), the going-ons round a station, and wonders of several aspects.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local gon = require("sim.goingons")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_wonders/"
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 20000 }
end
local function centre(st)
  local L = require("sim.stationhull").for_trader(st, 1)
  return gon.anchor(st, { anchor = "station" }, L.info.extent)
end
local function shoot(name, wait)
  T.wait(wait or 40)
  T.screenshot(D .. name)
  T.wait(2)
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
-- 1. the nearest Haven (not Home), from outside
local hv
for _, s in ipairs(galaxy.reach(st.seed, 1, 60)) do if s.haven and s.id ~= 1 then hv = s break end end
game.enter_sector(st, hv.id)
T.wait(5)
st = T.state()
local c, r = centre(st)
print("SHOT haven", hv.name, "r", r)
look_at({ c[1] - r * 2.6, c[2] + r * 0.9, c[3] - r * 2.2 }, c)
shoot("01_haven_station.png", 60)
-- 2. the going-ons round it, nearer
for _, g in ipairs(gon.all(st)) do print("SHOT going-on", g.kind) end
look_at({ c[1] + r * 1.6, c[2] + r * 0.4, c[3] - r * 1.4 }, { c[1], c[2] + r * 0.4, c[3] })
shoot("02_goingons_haven.png", 200)
-- 3. wonders: the first systems of several aspects
local seen, k = {}, 3
for _, s in ipairs(galaxy.reach(st.seed, 1, 420)) do
  if s.wonder and not seen[s.wonder] and k <= 6 then
    seen[s.wonder] = true
    game.enter_sector(T.state(), s.id)
    T.wait(5)
    st = T.state()
    local w = gon.wonder(st)
    local a = st.sector.arrival
    print("SHOT wonder", s.name, w.kind, w.name)
    for _, g in ipairs(gon.all(st)) do print("SHOT going-on", g.kind) end
    look_at({ a[1], a[2] + 60, a[3] }, w.pos)
    shoot(string.format("%02d_wonder_%s.png", k, w.kind), 120)
    if k == 3 then
      local cc, rr = centre(st)
      look_at({ cc[1] - rr * 2.0, cc[2] + rr * 0.6, cc[3] - rr * 2.0 }, cc)
      shoot(string.format("%02d_goingons_%s.png", k, s.name), 200)
    end
    k = k + 1
  end
end
print("SHOT done")
