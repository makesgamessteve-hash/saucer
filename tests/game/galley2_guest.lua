-- SPDX-License-Identifier: MIT
-- add-galley-2: a docked guest cooks a new recipe from the host pantry and
-- the two of them share a two-course meal. Run with --local-players 2.
local T = saucer.test
local ap = require("sim.autopilot")
local buffs = require("sim.buffs")
local cooking = require("sim.cooking")
local coop = require("sim.coop")
local game = require("sim.game")
local home = require("sim.home")
local homeedit = require("sim.homeedit")
local kitchen = require("sim.kitchen")

local function host() return T.state().players[1] end
local function guest() return T.state().players[2] end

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

T.assert(cooking.learn(T.state(), g, "pear_salad", game.ctx), "the guest learns a recipe")
T.assert(guest().home.pantry2.known.pear_salad, "the recipe is the guest's")
T.assert(host().home == nil or host().home.pantry2 == nil or host().home.pantry2.known == nil,
  "the host did not learn it")
kitchen.stock(host(), "sunfruit", 1)
kitchen.stock(host(), "honey", 1)
T.assert(cooking.start(T.state(), guest(), "pear_salad", game.ctx), "the guest cooks the host's fruit")
T.assert((host().pantry.sunfruit or 0) == 0, "the fruit came out of the host pantry")
T.assert(guest().pantry.sunfruit == nil and guest().pantry.honey == nil, "nothing went into the guest pantry")
T.wait(200)
T.assert(guest().meals == 1, "the guest finished the new recipe")
T.assert(buffs.active(T.state(), guest(), "fed"), "the guest is fed")
T.assert(buffs.active(T.state(), host(), "fed"), "the host shares the meal")

T.assert(cooking.learn(T.state(), g, "moon_tea", game.ctx), "learned the second course")
T.assert(cooking.learn(T.state(), g, "crumb_mash", game.ctx), "learned the mash")
kitchen.stock(host(), "moonpear", 1)
kitchen.stock(host(), "pet_crumbs", 1)
T.assert(cooking.serve(T.state(), guest(), { "moon_tea", "crumb_mash" }, game.ctx), "a shared two-course meal")
T.wait(200)
T.assert(guest().cooking == false, "the courses are done")
T.assert(buffs.active(T.state(), guest(), "calm") and buffs.active(T.state(), host(), "calm"), "both are calm")
T.assert(buffs.active(T.state(), guest(), "fed") and buffs.active(T.state(), host(), "fed"), "both stay fed")
T.assert(home.sleep(T.state(), guest(), game.ctx) == false, "sleep-and-save stays host-only")
T.assert(homeedit.guest_may("lab") == false, "the lab stays host-only")
T.assert(homeedit.guest_may("trade") == false, "trade stays host-only")
T.assert(homeedit.guest_may("hatch") == false, "the hatch stays host-only")
T.assert(homeedit.guest_may("kitchen") == true, "the galley is home-life")
T.assert(game.VERSION == 25, "version still 25")
T.assert(true, "guest galley path finished")
