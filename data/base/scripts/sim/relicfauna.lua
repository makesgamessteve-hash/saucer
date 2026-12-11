-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F4 (design.md §3.2): the creatures of a relic station around the Villa. Their poses are pure
-- functions of the relic's seed, the time and the eye, so nothing is stored: the view draws them and the sim only
-- reads them for the soft push. Curious ones (the hall leviathan, dome limpets, bale drifters) come alongside, shy ones
-- (lantern moths, trunk shoals, the spire eel) flee. Dome limpets ride the saucer's dome while it is near; a hall
-- leviathan now and then lies across its hall's door for at most LIE seconds; leviathans and bale drifters press the
-- saucer gently aside (a velocity nudge, capped, no hull damage).
local fauna = require("sim.fauna")
local sm = saucer.math
local M = {}

M.LIE, M.LIE_EVERY = 10, 120     -- s a leviathan lies across a door, and how often
M.PUSH_MAX = 3                   -- m/s per second at most from one creature
M.DOME = { r = 4.5, h = 2.2 }    -- where limpets sit on the saucer's dome

M.KINDS = { hall = "relic_hall", entrance = "relic_hall", trunk = "relic_trunk", shaft = "relic_shaft",
            passage = "relic_passage", chamber = "relic_chamber", reliquary = "relic_chamber", core = "relic_core" }
M.CAP = 120

local cache = setmetatable({}, { __mode = "k" })

local function kit_of(ruin) return require("sim.ruin").kit_of(ruin.kit) end
local function box(ruin, r) return require("sim.ruin").room_box(r, kit_of(ruin), ruin.origin) end

-- the relic's kinds -> set
function M.kinds_of(ruin)
  local out = {}
  for _, r in ipairs(ruin.rooms) do
    local k = M.KINDS[r.kind]
    if k then out[k] = true end
  end
  return out
end

