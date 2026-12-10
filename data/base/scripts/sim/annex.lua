-- SPDX-License-Identifier: MIT
-- The Fold Annex (add-fold-annex). A corridor of fold-space behind the bedroom
-- door, separate from the hull the way a holodeck program is. The first 8 m
-- and its two sealed bays are free. Fold anchors, and only fold anchors, hold
-- more of it open and fit a room into a bay. Progress is p.home.annex; a
-- missing table is the free stub. p.annex_run is the live visit and is not saved.
local data = require("lib.data")
local vec = require("lib.vec")
local comfort = require("sim.comfort")
local layout = require("sim.layout")
local claims = require("sim.claims")
local M = {}

M.SEG = 8
M.HALF = 1.6
M.BODY = 0.3
M.EYE = 1.62
M.MAX_SEG = 5
M.GHOSTS = 6
M.DECK = 0
M.PLAQUE = "A fold anchor can hold a room here."
M.STEADY = "The fold isn't steady past here."
M.GREET = "The corridor is fold-space. It isn't steady past the shimmer. Fold anchors found in relics can hold more of it open and fit rooms into the side bays."
M.OCCUPIED = "Someone is in the Annex"
M.DIR = "annex/rooms"

local list_cache
local queue = {}

function M.reset_cache() list_cache = nil end
function M.reset_queue() queue = {} end

local function say(ctx, state, p, text, sound)
  if not ctx then return end
  ctx.msg(state, p, text)
  if sound then ctx.fx(state, p, sound) end
end

