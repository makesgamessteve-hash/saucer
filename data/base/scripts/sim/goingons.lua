-- SPDX-License-Identifier: MIT
-- Going-ons and wonders (endless plane Phase 6, OpenSpec add-wonders-coop). Strange, harmless things that move near
-- a system's stations and cities, and one big slow wonder far off in a wonder system. Nobody explains them.
-- This module is the pure half: which going-ons a system carries (from its aspect and its zone owner's fate) and
-- where they hang, so the view (view/goingons.lua) draws them and the Lookout (sim/crew.lua) can log them. Nothing
-- here touches the state: no collision, no harm, no rng stream (hashes of the seed and the system id only).
--   aspect going-ons (one per plane system with an aspect):
--     lava_tide   ember   a tide of embers rolling round the station
--     tugs        stone   slow tugs hauling hollowed rocks on a long loop
--     slow_clocks weight  a ring of lamps ticking round, each slower than the last
--     lights_out  hush    a lane of lights going out one by one, then all back on
--     aurora      frost   curtains of light swaying over the station
--     beams       prism   lighthouse beams sweeping the system
--     assemble    abstract shards gathering into a ring and coming apart
--     storm_bands tide    bands of storm streaks crossing the sky
--     pods        verdant pods drifting off toward the nearest Haven
--   fate going-ons (the zone owner's civ.fate):
--     procession  flight          lights leaving along one bearing
--     sacs        plague          breathing sacs and drifting motes on the hull
--     shadows     war of silence  dark shapes that are gone when you come near
--     halos       ascension       rings rising off the station and fading
--     watchers    sleep           great eyes that turn to follow you
--     double_orbit schism         two rings of lights orbiting against each other in two colours
local M = {}

M.ASPECT = { "lava_tide", "tugs", "slow_clocks", "lights_out", "aurora", "beams", "assemble", "storm_bands", "pods" }
M.FATE = { flight = "procession", plague = "sacs", ["war of silence"] = "shadows", ascension = "halos",
           sleep = "watchers", schism = "double_orbit" }
M.HOME = "slow_clocks"   -- Home (and a commons system) still has one quiet going-on
M.NAMES = {
  lava_tide = "an ember tide rolling round the station", tugs = "slow tugs hauling hollowed rocks",
  slow_clocks = "lamps ticking round, each slower than the last", lights_out = "lights going out one by one",
  aurora = "aurora curtains over the station", beams = "beams sweeping the system like lighthouses",
  assemble = "shards gathering into a ring and coming apart", storm_bands = "storm bands crossing the sky",
  pods = "pods drifting toward the nearest Haven", procession = "a procession of lights leaving along one bearing",
  sacs = "breathing sacs on the hull", shadows = "shadows that are gone when you come near",
  halos = "halos rising off the station", watchers = "great eyes turning to watch you",
  double_orbit = "two rings of lights orbiting against each other",
  veil = "the Veil's curtains in every aspect's hue",
}
M.RANGE = 3000      -- m from a going-on's anchor inside which the Lookout can log it

local function h01(seed, k) return ((seed * 7919 + k * 104729) % 1000003) / 1000003 end
M.h01 = h01

-- a small positive seed for (seed, sid, salt)
function M.seed_of(seed, sid, salt)
  local h = saucer.hash64(seed or 0, sid or 0, salt or 0)
  return (h < 0 and -h or h) % 1000003
end

local function fate_of(seed, s)
  local z = s and s.zone
  if not z or z.state == "dead" or not z.civ or not z.civ[1] then return nil end
  local civs = require("sim.civs")
  local ok, civ = pcall(function() return civs.get(seed, civs.roster_of(seed, z.civ[1])) end)
  return ok and civ and civ.fate or nil
end

-- of(seed, sid) -> the system's going-ons { { kind, anchor = "station" | "city", site = i, seed, name } ... }
-- (one from the aspect, one from the zone owner's fate, and one over the first city site; at least one everywhere)
function M.of(seed, sid)
  local galaxy = require("sim.galaxy")
  local s = galaxy.sector(seed, sid)
  if not s then return {} end
  local out = {}
  local ak = s.aspect and s.aspect >= 1 and M.ASPECT[s.aspect] or M.HOME
  out[#out + 1] = { kind = ak, anchor = "station", seed = M.seed_of(seed, sid, 1) }
  local fk = M.FATE[fate_of(seed, s) or ""]
  if fk then out[#out + 1] = { kind = fk, anchor = "station", seed = M.seed_of(seed, sid, 2) } end
  -- add-civ-cohorts: a Veil system shimmers with every aspect's hue at once
  if s.veil then out[#out + 1] = { kind = "veil", anchor = "station", seed = M.seed_of(seed, sid, 4) } end
  for _, g in ipairs(out) do g.name = M.NAMES[g.kind] end
  return out
end

-- city(seed, sid, sites) -> the going-on over the system's first city site (or nil): the fate's, else the aspect's
function M.city(seed, sid, sites)
  for i, site in ipairs(sites or {}) do
    if site.city then
      local list = M.of(seed, sid)
      local g = list[2] or list[1]
      if not g then return nil end
      return { kind = g.kind, anchor = "city", site = i, seed = M.seed_of(seed, sid, 3), name = g.name }
    end
  end
  return nil
end

-- the list the Lookout can log in the current system (station going-ons plus the city's)
function M.all(state)
  local sid = state.sector_id or 1
  local out = {}
  for _, g in ipairs(M.of(state.seed, sid)) do out[#out + 1] = g end
  local c = M.city(state.seed, sid, state.sector and state.sector.sites)
  if c then out[#out + 1] = c end
  return out
end

-- where a going-on hangs: -> centre, radius (m). Station going-ons wrap the trader's hull; a city's hangs over it.
function M.anchor(state, g, ext)
  local sec = state.sector
  if g.anchor == "city" then
    local site = sec.sites and sec.sites[g.site]
    if site then return { site.pos[1], site.pos[2] + 600, site.pos[3] }, 700 end
  end
  local tp = sec.trader.pos
  if ext then
    local c = { tp[1] + (ext.lo[1] + ext.hi[1]) / 2, tp[2] + (ext.lo[2] + ext.hi[2]) / 2, tp[3] + (ext.lo[3] + ext.hi[3]) / 2 }
    local r = math.max(ext.hi[1] - ext.lo[1], ext.hi[2] - ext.lo[2], ext.hi[3] - ext.lo[3]) / 2
    return c, r
  end
  return { tp[1], tp[2], tp[3] + 400 }, 600
end

-- ---------- wonders ----------
-- The wonder library: one per aspect (the plane's s.wonder is its aspect's id). Each is something big and slow far
-- off in the system, and each gives a lead.
M.WONDERS = {
  ember = { name = "a star half-caged in slow shutters", lead = "haven" },
  stone = { name = "belt rocks arranged into a glyph", lead = "aspect" },
  weight = { name = "a station balanced on a tether over a black hole", lead = "haven" },
  hush = { name = "a beacon that answers with one old voice", lead = "beacon" },
  frost = { name = "a fleet frozen in an ice sea", lead = "haven" },
  prism = { name = "a crystal moon throwing sweeping beams", lead = "beacon" },
  abstract = { name = "worlds locked in a perfect 1:2:3 orbit chain", lead = "aspect" },
  tide = { name = "a city floating in a storm's eye", lead = "haven" },
  verdant = { name = "a tree moon seeding drifting pods", lead = "haven" },
}
M.WONDER_DIST = 1500   -- m from the arrival point
M.WONDER_SIZE = 380    -- m: the wonder's scale

-- wonder(state[, sid]) -> { kind, name, pos, size, seed, bearing } or nil
function M.wonder(state, sid)
  sid = sid or state.sector_id or 1
  local s = require("sim.galaxy").sector(state.seed, sid)
  if not s or not s.wonder or not M.WONDERS[s.wonder] then return nil end
  local sd = M.seed_of(state.seed, sid, 9)
  local a = state.sector and state.sector.arrival or { 0, 0, 0 }
  local tp = state.sector and state.sector.trader and state.sector.trader.pos or { 0, 0, 0 }
  -- well off to one side of the line from the arrival to the station (the hull is kilometres across) and high up,
  -- so it is in view over the station's shoulder without hiding the dock
  local sm = saucer.math
  local base = sm.atan2(tp[1] - a[1], tp[3] - a[3])
  local b = base + (h01(sd, 1) < 0.5 and -1 or 1) * (1.7 + 0.5 * h01(sd, 2))
  local pos = { a[1] + sm.sin(b) * M.WONDER_DIST, a[2] + 380 + 200 * h01(sd, 3), a[3] + sm.cos(b) * M.WONDER_DIST }
  return { kind = s.wonder, name = M.WONDERS[s.wonder].name, pos = pos, size = M.WONDER_SIZE, seed = sd, bearing = b }
end

-- the wonder's lead, said on the first arrival: a bearing to the nearest Haven, to the story's beacon, or a named aspect
function M.lead(state, sid)
  local s = require("sim.galaxy").sector(state.seed, sid)
  local w = s and s.wonder and M.WONDERS[s.wonder]
  if not w then return nil end
  local galaxy = require("sim.galaxy")
  if w.lead == "haven" then
    local h, d = require("sim.haven").nearest(state.seed, sid)
    if h ~= sid then
      local t = galaxy.sector(state.seed, h)
      return string.format("Its drift points to the Haven %s, %.0f ly away.", t.name, d), h
    end
  elseif w.lead == "beacon" then
    local bc = require("sim.beacon").cone(state)
    if bc then return "It points the way the signal runs: " .. require("sim.beacon").words(bc) .. ".", bc.sid end
  end
  local list = require("sim.plane").aspect_list()
  local k = (s.aspect or 1) % #list + 1
  return "It spells a name: " .. list[k].name .. "."
end

return M
