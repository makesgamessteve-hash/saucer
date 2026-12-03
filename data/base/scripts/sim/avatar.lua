-- SPDX-License-Identifier: MIT
-- The player's body inside their own saucer (concept §3.3, spec saucer-interior).
-- Positions are hull-local (feet), so the body rides along while the saucer
-- flies. Collision is 2D per deck against the layout in saucer/interior.lua:
-- the deck edge is a circle, furniture is boxes and circles, and a straight
-- stair joins the decks. Pure functions over plain tables: deterministic and
-- snapshot friendly.
local data = require("lib.data")
local vec = require("lib.vec")
local sm = saucer.math
local M = {}

function M.layout() return data.load("saucer/interior.lua") end

function M.new(L, pos, yaw)
  L = L or M.layout()
  local p = pos or L.spawn.pos
  return { pos = { p[1], p[2], p[3] }, yaw = yaw or L.spawn.yaw or 0, pitch = 0 }
end

-- hull-local -> world offset for a saucer yaw (same rotation as meshes and the renderer)
function M.rot(yaw, v)
  local c, s = sm.cos(yaw), sm.sin(yaw)
  return { v[1] * c + v[3] * s, v[2], -v[1] * s + v[3] * c }
end

-- every stair flight: the main stair (lower deck <-> dome deck) and, when the
-- layout has one, the belly stair (Tractor Room <-> lower deck). `low`/`high`
-- are the x of the flight's bottom and top ends (either order); lo/hi are decks.
function M.flights(L)
  local out = {}
  local st = L.stairs
  out[1] = { low = st.low, high = st.high, z0 = st.z0, z1 = st.z1, steps = st.steps, lo = st.lo or 2, hi = st.hi or 1 }
  local b = L.belly_stairs
  if b and L.decks[b.lo] then
    out[2] = { low = b.low, high = b.high, z0 = b.z0, z1 = b.z1, steps = b.steps, lo = b.lo, hi = b.hi }
  end
  return out
end

local function in_flight(f, x, z)
  local x0, x1 = math.min(f.low, f.high), math.max(f.low, f.high)
  return x >= x0 and x <= x1 and z >= f.z0 and z <= f.z1
end

-- the flight under (x, z) for a body at height y (nil when y is nowhere near it)
local function flight_at(L, x, z, y)
  for _, f in ipairs(M.flights(L)) do
    if in_flight(f, x, z) and (y == nil or (y >= L.decks[f.lo].floor - L.step and y <= L.decks[f.hi].floor + L.step)) then
      return f
    end
  end
  return nil
end
M.flight_at = flight_at

local function in_stairs(L, x, z)
  return in_flight(M.flights(L)[1], x, z)
end
M.in_stairs = in_stairs

-- the deck whose floor is nearest to height y
local function nearest_deck(L, y)
  local best, bd
  for d, deck in ipairs(L.decks) do
    local dd = math.abs(deck.floor - y)
    if not bd or dd < bd then best, bd = d, dd end
  end
  return best
end

-- floor height and deck index under (x, z) for a body currently at height y
function M.floor_at(L, x, z, y)
  local f = flight_at(L, x, z, y)
  if f then
    local lo, hi = L.decks[f.lo].floor, L.decks[f.hi].floor
    local h = lo + (hi - lo) * (x - f.low) / (f.high - f.low)
    return h, h > (lo + hi) / 2 and f.hi or f.lo
  end
  local d = nearest_deck(L, y)
  return L.decks[d].floor, d
end

function M.deck_of(L, body)
  local _, d = M.floor_at(L, body.pos[1], body.pos[3], body.pos[2])
  return d
end

local function box_hit(b, x, z, r)
  local cx = vec.clamp(x, b[1], b[3])
  local cz = vec.clamp(z, b[2], b[4])
  local dx, dz = x - cx, z - cz
  return dx * dx + dz * dz < r * r
end

