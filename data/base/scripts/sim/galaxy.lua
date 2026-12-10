-- SPDX-License-Identifier: MIT
-- Multiple sectors and Fold Core jumps (concept §3.4, §3.6, §5.1; OpenSpec
-- add-wider-dark). The galaxy is a pure function of the universe seed: a
-- spine of linked sectors from home to the Heart sector plus side branches,
-- each with 2-3 civs from the universe list. Only the current sector id, the
-- world state of sectors you left (state.visited) and each player's per
-- sector loot memory (p.away) are kept in the state.
--
-- A jump is a party vote (state.jump): whoever opens the sector map and
-- picks a reachable sector proposes it; every other player agrees on their
-- own map. When everyone has agreed and every saucer is ready (Villa size,
-- outside any site, not on foot, not reshaping, enough Charge) the Fold Core
-- spools for a few seconds and the whole party arrives in the new sector in
-- formation. Anyone can cancel.
--
-- Endless plane, Phase 1 (OpenSpec plane-under-the-game): the galaxy now lies on the plane of sim/plane.lua. A
-- sector id is an integer coordinate key: ids 1 to 7 are the legacy sectors (Home, the mystery spine and its
-- branches), pinned to cells next to their parents, and every other system's id encodes its cell
-- (M.id_of / M.cell_of_id). A jump reaches every system within the Fold Core's reach in light years (T1 18 ly,
-- T2 30, T3 45) instead of a number of links, and arriving reveals everything within the party's reach in the
-- atlas (sim/atlas.lua). Generated systems are never saved; only the atlas and the per-sector diffs are.
local data = require("lib.data")
local vec = require("lib.vec")
local plane = require("sim.plane")
local M = {}

function M.tune() return data.load("galaxy/galaxy.lua") end

local memo = {}
local pin_memo = {}
local sys_memo = { seed = nil, n = 0, t = {} }

-- add-story-pull (endless plane Phase 4): a universe's layout. "plane", a new game: only Home is pinned (cell 0,0)
-- and the mystery's spine runs through clue cells on the plane (sim/beacon.lua); "pinned", a save from before it
-- (or --legacy-pins): the 7 legacy sectors pinned next to their parents, as in Phase 1. Set by game.init and on
-- every restore (game.rebuild) from state.layout; a seed nobody set is pinned.
M.layouts = {}
function M.use(seed, layout)
  layout = layout == "plane" and "plane" or "pinned"
  local key = tostring(seed)
  if (M.layouts[key] or "pinned") ~= layout then
    memo[key], pin_memo[key] = nil, nil
    sys_memo = { seed = nil, n = 0, t = {} }
    require("sim.beacon").reset()
  end
  M.layouts[key] = layout
end
function M.layout(seed) return M.layouts[tostring(seed)] or "pinned" end
-- reset_layouts(): every seed back to pinned and every memo dropped (the spec runner, between spec files)
function M.reset_layouts()
  for k in pairs(M.layouts) do
    M.layouts[k], memo[k], pin_memo[k] = nil, nil, nil
  end
  sys_memo = { seed = nil, n = 0, t = {} }
  require("sim.beacon").reset()
end

