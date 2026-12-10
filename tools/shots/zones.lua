-- SPDX-License-Identifier: MIT
-- add-zones-planner: a screenshot tour of plane systems built by the site planner. Run from the folder that should
-- receive shots_zones/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/zones.lua
-- For each wanted setting (moon, planet, belt, ring edge ...) the nearest plane system with a body city: the trader
-- station in its setting, then the city from its approach; then the star map's Zones view.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local siteplan = require("sim.siteplan")
local settings = require("sim.settings")
local lights = require("view.lights")
local mapv = require("view.map")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_zones/"
local WANT = { "moon", "belt", "ring_edge", "planet" } -- (a fifth city in one run hits the mesh budget, view/assets.lua)
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 9000 }
end
local function find(setting, used)
  local seed = T.state().seed
  for Rr = 1, 20 do
    for j = -Rr, Rr do
      for i = -Rr, Rr do
        if math.max(math.abs(i), math.abs(j)) == Rr then
          local id = galaxy.id_of(seed, i, j)
          local s = id and galaxy.sector(seed, id)
          local p = s and s.plane and siteplan.plan(seed, id)
          if p and p.city and s.setting == setting and not used[p.hub.civ] then return s, p end
        end
      end
    end
  end
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local used = {}
for k, setting in ipairs(WANT) do
  local s, p = find(setting, used)
  if s then
    used[p.hub.civ] = true
    lights.forget_stars()
    game.enter_sector(T.state(), s.id)
    T.wait(5)
    local st = T.state()
    local set = settings.of(st.seed, st.sector_id)
    local tp = st.sector.trader.pos
    local m = set.main
    local mouth = { tp[1] + 112, tp[2] + 22, tp[3] }
    local from = { mouth[1] - m[1] * 700, mouth[2] - m[2] * 700 + 90, mouth[3] - m[3] * 700 }
    get().ship.pos = { from[1], from[2] - 20, from[3] + 40 }
    look_at(from, { tp[1], tp[2] + 20, tp[3] })
    T.wait(30)
    local civs = require("sim.civs")
    print("ZONE", k, s.name, setting, mapv.zone_label(st.seed, s.zone), "hub", civs.get(st.seed, p.hub.civ).name,
      "blueprint", p.hub.variant, "city", p.city.kit, civs.get(st.seed, p.city.civ).name)
    T.screenshot(D .. string.format("%02d_%s_station.png", k, setting))
    T.wait(2)
    -- the city: from 2.2 km out on the line from the trader, a little above
    local cs
    for _, site in ipairs(st.sector.sites) do if site.city then cs = site end end
    local ext = require("sim.sector").extent(cs.kit)
    local c = { cs.pos[1] + ext[1] / 2, cs.pos[2] + ext[2] / 2, cs.pos[3] + ext[3] / 2 }
    local dx, dz = tp[1] - c[1], tp[3] - c[3]
    local l = sm.sqrt(dx * dx + dz * dz)
    local r = math.max(ext[1], ext[3]) * 0.9 + 600
    local cf = { c[1] + dx / l * r, c[2] + ext[2] * 0.4 + 200, c[3] + dz / l * r }
    get().ship.pos = { cf[1], cf[2] - 30, cf[3] }
    look_at(cf, c)
    T.wait(40)
    T.screenshot(D .. string.format("%02d_%s_city.png", k, setting))
    T.wait(2)
  end
end
free = nil
local p = get()
require("sim.panel").open(p, "map")
p.panel.zoom = 3
T.wait(5)
T.screenshot(D .. "90_map_zones.png")
T.wait(2)
p.panel.zoom = 2
T.wait(3)
T.screenshot(D .. "91_map_region.png")
T.wait(2)
print("ZONE done")
