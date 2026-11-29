-- SPDX-License-Identifier: MIT
-- add-decor-sources: a docked guest pockets a relic piece and a souvenir into
-- the host store and places them. Ship systems stay host-only.
-- Run with --local-players 2.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local coop = require("sim.coop")
local decor = require("sim.decor")
local decorgen = require("sim.decorgen")
local game = require("sim.game")
local home = require("sim.home")
local homeedit = require("sim.homeedit")
local layout = require("sim.layout")

local function host() return T.state().players[1] end
local function guest() return T.state().players[2] end
local function spot(p, kind, deck)
  local def = decor.furniture(kind)
  local body = { pos = { 0, 0, 30 } }
  for x = -6, 6, 0.5 do
    for z = -6, 6, 0.5 do
      if decor.can_place(p, def, deck, x, z, 0, body) then return x, z end
    end
  end
  return nil
end

T.assert(#T.state().players == 2, "two players")
T.assert(game.VERSION == 25, "state version stays 25")
T.assert(ap.pick(T, 1, host, "Get up"), "host got up")
T.assert(ap.pick(T, 2, guest, "Get up"), "guest got up")
local h, g = host(), guest()
g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
g.ship.vel = { 0, 0, 0 }
coop.dock(T.state(), h, g, game.ctx)
T.assert(coop.dock(T.state(), g, h, game.ctx), "guest accepted the dock")
T.assert(coop.visit(T.state(), g, h, game.ctx), "guest steps into the host Villa")

local st = T.state()
local a, b = st.sector.sites[1], st.sector.sites[2]
local saved = {
  { city = a.city, relic = a.relic, seed = a.seed, civ = a.civ },
  { city = b.city, relic = b.relic, seed = b.seed, civ = b.civ },
}
a.relic, a.city, a.seed, a.civ = true, nil, 88011, 1
b.city, b.relic, b.seed, b.civ = true, nil, 88012, 2
g = guest()
local site0 = g.site
g.looted["1:1"] = true
g.berth = { phase = "landed", kind = "surface", site = 2 }
g.site = 2
T.assert(decorgen.claim(st, g, "decor:relic:1", game.ctx), "guest pockets a relic piece into the host store")
T.assert(decorgen.claim(st, g, "decor:keep:2", game.ctx), "guest pockets a souvenir into the host store")
local relic_id = host().home.curios.claimed["decor:relic:1"]
local keep_id = host().home.curios.claimed["decor:keep:2"]
T.assert(relic_id and keep_id, "both pieces are on the host")
T.assert(guest().home == nil or guest().home.curios == nil, "the guest did not gain a curios table")
T.assert(host().decor.store[relic_id] == 1 and host().decor.store[keep_id] == 1, "the host store holds them")
a.city, a.relic, a.seed, a.civ = saved[1].city, saved[1].relic, saved[1].seed, saved[1].civ
b.city, b.relic, b.seed, b.civ = saved[2].city, saved[2].relic, saved[2].seed, saved[2].civ
g.berth = nil
g.site = site0

local y = layout.base().decks[1].floor
g.vbody = avatar.new(layout.of(host()), { 0, y, 0 }, 0)
g.vbody.pos = { 0, y, 30 }
for _, kind in ipairs({ relic_id, keep_id }) do
  local x, z = spot(host(), kind, 1)
  T.assert(x ~= nil, "a spot for the piece")
  homeedit.enter(st, g, game.ctx)
  T.assert(homeedit.start_store(st, g, kind, game.ctx), "guest takes it from the host store")
  T.assert(homeedit.place_now(st, g, game.ctx, 1, x, z, 0), "guest places it in the host Villa")
  homeedit.leave(st, g, game.ctx, true)
end
local kinds = {}
for _, o in ipairs(host().decor.placed) do kinds[o.kind] = true end
T.assert(kinds[relic_id] and kinds[keep_id], "both pieces stand in the host Villa")
T.assert(guest().decor == nil, "nothing was placed in the guest's own store")
T.assert(home.sleep(st, guest(), game.ctx) == false, "sleep-and-save stays host-only")
T.assert(homeedit.guest_may("lab") == false, "the lab stays host-only")
T.assert(homeedit.guest_may("trade") == false, "trade stays host-only")
T.assert(homeedit.guest_may("hatch") == false, "the hatch stays host-only")
T.assert(homeedit.guest_may("kitchen") == true, "placing decor is home-life")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "guest decor path finished")