-- is a body of the layout's radius at (x, z) on deck d blocked? `extra` is an
-- optional list of { deck =, box = } solids (closed doors). A body on a stair
-- flight (`on_flight`) is inside the stairwell, not bounded by the deck edge.
function M.blocked(L, d, x, z, extra, on_flight)
  local r = L.body_radius
  local edge = L.decks[d].radius - r
  if not on_flight and x * x + z * z > edge * edge then return true end
  for _, e in ipairs(extra or {}) do
    if e.deck == d and box_hit(e.box, x, z, r) then return true end
  end
  for _, f in ipairs(L.furniture) do
    if f.deck == d and f.solid ~= false then
      if f.circle then
        local c = f.circle
        local dx, dz = x - c[1], z - c[2]
        local rr = c[3] + r
        if dx * dx + dz * dz < rr * rr then return true end
      elseif box_hit(f.box, x, z, r) then
        return true
      end
    end
  end
  return false
end

-- try one horizontal move; refuses walls and floor jumps bigger than a step
local function try(L, body, x, z, extra)
  local y = body.pos[2]
  local f, d = M.floor_at(L, x, z, y)
  if math.abs(f - y) > L.step then return false end
  local _, cur = M.floor_at(L, body.pos[1], body.pos[3], y)
  local on = flight_at(L, x, z, y) ~= nil
  if M.blocked(L, cur, x, z, extra, on) or M.blocked(L, d, x, z, extra, on) then return false end
  body.pos = { x, f, z }
  return true
end

-- heading offset from an XR head direction (quantized aim triple), or 0
function M.head_yaw(aim)
  if not aim then return 0 end
  local ax, az = aim[1] or 0, aim[3] or 0
  if ax == 0 and az == 0 then return 0 end
  return sm.atan2(ax, az)
end

-- step(body, input, dt, L, extra) ; input = { move_x, move_z, turn, look, run, aim }
-- extra: closed doors (see M.blocked). Returns the number of blocked axes (0..2)
function M.step(body, input, dt, L, extra)
  L = L or M.layout()
  body.yaw = sm.wrap(body.yaw - (input.turn or 0) * L.turn * dt)
  body.pitch = vec.clamp(body.pitch + (input.look or 0) * L.look * dt, -L.pitch_limit, L.pitch_limit)
  local mx, mz = input.move_x or 0, input.move_z or 0
  if mx == 0 and mz == 0 then return 0 end
  local heading = body.yaw + M.head_yaw(input.aim)
  local f, r = vec.fwd(heading), vec.right(heading)
  local speed = L.walk_speed * (input.run and L.run_factor or 1)
  local dx = (f[1] * mz + r[1] * mx) * speed * dt
  local dz = (f[3] * mz + r[3] * mx) * speed * dt
  local blocked = 0
  if dx ~= 0 and not try(L, body, body.pos[1] + dx, body.pos[3], extra) then blocked = blocked + 1 end
  if dz ~= 0 and not try(L, body, body.pos[1], body.pos[3] + dz, extra) then blocked = blocked + 1 end
  return blocked
end

function M.near_helm(L, body)
  local h = L.helm
  local dx, dz = body.pos[1] - h.seat[1], body.pos[3] - h.seat[3]
  return M.deck_of(L, body) == 1 and dx * dx + dz * dz <= h.use_radius * h.use_radius
end

-- name of the room the body stands in (HUD), or the deck name
function M.room(L, body)
  local d = M.deck_of(L, body)
  local x, z = body.pos[1], body.pos[3]
  for _, r in ipairs(L.rooms) do
    local b = r.box
    if r.deck == d and x >= b[1] and x <= b[3] and z >= b[2] and z <= b[4] then return r.name end
  end
  return L.decks[d].name
end

-- the Use spot (layout station) within reach of the body, nearest first, or nil
function M.station(L, body)
  local d = M.deck_of(L, body)
  local best, bd
  for _, st in ipairs(L.stations or {}) do
    local dx, dz = body.pos[1] - st.pos[1], body.pos[3] - st.pos[3]
    local dd = dx * dx + dz * dz
    if st.deck == d and dd <= st.radius * st.radius and (not bd or dd < bd) then best, bd = st, dd end
  end
  return best
end

function M.station_by_id(L, id)
  for _, st in ipairs(L.stations or {}) do
    if st.id == id then return st end
  end
  return nil
end

