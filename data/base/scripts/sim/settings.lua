-- SPDX-License-Identifier: MIT
-- Station settings (OpenSpec add-station-settings). Every sector's trader station sits somewhere: orbiting a moon,
-- inside an asteroid belt, at the edge of a Saturn-like ring, skimming a hot Jupiter... and its system has its own
-- star. The setting is a pure function of the universe seed and the sector id, computed on demand and never saved:
-- nothing here touches the state, so the sim, the saves and the replays are exactly as before. The bodies are laid
-- out round the station's existing dock anchor (sim/sector.lua place_station), in the direction you see it from
-- the arrival point, so the station reads as orbiting with them; view/settings.lua draws them.
local M = {}

-- star kinds (colour, brightness, glow size). The home sector keeps its old star (view/lights.lua).
M.STARS = {
  yellow = { color = { 1.0, 0.93, 0.80 }, k = 1.0, size = 1.0, name = "yellow dwarf" },
  white = { color = { 0.92, 0.95, 1.0 }, k = 1.1, size = 0.9, name = "white star" },
  orange = { color = { 1.0, 0.70, 0.45 }, k = 0.85, size = 1.1, name = "orange dwarf" },
  blue = { color = { 0.62, 0.76, 1.0 }, k = 1.45, size = 1.6, name = "blue giant" },
  red = { color = { 1.0, 0.45, 0.32 }, k = 0.65, size = 1.5, name = "red dwarf" },
  redgiant = { color = { 1.0, 0.38, 0.22 }, k = 0.9, size = 3.2, name = "red giant" },
  dwarf = { color = { 0.80, 0.88, 1.0 }, k = 0.7, size = 0.45, name = "white dwarf" },
  young = { color = { 1.0, 0.86, 0.70 }, k = 1.3, size = 2.0, name = "young star" },
  binary = { color = { 1.0, 0.85, 0.65 }, k = 1.2, size = 1.2, name = "binary star", pair = { 0.7, 0.82, 1.0 } },
  none = { color = { 0.45, 0.55, 0.85 }, k = 0.12, size = 0, name = "no star" },
}

