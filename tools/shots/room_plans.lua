-- SPDX-License-Identifier: MIT
-- add-room-plans: before/after shots of two presets and a repainted cabin.
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script this
-- Optional script-arg: a directory to write PNGs into.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local layout = require("sim.layout")
local plans = require("sim.plans")
local game = require("sim.game")
local R = require("view.render")
local hud = require("view.hud")
local sm = saucer.math
local free
local show_hud = false
local orig_cam = R.camera
R.camera = function(p, xr) if free then return free end return orig_cam(p, xr) end
local orig_hud = hud.draw
hud.draw = function(...)
  if show_hud then return orig_hud(...) end
  return nil
end

local function p1() return T.state().players[1] end
local D = ((T.arg and T.arg()) or "/opt/cursor/artifacts/p2")
if D:sub(-1) ~= "/" then D = D .. "/" end

local function world(p, lx, ly, lz)
  local e = avatar.rot(p.ship.yaw, { lx, ly, lz })
  return { p.ship.pos[1] + e[1], p.ship.pos[2] + e[2], p.ship.pos[3] + e[3] }
end

local function look_local(p, from, to, fov)
  local a, b = world(p, from[1], from[2], from[3]), world(p, to[1], to[2], to[3])
  local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
  free = { pos = a, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)),
           fov = fov or 62, near = 0.15, far = 80 }
end

local function shot(name, wait)
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  saucer.log.info("room_plans: " .. name)
  T.wait(1)
end

T.wait(6)
ap.wake(T, 1, p1)
local p = p1()
p.ship.pos, p.ship.vel, p.ship.yaw, p.ship.pitch, p.ship.bank = { 0, 80, 0 }, { 0, 0, 0 }, 0, 0, 0
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.base(), { 0.4, -3.0, 1.6 }, 0)
T.wait(3)

-- classic lower deck, looking into the starboard bedroom
look_local(p, { 0.2, -1.15, 1.5 }, { 4.6, -1.7, 4.4 }, 62)
shot("01_lower_classic")

-- open dome, living room with no partition
p.body = avatar.new(layout.of(p), { 0.2, 0.6, 1.2 }, 0)
look_local(p, { 0.4, 2.35, 2.4 }, { -6.2, 1.35, -0.2 }, 64)
shot("02_dome_open")

local ctx = game.ctx
plans.apply(T.state(), p, { dome = "walled" }, ctx)
T.wait(4)
look_local(p, { 0.4, 2.35, 2.4 }, { -6.2, 1.35, -0.2 }, 64)
shot("03_dome_walled")

plans.swap_rooms(T.state(), p, "Bedroom", "Bathroom", ctx)
p.body = avatar.new(layout.of(p), { -3.2, -3.0, 2.4 }, 0)
look_local(p, { -0.4, -1.2, 1.6 }, { -4.4, -1.8, 4.2 }, 62)
shot("04_lower_swapped")

-- stand clear of the divider so the repaint is not refused
local ok, why = plans.apply(T.state(), p, {
  finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "cool" },
}, ctx)
saucer.log.info("room_plans finish " .. tostring(ok) .. " " .. tostring(why or ""))
T.wait(6)
-- low eye so the coral floor, dark hull and blue cabin light are all in frame
look_local(p, { -1.2, -1.55, 1.8 }, { -4.2, -2.2, 3.6 }, 70)
shot("05_bedroom_refinished")

saucer.log.info("room_plans: wrote " .. D)
T.wait(2)
