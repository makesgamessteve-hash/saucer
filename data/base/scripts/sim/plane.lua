-- SPDX-License-Identifier: MIT
-- The endless plane (OpenSpec add-endless-plane, Phase 0 spike). The universe as a pure function of the universe
-- seed and a pair of integer cell coordinates: square cells of 10 ly on a flat plane, at most one system per cell.
-- Distance from Home sets the ring (how strange things get), the bearing picks one of nine aspects (a fixed compass
-- the seed only rotates), and sim/influence.lua lays a second field of alien influence zones on top.
--
-- Lockstep rules: integer hashing (saucer.hash64, saucer.seed_child, saucer.rng) and saucer.math only; no clock,
-- no math.random, no pairs() order. Cells are walked rows by j, then i. The caches below are bounded and pure:
-- evicting an entry changes speed, never results. Stubs are shared: treat them as read-only.
-- Phase 0 adds nothing to the state and nothing in the game calls this module yet.
local data = require("lib.data")
local M = {}

local floor = math.floor
local sqrt, atan2 = saucer.math.sqrt, saucer.math.atan2
local TAU = saucer.math.tau
local K = 9

function M.tune() return data.load("galaxy/plane.lua") end

-- ---------- small pure helpers ----------
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function lerp(a, b, t) return a + (b - a) * t end
function M.smoothstep(e0, e1, x)
  local t = clamp((x - e0) / (e1 - e0), 0, 1)
  return t * t * (3 - 2 * t)
end
local smoothstep = M.smoothstep

-- hash01(ts, a, b) -> [0, 1): 53 bits of saucer.hash64 over integers only
local function hash01(ts, a, b) return (saucer.hash64(ts, a, b) >> 11) / 9007199254740992.0 end
M.hash01 = hash01

-- value noise on the unit lattice, smooth (cubic) interpolation of hashed corners
function M.vnoise(x, y, ts)
  local xi, yi = floor(x), floor(y)
  local fx, fy = x - xi, y - yi
  local u, v = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
  local a, b = hash01(ts, xi, yi), hash01(ts, xi + 1, yi)
  local c, d = hash01(ts, xi, yi + 1), hash01(ts, xi + 1, yi + 1)
  return lerp(lerp(a, b, u), lerp(c, d, u), v)
end
local vnoise = M.vnoise

-- zigzag: signed cell index -> unsigned, so (i, j) packs into one 64-bit integer for seed_child
local function zz(n) if n >= 0 then return n << 1 end return ((-n) << 1) - 1 end
-- cells are 32-bit: |i|, |j| < 2^31 (billions of cells per axis, endless in play)
function M.pack(i, j) return (zz(i) << 32) | zz(j) end
function M.key(i, j) return i .. "," .. j end
function M.cell_seed(seed, i, j) return saucer.seed_child(seed, "cell", M.pack(i, j)) end

-- per-seed tag seeds, so the hot paths hash integers only
local tags = { seed = nil }
local TAGS = { "void", "exist", "life", "warp", "compass", "haven", "wonder", "name" }
local function tag(seed, name)
  if tags.seed ~= seed then
    tags = { seed = seed }
    for k, n in ipairs(TAGS) do tags[n] = saucer.seed_child(seed, "plane_" .. n, k) end
  end
  return tags[name]
end
M.tag = tag

-- ---------- rings, tiers, the Veil ----------
-- ring(d): widths grow, R1 8-32, R2 32-72, R3 72-128, R4 128-200, R5 200-288, R6 288-392, R7 392-512 ...
function M.ring(d) return floor(sqrt(d / M.tune().ring_k)) end
function M.tier(r)
  if r <= 1 then return 0 elseif r <= 3 then return 1 elseif r <= 5 then return 2 elseif r <= 8 then return 3 end
  return 4
