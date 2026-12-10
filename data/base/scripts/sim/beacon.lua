-- SPDX-License-Identifier: MIT
-- Story and pull (endless plane Phase 4, OpenSpec add-story-pull): the clue cells of the mystery on the plane, the
-- beacon cone the star map draws toward the next one and the signal strength the rail shows. Pure functions of the
-- seed and the mystery's progress (nothing here is saved).
--
-- A new universe has one story bearing (a hash of the seed). The Witness Echo (clue 2) waits in a city system of
-- a civ's zone in ring 1 or 2, at most two Tier-1 jumps from Home, within bearing_half degrees of that bearing; the
-- Heart Key (clue 3) in ring 3 or 4 within one aspect wedge of it; the Heart in ring heart_ring (default 5) within
-- bearing_half degrees, in a dead or ancient zone where one lies there. Each pick relaxes its wishes in a fixed
-- order until a cell qualifies, so every seed gets all three.
local data = require("lib.data")
local plane = require("sim.plane")
local M = {}

function M.tune() return data.load("galaxy/story.lua") end

local function galaxy() return require("sim.galaxy") end
local sm = function() return saucer.math end

local function deg(y, x)
  local a = sm().atan2(y, x) * 360 / sm().tau
  if a < 0 then a = a + 360 end
  return a
end
-- the smaller angle between two bearings (degrees)
function M.angdiff(a, b)
  local d = (a - b) % 360
  return d > 180 and 360 - d or d
end

-- bearing(seed) -> the story's bearing in degrees from Home (0 = +x, counter-clockwise toward +y)
function M.bearing(seed) return (saucer.hash64(seed, "story_bearing") >> 1) % 3600 / 10 end

