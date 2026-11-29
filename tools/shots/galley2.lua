-- SPDX-License-Identifier: MIT
-- add-galley-2: the new galley furniture, a recipe on the oven, and a shared
-- meal with a docked guest.
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720
--   --local-players 2 --viewports 1 --script this
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local cooking = require("sim.cooking")
local coop = require("sim.coop")
local decor = require("sim.decor")
local game = require("sim.game")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")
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
local D = "/opt/cursor/artifacts/p4/"
local mode = "all"
local arg = T.arg and T.arg() or nil
if type(arg) == "string" and #arg > 0 then
  if arg == "furniture" or arg == "meal" then mode = arg
  else
    D = arg
    if D:sub(-1) ~= "/" then D = D .. "/" end
  end
end

local function world(p, lx, ly, lz)
  local e = avatar.rot(p.ship.yaw, { lx, ly, lz })
  return { p.ship.pos[1] + e[1], p.ship.pos[2] + e[2], p.ship.pos[3] + e[3] }
end

local function look_local(p, from, to, fov)
  local a, b = world(p, from[1], from[2], from[3]), world(p, to[1], to[2], to[3])
  local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
  free = { pos = a, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)),
           fov = fov or 55, near = 0.08, far = 80 }
end

local function shot(name, wait)
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  saucer.log.info("galley2: " .. name)
  T.wait(1)
end

local function put(p, id, kind, deck, x, z)
  local store = decor.ensure(p)
  store.placed[#store.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = 0 }
end

T.wait(6)
ap.wake(T, 1, p1)
local p = p1()
p.ship.pos, p.ship.vel, p.ship.yaw, p.ship.pitch, p.ship.bank = { 0, 80, 0 }, { 0, 0, 0 }, 0, 0, 0
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.base(), { 0.2, 0.6, 2.4 }, 0)
T.wait(3)

-- oven, grill and crock on the open dome floor, clear of the island
put(p, 1, "oven", 1, 0.15, 1.15)
put(p, 2, "grill", 1, 1.7, 1.15)
put(p, 3, "crock", 1, -1.35, 1.15)
kitchen.stock(p, "sunfruit", 2)
cooking.start_crock(T.state(), p, 3, "pickles", game.ctx)

if mode ~= "meal" then
  look_local(p, { 0.2, 1.7, 3.35 }, { 0.15, 0.85, 1.15 }, 50)
  shot("01_galley_furniture", 10)

  cooking.learn(T.state(), p, "sunfruit_tart", game.ctx)
  kitchen.stock(p, "eggs", 1)
  cooking.start(T.state(), p, "sunfruit_tart", game.ctx)
  show_hud = true
  look_local(p, { -0.55, 1.45, 2.55 }, { 0.15, 0.9, 1.15 }, 46)
  shot("02_recipe_cooking", 8)
  show_hud = false
end

-- a docked guest at the table, both sharing the meal
local g = T.state().players[2]
if g and mode ~= "furniture" then
  ap.wake(T, 2, function() return g end)
  g.ship.pos = { p.ship.pos[1] + 30, p.ship.pos[2], p.ship.pos[3] }
  g.ship.vel = { 0, 0, 0 }
  coop.dock(T.state(), p, g, game.ctx)
  coop.dock(T.state(), g, p, game.ctx)
  coop.visit(T.state(), g, p, game.ctx)
  g.vbody = avatar.new(layout.of(p), { 0.85, 0.6, 2.35 }, 3.1)
  p.body = avatar.new(layout.of(p), { -0.7, 0.6, 2.35 }, 0.1)
  cooking.learn(T.state(), g, "moon_tea", game.ctx)
  cooking.learn(T.state(), g, "crumb_mash", game.ctx)
  kitchen.stock(p, "moonpear", 1)
  kitchen.stock(p, "pet_crumbs", 1)
  if p.cooking then p.cooking = false end
  cooking.serve(T.state(), g, { "moon_tea", "crumb_mash" }, game.ctx)
  if g.cooking then
    g.cooking.left = 0.4
  end
  show_hud = true
  look_local(p, { 0.1, 1.75, 3.6 }, { 0.15, 0.95, 1.2 }, 58)
  shot("03_shared_meal", 8)
else
  saucer.log.info("galley2: no second player, shared meal skipped")
end

saucer.log.info("galley2: wrote " .. D)
T.wait(2)