-- every room file, sorted by (order, id). Mods drop files in the same directory.
function M.rooms()
  if list_cache then return list_cache end
  local out = {}
  for _, path in ipairs(saucer.vfs.list(M.DIR)) do
    if path:sub(-4) == ".lua" then
      local ok, room = pcall(data.load, path)
      if ok and type(room) == "table" and room.id and room.name then out[#out + 1] = room
      else saucer.log.warn("annex: skipped " .. path) end
    end
  end
  table.sort(out, function(a, b)
    if (a.order or 50) ~= (b.order or 50) then return (a.order or 50) < (b.order or 50) end
    return a.id < b.id
  end)
  list_cache = out
  return out
end

function M.room(id)
  for _, r in ipairs(M.rooms()) do
    if r.id == id then return r end
  end
  return nil
end

-- what a bay costs. A refit is always 1. The pool is 2, even before that room exists.
function M.cost(id, replacing)
  if replacing then return 1 end
  if id == "pool" then return 2 end
  local room = M.room(id)
  if not room then return nil end
  return room.anchors or 1
end

-- read progress without creating it. A missing table is the free stub.
-- read-only. Render calls this on a frozen state, so it must not fill defaults in.
function M.progress(p)
  local a = p and p.home and p.home.annex
  if not a then return { seen = false, segments = 1, rooms = {}, trophies = {} } end
  return a
end

function M.ensure(p)
  local h = layout.ensure(p)
  if not h.annex then h.annex = { seen = false, segments = 1, rooms = {}, trophies = {} } end
  local a = h.annex
  a.segments = a.segments or 1
  a.rooms = a.rooms or {}
  a.trophies = a.trophies or {}
  return a
end

function M.segments(p)
  local a = p and p.home and p.home.annex
  return (a and a.segments) or 1
end

function M.room_of(p, bay)
  local a = p and p.home and p.home.annex
  local rooms = a and a.rooms
  -- add-wonders-coop: players 2 to 4 have the Navigator's Observatory in their first bay until they fit another room
  return rooms and rooms[bay] or require("sim.crew").free_room(p, bay)
end

-- every fitted room by bay, with the Navigator's free Observatory (read-only)
function M.rooms_map(p)
  local out = {}
  for bay, id in pairs(M.progress(p).rooms or {}) do out[bay] = id end
  local free = require("sim.crew").FREE_BAY
  if not out[free] and require("sim.crew").free_room(p, free) then out[free] = "observatory" end
  return out
end

function M.parse_bay(bay)
  if type(bay) ~= "string" then return nil end
  local seg, side = bay:match("^(%d+):([LR])$")
  return side, tonumber(seg)
end

function M.bays(p)
  local out = {}
  for i = 1, M.segments(p) do
    out[#out + 1] = i .. ":L"
    out[#out + 1] = i .. ":R"
  end
  return out
end

-- corridor-axis gap between adjacent same-side rooms. Each bay owns z inside
-- its segment, never below 0.2, never past the held corridor, and never into
-- a neighbor's span. size[1] (away from the corridor) is kept as planned;
-- size[2] is clamped to this span so meshes cannot stack.
M.ROOM_GAP = 0.3
M.ROOM_Z0 = 0.2

-- z range a bay may occupy, whether or not a room is fitted yet
function M.bay_span(host, side, seg)
  local nseg = M.segments(host)
  if not side or not seg or seg < 1 or seg > nseg then return nil end
  local half = M.ROOM_GAP / 2
  local z_lo = (seg - 1) * M.SEG + ((seg == 1) and M.ROOM_Z0 or half)
  local z_hi = seg * M.SEG - half
  local endz = nseg * M.SEG
  if z_hi > endz then z_hi = endz end
  if z_lo >= z_hi then return nil end
  return z_lo, z_hi
end

-- the interior box of a fitted bay, in annex metres. nil when the bay is empty
-- or the segment is not held open. Corridor-axis depth is clamped to bay_span.
function M.room_box(p, bay)
  local id = M.room_of(p, bay)
  local room = id and M.room(id)
  local side, seg = M.parse_bay(bay)
  if not room or not side or not seg or seg > M.segments(p) or seg < 1 then return nil end
  local w, d = room.size[1], room.size[2]
  local z_lo, z_hi = M.bay_span(p, side, seg)
  if not z_lo then return nil end
  local zc = (seg - 1) * M.SEG + M.SEG / 2
  local x0, x1
  if side == "L" then x0, x1 = -M.HALF - w, -M.HALF
  else x0, x1 = M.HALF, M.HALF + w end
  local z0, z1 = zc - d / 2, zc + d / 2
  if z0 < z_lo then z0 = z_lo end
  if z1 > z_hi then z1 = z_hi end
  return { x0, z0, x1, z1 }, room
end

-- add-annex-rooms: water sits inside the pool box, inset from the walkway.
M.WALK = 1.1
M.WATER_FLOOR = -2.8
M.WATER_SURFACE = 0
M.REFRESH_TICKS = 180
M.REFRESH_MINUTES = 8

function M.water_volume(host, bay)
  if M.room_of(host, bay) ~= "pool" then return nil end
  local box = M.room_box(host, bay)
  if not box then return nil end
  local w = M.WALK
  return {
    box[1] + w, M.WATER_FLOOR, box[2] + w,
    box[3] - w, M.WATER_SURFACE + 0.4, box[4] - w,
    surface = M.WATER_SURFACE,
  }
end

function M.water_at(host, x, z)
  local keys = {}
  local prog = M.progress(host)
  for bay, id in pairs(prog.rooms or {}) do
    if id == "pool" then keys[#keys + 1] = bay end
  end
  table.sort(keys)
  for _, bay in ipairs(keys) do
    local vol = M.water_volume(host, bay)
    if vol and x >= vol[1] and x <= vol[4] and z >= vol[3] and z <= vol[6] then
      return vol, bay
    end
  end
  return nil
end

function M.larder_count(host)
  local n = 0
  local prog = M.progress(host)
  for _, id in pairs(prog.rooms or {}) do
    if id == "larder" then n = n + 1 end
  end
  return n
end

function M.underwater(state, p)
  local run = p and p.annex_run
  if not run or not run.body then return false end
  local host = M.host_of(state, p)
  local vol = M.water_at(host, run.body.pos[1], run.body.pos[3])
  if not vol then return false end
  return require("sim.avatar").underwater(run.body, require("sim.avatar").layout(), vol)
end

-- six fish, view-only, deterministic from the tick and the bay name
function M.fish(host, bay, tick)
  local box = M.room_box(host, bay)
  if not box then return {} end
  local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
  local side = select(1, M.parse_bay(bay))
  -- swim inside the two far-wall tanks (see meshes/annex.lua aquarium)
  -- tanks: local x = hw-2.6..hw-0.3, z = -hd*0.7..hd*0.15 and hd*0.22..hd*0.7
  local far = (side == "L") and (box[1] + 1.45) or (box[3] - 1.45)
  local sx = 0.55
  local hd = (box[4] - box[2]) / 2
  local zc1, zc2 = cz - hd * 0.275, cz + hd * 0.46
  local sz = hd * 0.18
  local out = {}
  local t = tick or 0
  local seed = 0
  for i = 1, #bay do seed = seed + bay:byte(i) end
  for i = 1, 8 do
    local a = t * (0.03 + i * 0.007) + seed * 0.2 + i * 1.7
    local zc = (i <= 4) and zc1 or zc2
    out[i] = {
      x = far + sx * saucer.math.sin(a),
      y = 0.7 + 0.55 * (0.5 + 0.5 * saucer.math.sin(a * 1.4 + i)),
      z = zc + sz * saucer.math.cos(a * 0.85 + i * 0.5),
      kind = (i % 3 == 0) and "alien" or ((i % 2 == 0) and "gold" or "fish"),
    }
  end
  return out
end

function M.scan_lead(state, actor, ctx)
  if not state or not actor then return false, "no" end
  local sid = state.sector_id or 1
  actor.obs_scan = actor.obs_scan or {}
  if actor.obs_scan[sid] then
    say(ctx, state, actor, "You already marked a lead from this sector's sky.", "denied")
    return false, "done"
  end
  local sites = state.sector and state.sector.sites or {}
  actor.leads = actor.leads or {}
  local pick
  for i = 1, #sites do
    local s = sites[i]
    if s and (s.relic or s.city or s.planet or s.land) and not actor.leads[tostring(i)] then
      pick = i
      break
    end
  end
  if not pick then
    -- fall back to the first site even if already led, still only once
    if #sites == 0 then
      say(ctx, state, actor, "The sky is quiet in this sector.")
      return false, "empty"
    end
    pick = 1
  end
  actor.leads[tostring(pick)] = true
  actor.obs_scan[sid] = pick
  say(ctx, state, actor, string.format("A lead: something in this sector at site %d. It is marked on your radar.", pick), "scan")
  return true, pick
end

function M.use_larder(state, p, ctx)
  local host = M.host_of(state, p)
  local cooking = require("sim.cooking")
  local bay = p.annex_run and p.annex_run.room
  local id = "annex:" .. (bay or "larder")
  if cooking.crock_ready(state, host, id) then
    return cooking.collect_crock(state, p, id, ctx)
  end
  if cooking.busy(host, id) then
    say(ctx, state, p, "A crock is still working in the cellar.")
    return true
  end
  -- start the first ferment the pantry can feed
  local started, why
  for _, f in ipairs(cooking.ferments()) do
    started, why = cooking.start_larder(state, p, id, f.id, ctx)
    if started then return true end
    if why == "busy" then return false, why end
  end
  say(ctx, state, p, string.format("The cellar holds more (pantry capacity %d). Nothing is ready to ferment.", cooking.capacity(host)))
  return true
end

-- greenhouse bays, as rooms the garden light rule already understands (deck 0).
function M.light_rooms(host)
  local prog = M.progress(host)
  local keys = {}
  for bay, id in pairs(prog.rooms or {}) do
    if id == "greenhouse" then keys[#keys + 1] = bay end
  end
  table.sort(keys)
  local out = {}
  for _, bay in ipairs(keys) do
    local box = M.room_box(host, bay)
    if box then out[#out + 1] = { name = "Greenhouse", deck = M.DECK, box = box } end
  end
  return out
end

function M.door_of(p)
  local L = layout.of(p)
  return L.annex_door
end

local function inside(box, x, z)
  return box and x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4]
end

function M.in_opening(p, body)
  local door = M.door_of(p)
  if not door or not body or not body.pos then return false end
  return inside(door.opening, body.pos[1], body.pos[3])
end

-- whose house this visit mutates
function M.host_of(state, p)
  local run = p and p.annex_run
  if run and state and state.players[run.host] then return state.players[run.host] end
  return layout.house(state, p)
end

-- true when `p`'s saucer has someone in its Annex, or `p` is in an Annex.
function M.occupied(state, p)
  if not state or not p then return false end
  for _, o in ipairs(state.players or {}) do
    local run = o.annex_run
    if run and (o == p or run.host == p.index) then return true end
  end
  return false
end

function M.is_anchor(it)
  if not it then return false end
  if it.type == "fold_anchor" then return true end
  return it.home and it.home.kind == "anchor" or false
end

function M.count(p)
  local n = 0
  for _, it in ipairs(p and p.hold or {}) do
    if M.is_anchor(it) then n = n + 1 end
  end
  return n
end

-- a fold anchor that cannot be sold. `fixed` on the type keeps it out of loot rolls.
function M.item(p)
  local items = require("sim.items")
  local it = items.stamp(p, {
    type = "fold_anchor", name = "Fold Anchor", size = 1, rarity = "relic", affixes = {}, quirk = false,
    category = "curio", value = 0, unique = true, ident = true, home = { kind = "anchor" },
  }, 1, nil)
  it.hot = false
  it.unique = true
  it.ident = true
  it.value = 0
  it.home = { kind = "anchor" }
  return it
end

function M.grant(p, n)
  for _ = 1, n or 1 do p.hold[#p.hold + 1] = M.item(p) end
  return M.count(p)
end

-- take n anchors off the host's hold, lowest uid first. -> list, or nil
local function spend(host, n)
  local hold = host.hold or {}
  local idx = {}
  for i, it in ipairs(hold) do
    if M.is_anchor(it) then idx[#idx + 1] = i end
  end
  if #idx < n then return nil end
  table.sort(idx, function(a, b) return (hold[a].uid or 0) < (hold[b].uid or 0) end)
  local take = {}
  for k = 1, n do take[#take + 1] = idx[k] end
  table.sort(take, function(a, b) return a > b end)
  local items = {}
  for _, i in ipairs(take) do items[#items + 1] = table.remove(hold, i) end
  return items
end

local function refund(host, items)
  for _, it in ipairs(items or {}) do host.hold[#host.hold + 1] = it end
end

function M.revert(host, ev)
  if not ev then return false end
  local a = M.ensure(host)
  if ev.op == "unfurl" then
    a.segments = ev.segments or 1
    a.unfurl = ev.unfurl
  elseif ev.op == "fit" then
    if ev.prev then a.rooms[ev.bay] = ev.prev else a.rooms[ev.bay] = nil end
  end
  refund(host, ev.items)
  return true
end

local function greet(state, host, actor, ctx)
  local cur = host.home and host.home.annex
  if cur and cur.seen then return end
  local a = M.ensure(host)
  a.seen = true
  say(ctx, state, actor, M.GREET, "scan")
end

-- step through the bedroom membrane. The relative yaw and the lateral offset carry in.
function M.enter(state, p, ctx)
  if not p or p.annex_run then return false end
  if p.holo_run or p.mode == "foot" or p.mode == "helm" or p.mode == "wake" then return false end
  local host = layout.house(state, p)
  local body = layout.body(p)
  local door = M.door_of(host)
  if not door or not body then return false end
  local rel = body.yaw - door.yaw
  local lateral = body.pos[3] - door.at[3]
  if lateral > 1.1 then lateral = 1.1 elseif lateral < -1.1 then lateral = -1.1 end
  p.annex_run = {
    host = host.index,
    body = { pos = { lateral, 0, 0.85 }, yaw = rel, pitch = body.pitch or 0 },
    room = nil,
  }
  p.panel = false
  greet(state, host, p, ctx)
  say(ctx, state, p, "You step through the fold door.")
  return true
end

function M.try_enter(state, p, ctx)
  if not p or p.annex_run or p.holo_run or p.mode ~= "walk" then return false end
  local host = layout.house(state, p)
  local body = layout.body(p)
  if not M.in_opening(host, body) then return false end
  return M.enter(state, p, ctx)
end

function M.exit(state, p, ctx)
  local run = p.annex_run
  if not run then return false end
  local host = M.host_of(state, p)
  local door = M.door_of(host)
  local body = layout.body(p)
  if body and door then
    local lateral = run.body.pos[1]
    if lateral > 0.4 then lateral = 0.4 elseif lateral < -0.4 then lateral = -0.4 end
    body.pos = { door.back[1], door.back[2], door.back[3] + lateral }
    body.yaw = door.back_yaw + run.body.yaw
    body.pitch = run.body.pitch or 0
  end
  p.annex_run = nil
  p.annex_bay = nil
  p.panel = false
  say(ctx, state, p, "You step back into the bedroom.", "shrink")
  return true
end

function M.viewpoint(state, p)
  local b = p.annex_run and p.annex_run.body
  if not b then return { 0, M.EYE, 0 }, 0, 0 end
  return { b.pos[1], b.pos[2] + M.EYE, b.pos[3] }, b.yaw, b.pitch or 0
end

-- where a body may stand: the steady corridor, an open bay mouth, or a fitted room
function M.allowed(host, x, z)
  local prog = M.progress(host)
  local R = M.BODY
  local endz = (prog.segments or 1) * M.SEG
  if z >= 0 and z <= endz - R * 0.2 and math.abs(x) <= M.HALF - R then return true, "hall" end
  local keys = {}
  for bay in pairs(M.rooms_map(host)) do keys[#keys + 1] = bay end
  table.sort(keys)
  for _, bay in ipairs(keys) do
    local box = M.room_box(host, bay)
    if box and inside(box, x, z) then return true, bay end
    local side, seg = M.parse_bay(bay)
    if side and seg then
      local zc = (seg - 1) * M.SEG + M.SEG / 2
      local mouth = side == "L" and { -M.HALF - 0.4, zc - 0.75, -M.HALF + 0.45, zc + 0.75 }
        or { M.HALF - 0.45, zc - 0.75, M.HALF + 0.4, zc + 0.75 }
      if inside(mouth, x, z) then return true, bay end
    end
  end
  return false
end

function M.bay_near(host, x, z)
  local best, bd
  for _, bay in ipairs(M.bays(host)) do
    local side, seg = M.parse_bay(bay)
    local zc = (seg - 1) * M.SEG + M.SEG / 2
    local px = side == "L" and -M.HALF or M.HALF
    local dx, dz = x - px, z - zc
    local dd = dx * dx + dz * dz
    if dd <= 1.6 * 1.6 and (not bd or dd < bd) then best, bd = bay, dd end
  end
  return best
end

local function push_undo(host, ev)
  layout.push_undo(host, ev)
end

function M.unfurl(state, actor, ctx)
  local host = M.host_of(state, actor)
  local prog = M.progress(host)
  if (prog.segments or 1) >= M.MAX_SEG then
    say(ctx, state, actor, "The corridor won't unfurl any further.", "denied")
    return false, "full"
  end
  local items = spend(host, 1)
  if not items then
    say(ctx, state, actor, "The fold isn't steady past here. A fold anchor could hold another segment open.", "denied")
    return false, "anchors"
  end
  local a = M.ensure(host)
  local prev = a.segments
  a.segments = prev + 1
  a.unfurl = state.tick
  push_undo(host, { typ = "annex", op = "unfurl", segments = prev, unfurl = nil, items = items })
  say(ctx, state, actor, "A new segment unfurls out of the shimmer.", "grow")
  return true
end

function M.fit(state, actor, bay, id, ctx)
  local host = M.host_of(state, actor)
  local side, seg = M.parse_bay(bay)
  if not side or not seg or seg < 1 or seg > M.segments(host) then
    say(ctx, state, actor, "That bay isn't there.", "denied")
    return false, "bay"
  end
  local room = M.room(id)
  if not room then
    say(ctx, state, actor, "That room isn't one the Annex knows.", "denied")
    return false, "unknown"
  end
  local prev = M.room_of(host, bay)
  if prev == id then
    say(ctx, state, actor, "That bay already holds a " .. room.name .. ".", "denied")
    return false, "same"
  end
  local price = M.cost(id, prev ~= nil)
  local items = spend(host, price)
  if not items then
    say(ctx, state, actor, M.PLAQUE, "denied")
    return false, "anchors"
  end
  local a = M.ensure(host)
  a.rooms[bay] = id
  push_undo(host, { typ = "annex", op = "fit", bay = bay, prev = prev, items = items })
  local verb = prev and "The bay is refit as a " or "The bay holds a "
  say(ctx, state, actor, verb .. room.name .. ".", "grow")
  return true
end

-- panel rows for the bay the actor is considering (p.annex_bay)
function M.rows(state, p)
  local host = M.host_of(state, p)
  local bay = p.annex_bay
  local rows = {}
  if not bay then return rows end
  local prev = M.room_of(host, bay)
  for _, room in ipairs(M.rooms()) do
    if room.id ~= prev then
      local price = M.cost(room.id, prev ~= nil)
      local verb = prev and "Refit as " or "Fit "
      rows[#rows + 1] = {
        text = string.format("%s%s (%d anchor%s)", verb, room.name, price, price == 1 and "" or "s"),
        act = function(st, pl)
          M.queue_fit(pl, bay, room.id)
          require("sim.panel").close(pl)
        end,
      }
    end
  end
  rows[#rows + 1] = {
    text = "Leave it",
    act = function(_, pl) require("sim.panel").close(pl) end,
  }
  return rows
end

function M.queue_fit(actor, bay, id)
  queue[#queue + 1] = { p = actor, op = "fit", bay = bay, id = id }
end

function M.queue_unfurl(actor)
  queue[#queue + 1] = { p = actor, op = "unfurl" }
end

-- same-tick fits of one bay: the loot tie-break wins, the rest hear "That was taken."
function M.resolve(state, ctx)
  if #queue == 0 then return end
  local pending = queue
  queue = {}
  local groups, order = {}, {}
  for _, a in ipairs(pending) do
    local key = a.op == "fit" and ("fit:" .. (a.bay or "")) or a.op
    if not groups[key] then groups[key] = {}; order[#order + 1] = key end
    groups[key][#groups[key] + 1] = a
  end
  for _, key in ipairs(order) do
    local list = groups[key]
    local players = {}
    for _, a in ipairs(list) do players[#players + 1] = a.p end
    local winner = #players > 1 and claims.winner(players, state.tick, #state.players) or players[1]
    for _, a in ipairs(list) do
      if a.p ~= winner then
        say(ctx, state, a.p, "That was taken.", "denied")
      elseif a.op == "fit" then
        M.fit(state, a.p, a.bay, a.id, ctx)
      elseif a.op == "unfurl" then
        M.unfurl(state, a.p, ctx)
      end
    end
  end
end

local function material_index(host)
  local items = require("sim.items")
  local best, bi
  for i, it in ipairs(host.hold or {}) do
    local t = items.type_of(it.type)
    local cat = it.category or (t and t.category)
    if cat == "material" and (not bi or (it.uid or 0) < (best.uid or 0)) then best, bi = it, i end
  end
  return bi
end

function M.craft(state, actor, ctx)
  local host = M.host_of(state, actor)
  local i = material_index(host)
  if not i then
    say(ctx, state, actor, "The workshop needs a material from the hold.", "denied")
    return false, "material"
  end
  table.remove(host.hold, i)
  local decor = require("sim.decor")
  local D = decor.ensure(host)
  D.store.lamp = (D.store.lamp or 0) + 1
  say(ctx, state, actor, "The workshop turns the material into a floor lamp.", "bank")
  return true
end

function M.trophy_put(state, actor, ctx)
  local host = M.host_of(state, actor)
  local decor = require("sim.decor")
  local best, bi
  for i, it in ipairs(host.hold or {}) do
    if decor.displayable(it) and not M.is_anchor(it) and (not bi or (it.uid or 0) < (best.uid or 0)) then
      best, bi = it, i
    end
  end
  if not bi then
    say(ctx, state, actor, "Nothing identified to set on a plinth.", "denied")
    return false, "empty"
  end
  local it = table.remove(host.hold, bi)
  local a = M.ensure(host)
  a.trophies[#a.trophies + 1] = { uid = it.uid, name = it.name, type = it.type }
  say(ctx, state, actor, "Set out: " .. (it.name or "a find") .. ".", "bank")
  return true
end

function M.use_room(state, p, ctx)
  local host = M.host_of(state, p)
  local bay = p.annex_run and p.annex_run.room
  local id = bay and M.room_of(host, bay)
  if id == "greenhouse" then
    say(ctx, state, p, "The beds are watered. The light never goes out.")
    return true
  end
  if id == "workshop" then return M.craft(state, p, ctx) end
  if id == "trophy" then
    if M.trophy_put(state, p, ctx) then return true end
    local trophies = M.progress(host).trophies or {}
    if #trophies > 0 then
      say(ctx, state, p, "On the plinths: " .. trophies[1].name .. (#trophies > 1 and (" and " .. (#trophies - 1) .. " more") or "") .. ".")
      return true
    end
    return false
  end
  if id == "pool" then
    say(ctx, state, p, "The water is calm. Float, or look down to dive. No one drowns here.")
    return true
  end
  if id == "aquarium" then
    local n = #M.fish(host, bay, state.tick)
    say(ctx, state, p, "Fish and alien swimmers drift through the tanks (" .. n .. ").")
    return true
  end
  if id == "observatory" then
    -- add-wonders-coop: the Navigator's console (resolve past sight, plot routes, tune the Fold Core, scan for a lead)
    require("sim.panel").open(p, "navigator", ctx)
    return true
  end
  if id == "larder" then
    return M.use_larder(state, p, ctx)
  end
  if id == "sauna" then
    say(ctx, state, p, "The steam eases the journey.")
    return true
  end
  if id == "habitat" then
    return require("sim.pets").use_habitat(state, p, ctx)
  end
  return false
end

function M.use(state, p, ctx)
  local run = p.annex_run
  if not run then return M.enter(state, p, ctx) end
  local host = M.host_of(state, p)
  local b = run.body
  if b.pos[3] < 1.3 and math.abs(b.pos[1]) < M.HALF then return M.exit(state, p, ctx) end
  local endz = M.segments(host) * M.SEG
  if b.pos[3] > endz - 1.8 and math.abs(b.pos[1]) < M.HALF then return M.unfurl(state, p, ctx) end
  if run.room then return M.use_room(state, p, ctx) end
  local bay = M.bay_near(host, b.pos[1], b.pos[3])
  if not bay then
    say(ctx, state, p, "The fold door back to the bedroom is behind you.")
    return false
  end
  local id = M.room_of(host, bay)
  if not id then
    p.annex_bay = bay
    require("sim.panel").open(p, "annex", ctx)
    say(ctx, state, p, M.PLAQUE)
    return true
  end
  local room = M.room(id)
  say(ctx, state, p, "The bay holds a " .. (room and room.name or id) .. ". Step through.")
  return true
end

local function walk(state, p, cmd, dt, ctx)
  local run = p.annex_run
  local host = M.host_of(state, p)
  if not host then return M.exit(state, p, ctx) end
  local avatar = require("sim.avatar")
  local L = avatar.layout()
  local body = run.body
  local vol = M.water_at(host, body.pos[1], body.pos[3])
  if vol and (body.pos[2] < 0.15 or M.water_at(host, body.pos[1], body.pos[3])) then
    -- already in the pool, or stepping onto the water from the walkway
    if body.pos[2] >= 0.15 and not (body.pos[2] < vol.surface + 0.2) then
      -- on the walkway around the water; fall through to ordinary walking
    else
      local input = {
        move_x = cmd:axis("move_x"), move_z = cmd:axis("move_z"),
        turn = 0, look = cmd:axis("look"), run = cmd:held("boost"),
      }
      -- annex turning uses comfort.yaw, same as walking
      body.yaw = comfort.yaw(body.yaw, cmd, L.turn, dt)
      input.turn = 0
      avatar.swim(body, input, dt, vol, L)
      -- swim already applied look; re-apply comfort? swim set pitch from look. OK.
      run.swim_ticks = (run.swim_ticks or 0) + 1
      run.swam = true
      if body.pos[3] < 0.2 and math.abs(body.pos[1]) < M.HALF then
        M.exit(state, p, ctx)
        return
      end
      local still = M.water_at(host, body.pos[1], body.pos[3])
      if not still then
        body.pos[2] = 0
        if run.swam and (run.swim_ticks or 0) >= M.REFRESH_TICKS then
          require("sim.buffs").give(state, p, "refreshed", M.REFRESH_MINUTES)
          say(ctx, state, p, "You feel refreshed.")
        end
        run.swim_ticks, run.swam = 0, nil
      end
      local _, where = M.allowed(host, body.pos[1], body.pos[3])
      run.room = (where and where ~= "hall") and where or nil
      return
    end
  elseif run.swam then
    body.pos[2] = 0
    if (run.swim_ticks or 0) >= M.REFRESH_TICKS then
      require("sim.buffs").give(state, p, "refreshed", M.REFRESH_MINUTES)
      say(ctx, state, p, "You feel refreshed.")
    end
    run.swim_ticks, run.swam = 0, nil
  end
  body.yaw = comfort.yaw(body.yaw, cmd, L.turn, dt)
  body.pitch = vec.clamp((body.pitch or 0) + cmd:axis("look") * L.look * dt, -L.pitch_limit, L.pitch_limit)
  local mx, mz = cmd:axis("move_x"), cmd:axis("move_z")
  local moved = mx ~= 0 or mz ~= 0
  if moved then
    local f, r = vec.fwd(body.yaw), vec.right(body.yaw)
    local speed = L.walk_speed * (cmd:held("boost") and L.run_factor or 1)
    local endz = M.segments(host) * M.SEG
    for axis = 1, 2 do
      local i = axis == 1 and 1 or 3
      local d = (f[i] * mz + r[i] * mx) * speed * dt
      if d ~= 0 then
        local nx = body.pos[1] + (i == 1 and d or 0)
        local nz = body.pos[3] + (i == 3 and d or 0)
        if i == 3 and nz < 0.2 and math.abs(body.pos[1]) <= M.HALF and body.pos[3] < 1.2 then
          M.exit(state, p, ctx)
          return
        end
        if M.allowed(host, nx, nz) then
          body.pos[1], body.pos[3] = nx, nz
        elseif nz > endz - 0.05 and math.abs(nx) <= M.HALF then
          if not run.told or state.tick - run.told >= 90 then
            run.told = state.tick
            say(ctx, state, p, M.STEADY, "denied")
          end
        end
      end
    end
  end
  if body.pos[3] < 0.2 and math.abs(body.pos[1]) < M.HALF then
    M.exit(state, p, ctx)
    return
  end
  if M.water_at(host, body.pos[1], body.pos[3]) then
    -- stepped off the walkway; next tick's swim starts at the surface
    body.pos[2] = M.WATER_SURFACE - 0.05
  end
  local _, where = M.allowed(host, body.pos[1], body.pos[3])
  run.room = (where and where ~= "hall") and where or nil
end

function M.step(state, p, cmd, dt, ctx)
  if not p.annex_run then return end
  walk(state, p, cmd, dt, ctx)
end

-- relic loot. The home sector (and a relic pinned there) and the first relic
-- every universe places, a few folds from home, always hold one anchor. Later
-- relics roll 0, 1 or 2. Far ones lean toward the high end.
function M.drop_count(sector_id, site_seed, danger, depth)
  local sector = require("sim.sector")
  if sector_id == 1 or sector_id == sector.RELIC_FIRST then return 1 end
  local rng = saucer.rng.new(saucer.seed_child(site_seed or 1, "fold_anchor", sector_id or 0))
  local roll = rng:int(1, 100)
  local far = (depth or 0) >= 3 or (danger or 1) >= 3
  if far then
    if roll <= 10 then return 0 elseif roll <= 50 then return 1 else return 2 end
  end
  if roll <= 15 then return 0 elseif roll <= 85 then return 1 else return 2 end
end

function M.loot_candidates(state, p, site_idx, ruin)
  local site = state.sector and state.sector.sites and state.sector.sites[site_idx]
  if not site or not site.relic or not ruin or not p then return {} end
  local info = require("sim.galaxy").sector(state.seed, state.sector_id or 1)
  local n = M.drop_count(state.sector_id or 1, site.seed, info and info.danger, info and info.depth)
  if n <= 0 then return {} end
  local pos0
  for _, s in ipairs(ruin.slots or {}) do
    if s.warren and s.pos then pos0 = s.pos end
  end
  local origin = ruin.origin or { 0, 0, 0 }
  pos0 = pos0 or { origin[1] or 0, (origin[2] or 0) + 1.2, origin[3] or 0 }
  local out = {}
  for i = 1, n do
    local key = site_idx .. ":fold_anchor:" .. i
    if not p.looted[key] then
      out[#out + 1] = {
        key = key, kind = "fold_anchor", room = nil,
        pos = { pos0[1] + (i - 1) * 1.2, pos0[2], pos0[3] },
        item = {
          type = "fold_anchor", name = "Fold Anchor", size = 1, rarity = "relic", affixes = {}, quirk = false,
          category = "curio", value = 0, unique = true, ident = true, tier = 1, home = { kind = "anchor" },
        },
      }
    end
  end
  return out
end

require("sim.home").USE.annex = function(state, p, _, ctx) M.enter(state, p, ctx) end

require("sim.panel").register("annex", {
  title = "FOLD ANNEX",
  rows = function(state, p) return M.rows(state, p) end,
})

return M
