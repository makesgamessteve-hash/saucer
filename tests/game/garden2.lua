-- SPDX-License-Identifier: MIT
-- add-home-garden-2: place a pot, plant, water, grow under a lamp, harvest
-- and cook. VERSION stays 25. Also run with --restore-every-tick.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local clock = require("sim.clock")
local decor = require("sim.decor")
local game = require("sim.game")
local garden = require("sim.garden")
local home = require("sim.home")
local homeedit = require("sim.homeedit")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")

local function get() return T.state().players[1] end
local function row(rows, prefix)
  for _, r in ipairs(rows) do
    if r.text:find(prefix, 1, true) then return r end
  end
  return nil
end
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
  T.assert(x ~= nil, "a spot for the " .. kind)
  local y = layout.base().decks[deck].floor
  p.mode, p.panel = "walk", false
  p.body = avatar.new(layout.of(p), { 0, y, 0 }, 0)
  p.body.pos = { 0, y, 30 }
  decor.buy_furniture(p, kind)
  homeedit.enter(T.state(), p, game.ctx)
  T.assert(homeedit.start_store(T.state(), p, kind, game.ctx), "picked " .. kind .. " from the store")
  T.assert(homeedit.place_now(T.state(), p, game.ctx, deck, x, z, 0), "placed the " .. kind)
  homeedit.leave(T.state(), p, game.ctx, true)
  return x, z
end

T.assert(game.VERSION == 25, "state version stays 25")
T.assert(get().home == nil, "a new game has no home table")
T.wait(5)
T.assert(get().home == nil, "stepping does not create p.home")
T.assert(ap.pick(T, 1, get, "Get up"), "got up")

local px, pz = place("pot", 2)
T.assert(get().home == nil or get().home.pots == nil, "an empty pot does not store pots")
home.USE.garden(T.state(), get())
local plant = row(decor.garden_rows(T.state(), get(), game.ctx), "Plant Glowmoss in Clay pot")
T.assert(plant ~= nil, "the garden offers Glowmoss for the pot")
plant.act(T.state(), get())
garden.resolve(T.state(), game.ctx)
T.wait(1)
local id = get().decor.placed[#get().decor.placed].id
T.assert(garden.slot(get(), id, 1) ~= nil, "the seed is in the pot")
T.assert(get().home and get().home.pots, "p.home.pots appears on the first planting")
local water = row(decor.garden_rows(T.state(), get(), game.ctx), "Water Clay pot")
T.assert(water ~= nil, "the pot can be watered")
water.act(T.state(), get())
garden.resolve(T.state(), game.ctx)
T.wait(1)
clock.skip(T.state(), 30)
T.assert(garden.stage(T.state(), get(), id, 1) == 2, "thirty minutes in the dim is only a sprout")
local lx, lz = spot(get(), "grow_lamp", 2)
T.assert(lx ~= nil, "a spot for the lamp")
-- keep the lamp beside the pot; the search may land far away
lx, lz = px + 0.8, pz
local y = layout.base().decks[2].floor
get().body.pos = { 0, y, 30 }
decor.buy_furniture(get(), "grow_lamp")
homeedit.enter(T.state(), get(), game.ctx)
T.assert(homeedit.start_store(T.state(), get(), "grow_lamp", game.ctx), "lamp in hand")
local ok = homeedit.place_now(T.state(), get(), game.ctx, 2, lx, lz, 0)
if not ok then
  ok = homeedit.place_now(T.state(), get(), game.ctx, 2, px, pz + 0.8, 0)
  lz = pz + 0.8
  lx = px
end
T.assert(ok, "the grow lamp stands by the pot")
homeedit.leave(T.state(), get(), game.ctx, true)
T.assert(garden.stage(T.state(), get(), id, 1) == 2, "adding the lamp does not rewrite the time already passed")
local _, why = garden.light_factor(layout.of(get()), get(), 2, px, pz)
T.assert(why == "lamp", "the pot is under the lamp")
local again = row(decor.garden_rows(T.state(), get(), game.ctx), "Water Clay pot")
T.assert(again ~= nil, "the sprout can be watered again")
again.act(T.state(), get())
garden.resolve(T.state(), game.ctx)
T.wait(1)
clock.skip(T.state(), 15)
T.assert(garden.stage(T.state(), get(), id, 1) == 4, "under the lamp the sprout finishes")
local harvest = row(decor.garden_rows(T.state(), get(), game.ctx), "Harvest Clay pot")
T.assert(harvest ~= nil, "the ripe pot can be harvested")
harvest.act(T.state(), get())
garden.resolve(T.state(), game.ctx)
T.wait(1)
T.assert((get().pantry.glowcap or 0) >= 1, "the glowcap is in the pantry")
T.assert(kitchen.start(T.state(), get(), "glowcap_stew", game.ctx), "the harvest cooks")
T.wait(220)
T.assert(get().cooking == false, "the stew is done")
T.assert(get().meals == 1, "a harvested ingredient became a meal")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "garden path finished")