-- generate(seed) -> { sectors = { { id, name, pos, links, civs, danger, depth, heart } }, heart = id, spine = {ids} }
function M.generate(seed)
  local key = tostring(seed)
  if memo[key] then return memo[key] end
  local T = M.tune()
  local civs = require("sim.civs")
  local ncivs = #civs.universe(seed)
  local rng = saucer.rng.new(saucer.seed_child(seed, "galaxy", 0))
  local sectors = {}
  local function link(a, b)
    a.links[#a.links + 1] = b.id
    b.links[#b.links + 1] = a.id
  end
  local used = {}
  local function name()
    for _ = 1, 20 do
      local n = rng:pick(T.prefixes) .. " " .. rng:pick(T.names)
      if not used[n] then
        used[n] = true
        return n
      end
    end
    return "Sector " .. (#sectors + 1)
  end
  sectors[1] = { id = 1, name = "Home Drift", pos = { 0, 0, 0 }, links = {}, civs = { 1, 2 }, danger = 1, depth = 0 }
  used["Home Drift"] = true
  for i = 2, T.sectors do
    local parent = i <= T.spine and sectors[i - 1] or sectors[rng:int(1, T.spine - 1)]
    local a = rng:float() * saucer.math.tau
    local d = rng:int(T.hop[1], T.hop[2])
    -- the spine heads outward (+x); branches fan out round their parent
    if i <= T.spine then a = (rng:float() - 0.5) * 1.2 end
    local pos = { parent.pos[1] + saucer.math.cos(a) * d, parent.pos[2] + rng:int(-3, 3),
                  parent.pos[3] + saucer.math.sin(a) * d }
    for k = 1, 3 do pos[k] = math.floor(pos[k] * 10 + 0.5) / 10 end
    local cl = {}
    local nc = rng:int(T.civs_per_sector[1], T.civs_per_sector[2])
    -- a civ can appear in neighbouring sectors: the first civ is inherited
    cl[1] = parent.civs[#parent.civs]
    for _ = 2, nc do
      local c = rng:int(1, ncivs)
      local dup = false
      for _, x in ipairs(cl) do if x == c then dup = true end end
      if not dup then cl[#cl + 1] = c end
    end
    local s = { id = i, name = name(), pos = pos, links = {}, civs = cl, depth = parent.depth + 1 }
    s.danger = math.min(3, 1 + s.depth // 1)
    sectors[i] = s
    link(parent, s)
  end
  local g = { sectors = sectors, heart = T.spine, spine = {} }
  for i = 1, T.spine do g.spine[i] = i end
  sectors[T.spine].heart = true
  sectors[T.spine].name = "The Heart"
  memo[key] = g
  if M.layout(seed) == "plane" then
    -- the legacy table stays (its length keeps the plane ids where they were), but only Home is on the plane; the
    -- spine runs Home -> clue 2 -> clue 3 -> the Heart (memo first: the picks read the plane through M.sector)
    g.layout = "plane"
    local c = require("sim.beacon").cells(seed)
    g.spine = { 1, c.clue2, c.clue3, c.heart }
    g.heart, g.plane_heart = c.heart, c.heart
  end
  return g
end

-- ---------- the plane under the galaxy ----------
local function zz(n) if n >= 0 then return n << 1 end return ((-n) << 1) - 1 end
local function unzz(z) if z & 1 == 0 then return z >> 1 end return -((z + 1) >> 1) end
M.CELL_BITS = 24 -- cell ids hold |i|, |j| < 2^23 (80 million ly from Home in every direction)

-- pins(seed) -> { cell = { [i,j key] = id }, at = { [id] = { i, j } } }: the legacy sectors pinned to the plane.
-- Home sits on cell 0,0; every other sector takes the free cell next to (8-neighbourhood of) its parent's cell that
-- lies nearest its old map position, so each spine hop stays one Tier-1 jump (at most 14.2 ly).
function M.pins(seed)
  local key = tostring(seed)
  if pin_memo[key] then return pin_memo[key] end
  local g = M.generate(seed)
  local C = plane.tune().cell
  local out = { cell = {}, at = {} }
  for _, s in ipairs(g.sectors) do
    local ci, cj = 0, 0
    if s.id ~= 1 then
      local par = out.at[s.links[1]]
      local best
      for dj = -1, 1 do
        for di = -1, 1 do
          local i, j = par[1] + di, par[2] + dj
          if not out.cell[plane.key(i, j)] then
            local dx, dy = i * C - s.pos[1], j * C - s.pos[3]
            local d = dx * dx + dy * dy
            if not best or d < best then best, ci, cj = d, i, j end
          end
        end
      end
    end
    out.cell[plane.key(ci, cj)] = s.id
    out.at[s.id] = { ci, cj }
    if g.layout == "plane" then break end -- a plane universe pins Home only
  end
  pin_memo[key] = out
  return out
end

-- id_of(seed, i, j): the sector id of cell (i, j) (a legacy id where a sector is pinned)
function M.id_of(seed, i, j)
  local pin = M.pins(seed).cell[plane.key(i, j)]
  if pin then return pin end
  return #M.generate(seed).sectors + 1 + ((zz(i) << M.CELL_BITS) | zz(j))
end

-- cell_of_id(seed, id) -> i, j (nil for an id that names no cell)
function M.cell_of_id(seed, id)
  if type(id) ~= "number" or math.type(id) ~= "integer" or id < 1 then return nil end
  local n = #M.generate(seed).sectors
  if id <= n then
    local c = M.pins(seed).at[id]
    return c[1], c[2]
  end
  local v = id - n - 1
  local mask = (1 << M.CELL_BITS) - 1
  local i, j = unzz((v >> M.CELL_BITS) & mask), unzz(v & mask)
  if M.id_of(seed, i, j) ~= id then return nil end -- a pinned cell has its legacy id only
  return i, j
end

-- the roster civs of a plane system (zone owners first; a dead zone gets one free civ). Later civ cohorts borrow
-- the roster's civ at the same index until Phase 7 generates their own.
local function civs_of(seed, stub)
  local civs = require("sim.civs")
  local n = #civs.universe(seed)
  local out, seen = {}, {}
  for _, num in ipairs({ stub.zone.civ[1], stub.zone.civ[2] }) do
    local ci = civs.roster_of(seed, num)
    if not seen[ci] and (stub.zone.state ~= "dead" or #out == 0) then
      out[#out + 1] = ci
      seen[ci] = true
    end
  end
  if #out == 0 then out[1] = (saucer.hash64(seed, "free_civ", stub.i, stub.j) >> 1) % n + 1 end
  return out
end

-- the Heart of a plane universe is a plane system: it wears the name and the flag the legacy Heart sector had
local function heartify(g, out)
  if out and g.plane_heart == out.id then
    out.heart, out.name = true, "The Heart"
  end
  return out
end

-- sector(seed, id) -> the sector info { id, key, i, j, x, y, name, pos, links, civs, danger, depth, ring, plane }
-- for a legacy id or a plane system's id; nil for an id that names no system
function M.sector(seed, id)
  local g = M.generate(seed)
  local leg = g.sectors[id]
  local C = plane.tune().cell
  if leg and id ~= 1 and g.layout == "plane" then return nil end -- an unpinned legacy id names no system
  if leg then
    if not leg.key then
      local c = M.pins(seed).at[id]
      leg.i, leg.j, leg.key = c[1], c[2], plane.key(c[1], c[2])
      leg.x, leg.y = c[1] * C, c[2] * C
      leg.ring = plane.ring(saucer.math.sqrt(leg.x * leg.x + leg.y * leg.y))
    end
    return leg
  end
  if sys_memo.seed ~= seed or sys_memo.n >= 1024 then sys_memo = { seed = seed, n = 0, t = {} } end
  local hit = sys_memo.t[id]
  if hit ~= nil then return heartify(g, hit or nil) end
  local i, j = M.cell_of_id(seed, id)
  local stub = i and plane.stub(seed, i, j)
  local out = false
  if stub then
    out = { id = id, key = stub.key, i = i, j = j, x = stub.x, y = stub.y, name = stub.name,
            pos = { stub.x, 0, stub.y }, links = {}, civs = civs_of(seed, stub), danger = stub.danger,
            depth = stub.ring, ring = stub.ring, aspect = stub.aspect, plane = true,
            -- add-aspects: what sim/aspects.lua and sim/settings.lua read
            flavour = stub.flavour, strength = stub.strength, purity = stub.purity, tier = stub.tier, veil = stub.veil,
            star = stub.star, setting = stub.setting,
            -- add-zones-planner: the zone the site planner (sim/siteplan.lua) and the map read
            zone = stub.zone, haven = stub.haven, wonder = stub.wonder }
  end
  sys_memo.t[id] = out
  sys_memo.n = sys_memo.n + 1
  return heartify(g, out or nil)
end

-- distance(seed, a, b) in light years between two systems
function M.distance(seed, a, b)
  local A, B = M.sector(seed, a), M.sector(seed, b)
  if not A or not B then return math.huge end
  local dx, dy = A.x - B.x, A.y - B.y
  return saucer.math.sqrt(dx * dx + dy * dy)
end

-- reach(seed, id, R) -> every other system within R ly of system `id` (legacy pins included), nearest first
-- (ties by row, then column: a fixed order every peer agrees on)
function M.reach(seed, id, R)
  local here = M.sector(seed, id)
  if not here then return {} end
  local C, J = plane.tune().cell, plane.tune().jitter
  local out = {}
  local far = R + J
  for j = math.ceil((here.y - far) / C), math.floor((here.y + far) / C) do
    for i = math.ceil((here.x - far) / C), math.floor((here.x + far) / C) do
      local sid = M.id_of(seed, i, j)
      if sid ~= id then
        local s = M.sector(seed, sid)
        if s then
          local dx, dy = s.x - here.x, s.y - here.y
          local d = saucer.math.sqrt(dx * dx + dy * dy)
          if d <= R then out[#out + 1] = { s = s, d = d, k = #out } end
        end
      end
    end
  end
  table.sort(out, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.k < b.k end)
  for k, e in ipairs(out) do out[k] = e.s end
  return out
end

-- hops(seed, a, b) -> number of links between two sectors (breadth first)
function M.hops(seed, a, b)
  if a == b then return 0 end
  local g = M.generate(seed)
  local dist, queue, head = { [a] = 0 }, { a }, 1
  while queue[head] do
    local cur = queue[head]
    head = head + 1
    for _, n in ipairs((g.sectors[cur] or { links = {} }).links) do
      if not dist[n] then
        dist[n] = dist[cur] + 1
        if n == b then return dist[n] end
        queue[#queue + 1] = n
      end
    end
  end
  return math.huge
end

function M.core(p) return M.tune().core[p.fold_tier or 1] or M.tune().core[1] end

-- can the party's Fold Core reach sector `to` from here? (the proposer's tier, in light years on the plane)
function M.in_range(state, p, to)
  return M.distance(state.seed, state.sector_id or 1, to) <= M.core(p).reach
end

-- is this saucer ready to fold? -> ok, reason
function M.ready(state, p)
  local ship = p.ship
  if require("sim.annex").occupied(state, p) then return false, "Someone is in the Annex" end
  if p.mode == "foot" then return false, "on foot" end
  if ship.size ~= 1 then return false, "not at Villa size" end
  if ship.morph then return false, "reshaping" end
  if p.site ~= 0 then return false, "inside a site" end
  if p.holo_run then return false, "in the holodeck" end
  -- add-havens-debt: the jump's own cost (a lit Relay beacon at either end cuts it)
  local to = state.jump and state.jump.to
  if ship.charge < (to and require("sim.haven").jump_charge(state, p, to) or M.core(p).charge) then return false, "low Charge" end
  return true
end

-- propose(state, p, to) -> ok, reason
function M.propose(state, p, to, ctx)
  if require("sim.annex").occupied(state, p) then
    ctx.msg(state, p, "Someone is in the Annex")
    ctx.fx(state, p, "denied")
    return false, "Someone is in the Annex"
  end
  local target = M.sector(state.seed, to)
  if not target then return false, "no such sector" end
  if to == (state.sector_id or 1) then return false, "already here" end
  if state.jump then return false, "a jump is already proposed" end
  if not M.in_range(state, p, to) then return false, "out of Fold Core range" end
  state.jump = { to = to, by = p.index, yes = { [tostring(p.index)] = true }, spool = -1 }
  for _, o in ipairs(state.players) do
    if o == p then
      ctx.msg(state, o, "Fold jump to " .. target.name .. " proposed")
    else
      ctx.msg(state, o, string.format("P%d proposes a fold jump to %s: open your map (Tab) to agree", p.index,
        target.name))
    end
    ctx.fx(state, o, "scan")
  end
  return true
end

function M.agree(state, p, ctx)
  local j = state.jump
  if not j then return false end
  j.yes[tostring(p.index)] = true
  ctx.msg(state, p, "You agreed to the fold jump")
  return true
end

function M.cancel(state, p, ctx)
  if not state.jump then return false end
  state.jump = false
  for _, o in ipairs(state.players) do
    ctx.msg(state, o, p and string.format("P%d called off the fold jump", p.index) or "The fold jump was called off")
    ctx.fx(state, o, "denied")
  end
  return true
end

-- everyone said yes?
function M.agreed(state)
  local j = state.jump
  if not j then return false end
  for _, o in ipairs(state.players) do
    if not j.yes[tostring(o.index)] then return false end
  end
  return true
end

-- step(state, dt, ctx, enter): runs once per tick for the whole party
function M.step(state, dt, ctx, enter)
  local j = state.jump
  if not j then return end
  if not M.agreed(state) then return end
  local all = true
  for _, o in ipairs(state.players) do
    local ok, why = M.ready(state, o)
    if not ok then
      all = false
      if state.tick % 180 == 0 then ctx.msg(state, o, "Fold jump waiting: you are " .. why) end
    end
  end
  if not all then
    j.spool = -1
    return
  end
  if j.spool < 0 then
    j.spool = M.tune().spool
    for _, o in ipairs(state.players) do
      ctx.msg(state, o, "Fold Core spooling...")
      ctx.fx(state, o, "grow")
    end
  end
  j.spool = j.spool - dt
  if j.spool <= 1e-9 then
    state.jump = false
    enter(state, j.to)
  end
end

-- per-sector world state that stays behind when the party jumps away
M.WORLD = { "traders", "nests", "caches", "vault", "locks", "grids", "lockdowns", "decoys", "gifts", "twins" }
-- per-player memory of a sector
M.AWAY = { "looted", "trails" }

local function copy(v)
  if type(v) ~= "table" then return v end
  local r = {}
  for k, x in pairs(v) do r[k] = copy(x) end
  return r
end

-- leave the current sector: stash what must stay (state.visited, p.away)
function M.stash(state)
  local cur = tostring(state.sector_id or 1)
  state.visited = state.visited or {}
  local w = {}
  for _, k in ipairs(M.WORLD) do w[k] = state[k] end
  state.visited[cur] = w
  for _, p in ipairs(state.players) do
    p.away = p.away or {}
    local a = {}
    for _, k in ipairs(M.AWAY) do a[k] = p[k] or {} end
    p.away[cur] = a
  end
end

-- arrive in sector `to`: what was stashed comes back, or a fresh start
function M.unstash(state, to, fresh)
  local key = tostring(to)
  local w = state.visited and state.visited[key]
  for _, k in ipairs(M.WORLD) do state[k] = w and w[k] or fresh[k] end
  if state.visited then state.visited[key] = nil end
  for _, p in ipairs(state.players) do
    local a = p.away and p.away[key]
    for _, k in ipairs(M.AWAY) do p[k] = a and a[k] or {} end
    if p.away then p.away[key] = nil end
  end
end

-- formation slots round the arrival point, facing the trader
function M.formation(sector, i, n)
  local sp = M.tune().arrival_spacing
  local a = sector.arrival
  return { a[1] + (i - 1 - (n - 1) / 2) * sp, a[2], a[3] }
end

function M.copy(v) return copy(v) end

-- the systems the map panel lists: the 7 legacy sectors (the known lanes: Home, the mystery spine, its branches;
-- greyed when out of reach) and the nearest other systems in reach (at most M.NEAREST), nearest first,
-- each { s, d, lead }
M.NEAREST = 8
function M.listed(state, p)
  local cur = state.sector_id or 1
  local res = require("sim.mystery").resonant_sectors(state.mystery)
  local reach = M.core(p).reach
  local out, n = {}, 0
  for _, s in ipairs(M.reach(state.seed, cur, reach)) do
    if s.plane and n < M.NEAREST then
      n = n + 1
      out[#out + 1] = { s = s, d = M.distance(state.seed, cur, s.id), lead = false }
    end
  end
  local legacy = {}
  local g = M.generate(state.seed)
  for _, s in ipairs(g.sectors) do
    if s.id ~= cur and M.sector(state.seed, s.id) then
      legacy[#legacy + 1] = { s = M.sector(state.seed, s.id), d = M.distance(state.seed, cur, s.id),
                              lead = res[s.id] and true or false }
    end
  end
  -- add-story-pull: in a plane universe the leads are plane systems; they are listed however far they are
  if g.layout == "plane" then
    local have = {}
    for _, e in ipairs(out) do have[e.s.id] = true end
    for sid in saucer.util.sorted_pairs(res) do
      if sid ~= cur and not have[sid] and sid ~= 1 and M.sector(state.seed, sid) then
        legacy[#legacy + 1] = { s = M.sector(state.seed, sid), d = M.distance(state.seed, cur, sid), lead = true }
      end
    end
    for _, e in ipairs(out) do if res[e.s.id] then e.lead = true end end
  end
  -- the leads first, then the other known sectors, then the nearest systems
  table.sort(legacy, function(a, b)
    if a.lead ~= b.lead then return a.lead end
    if a.d ~= b.d then return a.d < b.d end
    return a.s.id < b.s.id
  end)
  for _, e in ipairs(out) do legacy[#legacy + 1] = e end
  return legacy
end

-- the sector map panel: where you are, the jump being voted on, the systems in reach (leads first),
-- the map zoom, the party and the Xenoarchive
function M.rows(state, p, ctx)
  local cur = state.sector_id or 1
  local civs = require("sim.civs")
  local core = M.core(p)
  local here = M.sector(state.seed, cur)
  local asp = here.aspect and plane.aspect_list()[here.aspect].name or "Commons"
  -- (short enough for one panel line: R ring, d danger, T Fold Core tier and its reach)
  local rows = { { text = string.format("Here: %s R%d %s%s d%d T%d %dly%s", here.name,
    here.ring or 0, asp, here.veil and " VEIL" or "", here.danger, p.fold_tier or 1, core.reach,
    here.haven and (require("sim.haven").lit(state, cur) and " HAVEN*" or " HAVEN") or ""), enabled = false,
    hint = string.format("Fold Core T%d: %d ly a jump, %d CHG", p.fold_tier or 1, core.reach, core.charge) } }
  -- add-aspects: a plane system's mild hazard, said where you choose the next jump
  local hz = require("sim.aspects").hazard(state.seed, cur)
  if hz then rows[#rows + 1] = { text = require("sim.aspects").describe(hz), enabled = false } end
  -- add-zones-planner: who holds this system (plane systems only, so the legacy rows stay where they were)
  if here.plane and here.zone then
    rows[#rows + 1] = { text = "Zone: " .. require("view.map").zone_label(state.seed, here.zone), enabled = false }
  end
  -- add-story-pull: the beacon's signal here (the cone and the ring band are on the map)
  local sl = require("view.hud").signal_line(state)
  if sl then rows[#rows + 1] = { text = sl, enabled = false } end
  local j = state.jump
  if j then
    local target = M.sector(state.seed, j.to)
    local name = target and target.name or "?"
    if not j.yes[tostring(p.index)] then
      rows[#rows + 1] = { text = string.format("Agree: P%d's fold jump to %s", j.by, name),
        act = function(st, pl) M.agree(st, pl, ctx) pl.panel = false end }
    else
      local n, total = 0, #state.players
      for _ in pairs(j.yes) do n = n + 1 end
      rows[#rows + 1] = { text = string.format("Jump to %s: %d/%d agreed%s", name, n, total,
        j.spool >= 0 and string.format(", spooling %.1f s", j.spool) or ""), enabled = false }
    end
    rows[#rows + 1] = { text = "Call off the jump", act = function(st, pl) M.cancel(st, pl, ctx) end }
  end
  local res = require("sim.mystery").resonant_sectors(state.mystery)
  for _, e in ipairs(M.listed(state, p)) do
    local s = e.s
    local tags = {}
    if res[s.id] then tags[#tags + 1] = s.heart and "HEART" or "RESONANT" end
    local ck = not s.plane and require("sim.sector").city_of(state.seed, s.id)
    if ck then tags[#tags + 1] = "CITY:" .. ck:sub(6) end
    if require("sim.atlas").visited(state, s) then tags[#tags + 1] = "visited" end
    if s.haven then tags[#tags + 1] = require("sim.haven").lit(state, s.id) and "HAVEN*" or "HAVEN" end -- add-havens-debt
    if s.wonder and require("sim.atlas").revealed(state, s) then tags[#tags + 1] = "WONDER" end -- add-wonders-coop
    if s.veil then tags[#tags + 1] = "VEIL" end -- add-civ-cohorts
    if require("sim.crew").next_hop(state) == s.id then table.insert(tags, 1, "ROUTE") end
    local names = {}
    for _, ci in ipairs(s.civs) do names[#names + 1] = civs.get(state.seed, ci).name end
    local ok = not j and e.d <= core.reach
    local id = s.id
    rows[#rows + 1] = { text = string.format("%-14s d%d %4.1fly %s %s", s.name, s.danger, e.d, table.concat(names, "/"),
      table.concat(tags, " ")), enabled = ok, sector = id, act = function(st, pl)
        -- add-playtest-recs: deeper danger than you have braved asks first
        if #M.warning(st, pl, id) > 0 then
          require("sim.panel").open(pl, "fold_warn", id)
          return
        end
        local okp, why = M.propose(st, pl, id, ctx)
        if not okp then
          ctx.msg(st, pl, "Fold Core: " .. why)
          ctx.fx(st, pl, "denied")
        end
        pl.panel = false
      end }
  end
  -- add-wider-dark: inside the open Heart, the vote comes first
  if require("sim.heart").can_vote(state, p) then
    table.insert(rows, 2, { text = "Vote on an ending at the Heart", act = function(_, pl) require("sim.panel").open(pl, "heart") end })
  end
  -- add-wonders-coop: the Lookout logs the going-ons in sight
  local look = require("sim.crew").map_row(state, p, ctx)
  if look then rows[#rows + 1] = look end
  -- the star map pans to the system under the cursor; this row steps its zoom (Reach, Region)
  local zoom = p.panel and p.panel.zoom or 1
  rows[#rows + 1] = { text = "Map zoom: " .. (M.ZOOMS[zoom] or M.ZOOMS[1]).name, act = function(_, pl)
    if pl.panel then pl.panel.zoom = zoom % #M.ZOOMS + 1 end
  end }
  rows[#rows + 1] = { text = "Party: docking, visits, gifts", act = function(_, pl) require("sim.panel").open(pl, "party") end }
  rows[#rows + 1] = { text = "Xenoarchive", act = function(_, pl) require("sim.panel").open(pl, "archive") end }
  rows[#rows + 1] = { text = "Close", act = function(_, pl) pl.panel = false end }
  return rows
end
-- the star map's zoom levels: light years from the centre to the edge of the map box
M.ZOOMS = { { name = "Reach", ly = 40 }, { name = "Region", ly = 120 },
            { name = "Zones", ly = 120, zones = true } } -- add-zones-planner: who holds the space round you
-- add-playtest-recs (recommendation 3): what folding to sector `to` means
-- for this saucer, as warning lines (empty: no warning). It warns once per
-- danger level above the deepest you have agreed to (p.braved), and the
-- lines name what is missing: a first Seat dive, Fold Core T2, repair money.
M.WARN_CREDITS = 100
function M.warning(state, p, to)
  local s = M.sector(state.seed, to)
  if not s or s.danger < 2 or s.danger <= (p.braved or 1) then return {} end
  local lines = {}
  if s.danger == 2 then
    lines[1] = "Danger 2: Watchers lock on to a Villa's hull."
    lines[2] = "Dive guarded sites in the Seat (2 or Q)."
  else
    lines[1] = string.format("Danger %d: Clamps, Lockdowns and a Warden.", s.danger)
    lines[2] = "The Seat, Decoys (B) and the Jammer (T) help."
  end
  if (p.seat_dives or 0) == 0 then lines[#lines + 1] = "No Seat dive yet: try one in a home site first." end
  if (p.fold_tier or 1) < 2 then lines[#lines + 1] = "Fold Core T1: 18 ly a jump, slow way home." end
  local bill = (data.load("sentries/sentries.lua").retreat_bill or {})[s.danger] or 0
  if (p.credits or 0) < M.WARN_CREDITS then
    lines[#lines + 1] = string.format("You have %d c; a Fold Retreat there: %d c tow bill.", p.credits or 0, bill)
  end
  return lines
end

function M.warn_rows(state, p, ctx)
  local to = p.panel and p.panel.ctx
  local rows = {}
  for _, l in ipairs(M.warning(state, p, to)) do rows[#rows + 1] = { text = l, enabled = false } end
  local s = M.sector(state.seed, to)
  rows[#rows + 1] = { text = "Fold anyway", act = function(st, pl)
    pl.braved = math.max(pl.braved or 1, s and s.danger or 1)
    local okp, why = M.propose(st, pl, to, ctx)
    if not okp then
      ctx.msg(st, pl, "Fold Core: " .. why)
      ctx.fx(st, pl, "denied")
    end
    pl.panel = false
  end }
  rows[#rows + 1] = { text = "Not yet", act = function(_, pl) pl.panel = false end }
  return rows
end

function M.dist(a, b) return vec.dist(a, b) end

return M
