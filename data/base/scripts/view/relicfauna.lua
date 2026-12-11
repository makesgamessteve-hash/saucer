-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F4 (first part, design.md §3.2): the creatures of a relic station, seen from the Villa.
-- Render-only like the phenomena (view/phenomena.lua): a relic's roster comes from its seed and builder civ, every
-- creature swims a slow loop through its room, and reacts to the eye only in the view: curious ones (the hall
-- leviathan, dome limpets, bale drifters) come alongside and hold at their distance, shy ones (lantern moths, trunk
-- shoals, the spire eel) part and flee from it. Never touches the state, never collides: the seed-42 replays and
-- every relic hash stay as they were. (Soft pushes on the saucer and a leviathan lying across a door are sim work
-- for a later phase: tasks.md 4.3.)
local fauna = require("sim.fauna")
local vf = require("view.fauna")
local sm = saucer.math
local M = {}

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

-- where creature c is at time t for the eye -> pos, yaw, mode, scale (pure; inside the room's box)
function M.pose(c, sp, t, eye, mn, mx)
  local dims = { mx[1] - mn[1], mx[2] - mn[2], mx[3] - mn[3] }
  local small = math.min(dims[1], dims[2], dims[3])
  local scale = c.scale * math.min(1, small * 0.5 / sp.size)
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
  return p0, sm.atan2(dx, dz), mode, scale
end

local function emit(v, A, part)
  if part.mesh == "spark" then
    require("view.sprites").spark(v, A, part.pos, part.scale, { tint = part.tint })
    return
  end
  local sc = part.scale
  if type(sc) == "number" then sc = { sc, sc, sc } end
  v:mesh(part.mesh == "sphere" and (A.sphere or A.unit) or A.unit,
         { pos = part.pos, scale = sc, tint = part.tint, yaw = part.yaw, roll = part.roll,
           ghost = part.tint and part.tint[4] and part.tint[4] < 0.99 or nil })
end

-- draw the creatures in the shown rooms -> draw calls
function M.draw(v, A, ruin, show, cam, time)
  local n = 0
  local set = M.of(ruin)
  for _, c in ipairs(set.herd) do
    if show[c.room] and n < M.CAP then
      local sp = fauna.species(c.sp)
      local mn, mx = box(ruin, ruin.rooms[c.room])
      local pos, yaw, mode, scale = M.pose(c, sp, time, cam.pos, mn, mx)
      for _, part in ipairs(vf.parts({ pos = pos, yaw = yaw, mode = mode, scale = scale, phase = c.phase }, sp, time * 60)) do
        if n < M.CAP then
          emit(v, A, part)
          n = n + 1
        end
      end
    end
  end
  return n
end

return M
