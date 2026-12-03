-- SPDX-License-Identifier: MIT
-- add-pets: a docked guest feeds and plays with the host's pet, and cannot
-- take it home. Run with --local-players 2.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local coop = require("sim.coop")
local game = require("sim.game")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")
local pets = require("sim.pets")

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
local pet = pets.adopt(T.state(), host(), "ember_newt", "shop", { deck = 1, x = 0, z = 2 })
T.assert(pet ~= nil, "the host has a newt")
kitchen.ensure(host())
host().pantry.pet_crumbs = 1
g = guest()
g.vbody = avatar.new(layout.of(host()), { pet.x, layout.of(host()).decks[1].floor, pet.z }, 0)
T.assert(pets.near_pet(T.state(), g, pet), "the guest can reach the newt")
T.assert(pets.feed(T.state(), g, pet.id, game.ctx), "guest feeds the newt")
T.assert(pets.play(T.state(), g, pet.id, game.ctx), "guest plays with the newt")
T.assert(heard(guest(), "You feed the Ember-newt."), "guest feeding is said out loud")
T.assert(pets.take(T.state(), guest(), pet.id, game.ctx) == false, "the guest cannot take the pet")
T.assert(pets.count(host()) == 1, "the newt stayed on the host")
T.assert(guest().home == nil or guest().home.pets == nil, "the guest's pets table was not written")
T.assert(game.VERSION == 26, "version still 26")
T.assert(true, "pets guest path finished")
