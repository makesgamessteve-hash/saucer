-- SPDX-License-Identifier: MIT
-- add-fold-annex: the bedroom fold door, the stub and its shimmer, a fitted
-- greenhouse, and the fold refused while someone is inside.
--   saucer_headless --root REPO --seed 42 --script tools/shots/annex.lua --script-arg /opt/cursor/artifacts/p6/
local T = saucer.test
local annex = require("sim.annex")
local avatar = require("sim.avatar")
local galaxy = require("sim.galaxy")
local game = require("sim.game")
local layout = require("sim.layout")
local R = require("view.render")
local hud = require("view.hud")
local sm = saucer.math

local free
local show_hud = false
local orig_cam = R.camera
R.camera = function(p, xr)
  if free then return free end
  return orig_cam(p, xr)
end
local orig_hud = hud.draw
hud.draw = function(...)
  if show_hud then return orig_hud(...) end
  return nil
end

local function p1() return T.state().players[1] end
local D = (T.arg and T.arg()) or "/opt/cursor/artifacts/p6/"
if D:sub(-1) ~= "/" then D = D .. "/" end

local function world(p, lx, ly, lz)
  local e = avatar.rot(p.ship.yaw, { lx, ly, lz })
  return { p.ship.pos[1] + e[1], p.ship.pos[2] + e[2], p.ship.pos[3] + e[3] }
end

local function look_local(p, from, to, fov)
  local a, b = world(p, from[1], from[2], from[3]), world(p, to[1], to[2], to[3])
  local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
  free = { pos = a, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)),
           fov = fov or 62, near = 0.12, far = 40 }
end

local function shot(name, wait)
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  saucer.log.info("annex shot " .. name)
  T.wait(2)
end

local ctx = game.ctx
T.wait(4)
local p = p1()
p.mode, p.panel = "walk", false
p.ship.pos, p.ship.vel, p.ship.yaw = { 0, 40, 0 }, { 0, 0, 0 }, 0
p.body = avatar.new(layout.base(), { 5.2, -3.0, 2.2 }, 1.2)
T.wait(2)

-- the fold-blue jambs and the membrane, from the open bedroom floor
local door = layout.base().annex_door
look_local(p, { 4.0, -1.15, 4.2 }, { door.at[1] - 0.2, door.at[2] + 1.3, door.at[3] }, 58)
shot("01_bedroom_fold_door", 6)

-- into the stub, looking down the corridor at the shimmer
free = nil
annex.enter(T.state(), p, ctx)
p = p1()
p.annex_run.body.pos = { 0, 0, 1.1 }
p.annex_run.body.yaw = 0
p.annex_run.body.pitch = -0.18
shot("02_corridor_stub", 6)

-- a fitted greenhouse, looking down at the beds
annex.grant(p, 1)
annex.fit(T.state(), p, "1:L", "greenhouse", ctx)
local box = annex.room_box(p, "1:L")
local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
p.annex_run.body.pos = { cx, 0, cz }
p.annex_run.body.yaw = 0.4
p.annex_run.body.pitch = -1.05
p.annex_run.room = "1:L"
shot("03_greenhouse", 6)

-- the refusal, with the message on screen
show_hud = true
p.annex_run.body.pos = { 0, 0, 3.2 }
p.annex_run.body.yaw = 0
p.annex_run.body.pitch = 0
galaxy.propose(T.state(), p, 2, ctx)
shot("04_fold_refused", 4)
T.assert(true, "annex shots written")
