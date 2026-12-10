-- SPDX-License-Identifier: MIT
-- Alien influence zones (OpenSpec add-endless-plane, Phase 0 spike): a second field on the plane of sim/plane.lua.
-- The plane is cut into provinces of 12 x 12 cells (120 ly); a province holds at most one seat of a civ. A seat's
-- influence falls off rationally (no exp) and is shaped by the civ's social axis (civs/traits.lua): a hive is
-- patchy, a caste runs a corridor, a council sits as three seats close together, a nomad zone is an arc along its
-- ring, a gestalt is huge and faint, a solitary civ is one tiny intense seat. A civ's tech suits some aspects
-- better (gravitics in Weight, optics in Prism ...). The strongest civ at a point owns it: core, marches, fringe
-- or dead space; two strong civs make it contested, and their history relation (sim/civs.lua) says how.
-- Every ring band of 6 (open question 7) draws a new cohort of civs; cohort 0 is the universe's roster.
-- Pure: same rules as sim/plane.lua (no clock, no math.random, fixed walk order, bounded caches).
local plane = require("sim.plane")
local civs = require("sim.civs")
local data = require("lib.data")
local M = {}

local floor = math.floor
local sqrt, cos, sin = saucer.math.sqrt, saucer.math.cos, saucer.math.sin
local TAU = saucer.math.tau
local COHORT = 16 -- civ number = cohort * 16 + index in the cohort (cohort 0: the index into civs.universe)

local function Z() return plane.tune().zones end
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

function M.cohort_of(ring) return ring // Z().cohort_rings end
function M.civ_number(cohort, m) return cohort * COHORT + m end
function M.split(num) return num // COHORT, num % COHORT end