-- the relic's roster and creatures (cached per ruin table): { roster, herd = { { sp, room, frac, scale, phase } } }
function M.of(ruin)
  local c = cache[ruin]
  if c then return c end
  local seed = ruin.seed or 1
  local civ = ruin.relic and ruin.relic.civ
  local ids = fauna.roster(seed, type(civ) == "table" and civ.id or civ, M.kinds_of(ruin), fauna.catalog().rules.relic)
  local rng = saucer.rng.new(saucer.seed_child(seed, "relic_fauna", 1))
  local herd = {}
  for _, id in ipairs(ids) do
    local sp = fauna.species(id)
    local rooms = {}
    for _, r in ipairs(ruin.rooms) do
      for _, h in ipairs(sp.homes) do if M.KINDS[r.kind] == h then rooms[#rooms + 1] = r break end end
    end
    local n = rng:int(sp.count[1], sp.count[2])
    if id == "hall_leviathan" then n = n + 1 end
    for _ = 1, (#rooms > 0) and n or 0 do
      local r = rooms[rng:int(1, #rooms)]
      herd[#herd + 1] = { id = #herd + 1, sp = id, room = r.id, frac = { rng:float(), rng:float(), rng:float() },
                          scale = 0.88 + rng:int(0, 24) / 100, phase = rng:int(0, 999), speed = 0.5 + rng:float() }
    end
  end
  c = { roster = ids, herd = herd }
  cache[ruin] = c
  return c
end

-- the first side door of room r -> its centre, the inward normal (or nil)
function M.door_of(ruin, r)
  local kit = kit_of(ruin)
  local mn, mx = box(ruin, r)
  for _, d in ipairs(ruin.doors or {}) do
    local sign = (d.a == r.id and d.sign) or (d.b == r.id and -d.sign) or nil
    if sign and d.axis ~= 2 and kit.doors[d.class] then
      local l = d.axis == 1 and 3 or 1
      local p = {}
      p[l] = ruin.origin[l] + (d.lo + d.hi) / 2 * kit.cell
      p[2] = ruin.origin[2] + d.vlo * kit.cell + kit.wall + kit.doors[d.class][2] / 2
      p[d.axis] = sign > 0 and mx[d.axis] or mn[d.axis]
      local nrm = { 0, 0, 0 }
      nrm[d.axis] = -sign
      return p, nrm
    end
  end
  return nil
end

-- is a leviathan lying across its door at time t?
function M.lying(c, sp, t) return sp.quirk == "swim" and ((t + (c.phase or 0)) % M.LIE_EVERY) < M.LIE end

-- where creature c is at time t for the eye -> pos, yaw, mode, scale (pure; inside the room's box, or across its
-- door while it lies there, or on the dome of the saucer at `ship` while it rides)
function M.pose(c, sp, t, eye, mn, mx, door, ship)
  local dims = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
  local small = math.min(dims[1], dims[2], dims[3])
  local scale = c.scale * math.min(1, small * 0.5 / sp.size)
  if door and M.lying(c, sp, t) then
    -- across the door at the same size it swims in the room, its belly just inside the wall
    local p, n = door[1], door[2]
    local off = math.max(4, sp.size * scale * 0.15)
    local q = { p[1] + n[1] * off, p[2], p[3] + n[3] * off }
    for k = 1, 3 do q[k] = math.max(mn[k], math.min(mx[k], q[k])) end
    return q, sm.atan2(n[3], -n[1]), "lie", scale
  end
  local m = math.min(sp.size * scale * 0.6, small * 0.45)
  local function base(tt)
    local w = (c.speed or 1) * 0.02 * (fauna.LARGE[sp.class] and 0.5 or 1)
    local q = {}
    for k = 1, 3 do
      local span = math.max(0, dims[k] - 2 * m)
      local f = 0.5 + 0.45 * sm.sin(tt * w * (1 + k * 0.37) + c.frac[k] * 6.283)
      q[k] = mn[k] + m + span * f
    end
    return q
  end
  local p0, p1 = base(t), base(t + 0.5)
  local mode = "wander"
  local dx, dy, dz = eye[1] - p0[1], eye[2] - p0[2], eye[3] - p0[3]
  local d = sm.sqrt(dx * dx + dy * dy + dz * dz)
  if d > 0.01 then
    if sp.temper == "curious" and d < (sp.notice or 20) then
      local keep = math.max(sp.keep or 0, sp.size * scale * 0.8, 3)
      local pull = math.max(0, d - keep) * 0.6
      p0 = { p0[1] + dx / d * pull, p0[2] + dy / d * pull, p0[3] + dz / d * pull }
      mode = "approach"
    elseif sp.temper == "shy" and d < (sp.fear or 10) then
      local push = (sp.fear - d) * 0.9
      p0 = { p0[1] - dx / d * push, p0[2] - dy / d * push, p0[3] - dz / d * push }
      mode = "flee"
    end
  end
  for k = 1, 3 do p0[k] = math.max(mn[k] + m, math.min(mx[k] - m, p0[k])) end
  if mode == "approach" then
    dx, dz = eye[1] - p0[1], eye[3] - p0[3]
  else
    dx, dz = p1[1] - p0[1], p1[3] - p0[3]
  end
  if ship and sp.quirk == "ride" and d < (sp.notice or 20) then
    local a = (c.id or 1) * 1.7 + t * 0.05
    return { ship[1] + sm.cos(a) * M.DOME.r, ship[2] + M.DOME.h, ship[3] + sm.sin(a) * M.DOME.r }, a, "ride", c.scale
  end
  return p0, sm.atan2(dx, dz), mode, scale
end

-- the pose of creature c in relic `ruin` at time t for the eye (and the saucer at `ship`)
function M.pose_in(ruin, c, sp, t, eye, ship)
  local r = ruin.rooms[c.room]
  local mn, mx = box(ruin, r)
  local door
  if sp.quirk == "swim" then
    local dp, dn = M.door_of(ruin, r)
    if dp then door = { dp, dn } end
  end
  return M.pose(c, sp, t, eye, mn, mx, door, ship)
end

-- the soft push: leviathans and drifters near the saucer press it gently aside (no damage) -> pushes applied
function M.step(state, p, dt)
  local i = p.site or 0
  if i == 0 or p.mode ~= "helm" then return 0 end
  local g = require("sim.game")
  local ruin = g.ruin(i)
  if not (ruin and ruin.relic) then return 0 end
  local ship = p.ship
  local room = require("sim.ruin").room_at(ruin, ruin.origin, ship.pos)
  if not room then return 0 end
  local t = (state.tick or 0) / 60
  local n = 0
  for _, c in ipairs(M.of(ruin).herd) do
    local sp = fauna.species(c.sp)
    if c.room == room.id and sp.push then
      local q, _, _, scale = M.pose_in(ruin, c, sp, t, ship.pos)
      local dx, dy, dz = ship.pos[1] - q[1], ship.pos[2] - q[2], ship.pos[3] - q[3]
      local d = sm.sqrt(dx * dx + dy * dy + dz * dz)
      local reach = sp.size * scale * 0.5 + 8
      if d < reach and d > 0.01 then
        local k = math.min(M.PUSH_MAX, sp.push * 6 * (1 - d / reach)) * dt
        ship.vel = { ship.vel[1] + dx / d * k, ship.vel[2] + dy / d * k, ship.vel[3] + dz / d * k }
        n = n + 1
      end
    end
  end
  return n
end

return M
