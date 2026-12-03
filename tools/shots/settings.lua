-- SPDX-License-Identifier: MIT
-- Screenshot tour for add-station-settings: every station setting, seen from just behind the saucer at the
-- arrival point, looking past the station at its worlds. Run from the folder that should receive shots_stations/:
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/settings.lua
-- Staged: each setting is forced in turn (sim/settings.lua M.force) and the party folds to a far sector for it.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local settings = require("sim.settings")
local lights = require("view.lights")
local R = require("view.render")
local sm = saucer.math
local get = function() return T.state().players[1] end
local D = "shots_stations/"
local free
local orig = R.camera
R.camera = function(p, xr) if free then return free end return orig(p, xr) end
local function look_at(from, to)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)), fov = 70, near = 0.5, far = 6000 }
end
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local only = nil -- e.g. "moon belt" while iterating
-- far sectors without a body city (re-entering a city sector builds its planet's meshes again)
local plain = {}
for sid = 2, #require("sim.galaxy").generate(42).sectors do
  if not require("sim.sector").city_of(T.state().seed, sid) then plain[#plain + 1] = sid end
end
if #plain == 0 then plain = { 5 } end
for i, s in ipairs(settings.LIST) do
  if not only or only:find(s.id, 1, true) then
    settings.force = s.id
    settings.reset()
    lights.forget_stars()
    local to = plain[(i - 1) % #plain + 1]
    game.enter_sector(T.state(), to)
    T.wait(5)
    local st = T.state()
    local set = settings.of(st.seed, st.sector_id)
    local tp = st.sector.trader.pos
    local m = set.main
    local mouth = { tp[1] + 112, tp[2] + 22, tp[3] }
    -- back off from the mouth against the main direction and look past the station at the worlds
    local from = { mouth[1] - m[1] * 900, mouth[2] - m[2] * 900 + 120, mouth[3] - m[3] * 900 }
    get().ship.pos = { from[1], from[2] - 20, from[3] + 40 }
    look_at(from, { from[1] + m[1] * 1000, from[2] + m[2] * 1000 - 60, from[3] + m[3] * 1000 })
    T.wait(4)
    print("SETTING", i, s.id, set.star.kind, st.sector_id)
    T.screenshot(D .. string.format("setting_%02d_%s.png", i, s.id))
    T.wait(1)
    if s.id == "belt" or s.id == "ring_edge" or s.id == "planet" then
      -- a second angle: flying past the station's flank, the worlds and rocks seen across it
      local side = { m[3], 0, -m[1] }
      local f2 = { mouth[1] + side[1] * 420 - m[1] * 150, mouth[2] + 60, mouth[3] + side[3] * 420 - m[3] * 150 }
      get().ship.pos = { f2[1] - side[1] * 30, f2[2] - 15, f2[3] - side[3] * 30 }
      look_at(f2, { mouth[1] - side[1] * 200 + m[1] * 300, mouth[2] - 20, mouth[3] - side[3] * 200 + m[3] * 300 })
      T.wait(4)
      T.screenshot(D .. string.format("setting_%02d_%s_b_flying_past.png", i, s.id))
      T.wait(1)
    end
  end
end
settings.force = nil
