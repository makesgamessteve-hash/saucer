-- SPDX-License-Identifier: MIT
-- add-home-garden-2: pots and a planter at several stages, a lit hydroponic
-- rack, and a harvest.   saucer --root REPO --seed 42 --windowed --width 1280
-- --height 720 --script this
-- Optional script-arg: a directory to write PNGs into.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local clock = require("sim.clock")
local decor = require("sim.decor")
local game = require("sim.game")
local garden = require("sim.garden")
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
local D = ((T.arg and T.arg()) or "/opt/cursor/artifacts/p3")
if D:sub(-1) ~= "/" then D = D .. "/" end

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
  saucer.log.info("garden2: " .. name)
  T.wait(1)
end

local function put(p, id, kind, deck, x, z, turn)
  local store = decor.ensure(p)
  store.placed[#store.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = turn or 0 }
end

local function sow(st, p, id, species, frac)
  decor.buy_seeds(p, species, 1)
  garden.plant(st, p, id, 1, species, game.ctx)
  local slot = p.home.pots.pieces[id][1]
  local spec = garden.species(species)
  slot.growth = (spec.minutes or 30) * frac
  slot.last = clock.minutes(st)
  slot.watered = slot.last + 100
end

T.wait(6)
ap.wake(T, 1, p1)
local p = p1()
p.ship.pos, p.ship.vel, p.ship.yaw, p.ship.pitch, p.ship.bank = { 0, 80, 0 }, { 0, 0, 0 }, 0, 0, 0
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.base(), { 0, 0.6, 0 }, 0)
T.wait(3)

-- a row of pots on the open dome, six species, four stages
local row = {
  { "glowmoss", 0 }, { "sunvine", 0.34 }, { "emberleaf", 0.7 },
  { "lantern", 1 }, { "pearlpod", 0.34 }, { "singbulb", 1 },
}
for i, s in ipairs(row) do
  local x = -1.85 + (i - 1) * 0.78
  put(p, i, "pot", 1, x, -1.05)
  sow(T.state(), p, i, s[1], s[2])
end
put(p, 7, "planter_box", 1, 0.05, -2.15)
decor.buy_seeds(p, "nightvine", 1)
decor.buy_seeds(p, "glassbloom", 1)
garden.plant(T.state(), p, 7, 1, "nightvine", game.ctx)
garden.plant(T.state(), p, 7, 2, "glassbloom", game.ctx)
local rec = p.home.pots.pieces[7]
rec[1].growth, rec[1].last, rec[1].watered = 50, clock.minutes(T.state()), clock.minutes(T.state()) + 100
rec[2].growth, rec[2].last, rec[2].watered = 65, clock.minutes(T.state()), clock.minutes(T.state()) + 100

look_local(p, { 0.15, 1.95, 2.55 }, { 0.2, 0.95, -1.15 }, 56)
shot("01_pots_stages", 10)

-- hydroponic rack under a grow lamp, in the open bedroom, four stages
local rack_id = 8
put(p, rack_id, "hydro_rack", 2, 1.65, 4.15)
put(p, 9, "grow_lamp", 2, 0.45, 4.15)
local rack_sp = { "coppercap", "dustfern", "ribbonkelp", "choir" }
for s = 1, 4 do
  decor.buy_seeds(p, rack_sp[s], 1)
  garden.plant(T.state(), p, rack_id, s, rack_sp[s], game.ctx)
  local slot = p.home.pots.pieces[rack_id][s]
  local spec = garden.species(rack_sp[s])
  slot.growth = (spec.minutes or 30) * ((s - 1) / 3)
  slot.last = clock.minutes(T.state())
  slot.watered = slot.last + 100
end
p.body = avatar.new(layout.of(p), { 2.6, -3.0, 1.4 }, 0)
look_local(p, { 2.7, -1.35, 1.35 }, { 1.5, -2.25, 4.15 }, 52)
shot("02_grow_lamp_rack", 10)

-- harvest the ripe lantern gourd: the pot goes back to a seedling beside ripe neighbours
show_hud = true
p.body = avatar.new(layout.of(p), { 0.4, 0.6, 0.4 }, 0)
local ripe = garden.harvest(T.state(), p, 4, 1, game.ctx)
saucer.log.info("garden2 harvest " .. tostring(ripe) .. " glow " .. tostring(p.pantry and p.pantry.moonpear))
look_local(p, { 0.55, 1.55, 1.15 }, { 0.45, 0.95, -1.05 }, 48)
shot("03_harvest", 6)

saucer.log.info("garden2: wrote " .. D)
T.wait(2)
