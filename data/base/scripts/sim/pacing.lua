-- SPDX-License-Identifier: MIT
-- The pacing director (endless plane Phase 4, OpenSpec add-story-pull): tick-based and deterministic, it watches
-- the minutes since the party's last discovery (sim/atlas.lua's log) while the story pulls somewhere
-- (sim/beacon.lua target). After quiet[1] quiet minutes it injects a lead as a signal fragment (the beacon's bearing,
-- ring band and strength); after quiet[2] a trader tip names the target, its distance and its bearing from here.
-- Then it waits another quiet[1] minutes. Any discovery starts the count again. state.pacing (saved):
-- { stage = 0|1, from = tick the count starts at, lead = sid of the last lead }.
local beacon = require("sim.beacon")
local atlas = require("sim.atlas")
local M = {}

M.TICKS_PER_MINUTE = 3600

local function deg(y, x)
  local a = saucer.math.atan2(y, x) * 360 / saucer.math.tau
  if a < 0 then a = a + 360 end
  return a
end

-- quiet(state) -> minutes since the last discovery (or the last lead)
function M.quiet(state)
  local P = state.pacing
  local from = math.max(atlas.last_discovery(state), P and P.from or 0)
  return (state.tick - from) / M.TICKS_PER_MINUTE
end

function M.step(state, ctx)
  if state.tick % 60 ~= 0 then return nil end
  local sid = beacon.target(state)
  if not sid then return nil end
  local P = state.pacing
  if not P then
    P = { stage = 0, from = 0, lead = 0, mark = 0 }
    state.pacing = P
  end
  -- a discovery since the last look starts the count again
  local last = atlas.last_discovery(state)
  if last ~= P.mark then P.mark, P.stage = last, 0 end
  local T = beacon.tune().quiet
  local q = M.quiet(state)
  local galaxy = require("sim.galaxy")
  if P.stage == 0 and q >= T[1] then
    local n, c = beacon.signal(state)
    P.stage, P.lead = 1, sid
    for _, p in ipairs(state.players) do
      ctx.msg(state, p, string.format("Signal fragment: the beacon reads %s, signal %d/5 (TAB: map)", beacon.words(c), n))
      ctx.fx(state, p, "echo")
    end
    return "fragment"
  elseif P.stage == 1 and q >= T[2] then
    local here = galaxy.sector(state.seed, state.sector_id or 1)
    local t = galaxy.sector(state.seed, sid)
    local d = galaxy.distance(state.seed, here.id, sid)
    local brg = math.floor(deg(t.y - here.y, t.x - here.x) + 0.5) % 360
    local civ = require("sim.civs").get(state.seed, (here.civs or { 1 })[1] or 1)
    P.stage, P.from, P.lead = 0, state.tick, sid
    for _, p in ipairs(state.players) do
      ctx.msg(state, p, string.format("Trader tip: %s pilots say %s lies %d ly from here, bearing %03d", civ.name,
        t.name, math.floor(d + 0.5), brg))
    end
    return "tip"
  end
  return nil
end

return M
