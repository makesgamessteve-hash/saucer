-- SPDX-License-Identifier: MIT
-- add-aspects: a screenshot tour of the aspects. Run from the folder that should receive shots_aspects/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/aspects.lua
-- Home first, then the nearest far system (ring 3 or more, outside a Veil) of each aspect in ASPECTS, each seen from
-- just behind the saucer at the arrival point, looking past the station at its worlds and its sky going-on.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local plane = require("sim.plane")
local settings = require("sim.settings")
local lights = require("view.lights")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_aspects/"
local ASPECTS = { "ember", "frost", "prism", "weight", "verdant" }
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 6000 }
end
local function system(id)
  for Rr = 1, 30 do
    for j = -Rr, Rr do
      for i = -Rr, Rr do
        if math.max(math.abs(i), math.abs(j)) == Rr then
          local sid = galaxy.id_of(T.state().seed, i, j)
          local s = sid and galaxy.sector(T.state().seed, sid)
          if s and s.plane and s.flavour and plane.aspect_list()[s.flavour].id == id and s.ring >= 3 and not s.veil
             and s.strength > 0.8 then return s end
        end
      end
    end
  end
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local function shoot(name)
  local st = T.state()
  local set = settings.of(st.seed, st.sector_id)
  local tp = st.sector.trader.pos
  local m = set.main
  local mouth = { tp[1] + 112, tp[2] + 22, tp[3] }
  local from = { mouth[1] - m[1] * 900, mouth[2] - m[2] * 900 + 120, mouth[3] - m[3] * 900 }
  get().ship.pos = { from[1], from[2] - 20, from[3] + 40 }
  look_at(from, { from[1] + m[1] * 1000, from[2] + m[2] * 1000 + 80, from[3] + m[3] * 1000 })
  T.wait(30)
  print("ASPECT", name, st.sector_id, galaxy.sector(st.seed, st.sector_id).name, set.id, set.star.kind,
    set.aspect and set.aspect.aura or "-", set.aspect and string.format("%.2f", set.aspect.s) or "-")
  T.screenshot(D .. name .. ".png")
  T.wait(2) -- the shot is taken on the next frame
end
shoot("00_home")
for i, id in ipairs(ASPECTS) do
  local s = system(id)
  if s then
    lights.forget_stars()
    game.enter_sector(T.state(), s.id)
    T.wait(5)
    shoot(string.format("%02d_%s", i, id))
  end
end
-- the star map from the last system: SYSTEMS title, one-line Here, reach ring, dots
free = nil
local p = get()
require("sim.panel").open(p, "map")
T.wait(5)
T.screenshot(D .. "90_map.png")
T.wait(2)
print("ASPECT done")
