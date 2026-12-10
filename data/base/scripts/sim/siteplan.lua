-- SPDX-License-Identifier: MIT
-- The site planner (OpenSpec add-zones-planner, Phase 3 of the endless plane). A plane system's stub (sim/plane.lua)
-- and its influence zone (sim/influence.lua) decide who built what, and where in the system's setting it sits;
-- sim/sector.lua keeps building the 3D locale from this plan. Pure: a function of the universe seed and the system.
--   hub     the trader station: the zone's owner (an ancient zone's station is run by its neighbour or a free civ)
--   sites   2 to 5 derelict sites: civs drawn by influence plus a free share, a kit the civ builds, an anchor
--   city    a body city whose body follows the setting (a moon setting: a moon city; a belt: an asteroid city ...)
--   relic   the civ of a relic, if the system holds one
-- Anchors say where in the setting a site sits: orbit (out by the worlds), belt (in the rock plane), ring (on a
-- ring's layer), star (hugging the star, far and high) or deep (out in the dark). The variant lattice gives every
-- station of a species a blueprint number, (3i + 7j + 11 civ) mod 61, which never repeats within 4 cells: two
-- stations of one species nearby always differ (sim/stationhull.lua shuffles the civ's palette by it).
local plane = require("sim.plane")
local civs = require("sim.civs")
local M = {}

M.VARIANTS = 61
-- the anchors a setting offers its sites (the first is where its station and its city sit)
M.ANCHORS = {
  moon = { "orbit", "orbit", "deep" }, planet = { "orbit", "orbit", "star" }, belt = { "belt", "belt", "orbit" },
  ring_edge = { "ring", "ring", "orbit" }, trojan = { "belt", "orbit", "belt" }, ring_gap = { "ring", "ring", "deep" },
  hot_jupiter = { "star", "orbit", "star" }, binary = { "orbit", "star", "orbit" }, terminator = { "orbit", "star", "deep" },
  comet = { "deep", "deep", "orbit" }, nebula = { "deep", "orbit", "deep" }, lagrange = { "orbit", "orbit", "belt" },
  rogue = { "deep", "orbit", "deep" }, debris = { "belt", "belt", "star" },
}
-- the body a city takes in each setting (nil: by the aspect's lean)
M.CITY_BODY = { moon = "moon", planet = "planet", belt = "asteroid", trojan = "asteroid", debris = "asteroid",
                lagrange = "moon", binary = "planet", terminator = "planet", ring_edge = "moon", ring_gap = "moon",
                hot_jupiter = "planet", rogue = "planet" }
M.ASPECT_BODY = { ember = "planet", stone = "asteroid", weight = "planet", hush = "moon", frost = "moon",
                  prism = "asteroid", abstract = "moon", tide = "planet", verdant = "planet" }
-- where a site sits by anchor: { distance lo, hi (m from the trader), height lo, hi }
M.PLACE = { orbit = { 1250, 1600, -260, 260 }, belt = { 1100, 1450, -70, 70 }, ring = { 1300, 1700, -220, -120 },
            star = { 1700, 2100, 300, 520 }, deep = { 2000, 2400, -500, 500 } }

function M.variant(i, j, civnum) return (3 * i + 7 * j + 11 * civnum) % M.VARIANTS end

local function Z() return plane.tune().zones end

-- the zone's depth word: an ancient zone keeps its shape but its civ is gone
local function depth(zone) return zone.ancient and "ancient" or zone.state end

local memo = { seed = nil, n = 0, t = {} }
-- plan(seed, sid) -> nil for Home and the legacy sectors, else the plan above
function M.plan(seed, sid)
  local info = sid and require("sim.galaxy").sector(seed, sid)
  if not info or not info.plane then return nil end
  if memo.seed ~= seed or memo.n >= 1024 then memo = { seed = seed, n = 0, t = {} } end
  if memo.t[sid] then return memo.t[sid] end
  local zt = Z()
  local zone = info.zone
  local rng = saucer.rng.new(saucer.seed_child(seed, "siteplan", sid))
  local n = #civs.universe(seed)
  local free = function() return rng:int(1, n) end
  local c1 = zone.civ[1] and civs.roster_of(seed, zone.civ[1]) or nil
  local c2 = zone.civ[2] and civs.roster_of(seed, zone.civ[2]) or nil
  local dw = depth(zone)
  local anchors = M.ANCHORS[info.setting] or M.ANCHORS.moon
  -- the hub: the owner's station; ancient or dead space: the neighbour's, else a free trader
  local hub_civ = (dw ~= "ancient" and dw ~= "dead" and c1) or (c2 ~= c1 and c2) or free()
  local num_of = function(ci) return ci end
  local plan = { sid = sid, zone = zone, depth = dw, setting = info.setting,
                 hub = { civ = hub_civ, anchor = anchors[1], variant = M.variant(info.i, info.j, hub_civ) }, sites = {} }
  -- the derelict sites: by influence, a free share, the ring and a wonder add one each (at most 5)
  local count = (zt.sites[zone.state] or 3) + (info.ring >= 3 and 1 or 0) + (info.wonder and 1 or 0)
  count = math.max(2, math.min(5, count))
  local w1 = c1 and math.max(1, math.floor(zone.v1 * 20 + 0.5)) or 0
  local w2 = c2 and math.max(0, math.floor((zone.v2 or 0) * 20 + 0.5)) or 0
  for k = 1, count do
    local ci
    if k == 1 then ci = hub_civ -- the first site is the hub's own (its station wears that civ, sim/stationhull.lua)
    else
      local roll = rng:int(1, w1 + w2 + zt.free)
      ci = roll <= w1 and c1 or (roll <= w1 + w2 and c2) or free()
      ci = ci or free()
    end
    local civ = civs.get(seed, ci)
    local ks = civ.kits or { "starship", "station", "city" }
    local kit = ks[rng:int(1, math.min(2, #ks))]
    if dw == "ancient" and k > 1 and ci == c1 then kit = "starship" end -- the gone civ left hulks
    local anchor = anchors[(k - 1) % #anchors + 1]
    if rng:int(1, 4) == 1 then anchor = ({ "orbit", "belt", "ring", "star", "deep" })[rng:int(1, 5)] end
    plan.sites[k] = { civ = ci, kit = kit, anchor = anchor, variant = M.variant(info.i, info.j, num_of(ci)) }
  end
  -- a body city in the setting's body (or the aspect's lean)
  local crng = saucer.rng.new(saucer.seed_child(seed, "siteplan_city", sid))
  if crng:int(1, 100) <= (zt.city[dw] or 0) then
    local asp = info.flavour and plane.aspect_list()[info.flavour].id
    local body = M.CITY_BODY[info.setting] or (asp and M.ASPECT_BODY[asp]) or "planet"
    plan.city = { kit = "city_" .. body, civ = c1 or hub_civ, anchor = anchors[1] }
  end
  -- a relic: the ancient civ's, else one of the zone's
  local rrng = saucer.rng.new(saucer.seed_child(seed, "siteplan_relic", sid))
  if rrng:int(1, 100) <= (zt.relic[dw] or 0) then
    plan.relic = (dw == "ancient" and c1) or ({ c1 or hub_civ, c2 or c1 or hub_civ })[rrng:int(1, 2)]
  end
  memo.t[sid] = plan
  memo.n = memo.n + 1
  return plan
end

-- siblings(seed, sid, ci) -> the relic seeds of civ ci within 4 cells of system sid that rank lower by hash, so the
-- relic generator keeps this one unlike its neighbours (sim/relicgen.lua); a fixed order: rows, then columns
M.SIBLING_CELLS = 4
local function rank(seed, sid) return saucer.hash64(seed, "relic_rank", sid) >> 1 end
function M.siblings(seed, sid, ci)
  local galaxy = require("sim.galaxy")
  local here = galaxy.sector(seed, sid)
  local out = {}
  if not here or not here.plane then return out end
  local r0 = rank(seed, sid)
  local R = M.SIBLING_CELLS
  for j = here.j - R, here.j + R do
    for i = here.i - R, here.i + R do
      local id = galaxy.id_of(seed, i, j)
      if id and id ~= sid then
        local p = M.plan(seed, id)
        if p and p.relic == ci and rank(seed, id) < r0 then out[#out + 1] = saucer.seed_child(seed, "relic_site", id) end
      end
    end
  end
  return out
end

return M
