-- SPDX-License-Identifier: MIT
-- add-decor-sources: pocket a relic decor piece and a planet souvenir, then
-- place both from the furniture store. VERSION stays 25. Also run with
-- --restore-every-tick; that run must finish on the same hash.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local decor = require("sim.decor")
local decorgen = require("sim.decorgen")
local game = require("sim.game")
local homeedit = require("sim.homeedit")
local layout = require("sim.layout")

local function get() return T.state().players[1] end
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
local function place(kind, deck)
  local p = get()
  local x, z = spot(p, kind, deck)
  T.assert(x ~= nil, "a spot for the piece")
  local y = layout.base().decks[deck].floor
  p.mode, p.panel = "walk", false
  p.body = avatar.new(layout.of(p), { 0, y, 0 }, 0)
  p.body.pos = { 0, y, 30 }
  homeedit.enter(T.state(), p, game.ctx)
  T.assert(homeedit.start_store(T.state(), p, kind, game.ctx), "picked the piece from the store")
  T.assert(homeedit.place_now(T.state(), p, game.ctx, deck, x, z, 0), "placed the piece")
  homeedit.leave(T.state(), p, game.ctx, true)
end

T.assert(game.VERSION == 25, "state version stays 25")
T.assert(get().home == nil, "a new game has no home table")
T.wait(5)
T.assert(get().home == nil, "stepping does not create p.home")
T.assert(ap.pick(T, 1, get, "Get up"), "got up")

local st = T.state()
local sites = st.sector.sites
T.assert(#sites >= 2, "the sector has two sites")
local a, b = sites[1], sites[2]
local saved = {
  { city = a.city, relic = a.relic, seed = a.seed, civ = a.civ },
  { city = b.city, relic = b.relic, seed = b.seed, civ = b.civ },
}
a.relic, a.city, a.seed, a.civ = true, nil, 88001, 1
b.city, b.relic, b.seed, b.civ = true, nil, 88002, 2
local p = get()
local site0 = p.site
p.looted["1:1"] = true
p.berth = { phase = "landed", kind = "surface", site = 2 }
p.site = 2
T.assert(decorgen.claim(st, p, "decor:relic:1", game.ctx), "pocketed a relic decor piece")
T.assert(p.home and p.home.curios, "curios appears when a piece is pocketed")
local relic_id = p.home.curios.claimed["decor:relic:1"]
T.assert(decor.furniture(relic_id).source == "relic", "the relic piece is in the store")
T.assert(decorgen.claim(st, p, "decor:keep:2", game.ctx), "pocketed a planet souvenir")
local keep_id = p.home.curios.claimed["decor:keep:2"]
T.assert(decor.furniture(keep_id).source == "keep", "the souvenir is a keepsake")
T.assert(decorgen.claim(st, p, "decor:relic:1", game.ctx) == false, "the relic piece is pocketed once")
a.city, a.relic, a.seed, a.civ = saved[1].city, saved[1].relic, saved[1].seed, saved[1].civ
b.city, b.relic, b.seed, b.civ = saved[2].city, saved[2].relic, saved[2].seed, saved[2].civ
p.berth = nil
p.site = site0

place(relic_id, 1)
place(keep_id, 1)
local kinds = {}
for _, o in ipairs(get().decor.placed) do kinds[o.kind] = true end
T.assert(kinds[relic_id] and kinds[keep_id], "both pieces are placed")
T.assert(decor.comfort(T.state(), get()) >= 1, "placed decor counts toward comfort")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "decor path finished")
