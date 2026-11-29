-- SPDX-License-Identifier: MIT
-- Room plans for one Villa (OpenSpec add-room-plans). Presets move walls;
-- a swap mirrors the bedroom and the bathroom; each room can take a floor,
-- a wall finish and a cabin-light tint. Nothing is written until the result
-- still reaches every station, door and the hatch. p.home.plan is created
-- on the first accepted plan, so a game that never applies one keeps its
-- hashes. Same-tick requests for one house use the loot tie-break.
local data = require("lib.data")
local M = {}

local queue = {}

function M.reset_queue() queue = {} end

function M.data() return data.load("saucer/plans.lua") end

local function layout() return require("sim.layout") end
local function walkgrid() return require("sim.walkgrid") end
local function homeedit() return require("sim.homeedit") end

local SLOTS = { "floor", "wall", "tint" }

function M.preset(list_name, id)
  local list = M.data()[list_name]
  if not list then return nil end
  for i = 1, #list do
    if list[i].id == id then return list[i] end
  end
  return nil
end

function M.finish_def(slot, id)
  if not id then return nil end
  local list = M.data()[slot]
  if not list then return nil end
  for i = 1, #list do
    if list[i].id == id then return list[i] end
  end
  return nil
end

function M.room_ok(name)
  local rooms = M.data().rooms
  for i = 1, #rooms do
    if rooms[i] == name then return true end
  end
  return false
end

function M.swap_pair(a, b)
  local s = M.data().swap
  return (a == s[1] and b == s[2]) or (a == s[2] and b == s[1])
end

-- colour from the material library's bright end, else the slot's own colour
function M.color_of(def)
  if not def then return { 0.8, 0.8, 0.8 } end
  if def.lib then
    local rec = data.load("civs/materials.lua")[def.lib]
    if rec and rec.hi then
      return { rec.hi[1], rec.hi[2], rec.hi[3] }
    end
  end
  if def.color then return { def.color[1], def.color[2], def.color[3] } end
  return { 0.8, 0.8, 0.8 }
end

local function copy_finish(f)
  if not f then return nil end
  return { room = f.room, floor = f.floor, wall = f.wall, tint = f.tint }
end

local function copy_finishes(list)
  local out = {}
  if not list then return out end
  for i = 1, #list do out[i] = copy_finish(list[i]) end
  return out
end

function M.snapshot(host)
  local plan = host and host.home and host.home.plan
  return {
    lower = (plan and plan.lower) or "classic",
    swap = (plan and plan.swap) and true or false,
    dome = (plan and plan.dome) or "open",
    finishes = copy_finishes(plan and plan.finishes),
  }
end

local function sort_finishes(list)
  table.sort(list, function(a, b) return tostring(a.room) < tostring(b.room) end)
end

local function finish_index(list, room)
  for i = 1, #list do
    if list[i].room == room then return i end
  end
  return nil
end

local function prune_finish(entry)
  if not entry then return nil end
  if not entry.floor and not entry.wall and not entry.tint then return nil end
  return entry
end

function M.meaningful(spec)
  if spec.lower ~= "classic" then return true end
  if spec.swap then return true end
  if spec.dome ~= "open" then return true end
  if spec.finishes and #spec.finishes > 0 then return true end
  return false
end

function M.same(host, spec)
  local cur = M.snapshot(host)
  if cur.lower ~= spec.lower or cur.swap ~= spec.swap or cur.dome ~= spec.dome then return false end
  if #cur.finishes ~= #spec.finishes then return false end
  for i = 1, #cur.finishes do
    local a, b = cur.finishes[i], spec.finishes[i]
    if a.room ~= b.room or a.floor ~= b.floor or a.wall ~= b.wall or a.tint ~= b.tint then return false end
  end
  return true
end

