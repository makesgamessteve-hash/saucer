-- SPDX-License-Identifier: MIT
-- add-pets: wake, adopt, feed, play, fit a habitat and hatch an egg.
-- VERSION stays 26. Also run with --restore-every-tick.
local T = saucer.test
local annex = require("sim.annex")
local ap = require("sim.autopilot")
local game = require("sim.game")
local items = require("sim.items")
local kitchen = require("sim.kitchen")
local pets = require("sim.pets")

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
-- the pet lives in the living room; walk there the way a player would
T.assert(ap.walk_to(T, 1, get, "living"), "walked to the living room")
local p = get()
local pet = pets.adopt(T.state(), p, "puffball", "shop", {
  deck = 1, x = p.body.pos[1], z = p.body.pos[3],
})
T.assert(pet ~= nil, "a puffball joined the house")
T.assert(p.home and p.home.pets and pets.count(p) == 1, "pets is lazy on the host")
T.assert(not pets.sulking(T.state(), p, pet), "a new pet is not neglected")
T.assert(pets.near_pet(T.state(), p, pet), "the host is in reach of the puffball")
kitchen.ensure(p)
p.pantry.pet_crumbs = 2
T.assert(pets.feed(T.state(), p, pet.id, game.ctx), "fed the puffball")
T.assert(pets.play(T.state(), p, pet.id, game.ctx), "played with the puffball")
T.assert(heard(get(), "You feed the Puffball."), "feeding is said out loud")
T.wait(12)
T.assert(pets.get(get(), pet.id) ~= nil, "the pet did not die")
T.assert(pets.count(get()) == 1, "no breeding and no leaving")
annex.grant(get(), 2)
T.assert(ap.walk_to(T, 1, get, "annex_door"), "walked to the fold door")
T.assert(annex.enter(T.state(), get(), game.ctx), "stepped into the Annex")
T.wait(1)
T.assert(annex.fit(T.state(), get(), "1:L", "habitat", game.ctx), "the bay holds a habitat")
T.assert(annex.room_of(get(), "1:L") == "habitat", "the habitat is fitted")
local it = items.stamp(get(), pets.egg_item("glow_moth", true), 1, nil)
get().hold[#get().hold + 1] = it
local box = annex.room_box(get(), "1:L")
p = get()
p.annex_run.body.pos = { (box[1] + box[3]) / 2, 0, (box[2] + box[4]) / 2 }
T.assert(pets.hatch(T.state(), p, it.uid, game.ctx), "the moth egg hatched in the habitat")
T.assert(pets.count(get()) == 2, "two pets live in the house")
T.assert(pets.take(T.state(), get(), pet.id, game.ctx) == false, "a pet cannot be taken")
T.assert(game.VERSION == 27, "version still 27")
T.assert(true, "pets path finished")
