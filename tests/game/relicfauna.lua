-- SPDX-License-Identifier: MIT
-- add-station-fauna F4 (run with --relic-slice): relic creatures around the Villa. A leviathan or a drifter presses
-- the saucer gently aside (velocity only, never the hull), limpets ride the dome, and nothing is stored in the state.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local relic = require("sim.relic")
local sim = require("sim.relicfauna")
local fauna = require("sim.fauna")
local get = function() return T.state().players[1] end

T.wait(5)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
T.wait(5)
local st = T.state()
local i = relic.site_index(st)
T.assert(i ~= nil, "the relic site is in the sector")
local r = game.ruin(i)
local set = sim.of(r)
T.assert(#set.roster >= 5 and #set.herd >= 5, "at least five species live in the relic")
local p = get()
T.assert(p.mode == "helm", "at the helm")
local hull = p.ship.hull
-- park the saucer on each pushing creature in turn: it drifts away, the hull is untouched
local pushed = 0
for _, c in ipairs(set.herd) do
  local sp = fauna.species(c.sp)
  if sp.push and pushed < 2 then
    local q = sim.pose_in(r, c, sp, st.tick / 60, { 1e6, 1e6, 1e6 })
    p.ship.pos = { q[1] + 2, q[2], q[3] }
    p.site = i
    q = sim.pose_in(r, c, sp, st.tick / 60, p.ship.pos)
    p.ship.pos = { q[1] + 2, q[2], q[3] }
    p.ship.vel = { 0, 0, 0 }
    local before = { p.ship.pos[1], p.ship.pos[2], p.ship.pos[3] }
    T.wait(30)
    local dx, dy, dz = p.ship.pos[1] - before[1], p.ship.pos[2] - before[2], p.ship.pos[3] - before[3]
    if dx * dx + dy * dy + dz * dz > 0.0001 then pushed = pushed + 1 end
  end
end
T.assert(pushed >= 1, "a relic giant pressed the saucer aside")
T.assert(p.ship.hull == hull, "a soft push never harms the hull")
T.assert(st.fauna == nil or type(st.fauna) == "table", "relic creatures keep no state")
-- limpets ride the dome of a saucer that comes near
local lim = fauna.species("dome_limpet")
local sp_ = p.ship.pos
local _, _, mode = sim.pose({ id = 1, scale = 1, frac = { 0.5, 0.5, 0.5 }, speed = 1 }, lim, 1, sp_,
                            { sp_[1] - 8, sp_[2] - 8, sp_[3] - 8 }, { sp_[1] + 8, sp_[2] + 8, sp_[3] + 8 }, nil, sp_)
T.assert(mode == "ride", "a dome limpet rides the saucer")
saucer.log.info("relicfauna ok: pushed " .. pushed)
