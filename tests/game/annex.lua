-- SPDX-License-Identifier: MIT
-- add-fold-annex: wake, walk to the bedroom fold door, enter the stub,
-- unfurl a segment with an anchor, fit a greenhouse, and be refused a fold.
-- VERSION is 26. Also run with --restore-every-tick.
local T = saucer.test
local annex = require("sim.annex")
local ap = require("sim.autopilot")
local galaxy = require("sim.galaxy")
local game = require("sim.game")

local function get() return T.state().players[1] end
local function heard(p, text)
  for i = #p.msgs, 1, -1 do
    if p.msgs[i].text:find(text, 1, true) then return true end
  end
  return false
end

T.assert(game.VERSION == 27, "state version is 27")
T.assert(get().home == nil, "a new game has no home table")
T.wait(5)
T.assert(get().home == nil, "stepping does not create the Annex")
T.assert(ap.pick(T, 1, get, "Get up"), "got up")
T.assert(ap.walk_to(T, 1, get, "annex_door"), "walked to the fold door")
T.assert(annex.enter(T.state(), get(), game.ctx), "stepped into the Annex")
T.wait(1)
T.assert(get().annex_run ~= nil, "the visit is live")
T.assert(heard(get(), annex.GREET), "the first visit explains the fold")
T.assert(annex.segments(get()) == 1, "the stub is one free segment")
T.assert(get().home and get().home.annex, "progress lives on p.home.annex")
local credits = get().credits
annex.grant(get(), 2)
T.assert(annex.unfurl(T.state(), get(), game.ctx), "an anchor unfurls a segment")
T.wait(1)
T.assert(annex.segments(get()) == 2, "the corridor is two segments")
T.assert(annex.count(get()) == 1, "one anchor was spent")
T.assert(annex.fit(T.state(), get(), "1:L", "greenhouse", game.ctx), "the bay holds a greenhouse")
T.wait(1)
T.assert(annex.room_of(get(), "1:L") == "greenhouse", "the greenhouse is fitted")
T.assert(get().credits == credits, "rooms are not paid for with credits")
local ok, why = galaxy.propose(T.state(), get(), 2, game.ctx)
T.assert(not ok and why == "Someone is in the Annex", "folding is refused")
T.assert(heard(get(), "Someone is in the Annex"), "the refusal is said out loud")
T.assert(game.VERSION == 27, "version still 27")
T.assert(true, "annex path finished")