-- the fourteen settings. bodies: sky globes (dir = offset from the main direction in radians { yaw, pitch },
-- size = angular radius in sky meters at M.SKY_DIST, rings = { { rin, rout, color, alpha } }); field: a world-space
-- rock or ice field round the station (count, spread m, thickness m, size m range, colour, layers = y offsets);
-- fog: the air the station sits in; star: the kinds the system may have; terminator: the globe sits at right
-- angles to the star so its day/night line faces you.
M.LIST = {
  { id = "moon", name = "Orbiting a moon", stars = { "yellow", "orange", "white" },
    bodies = { { dir = { 0.62, 0.2 }, size = 110, color = { 0.35, 0.55, 0.8 }, atmo = { 0.5, 0.7, 1.0 } },
               { dir = { 0, -0.12 }, size = 560, color = { 0.66, 0.64, 0.6 }, craters = true } } },
  { id = "planet", name = "Orbiting a planet", stars = { "yellow", "white", "orange" },
    bodies = { { dir = { 0, -0.18 }, size = 520, color = { 0.25, 0.48, 0.78 }, atmo = { 0.55, 0.8, 1.0 } } } },
  { id = "belt", name = "Inside an asteroid belt", stars = { "orange", "yellow", "red" }, band = { 0.75, 0.66, 0.55 },
    field = { count = 300, spread = 1100, thick = 320, size = { 14, 120 }, color = { 0.62, 0.56, 0.48 } } },
  { id = "ring_edge", name = "At the edge of a ringed giant's rings", stars = { "yellow", "white" },
    bodies = { { dir = { 0.1, -0.1 }, size = 300, color = { 0.86, 0.74, 0.52 },
                 rings = { { 1.35, 2.3, { 0.85, 0.78, 0.62 }, 0.75 } }, tilt = 0.32, bank = 0.18 } },
    field = { count = 90, spread = 2200, thick = 70, size = { 1, 9 }, color = { 0.82, 0.8, 0.76 }, layers = { -160 } } },
  { id = "trojan", name = "In a gas giant's Trojan cluster", stars = { "yellow", "orange", "white" },
    bodies = { { dir = { 0.75, 0.08 }, size = 230, color = { 0.82, 0.62, 0.42 }, atmo = { 1.0, 0.8, 0.55 } } }, band = { 0.6, 0.55, 0.5 },
    field = { count = 260, spread = 1000, thick = 650, size = { 16, 130 }, color = { 0.55, 0.5, 0.46 } } },
  { id = "ring_gap", name = "In the gap of a double-ringed world", stars = { "white", "blue", "yellow" },
    bodies = { { dir = { -0.05, -0.08 }, size = 240, color = { 0.6, 0.7, 0.82 },
                 rings = { { 1.3, 1.75, { 0.75, 0.82, 0.9 }, 0.8 }, { 1.95, 2.6, { 0.9, 0.86, 0.78 }, 0.7 } },
                 tilt = 0.22, bank = -0.1 } },
    field = { count = 120, spread = 2400, thick = 50, size = { 1, 7 }, color = { 0.85, 0.88, 0.92 }, layers = { -230, 230 } } },
  { id = "hot_jupiter", name = "Skimming a hot Jupiter's clouds", stars = { "white", "yellow", "blue" }, star_size = 2.4,
    bodies = { { dir = { 0, -0.62 }, size = 1150, color = { 0.92, 0.48, 0.22 }, atmo = { 1.0, 0.55, 0.2 }, glow = 0.25 } },
    fog = { color = { 0.16, 0.07, 0.03 }, k = 1.6 } },
  { id = "binary", name = "Orbiting a binary pair of planets", stars = { "yellow", "binary", "orange" },
    bodies = { { dir = { -0.2, -0.04 }, size = 230, color = { 0.3, 0.62, 0.45 }, atmo = { 0.5, 0.9, 0.7 } },
               { dir = { 0.22, 0.06 }, size = 190, color = { 0.72, 0.42, 0.62 }, atmo = { 0.9, 0.6, 0.9 } } } },
  { id = "terminator", name = "Above a tidally locked world's terminator", stars = { "red", "orange" },
    bodies = { { dir = { 0, -0.3 }, size = 640, color = { 0.82, 0.52, 0.34 }, night = { 0.05, 0.07, 0.16 } } },
    terminator = true },
  { id = "comet", name = "Riding a comet's coma", stars = { "yellow", "white" },
    coma = { color = { 0.55, 1.0, 0.85 }, tail = 14 }, fog = { color = { 0.04, 0.12, 0.1 }, k = 1.4 },
    field = { count = 40, spread = 1200, thick = 1200, size = { 1, 4 }, color = { 0.8, 0.95, 0.9 } } },
  { id = "nebula", name = "Inside a nebula's dusty lane", stars = { "blue", "young", "white" },
    lane = { { 0.9, 0.55, 0.38 }, { 0.55, 0.38, 0.8 } }, fog = { color = { 0.2, 0.12, 0.1 }, k = 1.15 } },
  { id = "lagrange", name = "At a Lagrange point between a planet and its moon", stars = { "yellow", "orange", "white" },
    bodies = { { dir = { -0.36, -0.06 }, size = 300, color = { 0.3, 0.55, 0.85 }, atmo = { 0.6, 0.8, 1.0 } },
               { dir = { 0.4, 0.07 }, size = 150, color = { 0.7, 0.68, 0.64 }, craters = true } } },
  { id = "rogue", name = "Circling a rogue planet far from any star", stars = { "none" },
    no_nebula = true,
    bodies = { { dir = { 0, -0.12 }, size = 480, color = { 0.42, 0.5, 0.62 }, night = { 0.07, 0.09, 0.14 }, ice = true } } },
  { id = "debris", name = "At the edge of a young star's debris disk", stars = { "young" }, star_size = 1.6,
    disk = { color = { 0.85, 0.68, 0.5 } }, band = { 0.85, 0.7, 0.55 },
    field = { count = 280, spread = 1100, thick = 220, size = { 12, 100 }, color = { 0.62, 0.52, 0.42 } } },
}
M.BY_ID = {}
for i, s in ipairs(M.LIST) do
  s.index = i
  M.BY_ID[s.id] = s