-- merge a partial onto the host's current plan. nil, why when the partial is illegal.
function M.merged(host, partial)
  partial = partial or {}
  local spec = M.snapshot(host)
  if partial.lower ~= nil then
    if not M.preset("lower", partial.lower) then return nil, "unknown room plan" end
    spec.lower = partial.lower
  end
  if partial.dome ~= nil then
    if not M.preset("dome", partial.dome) then return nil, "unknown room plan" end
    spec.dome = partial.dome
  end
  if partial.swap ~= nil then spec.swap = partial.swap and true or false end
  if partial.finish then
    local f = partial.finish
    if not M.room_ok(f.room) then return nil, "that room cannot be finished" end
    local idx = finish_index(spec.finishes, f.room)
    local entry = idx and spec.finishes[idx] or { room = f.room }
    local function set_slot(slot, id)
      if id == false or id == nil then
        entry[slot] = nil
        return true
      end
      if not M.finish_def(slot, id) then return false end
      entry[slot] = id
      return true
    end
    if f.slot then
      if f.slot ~= "floor" and f.slot ~= "wall" and f.slot ~= "tint" then return nil, "unknown finish" end
      if not set_slot(f.slot, f.id) then return nil, "unknown finish" end
    else
      for i = 1, #SLOTS do
        local slot = SLOTS[i]
        if f[slot] ~= nil then
          if not set_slot(slot, f[slot]) then return nil, "unknown finish" end
        end
      end
    end
    entry = prune_finish(entry)
    if entry then
      if idx then spec.finishes[idx] = entry else spec.finishes[#spec.finishes + 1] = entry end
    elseif idx then
      table.remove(spec.finishes, idx)
    end
    sort_finishes(spec.finishes)
  end
  return spec
end

function M.stored_from(spec, rev)
  if not M.meaningful(spec) then return nil end
  local s = { rev = rev or 1 }
  if spec.lower ~= "classic" then s.lower = spec.lower end
  if spec.swap then s.swap = true end
  if spec.dome ~= "open" then s.dome = spec.dome end
  if spec.finishes and #spec.finishes > 0 then s.finishes = copy_finishes(spec.finishes) end
  return s
end

local function copy_stored(plan)
  if not plan then return nil end
  return {
    rev = plan.rev,
    lower = plan.lower,
    swap = plan.swap,
    dome = plan.dome,
    finishes = plan.finishes and copy_finishes(plan.finishes) or nil,
  }
end

-- geometry -------------------------------------------------------------------

local function centre_x(f)
  if f.circle then return f.circle[1] end
  return (f.box[1] + f.box[3]) / 2
end

local function centre_z(f)
  if f.circle then return f.circle[2] end
  return (f.box[2] + f.box[4]) / 2
end

local function mirror_box(b, axis)
  local x0 = 2 * axis - b[3]
  local x1 = 2 * axis - b[1]
  if x0 > x1 then x0, x1 = x1, x0 end
  return { x0, b[2], x1, b[4] }
end

local function is_divider(f)
  if f.deck ~= 2 or f.kind ~= "wall" or not f.box then return false end
  local b = f.box
  return (b[3] - b[1]) < 0.4 and (b[4] - b[2]) > 4 and centre_z(f) > 2
end

local function room_by(L, deck, name)
  local found
  for i = 1, #L.rooms do
    local r = L.rooms[i]
    if r.deck == deck and r.name == name then found = r end
  end
  return found
end

local function room_named(L, name)
  for i = 1, #L.rooms do
    if L.rooms[i].name == name then return L.rooms[i] end
  end
  return nil
end

local function shift_lower(L, dx)
  if dx == 0 then return end
  for i = 1, #L.furniture do
    local f = L.furniture[i]
    if is_divider(f) then
      local b = f.box
      local cx = (b[1] + b[3]) / 2 + dx
      local hw = (b[3] - b[1]) / 2
      f.box = { cx - hw, b[2], cx + hw, b[4] }
    end
  end
  local bed = room_by(L, 2, "Bedroom")
  local bath = room_by(L, 2, "Bathroom")
  if bed then bed.box = { bed.box[1] + dx, bed.box[2], bed.box[3], bed.box[4] } end
  if bath then bath.box = { bath.box[1], bath.box[2], bath.box[3] + dx, bath.box[4] } end
end

-- mirror the private cabins across x = 0. The entrance partition is symmetric,
-- so its solids stay put and the two doors exchange openings.
local function mirror_private(L)
  local axis = 0
  for i = 1, #L.furniture do
    local f = L.furniture[i]
    if f.deck == 2 and centre_z(f) > 0.5 then
      if f.box then f.box = mirror_box(f.box, axis) end
      if f.circle then f.circle = { 2 * axis - f.circle[1], f.circle[2], f.circle[3] } end
    end
  end
  for i = 1, #(L.doors or {}) do
    local d = L.doors[i]
    if d.room == "Bedroom" or d.room == "Bathroom" then d.box = mirror_box(d.box, axis) end
  end
  for i = 1, #(L.stations or {}) do
    local st = L.stations[i]
    if st.deck == 2 and (st.kind == "bed" or st.kind == "shower" or st.kind == "annex") then
      st.pos = { 2 * axis - st.pos[1], st.pos[2], st.pos[3] }
    end
  end
  if L.annex_door then
    local d = L.annex_door
    if d.opening then d.opening = mirror_box(d.opening, axis) end
    if d.at then d.at = { 2 * axis - d.at[1], d.at[2], d.at[3] } end
    if d.back then d.back = { 2 * axis - d.back[1], d.back[2], d.back[3] } end
    d.yaw = d.yaw and -d.yaw or d.yaw
    d.back_yaw = d.back_yaw and -d.back_yaw or d.back_yaw
  end
  if L.nav and L.nav.nodes then
    local names = { "bed", "shower", "bed_door_n", "bed_door_s", "bath_door_n", "bath_door_s",
                    "annex_corner", "annex_door" }
    for i = 1, #names do
      local n = L.nav.nodes[names[i]]
      if n then n[1] = 2 * axis - n[1] end
    end
  end
  for _, name in ipairs({ "Bedroom", "Bathroom" }) do
    local r = room_by(L, 2, name)
    if r then r.box = mirror_box(r.box, axis) end
  end
end

local function seal_doors(L)
  for i = 1, #(L.doors or {}) do
    local d = L.doors[i]
    if d.deck == 2 then
      local b = d.box
      L.furniture[#L.furniture + 1] = {
        deck = 2, kind = "wall", plan = "seal",
        box = { b[1] - 0.05, b[2] - 0.35, b[3] + 0.05, b[4] + 0.45 },
        h = 3.3, color = { 0.20, 0.20, 0.22 },
      }
    end
  end
end

local function add_dome_walls(L, preset)
  local walls = preset and preset.walls
  if not walls then return end
  for i = 1, #walls do
    local w = walls[i]
    local b = w.box
    L.furniture[#L.furniture + 1] = {
      deck = 1, kind = "wall", plan = "dome", h = 2.8,
      box = { b[1], b[2], b[3], b[4] },
      color = { 0.70, 0.68, 0.62 },
    }
  end
end

local function expand(box, m)
  return { box[1] - m, box[2] - m, box[3] + m, box[4] + m }
end

local function inside(box, x, z)
  return x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4]
