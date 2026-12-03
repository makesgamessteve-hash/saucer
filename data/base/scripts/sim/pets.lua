-- SPDX-License-Identifier: MIT
-- add-pets: needs, deterministic AI on the walk raster, perks, guest care.
-- State is a lazy p.home.pets on the host record. Pets never die, never
-- breed and never leave. A docked guest may pet, play and feed them.
local data = require("lib.data")
local claims = require("sim.claims")
local clock = require("sim.clock")
local layout = require("sim.layout")
local walkgrid = require("sim.walkgrid")
local M = {}

local queue = {}
local grid_cache = {}

function M.reset_queue() queue = {} end
function M.reset_cache() grid_cache = {}; M.reset_work() end

-- test counters only; not saved. Used to assert the 10 Hz stagger and that
-- a tick does not path every pet. The 0.1 ms/8-pet figure is the
-- uninstrumented target and is not timed in Debug Lua specs (os.clock is
-- sandboxed).
M.work = { ai = 0, path = 0 }
function M.reset_work() M.work.ai, M.work.path = 0, 0 end

function M.catalog() return data.load("home/pets.lua") end

function M.species(id)
  for _, s in ipairs(M.catalog().species) do
    if s.id == id then return s end
  end
  return nil
end

function M.by_source(source)
  local out = {}
  for _, s in ipairs(M.catalog().species) do
    if s.source == source then out[#out + 1] = s end
  end
  return out
end

local function house_of(state, p)
  return layout.house(state, p)
end

local function say(ctx, state, p, text, fx)
  if ctx and ctx.msg then ctx.msg(state, p, text) end
  if fx and ctx and ctx.fx then ctx.fx(state, p, fx) end
end

function M.progress(p)
  local a = p and p.home and p.home.pets
  if not a then return { next_id = 1, list = {}, claimed = {} } end
  return a
end

function M.ensure(p)
  layout.ensure(p)
  if not p.home.pets then p.home.pets = { next_id = 1, list = {}, claimed = {} } end
  p.home.pets.list = p.home.pets.list or {}
  p.home.pets.claimed = p.home.pets.claimed or {}
  p.home.pets.next_id = p.home.pets.next_id or 1
  return p.home.pets
end

function M.each(host)
  local rec = host and host.home and host.home.pets
  local list = rec and rec.list or {}
  local ids = {}
  for i = 1, #list do ids[i] = list[i].id end
  table.sort(ids)
  local by = {}
  for i = 1, #list do by[list[i].id] = list[i] end
  local n = 0
  return function()
    n = n + 1
    local id = ids[n]
    if not id then return nil end
    return by[id]
  end
end

function M.count(host)
  local rec = host and host.home and host.home.pets
  return rec and rec.list and #rec.list or 0
end

function M.get(host, id)
  local rec = host and host.home and host.home.pets
  if not rec then return nil end
  for i = 1, #rec.list do
    if rec.list[i].id == id then return rec.list[i] end
  end
  return nil
end

local function default_pos(host)
  local L = layout.of(host)
  local n = L.nav and L.nav.nodes and L.nav.nodes.living
  if n then return 1, n[1], n[3] end
  return 1, 0, 2
end

function M.adopt(state, host, species_id, origin, at)
  local spec = M.species(species_id)
  if not spec then return nil, "unknown species" end
  local rec = M.ensure(host)
  local id = rec.next_id
  rec.next_id = id + 1
  local deck, x, z = default_pos(host)
  if at then
    deck, x, z = at.deck or deck, at.x or x, at.z or z
  end
  local pet = {
    id = id,
    species = species_id,
    name = spec.name,
    origin = origin or spec.source,
    fed_at = clock.minutes(state),
    care_at = clock.minutes(state),
    ai = "idle",
    area = (at and at.area) or "villa",
    deck = deck, x = x, z = z, yaw = 0,
    ax = at and at.ax or 4, ay = 0, az = at and at.az or 20, ayaw = 0,
  }
  rec.list[#rec.list + 1] = pet
  return pet
end

function M.has_habitat(host)
  local annex = require("sim.annex")
  local prog = annex.progress(host)
  for _, id in pairs(prog.rooms or {}) do
    if id == "habitat" then return true end
  end
  return false
end

function M.habitat_bay(host)
  local annex = require("sim.annex")
  local prog = annex.progress(host)
  local keys = {}
  for bay, id in pairs(prog.rooms or {}) do
    if id == "habitat" then keys[#keys + 1] = bay end
  end
  table.sort(keys)
  return keys[1]
end

function M.has_bed(host)
  if M.has_habitat(host) then return true end
  local L = layout.of(host)
  if L.nav and L.nav.nodes and L.nav.nodes.bed then return true end
  if L.bed or (L.stations and L.stations.bed) then return true end
  return true -- the Villa's bedroom bed is in the base layout
end

function M.day_minutes()
  return M.catalog().day_minutes or 1440
end

function M.food_overdue(state, pet)
  local last = pet.fed_at
  if last == nil then return true end
  return clock.minutes(state) - last >= M.day_minutes()
end

function M.care_overdue(state, pet)
  local last = pet.care_at
  if last == nil then return true end
  return clock.minutes(state) - last >= M.day_minutes()
end

function M.sulking(state, host, pet)
  if not M.has_bed(host) then return true end
  if M.food_overdue(state, pet) then return true end
  if M.care_overdue(state, pet) then return true end
  return false
end

function M.perks_of(state, host, pet)
  if M.sulking(state, host, pet) then return { comfort = 0 } end
  local spec = M.species(pet.species)
  return (spec and spec.perks) or {}
end

function M.pollinate(state, host)
  local bonus = 0
  if not (host and host.home and host.home.pets) then return 0 end
  for pet in M.each(host) do
    local p = M.perks_of(state, host, pet)
    if p.pollinate and p.pollinate > bonus then bonus = p.pollinate end
  end
  return bonus
end

function M.add_comfort(state, host, add)
  if not (host and host.home and host.home.pets) then return end
  for pet in M.each(host) do
    local p = M.perks_of(state, host, pet)
    local c = p.comfort or 0
    if c > 0 then add("pet:" .. pet.id, c) end
  end
end

function M.food_id(host)
  local kitchen = require("sim.kitchen")
  local pan = kitchen.ensure(host)
  if (pan.crumb_mash or 0) > 0 then return "crumb_mash" end
  if (pan.pet_crumbs or 0) > 0 then return "pet_crumbs" end
  return nil
end

function M.take_food(host)
  local id = M.food_id(host)
  if not id then return nil end
  local kitchen = require("sim.kitchen")
  local pan = kitchen.ensure(host)
  pan[id] = pan[id] - 1
  if pan[id] <= 0 then pan[id] = nil end
  return id
end

-- a guest cannot move a pet onto their own record
function M.take(state, actor, id, ctx)
  say(ctx, state, actor, "The pet stays with the house.", "denied")
  return false, "host only"
end

local function pet_pos(pet)
  if pet.area == "annex" then
    return pet.ax or 0, pet.az or 0, 0
  end
  return pet.x or 0, pet.z or 0, pet.deck or 1
end

function M.near_pet(state, actor, pet)
  local host = house_of(state, actor)
  if not host or not pet then return false end
  if actor.annex_run then
    if pet.area ~= "annex" then return false end
    local b = actor.annex_run.body
    if not b then return false end
    local x, z = pet_pos(pet)
    local dx, dz = b.pos[1] - x, b.pos[3] - z
    return dx * dx + dz * dz <= M.catalog().reach * M.catalog().reach
  end
  if pet.area ~= "villa" then return false end
  if actor.visiting and actor.annex_run then return false end
  local body = layout.body(actor)
  if not body then return false end
  local L = layout.of(host)
  local deck = require("sim.avatar").deck_of(L, body)
  if deck ~= (pet.deck or 1) then return false end
  local x, z = pet_pos(pet)
  local dx, dz = body.pos[1] - x, body.pos[3] - z
  return dx * dx + dz * dz <= M.catalog().reach * M.catalog().reach
end

function M.feed(state, actor, id, ctx)
  local host = house_of(state, actor)
  local pet = M.get(host, id)
  if not pet then return false, "no pet" end
  if not M.near_pet(state, actor, pet) then return false, "too far" end
  local food = M.take_food(host)
  if not food then
    say(ctx, state, actor, "Nothing in the pantry for a pet.", "denied")
    return false, "no food"
  end
  pet.fed_at = clock.minutes(state)
  say(ctx, state, actor, "You feed the " .. (pet.name or "pet") .. ".", "bank")
  return true
end

function M.pet(state, actor, id, ctx)
  local host = house_of(state, actor)
  local pet = M.get(host, id)
  if not pet then return false, "no pet" end
  if not M.near_pet(state, actor, pet) then return false, "too far" end
  pet.care_at = clock.minutes(state)
  say(ctx, state, actor, "You pet the " .. (pet.name or "pet") .. ".")
  return true
end

function M.play(state, actor, id, ctx)
  local host = house_of(state, actor)
  local pet = M.get(host, id)
  if not pet then return false, "no pet" end
  if not M.near_pet(state, actor, pet) then return false, "too far" end
  pet.care_at = clock.minutes(state)
  pet.ai = "follow"
  pet.path = nil
  say(ctx, state, actor, "You play with the " .. (pet.name or "pet") .. ".")
  return true
end

local function egg_item(species_id, ident)
  local spec = M.species(species_id)
  local name = ident and ((spec and spec.name or "Pet") .. " egg") or "Dormant egg"
  return {
    type = "pet_egg", name = name, size = 1, rarity = "relic", affixes = {},
    quirk = false, category = "curio", value = 0, unique = true,
    ident = ident and true or false, tier = 1,
    home = { kind = "pet_egg", species = species_id },
  }
end
M.egg_item = egg_item

function M.identify_egg(it)
  if not (it and it.home and it.home.kind == "pet_egg") then return it end
  it.ident = true
  local spec = M.species(it.home.species)
  it.name = (spec and spec.name or "Pet") .. " egg"
  return it
end

function M.hatch(state, actor, uid, ctx)
  local host = house_of(state, actor)
  if not M.has_habitat(host) then
    say(ctx, state, actor, "The egg hatches in a habitat.", "denied")
    return false, "no habitat"
  end
  local items = require("sim.items")
  local it = items.find(actor, uid)
  if not it then it = items.find(host, uid) end
  if not (it and it.home and it.home.kind == "pet_egg") then
    return false, "no egg"
  end
  if not it.ident then
    say(ctx, state, actor, "Identify the egg at the lab bench first.", "denied")
    return false, "unidentified"
  end
  local sid = it.home.species
  items.remove(it == items.find(actor, uid) and actor or host, uid)
  local bay = M.habitat_bay(host)
  local annex = require("sim.annex")
  local box = bay and annex.room_box(host, bay)
  local at
  if box then
    at = { area = "annex", ax = (box[1] + box[3]) / 2, az = (box[2] + box[4]) / 2 }
  end
  local pet = M.adopt(state, host, sid, "egg", at)
  say(ctx, state, actor, "The egg hatches: a " .. (pet and pet.name or sid) .. " settles in.", "bank")
  return true, pet
end

-- relic eggs as extra loot, their own child seed so existing rolls stay put
function M.egg_species_for(site)
  local eggs = M.by_source("egg")
  if #eggs == 0 or not site then return nil end
  local seed = saucer.seed_child(site.seed, "pet_egg", 0)
  local rng = saucer.rng.new(seed)
  -- about one egg in three relics, deterministic
  if rng:int(1, 3) ~= 1 then return nil end
  return eggs[rng:int(1, #eggs)].id
end

function M.loot_candidates(state, p, site_idx, ruin)
  local site = state.sector and state.sector.sites and state.sector.sites[site_idx]
  if not site or not site.relic or not ruin or not p then return {} end
  local sid = M.egg_species_for(site)
  if not sid then return {} end
  local key = site_idx .. ":pet_egg:1"
  if p.looted and p.looted[key] then return {} end
  local origin = ruin.origin or { 0, 0, 0 }
  local pos0 = { origin[1] or 0, (origin[2] or 0) + 1.1, (origin[3] or 0) + 1.4 }
  for _, s in ipairs(ruin.slots or {}) do
    if s.warren and s.pos then
      pos0 = { s.pos[1] + 1.1, s.pos[2], s.pos[3] }
      break
    end
  end
  return {
    { key = key, kind = "pet_egg", room = nil, pos = pos0, item = egg_item(sid, false) },
  }
end

function M.shop_offer(site)
  local shops = M.by_source("shop")
  if #shops == 0 or not site then return nil end
  local seed = saucer.seed_child(site.seed, "pet_shop", 0)
  local rng = saucer.rng.new(seed)
  local s = shops[rng:int(1, #shops)]
  return { species = s.id, price = s.price or 40, name = s.name }
end

function M.buy_shop(state, actor, site, ctx)
  local host = house_of(state, actor)
  local offer = M.shop_offer(site)
  if not offer then return false, "none" end
  local key = "shop:" .. (site.seed or 0) .. ":" .. offer.species
  local rec = M.ensure(host)
  if rec.claimed[key] then
    say(ctx, state, actor, "That shop already sent a pet home.", "denied")
    return false, "already"
  end
  if (actor.credits or 0) < offer.price then
    say(ctx, state, actor, "Not enough credits.", "denied")
    return false, "credits"
  end
  actor.credits = (actor.credits or 0) - offer.price
  rec.claimed[key] = offer.species
  local pet = M.adopt(state, host, offer.species, "shop")
  say(ctx, state, actor, "The " .. offer.name .. " comes home with you.", "bank")
  return true, pet
end

function M.critter_species(site)
  local list = M.by_source("critter")
  if #list == 0 or not site then return nil end
  local seed = saucer.seed_child(site.seed, "pet_critter", 0)
  local rng = saucer.rng.new(seed)
  -- rare: about one landing in five
  if rng:int(1, 5) ~= 1 then return nil end
  return list[rng:int(1, #list)].id
end

function M.follow_critter(state, actor, species_id, ctx)
  actor.pet_follow = species_id
  local spec = M.species(species_id)
  say(ctx, state, actor, "A " .. (spec and spec.name:lower() or "critter") .. " is following the tractor home.")
  return true
end

function M.board_critter(state, actor, ctx)
  local sid = actor.pet_follow
  if not sid then return false end
  actor.pet_follow = nil
  local host = house_of(state, actor)
  local rec = M.ensure(host)
  local key = "critter:" .. sid
  if rec.claimed[key] then return false, "already" end
  rec.claimed[key] = sid
  local pet = M.adopt(state, host, sid, "critter")
  say(ctx, state, actor, "The " .. (pet and pet.name or sid) .. " follows you aboard.", "bank")
  return true, pet
end

function M.drop(state, host, name, deck, x, z)
  local rec = M.ensure(host)
  rec.loose = rec.loose or {}
  local id = (rec.loose_next or 1)
  rec.loose_next = id + 1
  rec.loose[#rec.loose + 1] = { id = id, name = name or "item", deck = deck or 1, x = x, z = z }
  return rec.loose[#rec.loose]
end

function M.loose(host)
  local rec = host and host.home and host.home.pets
  return rec and rec.loose or {}
end

-- ---------- same-tick tie-break ----------

function M.request(state, actor, op)
  queue[#queue + 1] = { state = state, actor = actor, op = op }
end

local function op_key(state, actor, op)
  local host = house_of(state, actor)
  local hid = host and host.index or 0
  if op.kind == "hatch" then return hid .. ":hatch:" .. tostring(op.uid) end
  if op.kind == "buy" then return hid .. ":buy:" .. tostring(op.key) end
  if op.kind == "board" then return hid .. ":board" end
  return string.format("%s:%s:%s", hid, op.kind, tostring(op.id))
end

local function apply_op(state, actor, op, ctx)
  if op.kind == "feed" then return M.feed(state, actor, op.id, ctx) end
  if op.kind == "pet" then return M.pet(state, actor, op.id, ctx) end
  if op.kind == "play" then return M.play(state, actor, op.id, ctx) end
  if op.kind == "hatch" then return M.hatch(state, actor, op.uid, ctx) end
  if op.kind == "buy" then return M.buy_shop(state, actor, op.site, ctx) end
  if op.kind == "board" then return M.board_critter(state, actor, ctx) end
  if op.kind == "take" then return M.take(state, actor, op.id, ctx) end
  return false
end

function M.resolve(state, ctx)
  if #queue == 0 then return end
  local batch = queue
  queue = {}
  local groups, keys = {}, {}
  for i = 1, #batch do
    local req = batch[i]
    if req.state == state then
      local k = op_key(req.state, req.actor, req.op)
      local g = groups[k]
      if not g then
        g = { reqs = {} }
        groups[k] = g
        keys[#keys + 1] = k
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
    local winner = #who == 1 and who[1] or claims.winner(who, state.tick, n)
    local chosen
    for k = 1, #g.reqs do
      if g.reqs[k].actor == winner then chosen = g.reqs[k] end
    end
    for k = 1, #g.reqs do
      if g.reqs[k] ~= chosen then say(ctx, state, g.reqs[k].actor, "That was taken.", "denied") end
    end
    if chosen then apply_op(state, chosen.actor, chosen.op, ctx) end
  end
end

function M.rows(state, actor, ctx)
  local host = house_of(state, actor)
  local rows = {}
  local function row(text, op)
    rows[#rows + 1] = { text = text, act = function(st, pl) M.request(st, pl, op) end }
  end
  if not host then return rows end
  for pet in M.each(host) do
    if M.near_pet(state, actor, pet) then
      local sulk = M.sulking(state, host, pet) and " (sulking)" or ""
      rows[#rows + 1] = { text = (pet.name or "Pet") .. sulk, enabled = false }
      row("Pet the " .. (pet.name or "pet"), { kind = "pet", id = pet.id })
      row("Play with the " .. (pet.name or "pet"), { kind = "play", id = pet.id })
      if M.food_id(host) then
        row("Feed the " .. (pet.name or "pet"), { kind = "feed", id = pet.id })
      end
    end
  end
  if actor.annex_run and M.has_habitat(host) then
    local items = require("sim.items")
    local hold = actor.hold or {}
    for i = 1, #hold do
      local it = hold[i]
      if it.home and it.home.kind == "pet_egg" then
        local label = it.ident and it.name or "dormant egg"
        row("Hatch the " .. label, { kind = "hatch", uid = it.uid })
      end
    end
  end
  return rows
end

function M.use_near(state, p, ctx)
  if p.mode ~= "walk" and not p.visiting and not p.annex_run then return false end
  local host = house_of(state, p)
  if not host or not (host.home and host.home.pets) then return false end
  local any
  for pet in M.each(host) do
    if M.near_pet(state, p, pet) then any = pet break end
  end
  if not any then return false end
  require("sim.panel").open(p, "pets")
  say(ctx, state, p, "The " .. (any.name or "pet") .. " looks up.")
  return true
end

function M.use_habitat(state, p, ctx)
  local rows = M.rows(state, p, ctx)
  if #rows > 0 then
    require("sim.panel").open(p, "pets")
    say(ctx, state, p, "Nests, bowls and a climbing frame. The air smells like moss.")
    return true
  end
  say(ctx, state, p, "Nests, bowls and a climbing frame. A pet could live here.")
  return true
end

-- ---------- AI ----------

local function grids_of(host)
  local L = layout.of(host)
  local rev = layout.rev and layout.rev(host) or (L.rev or 0)
  local c = grid_cache[host.index]
  if c and c.rev == rev then return c.grids, c.L end
  local grids = walkgrid.build(L)
  grid_cache[host.index] = { rev = rev, grids = grids, L = L }
  return grids, L
end

local function interest_points(state, host, pet)
  local pts = {}
  local L = layout.of(host)
  local nodes = L.nav and L.nav.nodes or {}
  local function add(name, deck, x, z, area)
    pts[#pts + 1] = { name = name, deck = deck or 1, x = x, z = z, area = area or "villa" }
  end
  if nodes.bed then add("bed", 2, nodes.bed[1], nodes.bed[3], "villa") end
  if nodes.living then add("living", 1, nodes.living[1], nodes.living[3], "villa") end
  if nodes.helm then add("helm", 1, nodes.helm[1], nodes.helm[3], "villa") end
  if nodes.dome then add("window", 1, nodes.dome[1], nodes.dome[3], "villa") end
  if nodes.kitchen or nodes.stove then
    local n = nodes.kitchen or nodes.stove
    add("bowl", 1, n[1], n[3], "villa")
  end
  local garden = require("sim.garden")
  if garden.each_piece then
    for id, rec in garden.each_piece(host) do
      local o = host.decor and host.decor.placed
      -- skip if we cannot place; plants are interest points when present
    end
  end
  if host.decor and host.decor.placed then
    local ids = {}
    for i = 1, #host.decor.placed do
      local o = host.decor.placed[i]
      if o and o.kind and require("sim.garden").container(o.kind) then
        ids[#ids + 1] = o
      end
    end
    table.sort(ids, function(a, b) return (a.id or 0) < (b.id or 0) end)
    for i = 1, #ids do
      local o = ids[i]
      add("plant" .. (o.id or i), o.deck or 1, o.x or 0, o.z or 0, "villa")
    end
  end
  -- owner
  for _, o in ipairs(state.players or {}) do
    if layout.house(state, o) == host then
      if o.annex_run and o.annex_run.body then
        local b = o.annex_run.body
        add("owner", 0, b.pos[1], b.pos[3], "annex")
      elseif o.mode ~= "helm" then
        local body = layout.body(o)
        if body and not o.excursion and o.site == 0 then
          local deck = require("sim.avatar").deck_of(L, body)
          add("owner", deck, body.pos[1], body.pos[3], "villa")
        end
      end
    end
  end
  local bay = M.habitat_bay(host)
  if bay then
    local annex = require("sim.annex")
    local box = annex.room_box(host, bay)
    if box then
      local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
      add("habitat", 0, cx, cz, "annex")
      add("habitat_bed", 0, cx + 1.5, cz - 1.2, "annex")
      add("habitat_bowl", 0, cx - 2.0, cz + 0.4, "annex")
      add("habitat_play", 0, cx + 0.4, cz + 1.6, "annex")
    end
  end
  -- food bowl default near living if no kitchen node
  if #pts == 0 then add("idle", 1, 0, 2, "villa") end
  return pts
end

local function helm_perch()
  -- on the helm desk, slightly to the right, visible from the stand
  return { deck = 1, x = 0.55, z = 8.85, y = 1.02, area = "villa" }
end

function M.sentry_near(state, host)
  if not state or not host or not host.ship then return false end
  local sites = state.sector and state.sector.sites or {}
  local pos = host.ship.pos
  for i = 1, #sites do
    local s = sites[i]
    if s and (s.relic or s.city) and s.pos then
      local dx = (pos[1] or 0) - (s.pos[1] or 0)
      local dy = (pos[2] or 0) - (s.pos[2] or 0)
      local dz = (pos[3] or 0) - (s.pos[3] or 0)
      if dx * dx + dy * dy + dz * dz < 90 * 90 then
        local defs = state.rt and state.rt.sentries and state.rt.sentries[i]
        if not defs and state.sector then
          -- sentries live on relic/city sites once generated
          if s.relic or s.city then return true end
        elseif defs and #defs > 0 then
          return true
        end
      end
    end
  end
  return false
end

local function owner_at_helm(state, host)
  for _, o in ipairs(state.players or {}) do
    if layout.house(state, o) == host and o.mode == "helm" and not o.berth and not o.excursion then
      return o
    end
  end
  return nil
end

local function pick_point(state, host, pet, pts, kind)
  local filtered = {}
  for i = 1, #pts do
    if not kind or pts[i].name:find(kind, 1, true) or pts[i].area == kind then
      filtered[#filtered + 1] = pts[i]
    end
  end
  if #filtered == 0 then filtered = pts end
  if #filtered == 0 then return nil end
  local seed = saucer.seed_child(state.seed or 0, "pets", host.index or 1, pet.id, state.tick)
  local rng = saucer.rng.new(seed)
  return filtered[rng:int(1, #filtered)]
end

local function set_pos_villa(pet, x, z, deck, yaw)
  pet.area, pet.x, pet.z, pet.deck = "villa", x, z, deck or pet.deck or 1
  if yaw then pet.yaw = yaw end
  pet.perch = nil
end

local function set_pos_annex(pet, x, z, yaw)
  pet.area, pet.ax, pet.az, pet.ay = "annex", x, z, 0
  if yaw then pet.ayaw = yaw end
  pet.perch = nil
end

local function face(pet, tx, tz)
  local x, z = pet_pos(pet)
  local dx, dz = tx - x, tz - z
  local yaw = saucer.math.atan2(dx, dz)
  if pet.area == "annex" then pet.ayaw = yaw else pet.yaw = yaw end
end

local function step_toward(pet, tx, tz, dist)
  local x, z = pet_pos(pet)
  local dx, dz = tx - x, tz - z
  local len = saucer.math.sqrt(dx * dx + dz * dz)
  if len <= dist or len < 1e-4 then
    if pet.area == "annex" then set_pos_annex(pet, tx, tz) else set_pos_villa(pet, tx, tz, pet.deck) end
    face(pet, tx + dx, tz + dz)
    return true
  end
  local nx, nz = x + dx / len * dist, z + dz / len * dist
  if pet.area == "annex" then set_pos_annex(pet, nx, nz) else set_pos_villa(pet, nx, nz, pet.deck) end
  face(pet, tx, tz)
  return false
end

local function follow_path(pet, dist)
  local path = pet.path
  if not path or #path == 0 then return true end
  local i = pet.path_i or 1
  while i <= #path do
    local wp = path[i]
    local reached = step_toward(pet, wp[1], wp[3], dist)
    if not reached then
      pet.path_i = i
      return false
    end
    -- arrived at this waypoint; if deck changes via floor, update
    if pet.area == "villa" and wp[2] then
      -- floor in the path; keep current deck unless we can infer
    end
    i = i + 1
    pet.path_i = i
  end
  pet.path, pet.path_i = nil, nil
  return true
end

local function path_villa(host, pet, to)
  M.work.path = (M.work.path or 0) + 1
  local L = layout.of(host)
  local extra
  local path = walkgrid.path(L, extra, { deck = pet.deck or 1, x = pet.x, z = pet.z },
    { deck = to.deck or 1, x = to.x, z = to.z })
  pet.path = path
  pet.path_i = 1
  pet.deck_goal = to.deck or 1
  return path ~= nil
end

local function hide_corner(host, pet)
  if pet.area == "annex" then
    local bay = M.habitat_bay(host)
    if bay then
      local box = require("sim.annex").room_box(host, bay)
      if box then return box[1] + 0.6, box[2] + 0.6 end
    end
    return pet.ax, pet.az
  end
  local L = layout.of(host)
  local n = L.nav and L.nav.nodes and (L.nav.nodes.shower or L.nav.nodes.aft)
  if n then return n[1], n[3], 2 end
  return -4.5, -3.2, pet.deck or 2
end

function M.step_pet(state, host, pet, dt, ctx)
  local cat = M.catalog()
  local period = cat.period or 6
  if (state.tick + pet.id) % period ~= 0 then return end
  M.work.ai = (M.work.ai or 0) + 1
  local step = (cat.speed or 1) * (period / 60)
  local spec = M.species(pet.species) or {}
  local perks = M.perks_of(state, host, pet)
  local sulk = M.sulking(state, host, pet)
  local pts = interest_points(state, host, pet)

  if sulk then
    pet.ai = "hide"
    pet.perch = nil
    local hx, hz, hd = hide_corner(host, pet)
    if pet.area == "annex" then
      step_toward(pet, hx, hz, step)
    else
      if pet.area ~= "villa" then set_pos_villa(pet, pet.x or 0, pet.z or 0, pet.deck or 1) end
      if not pet.path then path_villa(host, pet, { deck = hd or pet.deck, x = hx, z = hz }) end
      if follow_path(pet, step) then pet.deck = hd or pet.deck end
    end
    return
  end

  -- finder: walk to a loose item and mark it
  if perks.finder then
    local loose = M.loose(host)
    if #loose > 0 and pet.area == "villa" then
      local it = loose[1]
      for i = 1, #loose do
        if not loose[i].found then it = loose[i] break end
      end
      if it and not it.found then
        pet.ai = "wander"
        if not pet.path then path_villa(host, pet, { deck = it.deck or 1, x = it.x, z = it.z }) end
        if follow_path(pet, step) then
          local x, z = pet_pos(pet)
          local dx, dz = x - it.x, z - it.z
          if dx * dx + dz * dz < 0.6 * 0.6 then
            it.found = true
            pet.found = it.id
            say(ctx, state, host, (pet.name or "A pet") .. " found your " .. (it.name or "item") .. ".")
          end
        end
        return
      end
    end
  end

  -- co-pilot perch at the helm
  if perks.copilot and owner_at_helm(state, host) then
    local perch = helm_perch()
    pet.ai = "perch"
    if pet.area ~= "villa" then
      set_pos_villa(pet, perch.x, perch.z, 1)
    end
    if not pet.path then path_villa(host, pet, perch) end
    if follow_path(pet, step) then
      pet.x, pet.z, pet.deck = perch.x, perch.z, 1
      pet.perch = "helm"
      pet.yaw = saucer.math.pi
      if M.sentry_near(state, host) then
        local cd = cat.chirp_cooldown or 180
        if (pet.chirp or 0) + cd <= state.tick then
          pet.chirp = state.tick
          pet.chirping = true
          say(ctx, state, host, (pet.name or "The pet") .. " chirps: a sentry is near.")
        end
      else
        pet.chirping = nil
      end
    end
    return
  else
    if pet.perch == "helm" then pet.perch = nil end
  end

  -- sleep in a bed or habitat at "night": after a long stretch of minutes, modulo
  local minutes = clock.minutes(state)
  local clock_hour = minutes % 1440
  local bedtime = clock_hour >= 1320 or clock_hour < 360
  if bedtime and M.has_bed(host) then
    pet.ai = "sleep"
    local bed
    if M.has_habitat(host) then
      for i = 1, #pts do if pts[i].name == "habitat_bed" then bed = pts[i] break end end
    end
    if not bed then
      for i = 1, #pts do if pts[i].name == "bed" then bed = pts[i] break end end
    end
    if bed then
      if bed.area == "annex" then
        if pet.area ~= "annex" then
          -- step through the fold: appear at the corridor mouth, then walk in
          set_pos_annex(pet, 0, 1.2)
        end
        step_toward(pet, bed.x, bed.z, step)
      else
        if pet.area ~= "villa" then set_pos_villa(pet, pet.x or 0, pet.z or 2, pet.deck or 1) end
        if not pet.path then path_villa(host, pet, bed) end
        follow_path(pet, step)
        if pet.deck_goal then pet.deck = pet.deck_goal end
      end
      return
    end
  end

  -- follow the owner when they recently played, or when close
  if pet.ai == "follow" then
    local owner
    for i = 1, #pts do if pts[i].name == "owner" then owner = pts[i] break end end
    if owner then
      if owner.area ~= pet.area then
        if owner.area == "annex" then set_pos_annex(pet, 0, 1.2)
        else set_pos_villa(pet, 4.8, 2.4, 2) end
        pet.path = nil
      end
      if pet.area == "annex" then
        if step_toward(pet, owner.x, owner.z, step) then pet.ai = "idle" end
      else
        if not pet.path then path_villa(host, pet, owner) end
        if follow_path(pet, step) then pet.ai = "idle" end
      end
      return
    else
      pet.ai = "idle"
    end
  end

  -- wander or idle
  if pet.ai ~= "wander" or (pet.path == nil and pet.area == "villa") then
    local go = pick_point(state, host, pet, pts)
    if go then
      pet.ai = "wander"
      pet.target = go.name
      if go.area ~= pet.area then
        if go.area == "annex" then set_pos_annex(pet, 0, 1.2)
        else set_pos_villa(pet, 4.8, 2.4, 2) end
      end
      if pet.area == "annex" then
        pet.wx, pet.wz = go.x, go.z
        pet.path = nil
      else
        path_villa(host, pet, go)
      end
    else
      pet.ai = "idle"
    end
  end
  if pet.ai == "wander" then
    if pet.area == "annex" and pet.wx then
      if step_toward(pet, pet.wx, pet.wz, step) then pet.ai = "idle"; pet.wx, pet.wz = nil, nil end
    else
      if follow_path(pet, step) then pet.ai = "idle" end
    end
  end
end

function M.step(state, dt, ctx)
  if not state or not state.players then return end
  local hosts = {}
  for i = 1, #state.players do
    local p = state.players[i]
    if p and p.home and p.home.pets and M.count(p) > 0 then
      hosts[#hosts + 1] = p
    end
  end
  table.sort(hosts, function(a, b) return (a.index or 0) < (b.index or 0) end)
  for i = 1, #hosts do
    local host = hosts[i]
    for pet in M.each(host) do
      M.step_pet(state, host, pet, dt, ctx)
    end
  end
end

require("sim.panel").register("pets", {
  title = "PETS",
  rows = function(state, p)
    local ctx = require("sim.game").ctx
    return M.rows(state, p, ctx)
  end,
})

return M
