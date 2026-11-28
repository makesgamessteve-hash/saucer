-- SPDX-License-Identifier: MIT
-- add-room-plans: apply a partition preset, wall the dome, swap the cabins,
-- repaint a room, and keep every station reachable. A sealing plan is refused.
local T = saucer.test
local ap = require("sim.autopilot")
local avatar = require("sim.avatar")
local layout = require("sim.layout")
local plans = require("sim.plans")
local walkgrid = require("sim.walkgrid")
local game = require("sim.game")

local get = function() return T.state().players[1] end
local function said(s)
  for _, m in ipairs(get().msgs or {}) do if m.text:find(s, 1, true) then return true end end
  return false
end

T.assert(game.VERSION == 25, "state version stays 25")
T.assert(get().mode == "wake", "wakes up to the title card")
T.assert(get().home == nil, "a new game has no home table")
T.assert(ap.pick(T, 1, get, "Get up"), "picked Get up")
T.assert(get().mode == "walk", "standing in the Villa")

local ctx = game.ctx
local p = get()
-- the kitchen is still a walk away once the dome has walls
T.assert(plans.apply(T.state(), p, { dome = "walled" }, ctx), "walled the dome")
T.assert(plans.apply(T.state(), p, { lower = "shift_port" }, ctx), "widened the bedroom")
local L = layout.of(get())
T.assert(walkgrid.stations_ok(L), "stations stay reachable after the presets")
-- the pathfinder sees closed doors as walls; open them the way a walk would
for i = 1, #(L.doors or {}) do p.doors[i] = 1 end
local helm
for _, f in ipairs(L.furniture) do if f.kind == "helm_desk" then helm = f end end
T.assert(helm and math.abs((helm.box[1] + helm.box[3]) / 2) < 0.01, "the helm did not move")

T.assert(ap.walk_to(T, 1, get, "kitchen", 0.45, 900), "walked to the kitchen through the new walls")
T.assert(avatar.room(layout.of(get()), get().body) == "Kitchen", "in the kitchen")

T.assert(plans.swap_rooms(T.state(), get(), "Bedroom", "Bathroom", ctx), "swapped the cabins")
T.assert(get().home.plan.swap == true, "the swap is stored")
local bed = layout.piece(layout.of(get()), "bed")
local bcx = (bed.box[1] + bed.box[3]) / 2
T.assert(bcx < 0, "the bed moved to port")
T.assert(walkgrid.stations_ok(layout.of(get())), "stations stay reachable after the swap")

T.assert(plans.apply(T.state(), get(), {
  finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "cool" },
}, ctx), "repainted the bedroom")
local fin = layout.of(get()).finishes
T.assert(fin and fin[1].floor == "coral" and fin[1].wall == "obsidian" and fin[1].tint_id == "cool",
  "floor, wall and light tint are on the bedroom")

T.assert(ap.walk_to(T, 1, get, "bed", 0.5, 1200), "walked to the swapped bed")

local before = get().home.plan.lower
T.assert(not plans.apply(T.state(), get(), { lower = "sealed" }, ctx), "a sealing plan is refused")
T.assert(get().home.plan.lower == before, "the refused plan did not stick")
T.assert(said("That plan doesn't work"), "the refusal says why")
T.assert(true, "room plans path finished")