end
M.SKY_DIST = 1500 -- m from the eye a sky body is drawn at (it rides with the eye: it never gets nearer)

local function hash(a, b, c)
  local h = (a * 73856093 ~ b * 19349663 ~ (c or 0) * 83492791) & 0x7fffffff
  h = ((h ~ (h >> 13)) * 1274126177) & 0x7fffffff
  return h ~ (h >> 16)
end
M.hash = hash

-- the universe's order of settings: a seeded shuffle, so the first fourteen sectors are all different
local orders = {}
function M.order(seed)
  local key = tostring(seed)
  if orders[key] then return orders[key] end
  local o = {}
  for i = 1, #M.LIST do o[i] = i end
  local s = math.floor(seed) & 0x7fffffff
  for i = #o, 2, -1 do
    local j = hash(s, i, 31) % i + 1
    o[i], o[j] = o[j], o[i]
  end
  orders[key] = o
  return o
end

-- the setting of sector sid -> the M.LIST entry
-- (tools/shots/settings.lua sets M.force to a setting id to show every setting; nil in play)
M.force = nil
-- add-aspects: a plane system (sim/galaxy.lua) has the setting and star its aspect drew (sim/plane.lua); the
-- legacy sectors keep the seeded shuffle below
local function plane_info(seed, sid)
  if not sid or sid <= 1 then return nil end
  local g = require("sim.galaxy").sector(seed, sid)
  return g and g.plane and g or nil
