-- SPDX-License-Identifier: MIT
-- add-home-garden-2: a docked guest plants, waters and harvests into the
-- host's pantry, then cooks that harvest. Run with --local-players 2.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local clock = require("sim.clock")
local coop = require("sim.coop")
local decor = require("sim.decor")
local game = require("sim.game")
local garden = require("sim.garden")
local home = require("sim.home")
local homeedit = require("sim.homeedit")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")

local function host() return T.state().players[1] end
local function guest() return T.state().players[2] end
local function row(rows, prefix)
  for _, r in ipairs(rows) do
    if r.text:find(prefix, 1, true) then return r end
  end
  return nil
end

T.assert(#T.state().players == 2, "two players")
T.assert(ap.pick(T, 1, host, "Get up"), "host got up")
T.assert(ap.pick(T, 2, guest, "Get up"), "guest got up")
local h, g = host(), guest()
g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
g.ship.vel = { 0, 0, 0 }
coop.dock(T.state(), h, g, game.ctx)
T.assert(coop.dock(T.state(), g, h, game.ctx), "guest accepted the dock")
T.assert(coop.visit(T.state(), g, h, game.ctx), "guest steps into the host Villa")

-- the host's pot, in the sun, placed the way edit mode places furniture
local p = host()
p.mode = "walk"
p.body = avatar.new(layout.of(p), { 0, 0.6, 0 }, 0)
p.body.pos = { 0, 0.6, 30 }
local def = decor.furniture("pot")
local px, pz
local body = { pos = { 0, 0, 30 } }
for x = -6, 6, 0.5 do
  for z = -6, 6, 0.5 do
    if not px and decor.can_place(p, def, 1, x, z, 0, body) then px, pz = x, z end
  end
end
T.assert(px ~= nil, "a sunny spot for the pot")
decor.buy_furniture(p, "pot")
homeedit.enter(T.state(), p, game.ctx)
T.assert(homeedit.start_store(T.state(), p, "pot", game.ctx), "host takes a pot")
T.assert(homeedit.place_now(T.state(), p, game.ctx, 1, px, pz, 0), "host places the pot")
homeedit.leave(T.state(), p, game.ctx, true)
local id = p.decor.placed[#p.decor.placed].id

home.USE.garden(T.state(), guest())
local plant = row(decor.garden_rows(T.state(), guest(), game.ctx), "Plant Glowmoss in Clay pot")
T.assert(plant ~= nil, "the guest can plant the host's seed")
plant.act(T.state(), guest())
garden.resolve(T.state(), game.ctx)
T.wait(1)
T.assert(garden.slot(host(), id, 1) ~= nil, "the plant is on the host")
T.assert(guest().home == nil, "the guest's own Villa was not planted")
local water = row(decor.garden_rows(T.state(), guest(), game.ctx), "Water Clay pot")
T.assert(water ~= nil, "the guest can water")
water.act(T.state(), guest())
garden.resolve(T.state(), game.ctx)
T.wait(1)
clock.skip(T.state(), 30)
T.assert(garden.stage(T.state(), host(), id, 1) == 4, "sunlight ripens the pot")
local harvest = row(decor.garden_rows(T.state(), guest(), game.ctx), "Harvest Clay pot")
T.assert(harvest ~= nil, "the guest can harvest")
harvest.act(T.state(), guest())
garden.resolve(T.state(), game.ctx)
T.wait(1)
T.assert((host().pantry.glowcap or 0) >= 1, "the glowcap went to the host pantry")
T.assert(guest().pantry.glowcap == nil, "the harvest did not go to the guest")
T.assert(kitchen.start(T.state(), guest(), "glowcap_stew", game.ctx), "the guest cooks the host's harvest")
T.wait(220)
T.assert(guest().meals == 1, "the guest ate the stew")
T.assert((host().pantry.glowcap or 0) == 0, "the stew used the host's glowcap")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "guest garden path finished")
