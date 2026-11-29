-- SPDX-License-Identifier: MIT
-- add-decor-sources: two civs' relic pieces in the Villa, a city souvenir
-- stall, and a Velari corner on the planner.
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720
--   --script this
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local civs = require("sim.civs")
local decor = require("sim.decor")
local decorgen = require("sim.decorgen")
local galaxy = require("sim.galaxy")
local game = require("sim.game")
local layout = require("sim.layout")
local panel = require("sim.panel")
local sector = require("sim.sector")
local hud = require("view.hud")
local R = require("view.render")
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
local D = "/opt/cursor/artifacts/p5/"

local function world(p, lx, ly, lz)
  local e = avatar.rot(p.ship.yaw, { lx, ly, lz })
  return { p.ship.pos[1] + e[1], p.ship.pos[2] + e[2], p.ship.pos[3] + e[3] }
end

local function look_local(p, from, to, fov)
  local a, b = world(p, from[1], from[2], from[3]), world(p, to[1], to[2], to[3])
  local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
  free = { pos = a, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)),
           fov = fov or 50, near = 0.08, far = 80 }
end

local function look_world(from, to, fov)
  local dx, dy, dz = to[1] - from[1], to[2] - from[2], to[3] - from[3]
  free = { pos = from, yaw = sm.atan2(dx, dz), pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz)),
           fov = fov or 55, near = 0.2, far = 4000 }
end

local function shot(name, wait)
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  saucer.log.info("decorgen shot: " .. name)
  T.wait(1)
end

local function put(p, id, kind, deck, x, z)
  local store = decor.ensure(p)
  store.placed[#store.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = 0 }
end

local function piece_of(civ, form, salt)
  for s = 1, 200 do
    local d = decorgen.from_civ(salt + s, "relic", civ)
    if d.place == "floor" and d.form == form then return d end
  end
  return decorgen.from_civ(salt, "relic", civ)
end

local function floor_pieces(civ, n, salt)
  local out, seen = {}, {}
  for s = 1, 160 do
    local d = decorgen.from_civ(salt + s, "relic", civ)
    if d.place == "floor" and not seen[d.form] then
      seen[d.form] = true
      out[#out + 1] = d
      if #out == n then break end
    end
  end
  return out
end

T.wait(6)
ap.wake(T, 1, p1)
local p = p1()
civs.use(T.state().seed)
p.ship.pos, p.ship.vel, p.ship.yaw, p.ship.pitch, p.ship.bank = { 0, 80, 0 }, { 0, 0, 0 }, 0, 0, 0
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.base(), { 0.2, 0.6, 2.4 }, 0)
T.wait(3)

local vel = civs.get(T.state().seed, 1)
local oq = civs.get(T.state().seed, 2)
local left = piece_of(vel, "idol", 100)
local right = piece_of(oq, "urn", 400)
put(p, 1, left.id, 1, -6.55, 1.75)
put(p, 2, right.id, 1, -5.75, 1.75)
saucer.log.info(string.format("pieces %s / %s", left.name, right.name))
look_local(p, { -6.15, 1.45, 3.15 }, { -6.15, 0.85, 1.75 }, 40)
shot("01_two_civs", 10)

-- a city souvenir stall, on the market street
free = nil
local g = galaxy.generate(T.state().seed)
local sid
for id = 2, #g.sectors do
  if sector.city_of(T.state().seed, id) == "city_planet" then sid = id break end
end
T.assert(sid, "a planet city sector")
game.enter_sector(T.state(), sid)
p = p1()
ap.take_helm(T, 1, p1)
local site
for i, s in ipairs(T.state().sector.sites) do
  if s.city then site = i break end
end
local ruin = game.ruin(site)
local spot = decorgen.stall_at(T.state().sector.sites[site], ruin)
T.assert(spot, "the stall has a spot")
local piece = decorgen.stall_piece(T.state().sector.sites[site])
saucer.log.info(string.format("stall %s at %.1f %.1f %.1f", piece.name, spot.pos[1], spot.pos[2], spot.pos[3]))
local yaw = spot.yaw
local fx, fz = sm.sin(yaw), sm.cos(yaw)
local from = { spot.pos[1] + fx * 6.2, spot.pos[2] + 2.2, spot.pos[3] + fz * 6.2 }
local to = { spot.pos[1], spot.pos[2] + 1.6, spot.pos[3] }
look_world(from, to, 44)
shot("02_souvenir_stall", 16)

-- three Velari pieces in the living room, and the corner on the planner
free = nil
game.enter_sector(T.state(), 1)
p = p1()
p.ship.pos, p.ship.vel, p.ship.yaw, p.ship.pitch, p.ship.bank = { 0, 80, 0 }, { 0, 0, 0 }, 0, 0, 0
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.of(p), { -5.1, 0.6, 3.2 }, 3.14)
while #p.decor.placed > 0 do table.remove(p.decor.placed) end
local trio = floor_pieces(vel, 3, 800)
for i, d in ipairs(trio) do
  put(p, 10 + i, d.id, 1, -6.85 + (i - 1) * 0.55, 1.7)
end
local sets = decorgen.sets(T.state(), p)
saucer.log.info("sets " .. (sets[1] and sets[1].name or "none") .. " comfort " .. decor.comfort(T.state(), p))
panel.open(p, "planner")
p.panel.sel = 2
show_hud = true
look_local(p, { -4.6, 1.75, 3.5 }, { -6.2, 0.9, 1.7 }, 58)
shot("03_set_bonus", 10)

saucer.log.info("decorgen shots wrote " .. D)
T.wait(2)