-- Tier-1 jumps from Home to system sid within `limit` (math.huge when farther), breadth first over reach()
function M.t1_hops(seed, sid, limit)
  local g = galaxy()
  local R = g.tune().core[1].reach
  local seen, front = { [1] = true }, { 1 }
  for hop = 1, limit do
    local nxt = {}
    for _, cur in ipairs(front) do
      for _, s in ipairs(g.reach(seed, cur, R)) do
        if s.id == sid then return hop end
        if not seen[s.id] then
          seen[s.id] = true
          nxt[#nxt + 1] = s.id
        end
      end
    end
    front = nxt
  end
  return math.huge
end

-- scan(seed, r0, r1, bearing, half) -> the systems at r0 <= d < r1 ly from Home within `half` degrees of `bearing`,
-- each { s, d, rank } in row, then column order
local function scan(seed, r0, r1, bearing, half)
  local g = galaxy()
  local C = plane.tune().cell
  local n = math.ceil(r1 / C) + 1
  local out = {}
  for j = -n, n do
    for i = -n, n do
      local cd = sm().sqrt((i * C) * (i * C) + (j * C) * (j * C))
      if cd >= r0 - C and cd < r1 + C and (cd < C or M.angdiff(deg(j, i), bearing) <= half + 15) then
        local sid = g.id_of(seed, i, j)
        local s = sid ~= 1 and g.sector(seed, sid)
        if s then
          local d = sm().sqrt(s.x * s.x + s.y * s.y)
          if d >= r0 and d < r1 and M.angdiff(deg(s.y, s.x), bearing) <= half then
            out[#out + 1] = { s = s, d = d, rank = saucer.hash64(seed, "clue_rank", sid) >> 1 }
          end
        end
      end
    end
  end
  return out
end

-- pick(list, wishes) -> the lowest-ranked system meeting the first wish list that any system meets
local function pick(list, wishes)
  for _, wish in ipairs(wishes) do
    local best
    for _, e in ipairs(list) do
      if wish(e) and (not best or e.rank < best.rank) then best = e end
    end
    if best then return best.s.id end
  end
  return nil
end

local function plan(seed, sid) return require("sim.siteplan").plan(seed, sid) end
local function owned(s) return s.zone and s.zone.state ~= "dead" and not s.zone.ancient and s.zone.civ[1] ~= nil end

local memo = {}
function M.reset() memo = {} end

-- cells(seed) -> { clue2 = sid, clue3 = sid, heart = sid } on the plane (memoised per seed)
function M.cells(seed)
  local key = tostring(seed)
  if memo[key] then return memo[key] end
  local T = M.tune()
  local b = M.bearing(seed)
  local h = T.bearing_half
  -- clue 2: a city system in a civ's zone, at most clue2_hops Tier-1 jumps from Home
  local near = scan(seed, T.clue2[1], T.clue2[2], b, 180)
  local function reach_ok(e) return M.t1_hops(seed, e.s.id, T.clue2_hops) <= T.clue2_hops end
  local function sites3(e) return #plan(seed, e.s.id).sites >= 3 end
  local function inside(e) return M.angdiff(deg(e.s.y, e.s.x), b) <= h end
  local c2 = pick(near, {
    function(e) return inside(e) and owned(e.s) and plan(seed, e.s.id).city and sites3(e) and reach_ok(e) end,
    function(e) return M.angdiff(deg(e.s.y, e.s.x), b) <= 2 * h and owned(e.s) and plan(seed, e.s.id).city and sites3(e) and reach_ok(e) end,
    function(e) return owned(e.s) and plan(seed, e.s.id).city and sites3(e) and reach_ok(e) end,
    function(e) return sites3(e) and reach_ok(e) end,
    function(e) return reach_ok(e) end,
  })
  local rings = T.clue3_rings
  local mid = scan(seed, 8 * rings[1] * rings[1], 8 * (rings[2] + 1) * (rings[2] + 1), b, 180)
  local c3 = pick(mid, {
    function(e) return M.angdiff(deg(e.s.y, e.s.x), b) <= T.wedge and owned(e.s) and sites3(e) end,
    function(e) return M.angdiff(deg(e.s.y, e.s.x), b) <= T.wedge and sites3(e) end,
    function(e) return sites3(e) end,
    function() return true end,
  })
  local r = T.heart_ring
  local far = scan(seed, 8 * r * r, 8 * (r + 1) * (r + 1), b, 2 * h)
  local function deep(e) return e.s.zone and (e.s.zone.state == "dead" or e.s.zone.ancient) end
  local hs = pick(far, {
    function(e) return inside(e) and deep(e) and not e.s.haven end,
    function(e) return inside(e) and not e.s.haven end,
    function() return true end,
  })
  local out = { clue2 = c2, clue3 = c3, heart = hs, bearing = b }
  memo[key] = out
  return out
end

-- target(state) -> sid, kind ("witness", "heart_key" or "heart"), echo index: where the story pulls now (nil in
-- Act I, which plays out at Home, while an Echo waits to be decoded, and after the ending)
function M.target(state)
  local mystery = require("sim.mystery")
  local m = state.mystery
  if not m or not mystery.active(m) or m.ending or not m.vault_open then return nil end
  for i, e in ipairs(m.echoes) do
    if (e.sector or 1) ~= 1 and e.found_by == 0 and mystery.unlocked(m, i) then return e.sector, e.role, i end
  end
  if m.heart_sector and m.act >= 3 then
    local k = mystery.index_of(m, "heart_key")
    if not k or m.echoes[k].found_by ~= 0 then return m.heart_sector, "heart" end
  end
  return nil
end

-- cone(state) -> the beacon cone toward the target: { sid, kind, bearing, half, r0, r1, blocker } (r0, r1: the
-- target's ring band in ly from Home; blocker: the civ whose Xenoarchive gates the Witness, while it does), or nil
function M.cone(state)
  local sid, kind, idx = M.target(state)
  if not sid then return nil end
  local s = galaxy().sector(state.seed, sid)
  if not s then return nil end
  local T = M.tune()
  local jit = T.cone_jitter
  local off = (saucer.hash64(state.seed, "cone", sid) >> 1) % (2 * jit + 1) - jit
  local ring = s.ring or plane.ring(sm().sqrt(s.x * s.x + s.y * s.y))
  local out = { sid = sid, kind = kind, bearing = (deg(s.y, s.x) + off) % 360, half = T.cone, ring = ring,
                r0 = 8 * ring * ring, r1 = 8 * (ring + 1) * (ring + 1) }
  local e = idx and state.mystery.echoes[idx]
  if e and e.gate and e.gate_civ and require("sim.archive").best(state, e.gate_civ) < e.gate then
    out.blocker = require("sim.civs").by_id(state.seed, e.gate_civ)
  end
  return out
end

-- signal(state[, sid]) -> 0 to 5: how strongly the target's beacon reads at system sid (default: where the party
-- is). Inside the cone (or at Home) it grows as you close in; 5 at the target; 0 outside the cone; nil without one.
function M.signal(state, sid)
  local c = M.cone(state)
  if not c then return nil end
  local g = galaxy()
  sid = sid or state.sector_id or 1
  if sid == c.sid then return 5, c end
  local here = g.sector(state.seed, sid)
  if not here then return 0, c end
  local dh = sm().sqrt(here.x * here.x + here.y * here.y)
  if dh >= plane.tune().cell and M.angdiff(deg(here.y, here.x), c.bearing) > c.half then return 0, c end
  local d = g.distance(state.seed, sid, c.sid)
  local n = 1
  for k, lim in ipairs(M.tune().signal) do if d <= lim then n = k + 1 end end
  return n, c
end

-- the beacon's words: "BRG 041 R2" (bearing from Home and ring band)
function M.words(c) return string.format("BRG %03d R%d", math.floor(c.bearing + 0.5) % 360, c.ring) end

return M