-- integer weights from a { key = w } table (or { key = { w = n } }), sorted by key
local function pick_key(rng, t)
  local l = {}
  for k, v in saucer.util.sorted_pairs(t) do l[#l + 1] = { type(v) == "table" and (v.w or 1) or v, k } end
  return rng:weighted(l)
end

-- cohort(seed, k) -> list of { num, social, tech, bearing }; cohort 0 reads the roster, later cohorts draw their own
-- traits from their own civs (add-civ-cohorts: sim/civs.lua M.cohort)
local cohorts = { seed = nil }
function M.cohort(seed, k)
  if cohorts.seed ~= seed then cohorts = { seed = seed } end
  local c = cohorts[k]
  if c then return c end
  c = {}
  local T = civs.traits()
  local roster = civs.universe(seed)
  for m = 1, #roster do
    local num = M.civ_number(k, m)
    local rng = saucer.rng.new(saucer.seed_child(seed, "plane_civ", num))
    local social, tech
    -- add-civ-cohorts: a later cohort's zones take the shape of its own civs' axes (sim/civs.lua cohort)
    local rc = k == 0 and roster[m] or civs.cohort(seed, k)[m]
    local ax = rc.axes or {}
    social, tech = ax.social or "council", ax.tech or rc.domains[1]
    c[m] = { num = num, social = social, tech = tech, bearing = rng:float() * TAU }
  end
  cohorts[k] = c
  return c
end

function M.civ(seed, num)
  local k, m = M.split(num)
  return M.cohort(seed, k)[m]
end

-- seat(seed, pi, pj) -> the seat of province (pi, pj) or nil. The four provinces round Home always hold one.
local seats = { seed = nil, n = 0, t = {} }
function M.reset()
  seats = { seed = nil, n = 0, t = {} }
  cohorts = { seed = nil }
end

local function build_seat(seed, pi, pj)
  local zt = Z()
  local span = zt.province * plane.tune().cell
  local rng = saucer.rng.new(saucer.seed_child(seed, "prov", plane.pack(pi, pj)))
  local home = (pi == 0 or pi == -1) and (pj == 0 or pj == -1)
  local roll = rng:float()
  if not home and roll > zt.seat_p then return false end
  local fx, fy = rng:float(), rng:float()
  if home then -- near Home, but never on it: each coordinate 0.15 to 0.55 of a province out
    local lo = zt.home_min
    fx = pi == 0 and lo + 0.4 * fx or 1 - lo - 0.4 * fx
    fy = pj == 0 and lo + 0.4 * fy or 1 - lo - 0.4 * fy
  end
  local sx, sy = (pi + fx) * span, (pj + fy) * span
  local d = sqrt(sx * sx + sy * sy)
  local ring = plane.ring(d)
  local k = M.cohort_of(ring)
  local seam = rng:float()
  if k > 0 and ring % zt.cohort_rings == 0 and seam < 0.5 then k = k - 1 end -- seams mix with the cohort before
  -- who builds here: every civ of the cohort, weighted toward the civs whose home bearing points this way
  local list = M.cohort(seed, k)
  local bear = saucer.math.atan2(sy, sx)
  local wl = {}
  for m, c in ipairs(list) do wl[m] = { 4 + floor(8 * (1 + cos(bear - c.bearing)) / 2 + 0.5), c } end
  local civ = rng:weighted(wl)
  local S = zt.social[civ.social] or zt.social.council
  local seat = { civ = civ.num, social = civ.social, tech = civ.tech, x = sx, y = sy, ring = ring, cohort = k,
                 r = S.reach * (zt.reach_k or 1) * (0.7 + 0.6 * rng:float()), s = S.s * (0.6 + 0.4 * rng:float()),
                 dir = rng:float() * TAU, tag = rng:int(1, 1 << 30) }
  -- add-zones-planner: a few seats are ancient, their civ long gone (a hash of its own, so nothing else moves):
  -- the zone keeps its shape but holds ruins and relics, no living traders. Never round Home.
  seat.ancient = not home and (saucer.hash64(seed, "ancient", plane.pack(pi, pj)) >> 1) % 10000 < (zt.ancient_p or 0) * 10000
  if civ.social == "council" then -- three seats close together
    seat.subs = {}
    for q = 0, 2 do
      local a = seat.dir + q * TAU / 3
      seat.subs[q + 1] = { sx + cos(a) * seat.r * 0.6, sy + sin(a) * seat.r * 0.6 }
    end
  end
  return seat
end

function M.seat(seed, pi, pj)
  if seats.seed ~= seed or seats.n >= 1024 then seats = { seed = seed, n = 0, t = {} } end
  local p = plane.pack(pi, pj)
  local s = seats.t[p]
  if s == nil then
    s = build_seat(seed, pi, pj)
    seats.t[p] = s
    seats.n = seats.n + 1
  end
  return s or nil
end

-- the influence of one blob centred at (cx, cy), shaped by the civ's social axis
local function blob(seat, x, y, cx, cy, r)
  local dx, dy = x - cx, y - cy
  local dist2 = dx * dx + dy * dy
  local cut = Z().cutoff
  if dist2 >= cut * cut then return 0 end
  local d2
  local soc = seat.social
  if soc == "nomad" then -- an arc along the seat's ring: stretched across the radius from Home
    local l = sqrt(cx * cx + cy * cy)
    local ux, uy = cx / l, cy / l
    local along, across = dx * ux + dy * uy, -dx * uy + dy * ux
    d2 = (along * along + 0.12 * across * across) / (r * r)
  elseif soc == "caste" then -- one compact core with a long corridor toward one bearing
    local ux, uy = cos(seat.dir), sin(seat.dir)
    local along, across = dx * ux + dy * uy, -dx * uy + dy * ux
    if along < 0 then along = along * 0.3 end
    d2 = (0.09 * along * along + across * across) / (r * r)
  else
    d2 = dist2 / (r * r)
  end
  local q = 1 + d2
  local u = dist2 / (cut * cut)
  local t = 1 - u * u                          -- compact taper: nothing past the cutoff, no seam at the window
  return seat.s / (q * q) * t * t
end

-- the tech of a civ suits some aspects: 0.7 (absent) .. 0.8 (the commons) .. 1.0 (pure)
local aspect_index = nil
local function fit(seat, asp)
  if not aspect_index then
    aspect_index = {}
    for k, a in ipairs(plane.aspect_list()) do aspect_index[a.id] = k end
  end
  local a = aspect_index[Z().domain_aspect[seat.tech] or ""]
  return 0.8 + 0.2 * clamp(((a and asp.w[a] or 1 / 9) * 9 - 1) / 2, -1, 1)
end

local function value(seed, seat, x, y, asp)
  local v
  if seat.subs then
    v = 0
    for _, c in ipairs(seat.subs) do v = v + blob(seat, x, y, c[1], c[2], seat.r * 0.6) end
  else
    v = blob(seat, x, y, seat.x, seat.y, seat.r)
  end
  if v <= 0 then return 0 end
  if seat.social == "hive" then -- 3 to 6 small patches with ragged edges
    v = v * (0.15 + 0.85 * plane.smoothstep(0.42, 0.58, plane.vnoise(x / 16, y / 16, seat.tag)))
  end
  return v * fit(seat, asp)
end

function M.relation(seed, a, b)
  if a > b then a, b = b, a end
  if a < COHORT and b < COHORT then return civs.relation(seed, a, b) end
  local rng = saucer.rng.new(saucer.seed_child(seed, "plane_rel", (a << 16) | b))
  return pick_key(rng, data.load("civs/history.lua").relations)
end

local function depth(v)
  local zt = Z()
  if v >= zt.core then return "core" elseif v >= zt.march then return "march" elseif v >= zt.fringe then return "fringe" end
  return "dead"
end
M.depth = depth

-- at(seed, x, y[, asp]) -> { civ = { top, second }, v1, v2, state, contested, relation, ancient }
function M.at(seed, x, y, asp)
  asp = asp or plane.aspects(seed, x, y)
  local span = Z().province * plane.tune().cell
  local pi0, pj0 = floor(x / span), floor(y / span)
  local acc, order, best, anc = {}, {}, {}, {}
  for pj = pj0 - 1, pj0 + 1 do
    for pi = pi0 - 1, pi0 + 1 do
      local seat = M.seat(seed, pi, pj)
      if seat then
        local v = value(seed, seat, x, y, asp)
        if v > 0 then
          if not acc[seat.civ] then order[#order + 1] = seat.civ; acc[seat.civ] = 0 end
          acc[seat.civ] = acc[seat.civ] + v
          -- (a civ is ancient here when its strongest seat at this point is)
          if not best[seat.civ] or v > best[seat.civ] then best[seat.civ], anc[seat.civ] = v, seat.ancient end
        end
      end
    end
  end
  local c1, c2
  for _, c in ipairs(order) do -- ties go to the lower civ number
    local v = acc[c]
    if not c1 or v > acc[c1] or (v == acc[c1] and c < c1) then c1, c2 = c, c1
    elseif not c2 or v > acc[c2] or (v == acc[c2] and c < c2) then c2 = c end
  end
  local v1, v2 = c1 and acc[c1] or 0, c2 and acc[c2] or 0
  local zt = Z()
  local contested = c2 ~= nil and v2 >= zt.contest * v1 and v2 > zt.contest_min
  local state = depth(v1)
  return { civ = { c1, c2 }, v1 = v1, v2 = v2, state = state, contested = contested,
           relation = contested and M.relation(seed, c1, c2) or nil,
           ancient = (c1 and state ~= "dead" and anc[c1]) or nil }
end

return M
