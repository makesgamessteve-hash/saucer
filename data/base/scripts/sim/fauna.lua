-- SPDX-License-Identifier: MIT
-- add-station-fauna (design.md): the creatures and plants of a station. This file holds the pure part: the catalog
-- (station/fauna.lua), a station's roster drawn from its seed and hull family (or builder civ), and where every
-- creature and plant starts. Own child seeds only, so layouts, their hashes and every other roll are as before.
-- Nothing here is saved: a herd's live state (sim/faunaai.lua) is rebuilt from these spots.
local data = require("lib.data")
local sg = require("sim.stationgen")
local M = {}

M.SMALL = { tiny = true, small = true }
M.LARGE = { big = true, giant = true }

function M.catalog() return data.load("station/fauna.lua") end

function M.species(id)
  for _, s in ipairs(M.catalog().fauna) do if s.id == id then return s end end
  return nil
end

function M.flora(id)
  for _, s in ipairs(M.catalog().flora) do if s.id == id then return s end end
  return nil
end

-- the fauna home kind of a trader-station area
function M.area_kind(a)
  if a.kind == "chamber" then return a.alien end
  if a.kind == "corridor" then
    if a.wing then return "wing_passage" end
    if a.name == "Concourse" then return "concourse" end
    return "passage"
  end
  return a.kind
end

-- the home kinds a layout offers -> set
function M.kinds_of(L)
  local out = {}
  for _, a in ipairs(L.areas) do out[M.area_kind(a)] = true end
  return out
end

local function lives_in(sp, kinds)
  for _, h in ipairs(sp.homes) do if kinds[h] then return true end end
  return false
end

local function weight(sp, fam)
  local f = fam and fam.favour and fam.favour[sp.class] or 1
  return math.max(1, math.floor((sp.weight or 1) * 10 * f + 0.5))
end

-- one weighted draw from the candidates that pass `ok` -> index or nil
local function draw(rng, cands, fam, ok)
  local total = 0
  for _, sp in ipairs(cands) do if ok(sp) then total = total + weight(sp, fam) end end
  if total == 0 then return nil end
  local r = rng:int(1, total)
  local last
  for i, sp in ipairs(cands) do
    if ok(sp) then
      last = i
      r = r - weight(sp, fam)
      if r <= 0 then return i end
    end
  end
  return last
end

