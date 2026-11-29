-- SPDX-License-Identifier: MIT
-- Per-saucer interior layout (OpenSpec add-home-layout, add-room-plans). The
-- base table in saucer/interior.lua is shared. When a player has moved a
-- built-in, or applied a room plan, of(p) returns a copy. p.home is created
-- on first use so a game that never edits and never applies a plan keeps its
-- hashes (VERSION is 26 because the bedroom fold door is in the base layout;
-- p.home.plan is absent until a plan is accepted, p.home.pots until someone
-- plants, p.home.curios until someone pockets a relic piece or a souvenir,
-- and p.home.annex until someone steps into the Annex or spends an anchor).
local data = require("lib.data")
local M = {}

M.STEP = math.pi / 12   -- 15°
M.UNDO_MAX = 20

local cache = {}

function M.base() return data.load("saucer/interior.lua") end

function M.reset_cache() cache = {} end

function M.house(state, p)
  if p.visiting and state and state.players[p.visiting] then return state.players[p.visiting] end
  return p
end

function M.body(p) return p.vbody or p.body end

function M.ensure(p)
  if not p.home then
    p.home = { layout = nil, plan = nil, pots = nil, pantry2 = nil, annex = nil, pets = nil, curios = nil, undo = nil }
  end
  return p.home
end

function M.view(p)
  if p.home then return p.home end
  return { layout = nil, plan = nil, pots = nil, pantry2 = nil, annex = nil, pets = nil, curios = nil, undo = nil }
end

function M.has_moves(p)
  -- use rev, not next(moved): next() is raw and misses the read-only proxies
  -- on_render wraps state in, so a next() check would always look empty.
  local lay = p and p.home and p.home.layout
  return lay and (lay.rev or 0) > 0 and true or false
end

