-- SPDX-License-Identifier: MIT
-- Civilizations (concept §5.3, OpenSpec add-wider-dark). A universe has the
-- two hand-tuned civs of civs/civs.lua plus civs generated from the trait
-- tables in civs/traits.lua, each from its own child seed of the universe
-- seed. Nothing here is saved: the list is a pure function of the seed.
local data = require("lib.data")
local roster = require("sim.civroster")
local language = require("sim.language")
local M = {}

function M.traits() return data.load("civs/traits.lua") end
function M.fixed() return data.load("civs/civs.lua") end

local function name_of(rng, T)
  local n = rng:pick(T.onsets) .. rng:pick(T.middles) .. rng:pick(T.codas)
  return n:sub(1, 1):upper() .. n:sub(2):lower()
end

-- generate(seed, i) -> one civ (i > #fixed). taken: ids already used
function M.generate(seed, i, taken)
  local T = M.traits()
  local rng = saucer.rng.new(saucer.seed_child(seed, "civ", i))
  local name = name_of(rng, T)
  local id = name:lower()
  if taken and taken[id] then id = id .. i end
  local shape_names = {}
  for k in saucer.util.sorted_pairs(T.shapes) do shape_names[#shape_names + 1] = k end
  local shape = rng:pick(shape_names)
  local doms = {}
  local d1 = rng:int(1, #T.domains)
  local d2 = (d1 + rng:int(0, #T.domains - 2)) % #T.domains + 1
  doms[1], doms[2] = T.domains[d1], T.domains[d2]
  local sl = T.size_lock
  return {
    id = id, name = name, generated = true, index = i,
    body = rng:pick(T.bodies), shape = shape, palette = T.shapes[shape].palette,
    domains = doms, fate = rng:pick(T.fates), temperament = rng:pick(T.temperaments),
    entrance = rng:pick(T.entrances), size_lock = rng:int(sl[1], sl[2]),
    tint = rng:pick(T.tints), kits = T.shapes[shape].kits,
    music = { scale = rng:pick(T.scales), root = rng:int(0, 11), tempo = rng:int(T.tempo[1], T.tempo[2]),
              voice = rng:pick(T.voices) },
    glyph = rng:int(1, 999),
  }
end

local memo, hist, hashes = {}, {}, {}
local current = nil
-- the universe the sim runs right now (game.init / rebuild set it), so code
-- that only has a civ id (item labels, prices) can find its civ
function M.use(seed) current = seed end
function M.current() return current end
-- universe(seed) -> the full civ list (memoized per seed)
function M.universe(seed)
  local key = tostring(seed)
  if memo[key] then return memo[key] end
  local out, taken = {}, {}
  for i, c in ipairs(M.fixed()) do
    out[i] = c
    c.index = i
    taken[c.id] = true
  end
  for i = #out + 1, roster.size() do
    local c = M.generate(seed, i, taken)
    taken[c.id] = true
    out[i] = c
  end
  -- add-civ-roster: trait axes (diversity-guarded), names, the generated history and the roster hash
  roster.apply(seed, out)
  for _, c in ipairs(out) do
    roster.name(seed, c)
    language.dress(seed, c) -- add-design-language: every civ's design language (render only)
  end
  memo[key] = out
  hist[key] = roster.history(seed, out)
  hashes[key] = roster.hash(out, hist[key])
  return out
end

-- add-civ-roster: the universe's generated history and the roster hash (both pure functions of the seed)
function M.history(seed)
  M.universe(seed)
  return hist[tostring(seed)]
end
function M.roster_hash(seed)
  M.universe(seed)
  return hashes[tostring(seed)]
end
-- lore(seed, i, n) -> a scanner lore line about civ i
function M.lore(seed, i, n)
  if M.is_cohort(i) then -- add-civ-cohorts: the far cohorts left no history the roster knows
    local c = M.get(seed, i)
    return string.format("The %s built here before any history this side of the rings remembers.", c and c.name or "unknown")
  end
  return roster.lore(seed, M.universe(seed), M.history(seed), i, n)
end
-- wing(seed, i, n) -> the conqueror's civ index when relic n of civ i carries a later wing (palimpsest), else nil
function M.wing(seed, i, n)
  if M.is_cohort(i) then return nil end
  return roster.wing(seed, M.history(seed), i, n)
end
-- relation(seed, i, j) -> trade, war, alliance, tutelage, conquest or ignorance
function M.relation(seed, i, j)
  if M.is_cohort(i) or M.is_cohort(j) then return require("sim.influence").relation(seed, i, j) end
  return roster.relation_of(M.history(seed), i, j)
end

-- ---------- add-civ-cohorts (endless plane Phase 7): a new cohort of civs every cohort_rings rings ----------
-- Cohort 0 is the universe's roster. Cohort k >= 1 is a full roster of its own (the same size), drawn through the
-- same pipeline (generate, roster.apply, names, design language) under the child seed "cohort" k, so its civs look
-- and sound like nobody nearer Home. Later cohorts are older and stranger: their era leans primordial, their
-- biology toward the lithic, colonial and energy-lattice bodies, their scale toward the colossal, and each wears
-- one stranger look (M.COHORT_LOOKS) over its materials. A cohort civ's index is its plane civ number
-- (sim/influence.lua: cohort * 16 + m, always past the roster), its id ends in "_c<number>" so it can be found
-- again from the id alone (an item's civ, a save). Pure functions of the seed; nothing is saved.
M.COHORT = 16
M.COHORT_LOOKS = {
  -- cohort 1 "elder": weathered to basalt and rust, warm lamps; cohort 2 "mythic": crystal-grown, cold lamps;
  -- cohort 3+ "abyssal": dark hulls lit by a single deep colour (then the three repeat with the cohort's own seed)
  { name = "elder", decay = { "basalt", "iron_rust" }, lamp = { 1.0, 0.72, 0.45 }, era = { primordial = 3, ancient = 3, old = 1 },
    biology = { lithic = 3, sessile_pairs = 2, radial = 1 } },
  { name = "mythic", decay = { "quartz", "rose_quartz" }, lamp = { 0.55, 0.85, 1.0 }, era = { primordial = 4, ancient = 2 },
    biology = { energy_lattice = 3, colonial = 2, radial = 1 } },
  { name = "abyssal", decay = { "obsidian", "flesh_necrotic" }, lamp = { 0.75, 0.35, 1.0 }, era = { primordial = 5 },
    biology = { colonial = 2, serpentine = 2, energy_lattice = 2, lithic = 1 } },
}
local cohort_memo = { seed = nil }

function M.cohort_look(k) return M.COHORT_LOOKS[(k - 1) % #M.COHORT_LOOKS + 1] end

local function wpick(rng, t)
  local l = {}
  for k, w in saucer.util.sorted_pairs(t) do l[#l + 1] = { w, k } end
  return rng:weighted(l)
end

-- cohort(seed, k) -> the civ list of cohort k (k >= 1)
function M.cohort(seed, k)
  if cohort_memo.seed ~= seed then cohort_memo = { seed = seed } end
  if cohort_memo[k] then return cohort_memo[k] end
  local base = M.universe(seed)
  local cs = saucer.seed_child(seed, "cohort", k)
  local look = M.cohort_look(k)
  local out, taken = {}, {}
  for _, c in ipairs(base) do taken[c.id] = true end
  for m = 1, #base do
    local c = M.generate(cs, m, taken)
    c.index = M.COHORT * k + m
    out[m] = c
  end
  roster.apply(cs, out)
  for m, c in ipairs(out) do
    -- older and stranger: the cohort's era, biology and scale lean (one draw each, from the cohort's own stream)
    local rng = saucer.rng.new(saucer.seed_child(cs, "strange", m))
    c.axes.era = wpick(rng, look.era)
    c.axes.biology = wpick(rng, look.biology)
    if rng:int(1, 100) <= 30 + 10 * k then c.axes.body_scale, c.body = "colossal", "giant" end
    roster.name(cs, c)
    c.id = c.name:lower() .. "_c" .. c.index
    c.cohort, c.look = k, look.name
    language.dress(cs, c)
    -- the cohort's look over the design language (render only): its decay materials, its lamp colour first
    local L = c.language
    if L.materials then L.materials.decay = { look.decay[1], look.decay[2] } end
    if L.light and L.light.lamp_colors then
      L.light.lamp_colors = { look.lamp, L.light.lamp_colors[2], L.light.lamp_colors[3] }
      L.lamp_colors = L.light.lamp_colors
    end
    taken[c.id] = true
  end
  cohort_memo[k] = out
  return out
end

-- get(seed, i): a roster civ (i <= #roster) or a cohort civ (i = cohort * 16 + m)
function M.get(seed, i)
  local u = M.universe(seed)
  if i and i > #u and i > M.COHORT then
    local k, m = i // M.COHORT, i % M.COHORT
    local list = M.cohort(seed, k)
    return list[m]
  end
  return u[i]
end

-- is civ index i a cohort civ?
function M.is_cohort(i) return i ~= nil and i > M.COHORT end

-- add-zones-planner: the roster civ that stands in for plane civ number `num` (sim/influence.lua: cohort * 16 +
-- index). Cohort 0 is the roster itself; later cohorts borrow the roster's civ at the same index until they get
-- their own (Phase 7).
function M.roster_of(seed, num)
  local n = #M.universe(seed)
  -- add-civ-cohorts: a later cohort's civ is its own (its index is its plane number)
  if num >= M.COHORT and (num % M.COHORT) >= 1 and (num % M.COHORT) <= n then return num end
  return (num % 16 - 1) % n + 1
end

function M.by_id(seed, id)
  -- add-relic-stations: the slice's hard-seeded Vyrr are not in the generated roster
  if id == "vyrr" then return M.vyrr() end
  for _, c in ipairs(M.universe(seed or current or 0)) do
    if c.id == id then return c end
  end
  -- add-civ-cohorts: a cohort civ's id carries its index
  local num = type(id) == "string" and tonumber(id:match("_c(%d+)$"))
  if num then
    local c = M.get(seed or current or 0, math.tointeger(num))
    if c and c.id == id then return c end
  end
  return nil
end

-- the slice's Vyrr, dressed by the general design language (add-design-language: its authored fields are pins)
function M.vyrr() return language.dress(0, data.load("civs/relic_slice.lua")) end

-- the civ of a site (sites keep an index into the universe list)
function M.of(state, site)
  if site and site.relic_civ then return M.vyrr() end
  return site and M.get(state.seed, site.civ) or nil
end

-- a human-readable trait line (the Xenoarchive and the sector map show it)
function M.describe(c)
  return string.format("%s: %s %s builders, %s, %s (%s/%s)", c.name, c.body, c.shape, c.temperament, c.fate,
    c.domains[1], c.domains[2])
end

return M