-- roster(seed, family, kinds, n) -> list of species ids (in catalog order). At least n species when the kinds allow
-- it, with at least one curious, one shy, one tiny/small and one giant; at most one snatcher and one blocker.
function M.roster(seed, family, kinds, n)
  local C = M.catalog()
  local fam = C.families[family or ""]
  local rng = saucer.rng.new(saucer.seed_child(seed or 1, "fauna", 1))
  local cands = {}
  for _, sp in ipairs(C.fauna) do if lives_in(sp, kinds) then cands[#cands + 1] = sp end end
  local picked, taken, out = {}, {}, {}
  local function free_of(sp)
    if taken[sp.id] then return false end
    if (sp.quirk == "snatch" or sp.quirk == "block") and picked[sp.quirk] then return false end
    return true
  end
  local function take(i)
    if not i then return end
    local sp = cands[i]
    taken[sp.id], picked[sp.quirk] = true, true
    out[#out + 1] = sp
  end
  local function has(f)
    for _, sp in ipairs(out) do if f(sp) then return true end end
    return false
  end
  take(draw(rng, cands, fam, function(sp) return sp.class == "giant" and free_of(sp) end))
  take(draw(rng, cands, fam, function(sp) return M.SMALL[sp.class] and free_of(sp) end))
  if not has(function(sp) return sp.temper == "curious" end) then
    take(draw(rng, cands, fam, function(sp) return sp.temper == "curious" and free_of(sp) end))
  end
  if not has(function(sp) return sp.temper == "shy" end) then
    take(draw(rng, cands, fam, function(sp) return sp.temper == "shy" and free_of(sp) end))
  end
  while #out < n do
    local i = draw(rng, cands, fam, free_of)
    if not i then break end
    take(i)
  end
  local order = {}
  for i, sp in ipairs(C.fauna) do order[sp.id] = i end
  table.sort(out, function(a, b) return order[a.id] < order[b.id] end)
  local ids = {}
  for i, sp in ipairs(out) do ids[i] = sp.id end
  return ids
end

-- how many species a trader layout gets
function M.size_for(L)
  local R = M.catalog().rules
  local ch = 0
  for _, a in ipairs(L.areas) do if a.kind == "chamber" then ch = ch + 1 end end
  return ch >= 6 and R.wing_bonus or R.trader
end

-- a trader layout's roster
function M.station_roster(L)
  return M.roster(L.seed, L.family, M.kinds_of(L), M.size_for(L))
end

local function areas_for(L, sp)
  local out = {}
  for _, a in ipairs(L.areas) do
    local k = M.area_kind(a)
    for _, h in ipairs(sp.homes) do if h == k then out[#out + 1] = a break end end
  end
  return out
end

-- the ground radius of a species (what it collides with)
function M.radius(sp) return math.min(1.6, math.max(0.15, sp.size * 0.35)) end

-- a spot in area a for species sp -> x, y, z or nil
local function spot(L, a, sp, rng)
  local b, r = a.box, M.radius(sp)
  local m = sp.fly and math.min(sp.size * 0.5, (math.min(b[3] - b[1], b[4] - b[2])) * 0.3) or r
  m = math.max(m, 0.5)
  for _ = 1, 30 do
    local x = b[1] + m + rng:float() * math.max(0, b[3] - b[1] - 2 * m)
    local z = b[2] + m + rng:float() * math.max(0, b[4] - b[2] - 2 * m)
    if sp.fly then
      local lo, hi = sp.fly[1], math.min(sp.fly[2], (a.h or 6) - 1)
      if lo > hi then
        lo = (a.h or 6) / 2
        hi = lo
      end
      return x, lo + rng:float() * (hi - lo), z
    end
    if sg.free(L, x, z, r) then return x, 0, z end
  end
  return nil
end
M.spot = spot

-- spawn(L) -> the creatures { id, sp, area, home = {x, y, z}, pos = {x, y, z}, yaw, scale, phase } and the flora
-- { sp, area, pos, scale, phase }. Pure: a function of the layout (its seed and areas).
function M.spawn(L, ids)
  local C = M.catalog()
  ids = ids or M.station_roster(L)
  local rng = saucer.rng.new(saucer.seed_child(L.seed or 1, "fauna_spawn", 1))
  local herd = {}
  for _, id in ipairs(ids) do
    local sp = M.species(id)
    local homes = areas_for(L, sp)
    local n = rng:int(sp.count[1], sp.count[2])
    for _ = 1, (#homes > 0) and n or 0 do
      if #herd >= C.rules.max_creatures then break end
      local a = homes[rng:int(1, #homes)]
      local x, y, z = spot(L, a, sp, rng)
      if x then
        herd[#herd + 1] = { id = #herd + 1, sp = id, area = a.id, home = { x, y, z }, pos = { x, y, z },
                            yaw = rng:int(0, 627) / 100, scale = 0.88 + rng:int(0, 24) / 100, phase = rng:int(0, 999) }
      end
    end
  end
  -- flora: rules.flora species with a home here, 8-20 clumps
  local fl, fcand = {}, {}
  local kinds = M.kinds_of(L)
  for _, f in ipairs(C.flora) do if lives_in(f, kinds) then fcand[#fcand + 1] = f end end
  local fr = saucer.rng.new(saucer.seed_child(L.seed or 1, "flora", 1))
  local chosen = {}
  for _ = 1, math.min(C.rules.flora, #fcand) do chosen[#chosen + 1] = table.remove(fcand, fr:int(1, #fcand)) end
  for k = 1, (#chosen > 0) and fr:int(8, 20) or 0 do
    local f = chosen[(k - 1) % #chosen + 1]
    local homes = areas_for(L, f)
    local a = homes[fr:int(1, #homes)]
    local x, _, z = spot(L, a, { size = math.min(f.size, 2), class = "small" }, fr)
    if x then
      fl[#fl + 1] = { sp = f.id, area = a.id, pos = { x, 0, z }, scale = 0.8 + fr:int(0, 40) / 100, phase = fr:int(0, 999) }
    end
  end
  return herd, fl
end

-- cached per layout hash (derived data)
local cache = {}
function M.of(L)
  local c = cache[L.hash]
  if not c then
    local ids = M.station_roster(L)
    local herd, fl = M.spawn(L, ids)
    c = { roster = ids, herd = herd, flora = fl }
    cache[L.hash] = c
  end
  return c
end
function M.reset_cache() cache = {} end

return M