-- iterate moved under both real tables and read-only render proxies
function M.each_moved(moved)
  local ids = {}
  if moved then
    for id in pairs(moved) do ids[#ids + 1] = id end
    table.sort(ids)
  end
  local i = 0
  return function()
    i = i + 1
    local id = ids[i]
    if not id then return nil end
    return id, moved[id]
  end
end

function M.rev(p)
  if not M.has_moves(p) then return 0 end
  return p.home.layout.rev or 1
end

function M.plan_rev(p)
  local plan = p and p.home and p.home.plan
  if not plan then return 0 end
  return plan.rev or 0
end

-- nil when this saucer still uses the base table (no moves, no plan)
function M.view_key(p)
  local h = p and p.home
  if not h then return nil end
  local a = (h.layout and h.layout.rev) or 0
  local b = (h.plan and h.plan.rev) or 0
  if a == 0 and b == 0 then return nil end
  return tostring(a) .. ":" .. tostring(b)
end

function M.drop_cache(p) cache[p] = nil end

-- drop an empty home table so a reverted plan leaves no state behind
function M.tidy(p)
  local h = p.home
  if not h then return end
  if h.layout or h.plan then return end
  if h.undo and #h.undo > 0 then return end
  if h.pots or h.pantry2 or h.annex or h.pets then return end
  p.home = nil
  cache[p] = nil
end

function M.movable(f)
  return f and f.id and not f.fixed and true or false
end

function M.piece(L, id)
  for _, f in ipairs(L.furniture or {}) do
    if f.id == id then return f end
  end
  return nil
end

function M.centre(f)
  if f.circle then return f.circle[1], f.circle[2] end
  local b = f.box
  return (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
end

function M.size_of(f)
  if f.circle then
    local r = f.circle[3] * 2
    return r, r
  end
  local b = f.box
  return b[3] - b[1], b[4] - b[2]
end

-- axis-aligned box of a w x d piece at (x, z) with turn in 15° steps
function M.footprint(w, d, x, z, turn)
  turn = turn or 0
  local q = turn % 24
  if q % 6 == 0 then
    if (q / 6) % 2 == 1 then w, d = d, w end
    return { x - w / 2, z - d / 2, x + w / 2, z + d / 2 }
  end
  local a = q * M.STEP
  local sm = saucer.math
  local c, s = math.abs(sm.cos(a)), math.abs(sm.sin(a))
  local hw, hd = (w * c + d * s) / 2, (w * s + d * c) / 2
  return { x - hw, z - hd, x + hw, z + hd }
end

function M.yaw(turn) return (turn or 0) * M.STEP end

function M.quarter_to_turn(q) return ((q or 0) % 4) * 6 end

local function copy_vec(v)
  if not v then return nil end
  local n = {}
  for i, x in ipairs(v) do n[i] = x end
  return n
end

local function copy_piece(f)
  local n = {}
  for k, v in pairs(f) do
    if k == "box" or k == "color" or k == "circle" then n[k] = copy_vec(v) else n[k] = v end
  end
  return n
end

local function apply_one(f, rec)
  f.deck = rec.deck or f.deck
  local w, d = M.size_of(f)
  -- size_of on an already-rotated piece would swap; store rest size
  w, d = rec.w or w, rec.d or d
  local fp = M.footprint(w, d, rec.x, rec.z, rec.turn)
  if f.box then f.box = fp end
  if f.circle then f.circle = { rec.x, rec.z, f.circle[3] } end
  f.turn = rec.turn
  f.moved = true
end

local function follow_stations(L)
  for _, f in ipairs(L.furniture) do
    if f.station and f.moved then
      local cx, cz = M.centre(f)
      for _, st in ipairs(L.stations or {}) do
        if st.id == f.station or st.kind == f.station then
          st.pos = { cx, L.decks[f.deck].floor, cz }
          st.deck = f.deck
        end
      end
      if L.nav and L.nav.nodes and L.nav.nodes[f.station] then
        local n = L.nav.nodes[f.station]
        L.nav.nodes[f.station] = { cx, L.decks[f.deck].floor, cz }
        n = n -- keep
      end
    end
  end
end

local function copy_stations(B)
  local stations = {}
  for i, st in ipairs(B.stations) do
    local s = {}
    for k, v in pairs(st) do s[k] = v end
    if st.pos then s.pos = copy_vec(st.pos) end
    stations[i] = s
  end
  return stations
end

local function copy_nav(B)
  local nav = { links = B.nav.links, nodes = {} }
  for name, n in saucer.util.sorted_pairs(B.nav.nodes) do
    nav.nodes[name] = copy_vec(n)
  end
  return nav
end

-- a private layout: rooms and doors are copied too, so a plan can move them
function M.copy_layout(B)
  B = B or M.base()
  local L = {}
  for k, v in pairs(B) do L[k] = v end
  L.furniture = {}
  for i, f in ipairs(B.furniture) do L.furniture[i] = copy_piece(f) end
  if B.stations then L.stations = copy_stations(B) end
  if B.nav then L.nav = copy_nav(B) end
  if B.rooms then
    L.rooms = {}
    for i, r in ipairs(B.rooms) do
      local n = {}
      for k, v in pairs(r) do n[k] = (k == "box") and copy_vec(v) or v end
      L.rooms[i] = n
    end
  end
  if B.doors then
    L.doors = {}
    for i, d in ipairs(B.doors) do
      local n = {}
      for k, v in pairs(d) do n[k] = (k == "box") and copy_vec(v) or v end
      L.doors[i] = n
    end
  end
  if B.annex_door then
    local d = B.annex_door
    L.annex_door = {
      opening = copy_vec(d.opening), at = copy_vec(d.at), yaw = d.yaw,
      back = copy_vec(d.back), back_yaw = d.back_yaw,
    }
  end
  return L
end

function M.apply_moves_onto(L, moved)
  local B = M.base()
  for id, mv in M.each_moved(moved) do
    local f = M.piece(L, id)
    if f then
      local bf = M.piece(B, id)
      local w, d = M.size_of(bf)
      apply_one(f, { deck = mv.deck, x = mv.x, z = mv.z, turn = mv.turn, w = mv.w or w, d = mv.d or d })
    end
  end
  follow_stations(L)
end

function M.resolve_moved(moved)
  -- do not use next(moved): it is raw and misses read-only render proxies
  if not moved then return M.base() end
  local B = M.base()
  local L = {}
  for k, v in pairs(B) do L[k] = v end
  L.furniture = {}
  for i, f in ipairs(B.furniture) do L.furniture[i] = copy_piece(f) end
  if B.stations then L.stations = copy_stations(B) end
  if B.nav then L.nav = copy_nav(B) end
  M.apply_moves_onto(L, moved)
  return L
end

-- plan geometry first, then absolute furniture moves (a move wins)
function M.compose(moved, plan)
  if not plan or (plan.rev or 0) == 0 then return M.resolve_moved(moved) end
  local L = M.copy_layout(M.base())
  require("sim.plans").apply_to(L, plan)
  if moved then M.apply_moves_onto(L, moved) end
  return L
end

function M.of(p)
  local key = M.view_key(p)
  if not key then return M.base() end
  local hit = cache[p]
  if hit and hit.key == key then return hit.L end
  local moved = M.has_moves(p) and p.home.layout.moved or nil
  local plan = (M.plan_rev(p) > 0) and p.home.plan or nil
  local L = M.compose(moved, plan)
  L.rev = key
  cache[p] = { key = key, L = L }
  return L
end

-- a layout with one extra or replacement move, without writing p.home
function M.preview(p, id, rec)
  local moved = {}
  if M.has_moves(p) then
    for k, v in M.each_moved(p.home.layout.moved) do
      moved[k] = v
    end
  end
  if rec then moved[id] = rec else moved[id] = nil end
  if M.plan_rev(p) > 0 then return M.compose(moved, p.home.plan) end
  return M.resolve_moved(moved)
end

function M.bump(p)
  local h = M.ensure(p)
  h.layout = h.layout or { moved = {}, rev = 0 }
  h.layout.rev = (h.layout.rev or 0) + 1
  cache[p] = nil
  return h.layout.rev
end

-- record a built-in move (or clear it when rec is nil, restoring the default)
function M.set_move(p, id, rec)
  local h = M.ensure(p)
  h.layout = h.layout or { moved = {}, rev = 0 }
  if rec then
    h.layout.moved[id] = { deck = rec.deck, x = rec.x, z = rec.z, turn = rec.turn or 0, w = rec.w, d = rec.d }
  else
    h.layout.moved[id] = nil
    if not next(h.layout.moved) then
      h.layout = nil
      cache[p] = nil
      return 0
    end
  end
  return M.bump(p)
end

function M.record(p)
  local h = p.home and p.home.layout
  if not h then return nil end
  return h.moved and h.moved
end

function M.push_undo(p, ev)
  local h = M.ensure(p)
  h.undo = h.undo or {}
  h.undo[#h.undo + 1] = ev
  while #h.undo > M.UNDO_MAX do table.remove(h.undo, 1) end
end

function M.pop_undo(p)
  local h = p.home
  if not h or not h.undo or #h.undo == 0 then return nil end
  return table.remove(h.undo)
end

-- default pose of a built-in (from the base table)
function M.home_pose(id)
  local f = M.piece(M.base(), id)
  if not f then return nil end
  local x, z = M.centre(f)
  local w, d = M.size_of(f)
  return { deck = f.deck, x = x, z = z, turn = f.turn or 0, w = w, d = d }
end

-- camera seat for the sofa (follows a moved piece); other seats stay put
function M.seat(p, name)
  local L = M.of(p)
  local s = L[name]
  if not s then return nil end
  if name ~= "sofa" then return s end
  local f = M.piece(L, "sofa")
  if not f or not f.box then return s end
  local cx, cz = M.centre(f)
  local dx, dz = cx - (-7.5), cz - (-0.25)
  local yaw = (s.yaw or 0) + M.yaw(f.turn or 0)
  return { eye = { s.eye[1] + dx, s.eye[2], s.eye[3] + dz }, yaw = yaw, pitch = s.pitch }
end

return M
