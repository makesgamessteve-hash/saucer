-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F2 (design.md §6-9): the live herd of a trader station walked on foot. One shared herd per
-- station in state.fauna["st:<seed>"], plain data (saved, snapshotted, hashed), created lazily when the first player
-- steps out and dropped when the last one leaves, so the state has no herd until someone walks a station (the seed-42
-- replays keep their hashes). Decisions at 10 Hz, staggered by id; moves every tick toward the goal. Every random pick
-- is a hash of (seed, tick, id): no rng state to save. Never hostile: nudges are small and never into a wall, a blocker
-- always yields, snatched credits always come back (caught, dropped and picked up, or refunded when you leave).
local fauna = require("sim.fauna")
local sg = require("sim.stationgen")
local sm = saucer.math
local M = {}

M.DECIDE = 6         -- ticks between two decisions of one creature (10 Hz at 60 Hz)
M.PICKUP = 1.0       -- m: walk this close to a dropped glint to take it back
M.BODY_R = 0.3

M.work = { ai = 0, path = 0 }
function M.reset_work() M.work.ai, M.work.path = 0, 0 end

local function tune() return fauna.catalog().tune end
local function walk_speed() return require("sim.avatar").layout().walk_speed end

function M.key(p) return p.station and p.station.seed and ("st:" .. p.station.seed) or nil end

local function hashn(seed, tick, id, n) return saucer.seed_child(seed, "ai", tick * 64 + id) % n end

local function d2(ax, az, bx, bz)
  local dx, dz = ax - bx, az - bz
  return sm.sqrt(dx * dx + dz * dz)
end

