-- SPDX-License-Identifier: MIT
-- add-room-plans: a docked guest applies a plan, swaps a room and repaints,
-- on the host's Villa. Ship systems stay where they are. Run with
-- --local-players 2 --viewports 2.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local layout = require("sim.layout")
local plans = require("sim.plans")
local walkgrid = require("sim.walkgrid")
local coop = require("sim.coop")
local game = require("sim.game")

local st = T.state()
T.assert(#st.players == 2, "two players")
local function host() return T.state().players[1] end
local function guest() return T.state().players[2] end

T.assert(ap.pick(T, 1, host, "Get up"), "host got up")
T.assert(ap.pick(T, 2, guest, "Get up"), "guest got up")

local ctx = game.ctx
local h, g = host(), guest()
g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
g.ship.vel = { 0, 0, 0 }
coop.dock(T.state(), h, g, ctx)
T.assert(coop.dock(T.state(), g, h, ctx), "guest accepted the dock")
T.assert(coop.docked(T.state(), host(), guest()), "the Villas are docked")
T.assert(coop.visit(T.state(), guest(), host(), ctx), "guest steps into the host Villa")
T.assert(guest().visiting == 1, "guest is visiting the host")

-- stand in the open dome so a cabin swap cannot bury the guest
guest().vbody.pos = { 0, 0.6, 1.5 }
T.assert(plans.apply(T.state(), guest(), { dome = "walled" }, ctx), "guest walled the host dome")
T.assert(plans.apply(T.state(), guest(), { lower = "shift_port" }, ctx), "guest widened the host bedroom")
T.assert(plans.swap_rooms(T.state(), guest(), "Bedroom", "Bathroom", ctx), "guest swapped the cabins")
T.assert(plans.apply(T.state(), guest(), {
  finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "cool" },
}, ctx), "guest repainted the bedroom")

T.assert(host().home and host().home.plan and host().home.plan.swap == true, "the plan is on the host")
T.assert(host().home.plan.dome == "walled" and host().home.plan.lower == "shift_port", "preset and walls stuck")
T.assert(host().home.plan.finishes and host().home.plan.finishes[1].floor == "coral", "the finish is on the host")
T.assert(guest().home == nil, "the guest's own Villa was not edited")

local L = layout.of(host())
T.assert(walkgrid.stations_ok(L), "the guest's plan still reaches every station")
local bed = layout.piece(L, "bed")
T.assert((bed.box[1] + bed.box[3]) / 2 < 0, "the host's bed moved to port")
local helm
for _, f in ipairs(L.furniture) do if f.kind == "helm_desk" then helm = f end end
T.assert(helm and math.abs(helm.box[1] + helm.box[3]) < 0.05, "the helm stayed fixed")
local lab
for _, s in ipairs(L.stations) do if s.kind == "lab" then lab = s end end
T.assert(lab and math.abs(lab.pos[1] - (-4.7)) < 0.01, "the lab bench stayed fixed")

local function as_guest()
  local h = host()
  local L = layout.of(h)
  h.doors = h.doors or {}
  for i = 1, #(L.doors or {}) do h.doors[i] = 1 end
  return { body = guest().vbody, home = h.home, doors = h.doors, index = h.index }
end
T.assert(ap.walk_to(T, 2, as_guest, "bed", 0.55, 1400), "guest walked to the swapped bed")
T.assert(avatar.room(layout.of(host()), guest().vbody) == "Bedroom", "guest is in the bedroom")

T.assert(not plans.apply(T.state(), guest(), { lower = "sealed" }, ctx), "guest cannot seal the cabins")
T.assert(host().home.plan.lower == "shift_port", "the refused plan did not replace the host's")
T.assert(true, "guest room plans path finished")