end

local function paint(L, spec)
  local list = spec.finishes
  if not list or #list == 0 then return end
  local drawn = {}
  for i = 1, #list do
    local fin = list[i]
    local room = room_named(L, fin.room)
    if room and (fin.floor or fin.wall or fin.tint) then
      local entry = {
        room = fin.room, deck = room.deck, box = { room.box[1], room.box[2], room.box[3], room.box[4] },
      }
      if fin.floor then
        local def = M.finish_def("floor", fin.floor)
        if def then
          entry.floor = fin.floor
          entry.floor_mat = def.mat or "floor"
          entry.floor_color = M.color_of(def)
        end
      end
      if fin.wall then
        local def = M.finish_def("wall", fin.wall)
        if def then
          entry.wall = fin.wall
          entry.wall_mat = def.mat or "panel"
          entry.wall_color = M.color_of(def)
          local zone = expand(room.box, 0.2)
          for k = 1, #L.furniture do
            local f = L.furniture[k]
            if f.kind == "wall" and f.deck == room.deck and f.box and inside(zone, centre_x(f), centre_z(f)) then
              f.color = { entry.wall_color[1], entry.wall_color[2], entry.wall_color[3] }
              f.mat = entry.wall_mat
            end
          end
        end
      end
      if fin.tint then
        local def = M.finish_def("tint", fin.tint)
        if def then
          entry.tint = M.color_of(def)
          entry.tint_id = fin.tint
        end
      end
      drawn[#drawn + 1] = entry
    end
  end
  if #drawn > 0 then L.finishes = drawn end
end

-- mutate a private copy of the base layout. Unknown ids are ignored (the
-- caller rejects them before a player can store one).
function M.apply_to(L, plan)
  plan = plan or {}
  local lower = M.preset("lower", plan.lower or "classic")
  shift_lower(L, lower and lower.shift or 0)
  if plan.swap then mirror_private(L) end
  if lower and lower.seal then seal_doors(L) end
  local dome = M.preset("dome", plan.dome or "open")
  if dome and dome.walls then add_dome_walls(L, dome) end
  paint(L, { finishes = plan.finishes })
  return L
end

-- commit ---------------------------------------------------------------------

local function say(ctx, state, p, text, sound)
  if not ctx then return end
  ctx.msg(state, p, text)
  if sound and ctx.fx then ctx.fx(state, p, sound) end
end

local function placed_extras(host)
  local out = {}
  if not (host.decor and host.decor.placed) then return out end
  local decor = require("sim.decor")
  local lay = layout()
  for i = 1, #host.decor.placed do
    local o = host.decor.placed[i]
    local def = decor.furniture(o.kind)
    if def and not def.walk and (def.place or "floor") == "floor" then
      local t = o.turn or lay.quarter_to_turn(o.q or 0)
      out[#out + 1] = { deck = o.deck, box = lay.footprint(def.size[1], def.size[2], o.x, o.z, t) }
    end
  end
  return out
end

local function body_blocked(state, host, L)
  local avatar = require("sim.avatar")
  for i = 1, #state.players do
    local pl = state.players[i]
    local body
    if pl.visiting == host.index then body = pl.vbody
    elseif pl == host then body = pl.body end
    if body and body.pos then
      local d = avatar.deck_of(L, body)
      local on = avatar.in_stairs(L, body.pos[1], body.pos[3])
      if avatar.blocked(L, d, body.pos[1], body.pos[3], nil, on) then return true end
    end
  end
  return false
end

function M.preview(host, partial)
  local spec, err = M.merged(host, partial)
  if not spec then return nil, err end
  local lay = layout()
  local moved = lay.has_moves(host) and host.home.layout.moved or nil
  local stored = M.stored_from(spec, 1)
  if not stored then return lay.resolve_moved(moved) end
  return lay.compose(moved, stored)
end

-- write the host's plan. Refused plans do not create p.home.
function M.commit(state, actor, partial, ctx)
  local ok, why = homeedit().can_start(state, actor)
  if not ok then
    say(ctx, state, actor, "Can't change the plan: " .. why, "denied")
    return false, why
  end
  local host = layout().house(state, actor)
  local spec, err = M.merged(host, partial)
  if not spec then
    say(ctx, state, actor, err, "denied")
    return false, err
  end
  if M.same(host, spec) then return true, "already" end
  local stored = M.stored_from(spec, 1)
  local lay = layout()
  local moved = lay.has_moves(host) and host.home.layout.moved or nil
  local trial = stored and lay.compose(moved, stored) or lay.resolve_moved(moved)
  local reach, rwhy = walkgrid().stations_ok(trial, placed_extras(host))
  if not reach then
    say(ctx, state, actor, "That plan doesn't work: " .. (rwhy or "keep the way clear"), "denied")
    return false, rwhy or "keep the way clear"
  end
  if body_blocked(state, host, trial) then
    say(ctx, state, actor, "Someone is standing in the way.", "denied")
    return false, "someone is standing in the way"
  end
  local prev = copy_stored(host.home and host.home.plan)
  -- cabin lights can change how fast a pot grows; freeze the open interval first
  require("sim.garden").bake_all(state, host)
  lay.push_undo(host, { typ = "plan", from = prev })
  local h = host.home
  local rev = ((prev and prev.rev) or 0) + 1
  h.plan = M.stored_from(spec, rev)
  lay.drop_cache(host)
  if not h.plan then lay.tidy(host) end
  local what = spec.swap and "swapped the cabins" or (spec.dome ~= "open" and "walled the dome" or "applied the room plan")
  if partial and partial.finish and not partial.lower and not partial.dome and partial.swap == nil then
    what = "repainted the " .. partial.finish.room:lower()
  end
  say(ctx, state, actor, "Room plan: " .. what .. ".", "bank")
  return true
end

function M.apply(state, actor, partial, ctx) return M.commit(state, actor, partial, ctx) end

function M.swap_rooms(state, actor, a, b, ctx)
  if not M.swap_pair(a, b) then
    say(ctx, state, actor, "Those rooms cannot be swapped.", "denied")
    return false, "those rooms cannot be swapped"
  end
  local host = layout().house(state, actor)
  local cur = M.snapshot(host)
  return M.commit(state, actor, { swap = not cur.swap }, ctx)
end

function M.restore(host, stored)
  local lay = layout()
  if not stored then
    if host.home then host.home.plan = nil end
    lay.drop_cache(host)
    lay.tidy(host)
    return
  end
  local h = lay.ensure(host)
  local copy = copy_stored(stored)
  copy.rev = ((h.plan and h.plan.rev) or 0) + 1
  h.plan = copy
  lay.drop_cache(host)
end

function M.request(state, actor, partial)
  queue[#queue + 1] = { state = state, actor = actor, partial = partial }
end

local function host_index(state, actor)
  local host = layout().house(state, actor)
  return host and host.index or actor.index
end

function M.resolve(state, ctx)
  if #queue == 0 then return end
  local batch = queue
  queue = {}
  local groups = {}
  local keys = {}
  for i = 1, #batch do
    local req = batch[i]
    if req.state == state then
      local hid = host_index(state, req.actor)
      local g = groups[hid]
      if not g then
        g = { reqs = {} }
        groups[hid] = g
        keys[#keys + 1] = hid
      end
      g.reqs[#g.reqs + 1] = req
    end
  end
  table.sort(keys)
  local n = #state.players
  for i = 1, #keys do
    local g = groups[keys[i]]
    local who = {}
    for k = 1, #g.reqs do who[k] = g.reqs[k].actor end
    local winner = #who == 1 and who[1] or require("sim.claims").winner(who, state.tick, n)
    local chosen
    for k = 1, #g.reqs do
      if g.reqs[k].actor == winner then chosen = g.reqs[k] end
    end
    for k = 1, #g.reqs do
      local req = g.reqs[k]
      if req ~= chosen then
        say(ctx, state, req.actor, "Someone else changed the plan first.", "denied")
      end
    end
    if chosen then M.commit(state, chosen.actor, chosen.partial, ctx) end
  end
end

-- planner rows (home planner). Acts are queued so two guests on one tick tie-break.
function M.planner_rows(state, actor, ctx)
  local function go(partial, label)
    return function(st, pl)
      M.request(st, pl, partial)
      if ctx then ctx.msg(st, pl, label) end
    end
  end
  local rows = {
    { text = "Plans: classic lower deck", act = go({ lower = "classic" }, "Classic lower deck.") },
    { text = "Plans: wide bedroom", act = go({ lower = "shift_port" }, "Wide bedroom.") },
    { text = "Plans: wide bathroom", act = go({ lower = "shift_starboard" }, "Wide bathroom.") },
    { text = "Plans: swap bedroom and bathroom", act = function(st, pl)
      local host = layout().house(st, pl)
      local cur = M.snapshot(host)
      M.request(st, pl, { swap = not cur.swap })
      if ctx then ctx.msg(st, pl, "Swapping the cabins.") end
    end },
    { text = "Plans: open dome", act = go({ dome = "open" }, "Open dome.") },
    { text = "Plans: walled dome", act = go({ dome = "walled" }, "Walled dome.") },
    { text = "Plans: repaint this room", act = function(st, pl)
      local host = layout().house(st, pl)
      local avatar = require("sim.avatar")
      local body = layout().body(pl)
      local L = layout().of(host)
      local room = body and avatar.room(L, body)
      if not room or not M.room_ok(room) then
        say(ctx, st, pl, "This room cannot be repainted.", "denied")
        return
      end
      local cur = M.snapshot(host)
      local idx = finish_index(cur.finishes, room)
      local entry = idx and cur.finishes[idx]
      local painted = entry and entry.floor == "coral" and entry.wall == "obsidian" and entry.tint == "cool"
      if painted then
        M.request(st, pl, { finish = { room = room, floor = false, wall = false, tint = false } })
      else
        M.request(st, pl, { finish = { room = room, floor = "coral", wall = "obsidian", tint = "cool" } })
      end
    end },
    { text = "Plans: clear this room's finish", act = function(st, pl)
      local host = layout().house(st, pl)
      local avatar = require("sim.avatar")
      local body = layout().body(pl)
      local room = body and avatar.room(layout().of(host), body)
      if not room or not M.room_ok(room) then
        say(ctx, st, pl, "This room cannot be repainted.", "denied")
        return
      end
      M.request(st, pl, { finish = { room = room, floor = false, wall = false, tint = false } })
    end },
  }
  return rows
end

return M