-- the players on foot in the station a herd belongs to
local function walkers(state, key)
  local out = {}
  for _, o in ipairs(state.players) do
    if o.mode == "foot" and o.station and M.key(o) == key then out[#out + 1] = o end
  end
  return out
end

function M.herd(state, p)
  local k = M.key(p)
  return k and state.fauna and state.fauna[k] or nil
end

-- the herd for p's station, made on first need
function M.ensure(state, p, L)
  local k = M.key(p)
  if not k then return nil end
  state.fauna = state.fauna or {}
  local h = state.fauna[k]
  if h then return h end
  local base = fauna.of(L)
  h = { seed = p.station.seed, herd = {}, drops = {}, doors = {} }
  for i, c in ipairs(base.herd) do
    h.herd[i] = { id = c.id, sp = c.sp, area = c.area, home = { c.home[1], c.home[2], c.home[3] },
                  pos = { c.pos[1], c.pos[2], c.pos[3] }, yaw = c.yaw, scale = c.scale, phase = c.phase,
                  mode = "idle", t = 0, cool = 0, bored = 0 }
  end
  state.fauna[k] = h
  return h
end

-- p leaves the station: refund what the herd still holds of theirs; drop the herd when nobody is left
function M.leave(state, p, key, ctx)
  local h = key and state.fauna and state.fauna[key]
  if not h then return 0 end
  local back = 0
  for _, c in ipairs(h.herd) do
    if c.carry and c.carry.by == p.index then
      back = back + c.carry.n
      c.carry = nil
    end
  end
  for i = #h.drops, 1, -1 do
    local d = h.drops[i]
    if d.by == p.index then
      back = back + d.n
      table.remove(h.drops, i)
    end
  end
  if back > 0 then
    p.credits = (p.credits or 0) + back
    if ctx then ctx.msg(state, p, string.format("The glint pips' hoard turns up in your pocket: %d c back.", back)) end
  end
  local left = false
  for _, o in ipairs(state.players) do
    if o ~= p and o.mode == "foot" and o.station and M.key(o) == key then left = true end
  end
  if not left then state.fauna[key] = nil end
  if next(state.fauna) == nil then state.fauna = nil end
  return back
end

local function area_of(L, id)
  for _, a in ipairs(L.areas) do if a.id == id then return a end end
  return nil
end

-- a new wander goal in the creature's home area
local function wander_goal(L, h, c, sp, tick)
  local a = area_of(L, c.area)
  local rng = saucer.rng.new(saucer.seed_child(h.seed, "wander", tick * 64 + c.id))
  local x, y, z = fauna.spot(L, a, sp, rng)
  if x then c.goal = { x, y, z } end
end

-- the point at distance `keep` from the player on the creature's side
local function near_point(c, px, pz, keep)
  local dx, dz = c.pos[1] - px, c.pos[3] - pz
  local d = sm.sqrt(dx * dx + dz * dz)
  if d < 0.001 then return { px + keep, c.pos[2], pz } end
  return { px + dx / d * keep, c.pos[2], pz + dz / d * keep }
end

-- the point `dist` straight away from the player
local function away_point(c, px, pz, dist)
  local dx, dz = c.pos[1] - px, c.pos[3] - pz
  local d = sm.sqrt(dx * dx + dz * dz)
  if d < 0.001 then dx, dz, d = 1, 0, 1 end
  return { c.pos[1] + dx / d * dist, c.pos[2], c.pos[3] + dz / d * dist }
end

-- a doorway near the player that a blocker may sit in (never a hangar's)
local function block_door(L, h, px, pz, tick)
  local best, bd
  for i, d in ipairs(L.doors) do
    local a, b = area_of(L, d.a), area_of(L, d.b)
    local ok = a and b and a.kind ~= "hangar" and b.kind ~= "hangar"
    if ok and (h.doors[tostring(i)] or -1e9) + tune().block_again * 60 <= tick then
      local cx = sg.door_center(d)
      local dd = d2(cx[1], cx[2], px, pz)
      if dd < 14 and (not bd or dd < bd) then best, bd = i, dd end
    end
  end
  return best
end

local function nudge(L, c, sp, o, ctx, state)
  local b = o.station.body
  local dx, dz = b.pos[1] - c.pos[1], b.pos[3] - c.pos[3]
  local d = sm.sqrt(dx * dx + dz * dz)
  if d < 0.001 then dx, dz, d = 0, 1, 1 end
  local push = math.min(tune().nudge_max, sp.push or 0.3)
  local moved = 0
  for _ = 1, 6 do
    local step = push / 6
    local nx, nz = b.pos[1] + dx / d * step, b.pos[3] + dz / d * step
    if not sg.free(L, nx, nz) then break end
    b.pos = { nx, 0, nz }
    moved = moved + step
  end
  if ctx then ctx.msg(state, o, string.format("A %s bumps into you.", sp.name:lower())) end
  return moved
end

-- one decision of creature c (10 Hz)
local function decide(state, L, h, c, sp, ps, ctx)
  M.work.ai = M.work.ai + 1
  local T = tune()
  local tick = state.tick
  local near, nd
  for _, o in ipairs(ps) do
    local b = o.station.body
    local dd = d2(c.pos[1], c.pos[3], b.pos[1], b.pos[3])
    if not nd or dd < nd then near, nd = o, dd end
  end
  local b = near and near.station.body
  local thief_on = near and near.station.thief and near.station.thief.mode == "flee"
  if c.mode == "block" then
    if c.t >= c.hold or c.shoo then
      c.mode, c.t, c.shoo, c.pushed, c.cool = "wander", 0, nil, 0, T.block_again
      if near and ctx then ctx.msg(state, near, string.format("The %s ambles out of the doorway.", sp.name:lower())) end
      wander_goal(L, h, c, sp, tick)
    end
    return
  end
  if c.carry then
    if near and near.index == c.carry.by and nd <= T.snatch_catch and c.t >= 1 then
      near.credits = (near.credits or 0) + c.carry.n
      if ctx then ctx.msg(state, near, string.format("You catch the glint pip: %d c back.", c.carry.n)) end
      c.carry, c.mode, c.cool = nil, "wander", T.snatch_cool
    elseif c.t >= T.snatch_drop then
      h.drops[#h.drops + 1] = { pos = { c.pos[1], c.pos[3] }, by = c.carry.by, n = c.carry.n }
      c.carry, c.mode, c.cool = nil, "wander", T.snatch_cool
    elseif b then
      c.goal = away_point(c, b.pos[1], b.pos[3], 4)
    end
    return
  end
  if sp.temper == "shy" then
    local fear = sp.fear or 5
    if c.mode == "hide" then
      if not nd or nd > fear * 1.5 then
        c.calm = (c.calm or 0) + M.DECIDE / 60
        if c.calm >= T.hide_calm then c.mode, c.t, c.calm = "idle", 0, 0 end
      else
        c.calm = 0
      end
      return
    end
    if nd and nd < fear then
      if c.mode ~= "flee" then c.mode, c.t = "flee", 0 end
      c.goal = away_point(c, b.pos[1], b.pos[3], fear)
      if sp.quirk == "coil" then c.goal[2] = math.min((area_of(L, c.area).h or 20) - 3, sp.fly[2]) end
      return
    end
    if c.mode == "flee" then
      c.mode, c.t, c.calm = "hide", 0, 0
      return
    end
  else
    local notice = sp.notice or 8
    if nd and nd < notice and c.bored <= 0 and not thief_on then
      if c.mode ~= "approach" then c.mode, c.t = "approach", 0 end
      local keep = sp.keep or 1
      if sp.quirk == "glide" or sp.quirk == "swarm" then
        -- circle round the player
        local a = c.t * 0.5 + c.id
        c.goal = { b.pos[1] + sm.cos(a) * keep, c.pos[2], b.pos[3] + sm.sin(a) * keep }
      else
        c.goal = near_point(c, b.pos[1], b.pos[3], keep)
      end
      if sp.quirk == "nudge" and nd <= keep + 0.4 and c.cool <= 0 and not near.panel then
        nudge(L, c, sp, near, ctx, state)
        c.cool = T.nudge_cool
      elseif sp.quirk == "snatch" and nd <= 1.0 and c.cool <= 0 and (near.credits or 0) > 0 and not near.panel then
        local n = math.min(T.snatch_max, near.credits, 1 + hashn(h.seed, tick, c.id, T.snatch_max))
        near.credits = near.credits - n
        c.carry, c.mode, c.t = { by = near.index, n = n }, "flee", 0
        if ctx then ctx.msg(state, near, string.format("A glint pip snatched %d c! Catch it or wait: it drops shiny things.", n)) end
      elseif sp.quirk == "block" and c.cool <= 0 then
        local di = block_door(L, h, b.pos[1], b.pos[3], tick)
        if di then
          local dc = sg.door_center(L.doors[di])
          c.goal, c.door = { dc[1], 0, dc[2] }, di
          if d2(c.pos[1], c.pos[3], dc[1], dc[2]) < 0.6 then
            c.mode, c.t, c.pushed = "block", 0, 0
            c.hold = T.block_min + hashn(h.seed, tick, c.id, T.block_max - T.block_min + 1)
            h.doors[tostring(di)] = tick
            if ctx then ctx.msg(state, near, string.format("A %s settles in the doorway.", sp.name:lower())) end
          end
        end
      end
      if c.t > T.bored then c.bored, c.mode = T.bored, "wander" end
      return
    end
  end
  if c.mode ~= "wander" or not c.goal or hashn(h.seed, tick, c.id, 40) == 0 then
    c.mode = "wander"
    wander_goal(L, h, c, sp, tick)
  end
end

-- move c toward its goal this tick
local function move(L, c, sp, dt)
  if c.mode == "hide" or c.mode == "block" or not c.goal then return end
  local speed = (sp.speed or 1) * walk_speed() * (c.mode == "flee" and 1.4 or 1)
  local dx, dz = c.goal[1] - c.pos[1], c.goal[3] - c.pos[3]
  local d = sm.sqrt(dx * dx + dz * dz)
  local step = math.min(d, speed * dt)
  if d > 0.001 then
    c.yaw = sm.atan2(dx, dz)
    local nx, nz = c.pos[1] + dx / d * step, c.pos[3] + dz / d * step
    if sp.fly then
      local a = area_of(L, c.area)
      local bx = a.box
      local m = math.min(sp.size * 0.3, (bx[3] - bx[1]) * 0.3, (bx[4] - bx[2]) * 0.3)
      nx = math.max(bx[1] + m, math.min(bx[3] - m, nx))
      nz = math.max(bx[2] + m, math.min(bx[4] - m, nz))
      c.pos[1], c.pos[3] = nx, nz
    elseif sg.free(L, nx, nz, fauna.radius(sp)) then
      c.pos[1], c.pos[3] = nx, nz
    else
      c.goal = nil
    end
  end
  if sp.fly then
    local gy = c.goal and c.goal[2] or c.pos[2]
    local dy = gy - c.pos[2]
    c.pos[2] = c.pos[2] + math.max(-speed * dt, math.min(speed * dt, dy))
  end
end

-- a blocker or a big body in the way: the player is pushed back out of it (never into a wall); pushing into a
-- blocker for block_shoo seconds shoos it
local function collide(L, c, sp, ps, dt)
  if sp.fly or not fauna.LARGE[sp.class] then return end
  local r = fauna.radius(sp) + M.BODY_R
  for _, o in ipairs(ps) do
    local b = o.station.body
    local dx, dz = b.pos[1] - c.pos[1], b.pos[3] - c.pos[3]
    local d = sm.sqrt(dx * dx + dz * dz)
    if d < r then
      if d < 0.001 then dx, dz, d = 0, 1, 1 end
      local nx, nz = c.pos[1] + dx / d * r, c.pos[3] + dz / d * r
      if sg.free(L, nx, nz) then b.pos = { nx, 0, nz } end
      if c.mode == "block" then
        c.pushed = (c.pushed or 0) + dt
        if c.pushed >= tune().block_shoo then c.shoo = true end
      end
    end
  end
end

-- Use near a creature: pet a curious one, shoo a blocker -> true when handled
function M.use(state, p, L, ctx)
  local h = M.herd(state, p)
  if not h then return false end
  local b = p.station.body
  for _, c in ipairs(h.herd) do
    local sp = fauna.species(c.sp)
    local r = fauna.radius(sp) + 1.2
    if not sp.fly and d2(c.pos[1], c.pos[3], b.pos[1], b.pos[3]) <= r then
      if c.mode == "block" then
        c.shoo = true
        ctx.msg(state, p, string.format("You shoo the %s.", sp.name:lower()))
        return true
      end
      if sp.temper == "curious" and not c.carry then
        ctx.msg(state, p, string.format("You pet the %s. It hums.", sp.name:lower()))
        ctx.fx(state, p, "chirp")
        c.bored = tune().bored
        return true
      end
    end
  end
  return false
end

-- step the herd of p's station (once a tick, whichever of its players steps first)
function M.step(state, p, dt, ctx, L)
  local h = M.ensure(state, p, L)
  if not h or h.tick == state.tick then return h end
  h.tick = state.tick
  local ps = walkers(state, M.key(p))
  for _, c in ipairs(h.herd) do
    local sp = fauna.species(c.sp)
    c.t = c.t + dt
    if c.cool > 0 then c.cool = math.max(0, c.cool - dt) end
    if c.bored > 0 then c.bored = math.max(0, c.bored - dt) end
    if (state.tick + c.id) % M.DECIDE == 0 then decide(state, L, h, c, sp, ps, ctx) end
    move(L, c, sp, dt)
    collide(L, c, sp, ps, dt)
  end
  -- dropped glints go back to whoever walks over them first of their owner
  for i = #h.drops, 1, -1 do
    local d = h.drops[i]
    local o = state.players[d.by]
    if o and o.mode == "foot" and o.station and M.key(o) == M.key(p) then
      local b = o.station.body
      if d2(d.pos[1], d.pos[2], b.pos[1], b.pos[3]) <= M.PICKUP then
        o.credits = (o.credits or 0) + d.n
        table.remove(h.drops, i)
        ctx.msg(state, o, string.format("You pick up the glint pip's drop: %d c.", d.n))
      end
    end
  end
  return h
end

return M
