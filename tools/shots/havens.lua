-- SPDX-License-Identifier: MIT
-- add-havens-debt: a screenshot tour. Run from the folder that should receive shots_havens/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/havens.lua
-- A broke retreat in a danger-2 system (the tow and debt messages at the Haven), the Haven's station, the star map
-- with the Havens ringed, and the STAT page with the tow debt.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local haven = require("sim.haven")
local panel = require("sim.panel")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_havens/"
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 9000 }
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
local trap
for _, s in ipairs(galaxy.reach(st.seed, 1, 60)) do
  if s.plane and s.danger >= 2 and not s.haven then trap = s break end
end
game.enter_sector(st, trap.id)
T.wait(5)
local p = get()
p.credits, p.ship.hull, p.site = 0, 0, 0
T.wait(30)
st = T.state()
print("HAVEN towed to", galaxy.sector(st.seed, st.sector_id).name, "debt", get().debt)
T.screenshot(D .. "01_towed_debt_message.png")
T.wait(2)
-- the Haven's station from out in its setting
local tp = st.sector.trader.pos
local from = { tp[1] - 620, tp[2] + 160, tp[3] - 520 }
look_at(from, { tp[1], tp[2] + 20, tp[3] })
T.wait(40)
T.screenshot(D .. "02_haven_station.png")
T.wait(2)
free = nil
p = get()
panel.open(p, "map")
p.panel.zoom = 2
T.wait(6)
T.screenshot(D .. "03_map_havens.png")
T.wait(2)
p.panel = false
print("HAVEN done")
