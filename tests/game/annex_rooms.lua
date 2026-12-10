-- SPDX-License-Identifier: MIT
-- add-annex-rooms: wake, enter the Annex, fit the pool, swim and dive, leave
-- refreshed, and fit an observatory. VERSION stays 26.
-- Also run with --restore-every-tick.
local T = saucer.test
local annex = require("sim.annex")
local ap = require("sim.autopilot")
local buffs = require("sim.buffs")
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
T.assert(ap.pick(T, 1, get, "Get up"), "got up")
T.assert(ap.walk_to(T, 1, get, "annex_door"), "walked to the fold door")
T.assert(annex.enter(T.state(), get(), game.ctx), "stepped into the Annex")
T.wait(1)
local p = get()
annex.grant(p, 3)
T.assert(annex.fit(T.state(), p, "1:L", "pool", game.ctx), "the bay holds a pool")
T.wait(1)
T.assert(annex.room_of(get(), "1:L") == "pool", "the pool is fitted")
local vol = annex.water_volume(get(), "1:L")
T.assert(vol ~= nil, "the pool has a water volume")
p = get()
p.annex_run.body.pos = { (vol[1] + vol[4]) / 2, -0.15, (vol[3] + vol[6]) / 2 }
p.annex_run.body.pitch = 0
T.wait(20)
p = get()
T.assert(not annex.underwater(T.state(), p), "floating keeps the eyes above water")
p.annex_run.body.pitch = -1.0
T.wait(80)
p = get()
T.assert(annex.underwater(T.state(), p), "looking down dives")
T.assert(p.annex_run ~= nil, "nobody drowned")
p.annex_run.swim_ticks = annex.REFRESH_TICKS
p.annex_run.swam = true
local box = annex.room_box(p, "1:L")
p.annex_run.body.pos = { box[1] + 0.3, p.annex_run.body.pos[2], (vol[3] + vol[6]) / 2 }
p.annex_run.body.pitch = 0
T.wait(8)
p = get()
T.assert(buffs.active(T.state(), p, "refreshed"), "a short swim leaves you refreshed")
T.assert(heard(p, "You feel refreshed."), "the buff is said out loud")
T.assert(annex.fit(T.state(), p, "1:R", "observatory", game.ctx), "the other bay holds an observatory")
T.wait(1)
T.assert(annex.room_of(get(), "1:R") == "observatory", "the observatory is fitted")
p = get()
p.annex_run.room = "1:R"
T.assert(annex.use_room(T.state(), p, game.ctx), "the Observatory's console opens")
-- add-wonders-coop: the Observatory is the Navigator's console; the sky scan is one of its rows
T.assert(p.panel and p.panel.kind == "navigator", "the Navigator's console")
local pn = require("sim.panel")
local row = pn.rows(T.state(), p)[pn.find(T.state(), p, "Scan the sky")]
row.act(T.state(), p, row)
T.assert(p.obs_scan and p.obs_scan[T.state().sector_id or 1], "a lead was marked")
T.assert(game.VERSION == 27, "version still 27")
T.assert(true, "annex rooms path finished")