end
function M.veil(r) local e = M.tune().veil_every return r >= e and r % e == 0 end
function M.reach(tier) local R = M.tune().reach return R[clamp(tier, 1, #R)] end

-- ---------- the nine aspects ----------
function M.aspect_list() return M.tune().aspects end
-- compass(seed): the seed rotates the fixed compass by a continuous angle
function M.compass(seed) return hash01(tag(seed, "compass"), 0, 0) * TAU end

-- aspects(seed, x, y[, d]) -> { w = 9 weights (sum 1), top, second, purity = w[top], s = 0 near Home .. 1 }
function M.aspects(seed, x, y, d)
  d = d or sqrt(x * x + y * y)
  local wedge = TAU / K
  local th = atan2(y, x) - M.compass(seed)
  -- ragged borders: noise bends the bearing more the further out we are (at most +-0.22 rad)
  local rw = smoothstep(20, 120, d)
  if rw > 0 then th = th + 0.44 * rw * (vnoise(x / 40, y / 40, tag(seed, "warp")) - 0.5) end
  local f = (th / wedge) % K
  local w, sum = {}, 0
  for k = 0, K - 1 do
    local dk = math.abs(((f - (k + 0.5) + K / 2) % K) - K / 2) -- wrapped distance in wedges
    local t = clamp(1 - dk / 1.15, 0, 1)                       -- each hat reaches into its neighbours
    w[k + 1] = t * t * (3 - 2 * t)
    sum = sum + w[k + 1]
  end
  local s = smoothstep(18, 70, d)                              -- near Home the aspects fade to the commons
  local veil = M.veil(M.ring(d))
  local best, second = 1, nil
  for k = 1, K do
    local v = lerp(1 / K, w[k] / sum, s)
    if veil then v = lerp(v, 1 / K, 0.7) end                   -- the Veil blurs the compass
    w[k] = v
    if v > w[best] then best = k end
  end
  for k = 1, K do
    if k ~= best and (second == nil or w[k] > w[second]) then second = k end
  end
  return { w = w, top = best, second = second, purity = w[best], s = s, veil = veil }
end

-- ---------- existence ----------
local raw_cache = { seed = nil, n = 0, t = {} }
local function raw_exists(seed, i, j)
  if i == 0 and j == 0 then return true end -- Home
  if raw_cache.seed ~= seed or raw_cache.n >= 4 * M.tune().cache then raw_cache = { seed = seed, n = 0, t = {} } end
  local p = M.pack(i, j)
  local hit = raw_cache.t[p]
  if hit ~= nil then return hit end
  local T = M.tune()
  local V = T.void
  local prob = T.exist
  local cd = sqrt((i * i + j * j) * 1.0) * T.cell
  local ramp = smoothstep(V.from, V.full, cd)
  if ramp > 0 then
    local v = vnoise(i / V.scale, j / V.scale, tag(seed, "void"))  -- blobs about 70 ly across
    prob = prob - V.cut * smoothstep(V.lo, V.hi, v) * ramp
  end
  local r = hash01(tag(seed, "exist"), i, j) < prob
  raw_cache.t[p] = r
  raw_cache.n = raw_cache.n + 1
  return r
end
M.raw_exists = raw_exists

-- orthogonal neighbours, fixed order; OPP[k] is the direction back
M.ORTHO = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
local ORTHO, OPP = M.ORTHO, { 3, 4, 1, 2 }
local function has_raw_ortho(seed, i, j)
  for k = 1, 4 do
    local n = ORTHO[k]
    if raw_exists(seed, i + n[1], j + n[2]) then return true end
  end
  return false
end
local function lifeline_of(seed, i, j) return 1 + (saucer.hash64(tag(seed, "life"), i, j) >> 1) % 4 end

-- exists(seed, i, j): raw systems, plus lifelines: a raw system with no raw orthogonal neighbour forces one
-- (hash-chosen) orthogonal neighbour to exist, so every system keeps at least one Tier-1 jump (at most 17.1 ly)
function M.exists(seed, i, j)
  if raw_exists(seed, i, j) then return true end
  for k = 1, 4 do
    local n = ORTHO[k]
    local ni, nj = i + n[1], j + n[2]
    if raw_exists(seed, ni, nj) and lifeline_of(seed, ni, nj) == OPP[k] and not has_raw_ortho(seed, ni, nj) then
      return true
    end
  end
  return false
end

-- ---------- stubs ----------
local lists = {}
-- weighted list { {w, id}, ... } in sorted id order (deterministic) from a { id = w } table
local function wlist(t)
  local l = lists[t]
  if l then return l end
  l = {}
  for id, w in saucer.util.sorted_pairs(t) do l[#l + 1] = { w, id } end
  lists[t] = l
  return l
end

local function danger_of(ring, tier, asp, zone, haven)
  local T = M.tune()
  if ring == 0 then return 1 end
  local d = ring >= 4 and 3 or ring >= 2 and 2 or 1
  if haven or (zone.state == "core" and zone.relation == "trade") then d = d - 1 end
  if zone.contested and zone.relation == "war" then d = d + 1 end
  if T.hazards and tier >= 2 and asp.purity >= 0.6 then d = d + 1 end
  return clamp(d, 1, T.danger_max)
end

-- add-havens-debt (endless plane Phase 5): the Haven lattice. The plane is cut into blocks of block x block cells
-- (3 out to ring 6, 4 to ring 9, then 5; the band of a cell is the ring of its centre); in each block the existing
-- cell of that band with the lowest hash holds the Haven, and Home's block has Home. So a Haven is always within
-- 2 Tier-1 jumps out to ring 6. Pure: cell existence and a hash.
function M.haven_block(i, j)
  local C = M.tune().cell
  local r = M.ring(sqrt((i * C) * (i * C) + (j * C) * (j * C)))
  for _, b in ipairs(M.tune().havens) do if r <= b[1] then return b[2] end end
  return 5
end
local haven_memo = { seed = nil, n = 0, t = {} }
-- haven_of_block(seed, i, j) -> the Haven cell i, j of the block holding cell (i, j) (nil when none exists)
function M.haven_of_block(seed, i, j)
  local s = M.haven_block(i, j)
  local bi, bj = floor(i / s), floor(j / s)
  if haven_memo.seed ~= seed or haven_memo.n >= 4096 then haven_memo = { seed = seed, n = 0, t = {} } end
  local key = s .. ":" .. bi .. ":" .. bj
  local hit = haven_memo.t[key]
  if hit == nil then
    hit = false
    local best
    for dj = 0, s - 1 do
      for di = 0, s - 1 do
        local ci, cj = bi * s + di, bj * s + dj
        if M.haven_block(ci, cj) == s and M.exists(seed, ci, cj) then
          if ci == 0 and cj == 0 then best, hit = -1, { 0, 0 } end
          local h = saucer.hash64(tag(seed, "haven"), ci, cj) >> 1
          if not best or h < best then best, hit = h, { ci, cj } end
        end
      end
    end
    haven_memo.t[key] = hit
    haven_memo.n = haven_memo.n + 1
  end
  if not hit then return nil end
  return hit[1], hit[2]
end
function M.is_haven(seed, i, j)
  local hi, hj = M.haven_of_block(seed, i, j)
  return hi == i and hj == j
end

local stub_cache = { seed = nil, n = 0, t = {} }
function M.reset()
  haven_memo = { seed = nil, n = 0, t = {} }
  stub_cache = { seed = nil, n = 0, t = {} }
  raw_cache = { seed = nil, n = 0, t = {} }
  tags = { seed = nil }
end
function M.cache_size() return stub_cache.n end

-- build(seed, i, j): the stub of an existing cell, uncached
local function build(seed, i, j)
  local T = M.tune()
  local rng = saucer.rng.new(M.cell_seed(seed, i, j))
  local home = i == 0 and j == 0
  local jx, jy = rng:float() * 2 - 1, rng:float() * 2 - 1
  local x, y = i * T.cell, j * T.cell
  if not home then x, y = x + jx * T.jitter, y + jy * T.jitter end
  local d = sqrt(x * x + y * y)
  local ring = M.ring(d)
  local tier = M.tier(ring)
  local asp = M.aspects(seed, x, y, d)
  local zone = require("sim.influence").at(seed, x, y, asp)
  local A = T.aspects
  -- the commons near Home, else the top aspect (or now and then its neighbour, more often where the blend is even)
  local src = T.commons
  local ai = asp.top
  local flavour = nil -- add-aspects: the aspect this system's star, setting and look come from (nil: the commons)
  if asp.s >= 0.35 then
    if rng:float() > asp.purity then ai = asp.second end
    src = A[ai]
    flavour = ai
  else
    rng:float()
  end
  local star = rng:weighted(wlist(src.stars))
  local setting = rng:weighted(wlist(src.settings))
  local haven = not home and M.is_haven(seed, i, j) -- add-havens-debt: the Haven lattice
  local p_wonder = ring >= 3 and 0.015 * tier * (asp.veil and 2 or 1) + ((zone.state == "dead" or zone.ancient) and 0.03 or 0) or 0
  local wonder = p_wonder > 0 and hash01(tag(seed, "wonder"), i, j) < p_wonder and A[asp.top].id or nil
  local mark = flavour and A[flavour].mark or "C" -- add-zones-planner: the aspect that drives the look names it
  local num = 10 + (saucer.hash64(tag(seed, "name"), i, j) >> 1) % 90
  return {
    key = M.key(i, j), i = i, j = j, x = x, y = y, d = d, home = home,
    ring = ring, tier = tier, veil = asp.veil,
    aspect = asp.top, aspect2 = asp.second, purity = asp.purity, strength = asp.s, w = asp.w, flavour = flavour,
    zone = zone, star = star, setting = setting, haven = haven, wonder = wonder,
    danger = danger_of(ring, tier, asp, zone, haven),
    name = mark .. ring .. "-" .. num,
  }
end
M.build = build

-- stub(seed, i, j) -> the system in cell (i, j) or nil; memoised in a bounded cache
function M.stub(seed, i, j)
  if stub_cache.seed ~= seed or stub_cache.n >= M.tune().cache then stub_cache = { seed = seed, n = 0, t = {} } end
  local p = M.pack(i, j)
  local s = stub_cache.t[p]
  if s == nil then
    s = M.exists(seed, i, j) and build(seed, i, j) or false
    stub_cache.t[p] = s
    stub_cache.n = stub_cache.n + 1
  end
  return s or nil
end

function M.cell_of(x, y)
  local c = M.tune().cell
  return floor(x / c + 0.5), floor(y / c + 0.5)
end

-- reach_set(seed, x, y, R[, halo]) -> systems within R ly (selectable) and those in the halo beyond (dim),
-- walked in a fixed order (rows by j, then i) so every peer builds the same lists
function M.reach_set(seed, x, y, R, halo)
  local T = M.tune()
  halo = halo or 0
  local out, dim = {}, {}
  local far = R + halo + T.jitter
  local i0, i1 = math.ceil((x - far) / T.cell), floor((x + far) / T.cell)
  local j0, j1 = math.ceil((y - far) / T.cell), floor((y + far) / T.cell)
  for j = j0, j1 do
    for i = i0, i1 do
      local s = M.stub(seed, i, j)
      if s then
        local dx, dy = s.x - x, s.y - y
        local dd = sqrt(dx * dx + dy * dy)
        if dd <= R then out[#out + 1] = s elseif dd <= R + halo then dim[#dim + 1] = s end
      end
    end
  end
  return out, dim
end

-- hash(seed[, R]) -> one integer over every stub within R ly of Home (default rings 0 to 3): the net handshake
-- (Phase 1) compares it so a mod or version that moves the plane is caught on join
function M.hash(seed, R)
  R = R or 128
  local list = M.reach_set(seed, 0, 0, R)
  local h = saucer.hash64(seed, "plane")
  for _, s in ipairs(list) do
    local z = s.zone
    h = saucer.hash64(h, s.i, s.j, floor(s.x * 65536), floor(s.y * 65536), s.ring, s.aspect, s.aspect2,
      z.civ[1] or 0, z.civ[2] or 0, z.state, s.star, s.setting, s.danger, s.haven and 1 or 0, s.wonder or "-", s.name)
  end
  return h
end

return M
