-- SPDX-License-Identifier: MIT
-- add-annex-rooms: a docked guest fits the host's pool, swims, is refreshed,
-- and fits a sauna. Anchors stay on the host. Run with --local-players 2.
local T = saucer.test
local annex = require("sim.annex")
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local buffs = require("sim.buffs")
local coop = require("sim.coop")
local game = require("sim.game")
local layout = require("sim.layout")

local function host() return T.state().players[1] end
local function guest() return T.state().players[2] end
local function heard(p, text)
  for i = #p.msgs, 1, -1 do
    if p.msgs[i].text:find(text, 1, true) then return true end
  end
  return false
end

T.assert(#T.state().players == 2, "two players")
T.assert(game.VERSION == 26, "state version is 26")
T.assert(ap.pick(T, 1, host, "Get up"), "host got up")
T.assert(ap.pick(T, 2, guest, "Get up"), "guest got up")
local h, g = host(), guest()
g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
g.ship.vel = { 0, 0, 0 }
coop.dock(T.state(), h, g, game.ctx)
T.assert(coop.dock(T.state(), g, h, game.ctx), "guest accepted the dock")
T.assert(coop.visit(T.state(), g, h, game.ctx), "guest steps into the host Villa")
g = guest()
g.vbody = avatar.new(layout.of(host()), layout.base().nav.nodes.annex_door, 1.57)
annex.grant(host(), 3)
local credits = host().credits
T.assert(annex.enter(T.state(), guest(), game.ctx), "guest steps into the Annex")
T.wait(1)
T.assert(annex.fit(T.state(), guest(), "1:L", "pool", game.ctx), "guest fits the pool")
T.wait(1)
T.assert(annex.room_of(host(), "1:L") == "pool", "the pool is on the host")
T.assert(annex.count(host()) == 1, "two anchors were the host's")
T.assert(host().credits == credits, "no credits changed hands")
T.assert(guest().home == nil or guest().home.annex == nil, "the guest's Annex was not written")
local vol = annex.water_volume(host(), "1:L")
g = guest()
g.annex_run.body.pos = { (vol[1] + vol[4]) / 2, -0.2, (vol[3] + vol[6]) / 2 }
g.annex_run.swim_ticks = annex.REFRESH_TICKS
g.annex_run.swam = true
local box = annex.room_box(host(), "1:L")
g.annex_run.body.pos = { box[1] + 0.3, -0.2, (vol[3] + vol[6]) / 2 }
T.wait(8)
T.assert(buffs.active(T.state(), guest(), "refreshed"), "the guest is refreshed")
T.assert(not buffs.active(T.state(), host(), "refreshed"), "the host was not buffed")
T.assert(heard(guest(), "You feel refreshed."), "the guest hears it")
T.assert(annex.fit(T.state(), guest(), "1:R", "sauna", game.ctx), "guest fits a sauna")
T.wait(1)
T.assert(annex.room_of(host(), "1:R") == "sauna", "the sauna is on the host")
T.assert(annex.count(host()) == 0, "the last anchor was the host's")
T.assert(game.VERSION == 26, "version still 26")
T.assert(true, "guest annex rooms path finished")
