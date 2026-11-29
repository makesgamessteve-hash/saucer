-- SPDX-License-Identifier: MIT
-- add-fold-annex: a docked guest enters the host's Annex, unfurls a segment
-- with the host's anchor, fits a greenhouse, and the host is refused a fold.
-- Run with --local-players 2.
local T = saucer.test
local annex = require("sim.annex")
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local coop = require("sim.coop")
local galaxy = require("sim.galaxy")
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
annex.grant(host(), 2)
local credits = host().credits
T.assert(annex.enter(T.state(), guest(), game.ctx), "guest steps into the Annex")
T.wait(1)
T.assert(guest().annex_run and guest().annex_run.host == 1, "the visit is the host's Annex")
T.assert(heard(guest(), annex.GREET), "the guest hears the first-visit message")
T.assert(annex.unfurl(T.state(), guest(), game.ctx), "guest unfurls with the host's anchor")
T.wait(1)
T.assert(annex.segments(host()) == 2, "the host's corridor grew")
T.assert(guest().home == nil or guest().home.annex == nil, "the guest's own Annex was not written")
T.assert(annex.fit(T.state(), guest(), "1:R", "greenhouse", game.ctx), "guest fits a greenhouse")
T.wait(1)
T.assert(annex.room_of(host(), "1:R") == "greenhouse", "the greenhouse is on the host")
T.assert(annex.count(host()) == 0, "both anchors were the host's")
T.assert(host().credits == credits, "no credits changed hands")
local ok, why = galaxy.propose(T.state(), host(), 2, game.ctx)
T.assert(not ok and why == "Someone is in the Annex", "the host cannot fold")
T.assert(heard(host(), "Someone is in the Annex"), "the host is told why")
T.assert(game.VERSION == 26, "version still 26")
T.assert(true, "guest annex path finished")
