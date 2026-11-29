-- SPDX-License-Identifier: MIT
-- add-galley-2: place galley furniture, cook a learned recipe from a fresh
-- harvest, and serve a plated course. VERSION stays 25. Also run with
-- --restore-every-tick; that run must finish on the same hash.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local cooking = require("sim.cooking")
local decor = require("sim.decor")
local game = require("sim.game")
local homeedit = require("sim.homeedit")
local kitchen = require("sim.kitchen")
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

place("oven", 1)
place("grill", 1)
place("crock", 1)
T.assert(get().home == nil or get().home.pantry2 == nil, "placing the galley does not open pantry2")

local p = get()
T.assert(cooking.learn(T.state(), p, "pear_salad", game.ctx), "learned the salad")
T.assert(p.home and p.home.pantry2 and p.home.pantry2.known.pear_salad, "pantry2 appears when a recipe is learned")
kitchen.stock(p, "sunfruit", 1)
kitchen.stock(p, "moonpear", 1)
T.assert(cooking.note_fresh(T.state(), p, "sunfruit"), "the sunfruit is a fresh harvest")
T.assert(cooking.start(T.state(), p, "pear_salad", game.ctx), "the new recipe starts")
T.assert(p.cooking and p.cooking.quality == 1.5, "home-grown lengthens the meal")
T.wait(200)
p = get()
T.assert(p.cooking == false, "the salad is done")
T.assert(p.meals == 1, "a learned recipe became a meal")
T.assert(p.buffs and p.buffs.fed and p.buffs.calm, "fed and calm, and nothing stronger")
local defs = require("sim.buffs").defs()
T.assert(defs.fed.stats.charge_regen == 1.5, "fed is still the small buff")

T.assert(cooking.learn(T.state(), p, "moon_tea", game.ctx), "learned the tea")
kitchen.stock(p, "moonpear", 1)
T.assert(cooking.plate(T.state(), p, "moon_tea", game.ctx), "plated a course into the pantry")
T.assert(cooking.serve_plates(T.state(), p, { "moon_tea" }, game.ctx), "served the plated course")
T.assert(p.meals == 2, "the plated course was eaten")

kitchen.stock(p, "sunfruit", 1)
local crock
for _, o in ipairs(p.decor.placed) do
  if o.kind == "crock" then crock = o.id end
end
T.assert(crock ~= nil, "the crock was placed")
T.assert(cooking.start_crock(T.state(), p, crock, "pickles", game.ctx), "the crock starts")
require("sim.clock").skip(T.state(), 20)
T.assert(cooking.collect_crock(T.state(), p, crock, game.ctx), "the pickle is ready on the clock")
T.assert((p.pantry.pickle or 0) >= 1, "the crock stocked the pantry")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "galley path finished")