end
function M.kind_of(seed, sid)
  if M.force then return M.BY_ID[M.force] end
  local g = plane_info(seed, sid)
  if g and M.BY_ID[g.setting] then return M.BY_ID[g.setting] end
  local o = M.order(seed)
  return M.LIST[o[((sid or 1) - 1) % #o + 1]]
end

local function norm(v)
  local l = saucer.math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
  if l < 1e-9 then return { 0, 0, 1 } end
  return { v[1] / l, v[2] / l, v[3] / l }
end
M.norm = norm

-- a direction from yaw (about +y, 0 = +z) and pitch (up)
local function dir_of(yaw, pitch)
  local sm = saucer.math
  local c = sm.cos(pitch)
  return { c * sm.sin(yaw), sm.sin(pitch), c * sm.cos(yaw) }
end
M.dir_of = dir_of

-- a sector's whole setting, laid out round its station. sector = the sector table of sim/sector.lua generate
-- (its trader and arrival); -> { kind, id, name, star = { kind, color, k, size, pair }, main (unit, eye -> body),
--   bodies = { { dir, size, color, ... } }, field = { rocks = { { pos, r, yaw } } } or nil, fog, ... }
local cache, cache_order = {}, {}
local sectors = {}
-- the sector table the setting is laid out in (sim/sector.lua generate; pure, so made once per seed and sector)
function M.sector_of(seed, sid)
  local key = tostring(seed) .. ":" .. tostring(sid)
  if not sectors[key] then
    local info = sid ~= 1 and require("sim.galaxy").sector(seed, sid) or nil
    sectors[key] = require("sim.sector").generate(seed, sid, info)
  end
  return sectors[key]
end

function M.of(seed, sid, sector)
  sid = sid or 1
  sector = sector or M.sector_of(seed, sid)
  local tp = sector and sector.trader and sector.trader.pos or { 0, 0, 0 }
  local key = string.format("%s:%d:%.1f,%.1f,%.1f", tostring(seed), sid, tp[1], tp[2], tp[3])
  if cache[key] then return cache[key] end
  local sm = saucer.math
  local kind = M.kind_of(seed, sid)
  local h = hash(math.floor(seed) & 0x7fffffff, sid, 97)
  local sk = kind.stars[h % #kind.stars + 1]
  local g = plane_info(seed, sid)
  if g and M.STARS[g.star] and not (#kind.stars == 1 and kind.stars[1] == "none") then sk = g.star end
  local sdef = M.STARS[sk]
  local star = { kind = sk, name = sdef.name, color = sdef.color, k = sdef.k, size = sdef.size * (kind.star_size or 1),
                 pair = sdef.pair }
  -- the main direction: from the arrival point past the station's mouth, so the body stands behind the station
  -- as you fly in (and the station's hull, reaching off toward -x, crosses in front of it)
  local arr = sector and sector.arrival or { 0, 0, -120 }
  local mouth = { tp[1] + 112, tp[2] + 22, tp[3] }
  local d = norm({ mouth[1] - arr[1], mouth[2] - arr[2], mouth[3] - arr[3] })
  local yaw = sm.atan2(d[1], d[3]) + ((h >> 5) % 100 - 50) / 100 * 0.5
  local pitch = ((h >> 12) % 100 - 50) / 100 * 0.3
  local out = { key = kind.id .. ":" .. key, kind = kind, id = kind.id, name = kind.name, star = star, yaw = yaw, pitch = pitch,
                main = dir_of(yaw, pitch), bodies = {}, fog = kind.fog, no_nebula = kind.no_nebula, coma = kind.coma, lane = kind.lane,
                band = kind.band, disk = kind.disk, anchor = { tp[1], tp[2], tp[3] } }
  -- the star's direction: a tidally locked world is seen side-on to its star, so its terminator faces you;
  -- otherwise the star is off to one side and above, so the bodies are lit three-quarters
  local sy = yaw + (kind.terminator and 1.5708 or (1.1 + ((h >> 18) % 100) / 100 * 0.9) * (((h >> 3) & 1) == 0 and 1 or -1))
  local sp = kind.terminator and 0.05 or (0.25 + ((h >> 22) % 100) / 100 * 0.45)
  star.dir = dir_of(sy, sp)
  for i, b in ipairs(kind.bodies or {}) do
    local sz = b.size * (0.85 + ((h >> (i + 6)) % 30) / 100)
    out.bodies[i] = { dir = dir_of(yaw + b.dir[1], pitch + b.dir[2]), size = sz, color = b.color, atmo = b.atmo,
                      night = b.night, ice = b.ice, rings = b.rings, tilt = b.tilt, bank = b.bank, glow = b.glow, craters = b.craters }
  end
  if kind.field then out.field = M.field(seed, sid, kind.field, tp, sector) end
  M.tint(out, require("sim.aspects").of(seed, sid))
  cache[key] = out
  cache_order[#cache_order + 1] = key
  if #cache_order > 32 then cache[table.remove(cache_order, 1)] = nil end
  return out
end

-- add-aspects: an aspect colours its system: worlds toward its body colour, the sky's lanes, bands and rocks and
-- the star's light toward its tint, and its air toward its fog, more the purer and further out it is.
-- out.aspect = { id, name, s, tint, aura } tells the view which going-on to draw. (No aspect: nothing changes.)
M.TINT = { body = 0.55, atmo = 0.45, sky = 0.45, star = 0.25, fog = 0.8 }
function M.tint(out, a)
  if not a then return out end
  local am = require("sim.aspects")
  local row, s = a.row, a.s
  out.aspect = { id = a.id, name = a.name, s = s, tint = row.tint, aura = row.aura }
  for _, b in ipairs(out.bodies) do
    b.color = am.mix(b.color, row.body, M.TINT.body * s)
    b.atmo = am.mix(b.atmo, row.tint, M.TINT.atmo * s)
  end
  local st = out.star
  st.color = am.mix(st.color, row.tint, M.TINT.star * s)
  if st.pair then st.pair = am.mix(st.pair, row.tint, M.TINT.star * s) end
  if out.band then out.band = am.mix(out.band, row.tint, M.TINT.sky * s) end
  if out.lane then out.lane = { am.mix(out.lane[1], row.tint, M.TINT.sky * s), am.mix(out.lane[2], row.tint, M.TINT.sky * s) } end
  if out.coma then out.coma = { color = am.mix(out.coma.color, row.tint, M.TINT.sky * s), tail = out.coma.tail } end
  if out.disk then out.disk = { color = am.mix(out.disk.color, row.tint, M.TINT.sky * s) } end
  if out.field then out.field.color = am.mix(out.field.color, row.body, M.TINT.body * s) end
  if row.fog then
    local base = out.fog and out.fog.color or row.fog
    out.fog = { color = am.mix(base, row.fog, M.TINT.fog * s), k = out.fog and out.fog.k or 1 }
  end
  return out
end

-- forget every cached setting (after M.force changes)
function M.reset()
  cache, cache_order = {}, {}
end

-- a rock (or ice) field round the station: flat in its layers, deterministic, clear of the station's dock (and
-- its approach), the arrival point and every site's ball. -> { rocks = { { pos, r, yaw, pitch } }, color }
M.CLEAR_DOCK = 260   -- m round the dock anchor's hangar cell with no rock
M.CLEAR_ARRIVAL = 300
function M.field(seed, sid, f, tp, sector)
  local rng = saucer.rng.new(saucer.seed_child(seed, "station_setting", sid))
  local rocks = {}
  local balls = {}
  for _, s in ipairs(sector and sector.sites or {}) do
    local ext = require("sim.sector").extent(s.kit)
    if ext then
      balls[#balls + 1] = { s.pos[1] + ext[1] / 2, s.pos[2] + ext[2] / 2, s.pos[3] + ext[3] / 2,
                            0.5 * saucer.math.sqrt(ext[1] * ext[1] + ext[2] * ext[2] + ext[3] * ext[3]) + 60 }
    end
  end
  local arr = sector and sector.arrival or { 0, 0, -120 }
  local cell = { tp[1] + 70, tp[2] + 20, tp[3] }
  local layers = f.layers or { 0 }
  local sh = require("sim.stationhull")
  local _, _, lo, hi = sh.envelope(sh.seed_of(seed, sid, 1), "port", require("sim.sector").station_family(seed, sid))
  local hlo = { tp[1] + lo[1] - 40, tp[2] + lo[2] - 40, tp[3] + lo[3] - 40 }
  local hhi = { tp[1] + hi[1] + 40, tp[2] + hi[2] + 40, tp[3] + hi[3] + 40 }
  local tries = 0
  while #rocks < f.count and tries < f.count * 8 do
    tries = tries + 1
    local a = rng:float() * saucer.math.tau
    local r = f.spread * (0.12 + 0.88 * saucer.math.sqrt(rng:float()))
    local ly = layers[rng:int(1, #layers)]
    local p = { cell[1] + saucer.math.sin(a) * r, cell[2] + ly + (rng:float() - 0.5) * f.thick, cell[3] + saucer.math.cos(a) * r }
    local size = f.size[1] + (f.size[2] - f.size[1]) * rng:float() ^ 2.2
    local yaw, pitch = rng:float() * saucer.math.tau, (rng:float() - 0.5) * 2
    local ok = true
    local function far(q, rad) local dx, dy, dz = p[1] - q[1], p[2] - q[2], p[3] - q[3] return dx * dx + dy * dy + dz * dz > rad * rad end
    if not far(cell, M.CLEAR_DOCK + size) or not far(arr, M.CLEAR_ARRIVAL + size) then ok = false end
    -- (the station's hull reaches off toward -x from the anchor: keep its box clear too)
    if ok and p[1] > hlo[1] - size and p[1] < hhi[1] + size and p[2] > hlo[2] - size and p[2] < hhi[2] + size
       and p[3] > hlo[3] - size and p[3] < hhi[3] + size then ok = false end
    for _, b in ipairs(balls) do
      if ok and not far(b, b[4] + size) then ok = false end
    end
    if ok then rocks[#rocks + 1] = { pos = p, r = size, yaw = yaw, pitch = pitch } end
  end
  return { rocks = rocks, color = f.color }
end

-- the star of a far sector, for view/lights.lua: -> { kind, color, intensity factor, dir, size, pair } or nil (home)
function M.star(seed, sid)
  if not sid or sid == 1 then return nil end
  return M.of(seed, sid).star
end

return M
