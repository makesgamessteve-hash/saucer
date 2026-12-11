-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F3 (design.md §10): the station's creatures and plants, drawn from unit boxes and spheres
-- (A.unit, A.sphere) so nothing new is built. Bodies sized for 480x270 with a bright accent on the small ones; gait,
-- flapping and coiling come from the tick only. Flora is render-only: it reacts to the eye (closes, curls, parts) and
-- never touches the state. Distance culling by size class and a draw cap per viewport.
local fauna = require("sim.fauna")
local ai = require("sim.faunaai")
local sm = saucer.math
local M = {}

M.CULL = { tiny = 30, small = 30, medium = 60, big = 120, giant = 400 }
M.FLORA_CULL = 60
M.CAP = 80          -- fauna draw calls per viewport
M.FLORA_CAP = 60

local function mix(c, t, k)
  if not t then return c end
  return { c[1] * (1 - k) + c[1] * t[1] * k, c[2] * (1 - k) + c[2] * t[2] * k, c[3] * (1 - k) + c[3] * t[3] * k }
end

local function tinted(c, dim, a) return { c[1] * dim, c[2] * dim, c[3] * dim, a or 1 } end

-- the parts of one creature at tick `tick` -> list of { mesh = "unit" | "sphere" | "spark", pos, scale, tint, yaw, roll }
function M.parts(c, sp, tick, family)
  local out = {}
  local fam = family and fauna.catalog().families[family]
  local col = mix(sp.color or { 0.7, 0.7, 0.7 }, fam and fam.tint, 0.5)
  local acc = sp.accent or { 1, 1, 0.8 }
  local s = (c.scale or 1) * sp.size
  local yaw = c.yaw or 0
  local fx, fz = sm.sin(yaw), sm.cos(yaw)
  local t = (tick or 0) + (c.phase or 0)
  local hide = c.mode == "hide"
  local dim = hide and 0.35 or 1
  local x0, y0, z0 = c.pos[1], c.pos[2], c.pos[3]
  -- a local offset (right, up, forward) -> world
  local function at(r, u, f) return { x0 + fz * r + fx * f, y0 + u, z0 - fx * r + fz * f } end
  local function add(mesh, pos, scale, tint, roll, pitch)
    out[#out + 1] = { mesh = mesh, pos = pos, scale = scale, tint = tint, yaw = yaw, roll = roll, pitch = pitch }
  end
  local q = sp.quirk
  if q == "swarm" or q == "scatter" or q == "part" then
    local n = math.min(sp.swarm or 20, 24)
    local spread = (q == "part" and 3.5 or 1.2) * (c.mode == "flee" and 2 or 1)
    for i = 1, n do
      local a = t * 0.03 * (1 + (i % 3) * 0.3) + i * 2.399
      local r = spread * (0.4 + ((i * 37) % 10) / 16)
      add(q == "part" and "unit" or "spark", { x0 + sm.cos(a) * r, y0 + sm.sin(a * 1.7) * spread * 0.4, z0 + sm.sin(a) * r },
          q == "part" and { 0.12, 0.08, 0.3 } or 0.06 + sp.size, tinted(q == "part" and col or acc, dim, 0.9))
    end
    return out
  end
  if q == "coil" then
    -- a long body spiralling up the wall, the head higher, bright eye spots
    for i = 0, 13 do
      local k = i / 13
      local a = k * 5 + t * 0.004
      local rr = 3 + s * 0.04
      local seg = 1.4 + (1 - k) * 0.8
      add("sphere", { x0 + sm.cos(a) * rr, y0 - (1 - k) * s * 0.45, z0 + sm.sin(a) * rr }, { seg, seg, seg }, tinted(col, dim))
    end
    add("sphere", { x0 + sm.cos(5 + t * 0.004) * 3.4, y0 + 0.6, z0 + sm.sin(5 + t * 0.004) * 3.4 }, 0.6, tinted(acc, dim))
    return out
  end
  if q == "glide" or q == "swim" then
    -- a ray or a leviathan: a flat body, flapping wings, a tail, glowing eyes
    local flap = sm.sin(t * (q == "glide" and 0.05 or 0.02)) * 0.35
    add("sphere", at(0, 0, 0), { s * 0.28, s * 0.07, s * 0.45 }, tinted(col, dim))
    add("unit", at(-s * 0.25, s * 0.04 * flap, 0), { s * 0.42, s * 0.025, s * 0.3 }, tinted(col, dim * 0.9), flap)
    add("unit", at(s * 0.25, s * 0.04 * flap, 0), { s * 0.42, s * 0.025, s * 0.3 }, tinted(col, dim * 0.9), -flap)
    add("unit", at(0, 0, -s * 0.45), { s * 0.03, s * 0.03, s * 0.5 }, tinted(col, dim * 0.8))
    add("sphere", at(-s * 0.07, s * 0.02, s * 0.2), s * 0.03, tinted(acc, 1))
    add("sphere", at(s * 0.07, s * 0.02, s * 0.2), s * 0.03, tinted(acc, 1))
    return out
  end
  if q == "drift" then
    local pulse = 1 + 0.06 * sm.sin(t * 0.03)
    add("sphere", at(0, 0, 0), { s * 0.8 * pulse, s * 0.7 / pulse, s * 0.8 * pulse }, tinted(col, dim, 0.8))
    for i = 1, 5 do
      local a = i * 1.256
      add("unit", at(sm.cos(a) * s * 0.25, -s * 0.55 + 0.1 * sm.sin(t * 0.04 + i), sm.sin(a) * s * 0.25),
          { 0.08, s * 0.5, 0.08 }, tinted(col, dim * 0.8))
    end
    return out
  end
  if q == "follow" or q == "ride" then
    -- a gull: body, two flapping wings, a beak
    local flap = sm.sin(t * 0.4) * 0.7
    add("sphere", at(0, 0, 0), { s * 0.3, s * 0.25, s * 0.5 }, tinted(col, dim))
    add("unit", at(-s * 0.3, 0, 0), { s * 0.5, s * 0.04, s * 0.22 }, tinted(col, dim), flap)
    add("unit", at(s * 0.3, 0, 0), { s * 0.5, s * 0.04, s * 0.22 }, tinted(col, dim), -flap)
    add("unit", at(0, 0, s * 0.3), { s * 0.08, s * 0.06, s * 0.15 }, tinted(acc, 1))
    return out
  end
  -- ground walkers
  local step = c.mode == "idle" or c.mode == "hide" or c.mode == "block" and 0 or sm.sin(t * 0.3)
  if step == true or step == false then step = 0 end
  if q == "flee" then
    -- a stilt wader: two long legs, a small body high up, a long neck
    local leg = s * 0.6
    add("unit", at(-0.15 * s, leg / 2, step * 0.1 * s), { 0.05 * s, leg, 0.05 * s }, tinted(col, dim * 0.8))
    add("unit", at(0.15 * s, leg / 2, -step * 0.1 * s), { 0.05 * s, leg, 0.05 * s }, tinted(col, dim * 0.8))
    add("sphere", at(0, leg + 0.1 * s, 0), { 0.35 * s, 0.2 * s, 0.4 * s }, tinted(col, dim))
    add("unit", at(0, leg + 0.3 * s, 0.2 * s), { 0.04 * s, 0.35 * s, 0.04 * s }, tinted(col, dim))
    add("sphere", at(0, leg + 0.5 * s, 0.25 * s), 0.08 * s, tinted(acc, dim))
    return out
  end
  if q == "block" then
    -- a ledge sloth: a great slumped body, a small head, long arms hanging
    local slump = c.mode == "block" and 0.8 or 1
    add("sphere", at(0, s * 0.3 * slump, 0), { s * 0.7, s * 0.6 * slump, s * 0.55 }, tinted(col, dim))
    add("sphere", at(0, s * 0.62 * slump, s * 0.22), s * 0.22, tinted(col, dim * 1.1))
    add("unit", at(-s * 0.36, s * 0.2, s * 0.1), { s * 0.1, s * 0.45, s * 0.1 }, tinted(col, dim * 0.8))
    add("unit", at(s * 0.36, s * 0.2, s * 0.1), { s * 0.1, s * 0.45, s * 0.1 }, tinted(col, dim * 0.8))
    add("sphere", at(-s * 0.06, s * 0.66 * slump, s * 0.32), s * 0.04, tinted({ 1, 1, 0.8 }, 1))
    add("sphere", at(s * 0.06, s * 0.66 * slump, s * 0.32), s * 0.04, tinted({ 1, 1, 0.8 }, 1))
    return out
  end
  if q == "nudge" then
    -- a mop hound: a shaggy blob with a bobbing fringe and four stubby legs
    local bob = 0.04 * s * math.abs(step)
    add("sphere", at(0, s * 0.42 + bob, 0), { s * 0.6, s * 0.5, s * 0.85 }, tinted(col, dim))
    for i = 1, 4 do
      add("unit", at((i % 2 == 0) and s * 0.2 or -s * 0.2, s * 0.1, (i <= 2) and s * 0.25 or -s * 0.25),
          { s * 0.12, s * 0.2, s * 0.12 }, tinted(col, dim * 0.7))
    end
    add("sphere", at(0, s * 0.55 + bob, s * 0.42), s * 0.12, tinted({ 0.15, 0.1, 0.1 }, 1))
    return out
  end
  if q == "perch" then
    -- a bulb snail: a glowing shell on a foot, on a wall or a pillar foot
    add("unit", at(0, s * 0.1, 0), { s * 0.4, s * 0.2, s * 0.9 }, tinted(col, dim))
    add("sphere", at(0, s * 0.45, -s * 0.1), s * 0.55, tinted(acc, hide and 0.25 or 0.9 + 0.1 * sm.sin(t * 0.05)))
    return out
  end
  -- small runners: skitter (six legs) and glint pip (a hopper with a glint in its beak when it carries)
  local hop = q == "snatch" and math.max(0, sm.sin(t * 0.25)) * 0.25 * s or 0
  add("sphere", at(0, s * 0.4 + hop, 0), { s * 0.7, s * 0.55, s }, tinted(col, dim))
  if q == "flee_vent" then
    for i = -1, 1 do
      add("unit", at(-s * 0.45, s * 0.15, i * s * 0.3 + step * 0.05), { s * 0.4, s * 0.06, s * 0.06 }, tinted(col, dim * 0.7))
      add("unit", at(s * 0.45, s * 0.15, i * s * 0.3 - step * 0.05), { s * 0.4, s * 0.06, s * 0.06 }, tinted(col, dim * 0.7))
    end
  end
  add("sphere", at(-s * 0.15, s * 0.6 + hop, s * 0.4), s * 0.14, tinted(acc, 1))
  add("sphere", at(s * 0.15, s * 0.6 + hop, s * 0.4), s * 0.14, tinted(acc, 1))
  if c.carry then add("spark", at(0, s * 0.5 + hop, s * 0.6), 0.25, { 1, 0.9, 0.3, 1 }) end
  return out
end

-- the parts of one plant for the eye at `eye`
function M.flora_parts(f, sp, tick, eye)
  local out = {}
  local x0, z0 = f.pos[1], f.pos[3]
  local s = sp.size * (f.scale or 1)
  local t = (tick or 0) + (f.phase or 0)
  local dx, dz = eye[1] - x0, eye[3] - z0
  local d = sm.sqrt(dx * dx + dz * dz)
  local near = math.max(0, math.min(1, 1 - (d - 1) / 3))
  local function add(mesh, pos, scale, tint, roll) out[#out + 1] = { mesh = mesh, pos = pos, scale = scale, tint = tint, roll = roll } end
  local r = sp.react
  if r == "close" then
    add("unit", { x0, s * 0.35, z0 }, { 0.04, s * 0.7, 0.04 }, { 0.3, 0.6, 0.3, 1 })
    local open = 1 - near * 0.7
    add("sphere", { x0, s * 0.75, z0 }, { s * 0.5 * open, s * 0.4, s * 0.5 * open }, { 1, 0.9 * open + 0.1, 0.5, 1 })
  elseif r == "curl" then
    local k = near > 0 and 0.5 or 0
    local ux, uz = d > 0.01 and dx / d or 0, d > 0.01 and dz / d or 0
    for i = 1, 6 do
      local h = i / 6
      local lean = (sm.sin(t * 0.02 + i) * 0.15 + k * h) * s * 0.4
      add("sphere", { x0 + ux * lean, h * s, z0 + uz * lean }, 0.25, { 0.35, 0.75, 0.4, 1 })
    end
  elseif r == "part" then
    for i = -2, 2 do
      local push = near * 0.6 * (i == 0 and 1 or i / math.abs(i))
      add("unit", { x0 + i * 0.4 + push, 6 - s * 0.5, z0 }, { 0.08, s, 0.08 }, { 0.3, 0.45, 0.25, 1 })
    end
  elseif r == "puff" then
    for i = 1, 3 do add("sphere", { x0 + (i - 2) * 0.3, s * 0.4, z0 + (i % 2) * 0.2 }, { s, s * 0.5, s }, { 0.8, 0.5, 0.6, 1 }) end
    if near > 0.5 then add("spark", { x0, s + 0.5 + (t % 60) / 60, z0 }, 0.4, { 1, 0.9, 0.9, 0.8 }) end
  elseif r == "sway" then
    local sw = sm.sin(t * 0.008) * 0.5
    add("unit", { x0, s * 0.45, z0 }, { 0.6, s * 0.9, 0.6 }, { 0.4, 0.3, 0.2, 1 })
    for i = 1, 6 do
      local a = i * 1.047
      add("unit", { x0 + sm.cos(a) * s * 0.25 + sw, s * 0.85, z0 + sm.sin(a) * s * 0.25 }, { s * 0.45, 0.1, s * 0.12 },
          { 0.3, 0.7, 0.45, 1 }, sw * 0.2)
    end
  else -- wake: glass kelp strands
    for i = 1, 3 do
      add("unit", { x0 + (i - 2) * 0.5 + sm.sin(t * 0.02 + i) * 0.3, s * 0.5, z0 }, { 0.1, s, 0.1 }, { 0.6, 0.9, 1.0, 0.6 })
    end
  end
  return out
end

local function emit(v, A, part)
  if part.mesh == "spark" then
    require("view.sprites").spark(v, A, part.pos, part.scale, { tint = part.tint })
    return
  end
  local sc = part.scale
  if type(sc) == "number" then sc = { sc, sc, sc } end
  local mesh = part.mesh == "sphere" and (A.sphere or A.unit) or A.unit
  v:mesh(mesh, { pos = part.pos, scale = sc, tint = part.tint, yaw = part.yaw, roll = part.roll,
                 ghost = part.tint and part.tint[4] and part.tint[4] < 0.99 or nil })
end

-- draw the station's creatures and plants for the eye -> number of draw calls
function M.draw(v, A, state, p, L, eye)
  local h = ai.herd(state, p)
  local base = fauna.of(L)
  local herd = h and h.herd or base.herd
  local n, nf = 0, 0
  for _, c in ipairs(herd) do
    local sp = fauna.species(c.sp)
    local dx, dz = c.pos[1] - eye[1], c.pos[3] - eye[3]
    local lim = M.CULL[sp.class] or 60
    if dx * dx + dz * dz <= lim * lim and n < M.CAP then
      for _, part in ipairs(M.parts(c, sp, state.tick, L.family)) do
        if n < M.CAP then
          emit(v, A, part)
          n = n + 1
        end
      end
    end
  end
  for _, d in ipairs(h and h.drops or {}) do
    require("view.sprites").spark(v, A, { d.pos[1], 0.15, d.pos[2] }, 0.3, { tint = { 1, 0.85, 0.3, 1 } })
    n = n + 1
  end
  for _, f in ipairs(base.flora) do
    local dx, dz = f.pos[1] - eye[1], f.pos[3] - eye[3]
    if dx * dx + dz * dz <= M.FLORA_CULL * M.FLORA_CULL and nf < M.FLORA_CAP then
      for _, part in ipairs(M.flora_parts(f, fauna.flora(f.sp), state.tick, eye)) do
        if nf < M.FLORA_CAP then
          emit(v, A, part)
          nf = nf + 1
        end
      end
    end
  end
  return n + nf
end

return M