-- shortest walk (fewest links) between two nav nodes -> list of points, or nil
function M.nav_path(L, from, to)
  local nodes, adj = L.nav.nodes, {}
  for _, l in ipairs(L.nav.links) do
    adj[l[1]] = adj[l[1]] or {}
    adj[l[2]] = adj[l[2]] or {}
    table.insert(adj[l[1]], l[2])
    table.insert(adj[l[2]], l[1])
  end
  if not nodes[from] or not nodes[to] then return nil end
  local prev, queue, head = { [from] = from }, { from }, 1
  while head <= #queue do
    local n = queue[head]
    head = head + 1
    if n == to then break end
    for _, m in ipairs(adj[n] or {}) do
      if not prev[m] then
        prev[m] = n
        queue[#queue + 1] = m
      end
    end
  end
  if not prev[to] then return nil end
  local path, n = {}, to
  while n ~= from do
    table.insert(path, 1, nodes[n])
    n = prev[n]
  end
  table.insert(path, 1, nodes[from])
  return path
end

-- nearest nav node to a body (same deck)
function M.nav_nearest(L, body)
  local d = M.deck_of(L, body)
  local best, bd
  for _, name in ipairs(M.sorted_keys(L.nav.nodes)) do
    local q = L.nav.nodes[name]
    local qd = nearest_deck(L, q[2])
    local dx, dz = body.pos[1] - q[1], body.pos[3] - q[3]
    local dd = dx * dx + dz * dz
    if qd == d and (not bd or dd < bd) then best, bd = name, dd end
  end
  return best
end

function M.sorted_keys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

-- eye position (hull-local)
function M.eye(L, body) return { body.pos[1], body.pos[2] + L.eye, body.pos[3] } end

-- add-annex-rooms: swim in a water volume. vol = { x0,y0,z0,x1,y1,z1, surface }
-- Buoyancy lifts the body toward a float height unless the look is down (dive).
-- Movement is slower. Nobody drowns. Returns whether the eyes are under the surface.
M.SWIM_FACTOR = 0.45
M.DIVE_PITCH = -0.45
M.FLOAT_DEPTH = 0.35
M.DIVE_SPEED = 1.4
M.RISE_SPEED = 1.8

function M.in_volume(vol, x, y, z)
  return vol and x >= vol[1] and x <= vol[4] and y >= vol[2] and y <= vol[5] and z >= vol[3] and z <= vol[6]
end

function M.underwater(body, L, vol)
  if not body or not vol then return false end
  L = L or M.layout()
  return (body.pos[2] + (L.eye or 1.62)) < (vol.surface or 0)
end

function M.swim(body, input, dt, vol, L)
  L = L or M.layout()
  if not vol then return false end
  body.yaw = sm.wrap(body.yaw - (input.turn or 0) * L.turn * dt)
  body.pitch = vec.clamp((body.pitch or 0) + (input.look or 0) * L.look * dt, -L.pitch_limit, L.pitch_limit)
  local mx, mz = input.move_x or 0, input.move_z or 0
  local heading = body.yaw + M.head_yaw(input.aim)
  local f, r = vec.fwd(heading), vec.right(heading)
  local speed = L.walk_speed * M.SWIM_FACTOR * (input.run and L.run_factor or 1)
  local nx, nz = body.pos[1], body.pos[3]
  if mx ~= 0 or mz ~= 0 then
    nx = body.pos[1] + (f[1] * mz + r[1] * mx) * speed * dt
    nz = body.pos[3] + (f[3] * mz + r[3] * mx) * speed * dt
    nx = vec.clamp(nx, vol[1], vol[4])
    nz = vec.clamp(nz, vol[3], vol[6])
  end
  local surface = vol.surface or 0
  local float_y = surface - M.FLOAT_DEPTH
  local y = body.pos[2]
  if (body.pitch or 0) <= M.DIVE_PITCH then
    y = y - M.DIVE_SPEED * dt
  else
    if y < float_y then y = y + M.RISE_SPEED * dt end
    if y > float_y then y = float_y end
  end
  local floor = vol[2] + 0.2
  local ceil = math.min(vol[5], float_y)
  if y < floor then y = floor end
  if y > ceil then y = ceil end
  body.pos = { nx, y, nz }
  return M.underwater(body, L, vol)
end

return M
