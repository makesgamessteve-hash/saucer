-- SPDX-License-Identifier: MIT
-- The Villa garden (OpenSpec add-home-garden-2). The four dome beds stay in
-- p.decor.garden, with the same watered-time growth they have always had.
-- Pots, planters and hydroponic racks are furniture; what they grow is a lazy
-- p.home.pots, created only when someone plants, composts or pockets a seed.
-- Growth is a pure function of the sim clock, the water window and the light
-- at the pot. Nothing here runs per tick. Same-tick grabs of one slot use the
-- loot tie-break. A docked guest works the host's pots and pantry.
local clock = require("sim.clock")
local data = require("lib.data")
local M = {}

local queue = {}

function M.reset_queue() queue = {} end

local function decor() return require("sim.decor") end
local function layout() return require("sim.layout") end
local function plants() return data.load("home/plants.lua") end

function M.data() return plants() end

function M.species_list() return plants().species end

function M.species(id)
  for _, s in ipairs(plants().species) do
    if s.id == id then return s end
  end
  return nil
end

function M.piece_defs()
  local d = plants()
  local list = {}
  for i, c in ipairs(d.containers) do list[i] = c end
  list[#list + 1] = d.lamp
  list[#list + 1] = d.bouquet
  return list
end

function M.piece(id)
  for _, d in ipairs(M.piece_defs()) do
    if d.id == id then return d end
  end
  return nil
end

function M.container(id)
  local d = M.piece(id)
  if d and d.slots then return d end
  return nil
end

-- a child of `seed`, never the loot stream. The same seed always yields the
-- same species, on every machine.
function M.species_from(seed, salt)
  local list = M.species_list()
  local rng = saucer.rng.new(saucer.seed_child(seed or 0, salt or "seed", 1))
  return list[rng:int(1, #list)].id
end

local function say(ctx, state, p, text, sound)
  if not ctx then return end
  if text then ctx.msg(state, p, text) end
  if sound then ctx.fx(state, p, sound) end
end

local function house_of(state, p) return layout().house(state, p) end

-- ---------- the four beds (p.decor.garden, unchanged) ----------

function M.bed_growth(state, bed)
  local D = decor()
  local def = D.seed(bed.seed)
  local now = clock.minutes(state)
  local to = math.min(now, (bed.watered or -1e9) + D.defs().water_minutes)
  local g = (bed.growth or 0) + math.max(0, to - (bed.last or now))
  return math.min(def and def.minutes or 30, g)
end

function M.bed_stage(state, bed)
  if not bed or not bed.seed then return 0 end
  local D = decor()
  local def = D.seed(bed.seed)
  local n = #D.defs().stages
  local f = M.bed_growth(state, bed) / (def and def.minutes or 30)
  return math.min(n, 1 + math.floor(f * (n - 1) + 1e-9))
end

function M.bed_plant(state, p, bed_i, seed, ctx)
  local host = house_of(state, p)
  local D = decor()
  local store = D.ensure(host)
  local L = layout().of(host)
  local def = D.seed(seed)
  if not L.garden[bed_i] or store.garden[bed_i] or not def then return false end
  if (store.seeds[seed] or 0) < 1 then return false end
  store.seeds[seed] = store.seeds[seed] - 1
  if store.seeds[seed] <= 0 then store.seeds[seed] = nil end
  local now = clock.minutes(state)
  store.garden[bed_i] = { seed = seed, growth = 0, watered = now, last = now }
  say(ctx, state, p, "Planted " .. def.name .. ". Water it now and then.")
  return true
end

function M.bed_grow(state, p)
  if not p.decor then return end
  local now = clock.minutes(state)
  for _, bed in pairs(p.decor.garden) do
    if bed then
      bed.growth = M.bed_growth(state, bed)
      bed.last = now
    end
  end
end

function M.bed_water(state, p, bed_i, ctx)
  local host = house_of(state, p)
  local bed = decor().ensure(host).garden[bed_i]
  if not bed then return false end
  M.bed_grow(state, host)
  bed.watered = clock.minutes(state)
  say(ctx, state, p, "You water the " .. decor().seed(bed.seed).name:lower() .. ".")
  return true
end

function M.bed_harvest(state, p, bed_i, ctx)
  local host = house_of(state, p)
  local bed = decor().ensure(host).garden[bed_i]
  M.bed_grow(state, host)
  if not bed or M.bed_stage(state, bed) < #decor().defs().stages then return false end
  local def = decor().seed(bed.seed)
  if def.yield == "bouquet" then
    decor().buy_furniture(host, plants().bouquet.id)
    say(ctx, state, p, string.format("Cut %s: a dried bouquet for the store.", def.name), "bank")
  elseif def.yield == "pet" then
    require("sim.kitchen").stock(host, def.harvest, 1)
    require("sim.cooking").note_fresh(state, host, def.harvest)
    say(ctx, state, p, string.format("Harvested %s: pet crumbs for the pantry.", def.name), "bank")
  else
    require("sim.kitchen").stock(host, def.harvest, 1)
    require("sim.cooking").note_fresh(state, host, def.harvest)
    say(ctx, state, p, string.format("Harvested %s: 1 %s for the kitchen", def.name,
      require("sim.kitchen").name(def.harvest)), "bank")
  end
  bed.growth = 0
  bed.harvests = (bed.harvests or 0) + 1
  return true
end

function M.seed_catalog()
  local list = {}
  local seen = {}
  for _, s in ipairs(decor().defs().seeds) do
    list[#list + 1] = s
    seen[s.id] = true
  end
  for _, s in ipairs(M.species_list()) do
    if not seen[s.id] then list[#list + 1] = s end
  end
  return list
end

function M.bed_rows(state, p, ctx)
  local host = house_of(state, p)
  local D = decor()
  local store = D.view(host)
  local L = layout().of(host)
  local stages = D.defs().stages
  local rows = {}
  for i = 1, #L.garden do
    local bed = store.garden[i]
    local bi = i
    if bed then
      local def = D.seed(bed.seed)
      local st = M.bed_stage(state, bed)
      local dry = clock.minutes(state) > (bed.watered or -1e9) + D.defs().water_minutes
      rows[#rows + 1] = { text = string.format("Bed %d: %s, %s%s", i, def.name, stages[st], dry and " (dry)" or ""),
        enabled = false }
      if st >= #stages then
        rows[#rows + 1] = { text = string.format("Harvest bed %d", i), act = function(s2, pl) M.bed_harvest(s2, pl, bi, ctx) end }
      else
        rows[#rows + 1] = { text = string.format("Water bed %d", i), act = function(s2, pl) M.bed_water(s2, pl, bi, ctx) end }
      end
    else
      local any = false
      for _, sd in ipairs(M.seed_catalog()) do
        if (store.seeds[sd.id] or 0) > 0 then
          any = true
          local sid = sd.id
          rows[#rows + 1] = { text = string.format("Plant %s in bed %d (%d)", sd.name, i, store.seeds[sid]),
            act = function(s2, pl) M.bed_plant(s2, pl, bi, sid, ctx) end }
        end
      end
      if not any then rows[#rows + 1] = { text = string.format("Bed %d: empty (buy seeds at a trader)", i), enabled = false } end
    end
  end
  return rows
end

-- ---------- pots (p.home.pots, lazy) ----------

local function pots_of(host)
  local h = host.home
  if not h or not h.pots then return nil end
  return h.pots
end

function M.ensure_pots(host)
  local h = layout().ensure(host)
  if not h.pots then h.pots = { pieces = {} } end
  h.pots.pieces = h.pots.pieces or {}
  return h.pots
end

function M.drop_if_empty(host)
  local pots = pots_of(host)
  if not pots then return end
  local any = false
  if (pots.compost or 0) > 0 then any = true end
  if pots.claimed then
    for _ in pairs(pots.claimed) do any = true break end
  end
  if pots.pieces then
    for _, rec in pairs(pots.pieces) do
      for i = 1, rec.n or 0 do
        if rec[i] then any = true break end
      end
      if any then break end
    end
  end
  if any then return end
  host.home.pots = nil
  layout().tidy(host)
end

local function placed(host, id)
  if not host.decor then return nil end
  for _, o in ipairs(host.decor.placed) do
    if o.id == id then return o end
  end
  return nil
end

function M.where(host, id, slot)
  local o = placed(host, id)
  if o then return o.deck, o.x, o.z end
  if slot and slot.at then return slot.at[1], slot.at[2], slot.at[3] end
  return nil
end

local function inside(box, x, z)
  return box and x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4]
end

-- 1 in sun, by a lamp, under cabin lights or in a greenhouse; 0.5 in the dim
-- lower deck. `why` is window, lamp, room, greenhouse or dim.
function M.light_factor(L, host, deck, x, z)
  if not deck then return plants().dim, "dim" end
  if L and L.rooms then
    for _, r in ipairs(L.rooms) do
      if r.name == "Greenhouse" and r.deck == deck and inside(r.box, x, z) then
        return 1, "greenhouse"
      end
    end
  end
  -- add-fold-annex: a fitted Annex greenhouse is always lit, on its own deck
  for _, r in ipairs(require("sim.annex").light_rooms(host)) do
    if r.name == "Greenhouse" and r.deck == deck and inside(r.box, x, z) then
      return 1, "greenhouse"
    end
  end
  if deck == 1 or deck == 3 then return 1, "window" end
  local range = plants().lamp_range
  if host and host.decor then
    local r2 = range * range
    for _, o in ipairs(host.decor.placed) do
      local def = M.piece(o.kind)
      if def and def.lamp and o.deck == deck then
        local dx, dz = (o.x - x), (o.z - z)
        if dx * dx + dz * dz <= r2 then return 1, "lamp" end
      end
    end
  end
  if L and L.finishes then
    for i = 1, #L.finishes do
      local f = L.finishes[i]
      if f.tint and f.deck == deck and inside(f.box, x, z) then return 1, "room" end
    end
  end
  return plants().dim, "dim"
end

function M.slot(host, id, i)
  local pots = pots_of(host)
  local rec = pots and pots.pieces and pots.pieces[id]
  if not rec or i < 1 or i > (rec.n or 0) then return nil, rec end
  return rec[i], rec
end

function M.living(host, id)
  local pots = pots_of(host)
  local rec = pots and pots.pieces and pots.pieces[id]
  if not rec then return false end
  for i = 1, rec.n or 0 do
    if rec[i] then return true end
  end
  return false
end

-- growth so far. Pure: it does not write. Hydroponic racks count as watered
-- the whole way. Compost and light scale the watered minutes.
function M.growth(state, host, id, i)
  local slot = M.slot(host, id, i)
  if not slot then return 0 end
  local def = M.species(slot.species)
  local now = clock.minutes(state)
  local cont = M.container(placed(host, id) and placed(host, id).kind or slot.kind)
  local until_m = now
  if not (cont and cont.self_water) then
    until_m = math.min(now, (slot.watered or -1e9) + plants().water_minutes)
  end
  local elapsed = math.max(0, until_m - (slot.last or now))
  local deck, x, z = M.where(host, id, slot)
  local rate = M.light_factor(layout().of(host), host, deck, x, z)
  if slot.compost then rate = rate * (1 + plants().compost_bonus) end
  rate = rate * (1 + require("sim.pets").pollinate(state, host))
  local g = (slot.growth or 0) + elapsed * rate
  return math.min(def and def.minutes or 30, g)
end

function M.stage(state, host, id, i)
  local slot = M.slot(host, id, i)
  if not slot then return 0 end
  local def = M.species(slot.species)
  local n = #plants().stages
  local f = M.growth(state, host, id, i) / (def and def.minutes or 30)
  return math.min(n, 1 + math.floor(f * (n - 1) + 1e-9))
end

function M.dry(state, host, id, i)
  local slot, rec = M.slot(host, id, i)
  if not slot then return true end
  local o = placed(host, id)
  local cont = M.container((o and o.kind) or slot.kind)
  if cont and cont.self_water then return false end
  return clock.minutes(state) > (slot.watered or -1e9) + plants().water_minutes
end

-- write growth up to now, using the light of the current pose, then stamp last.
function M.bake(state, host, id, i)
  local slot = M.slot(host, id, i)
  if not slot then return end
  local deck, x, z = M.where(host, id, slot)
  slot.growth = M.growth(state, host, id, i)
  slot.last = clock.minutes(state)
  if deck then slot.at = { deck, x, z } end
end

function M.each_piece(host)
  local pots = pots_of(host)
  local pieces = pots and pots.pieces
  local ids = {}
  if pieces then
    for id in pairs(pieces) do ids[#ids + 1] = id end
    table.sort(ids)
  end
  local n = 0
  return function()
    n = n + 1
    local id = ids[n]
    if not id then return nil end
    return id, pieces[id]
  end
end

function M.bake_all(state, host)
  if not pots_of(host) then return end
  for id, rec in M.each_piece(host) do
    for i = 1, rec.n or 0 do
      if rec[i] then M.bake(state, host, id, i) end
    end
  end
end

-- snapshot every plant at the light it has now, before a move or a new lamp
function M.note_pick(state, host) M.bake_all(state, host) end
function M.note_place(state, host) M.bake_all(state, host) end

local function piece_ids(host)
  local ids = {}
  if not host.decor then return ids end
  for _, o in ipairs(host.decor.placed) do
    if M.container(o.kind) then ids[#ids + 1] = o.id end
  end
  table.sort(ids)
  return ids
end

function M.plant(state, p, id, slot_i, species, ctx)
  local host = house_of(state, p)
  local o = placed(host, id)
  local cont = o and M.container(o.kind)
  local spec = M.species(species)
  if not cont or not spec or slot_i < 1 or slot_i > cont.slots then return false, "no pot" end
  local cur = M.slot(host, id, slot_i)
  if cur then return false, "occupied" end
  local store = decor().ensure(host)
  if (store.seeds[species] or 0) < 1 then return false, "no seeds" end
  store.seeds[species] = store.seeds[species] - 1
  if store.seeds[species] <= 0 then store.seeds[species] = nil end
  local pots = M.ensure_pots(host)
  local rec = pots.pieces[id]
  if not rec then
    rec = { n = cont.slots }
    pots.pieces[id] = rec
  end
  local now = clock.minutes(state)
  rec[slot_i] = {
    species = species, growth = 0, watered = now, last = now, kind = o.kind,
    at = { o.deck, o.x, o.z }, harvests = 0,
  }
  say(ctx, state, p, string.format("Planted %s in the %s.", spec.name:lower(), cont.name:lower()))
  return true
end

function M.water(state, p, id, slot_i, ctx)
  local host = house_of(state, p)
  local slot = M.slot(host, id, slot_i)
  if not slot then return false end
  local o = placed(host, id)
  local cont = M.container((o and o.kind) or slot.kind)
  if cont and cont.self_water then
    say(ctx, state, p, "The rack waters itself.")
    return true
  end
  M.bake(state, host, id, slot_i)
  slot.watered = clock.minutes(state)
  local spec = M.species(slot.species)
  say(ctx, state, p, "You water the " .. (spec and spec.name:lower() or "plant") .. ".")
  return true
end

local function give_yield(state, host, p, spec, ctx)
  local kind = spec.yield or "pantry"
  if kind == "bouquet" then
    decor().buy_furniture(host, plants().bouquet.id)
    say(ctx, state, p, string.format("Cut %s: a dried bouquet for the store.", spec.name), "bank")
  elseif kind == "pet" then
    require("sim.kitchen").stock(host, spec.harvest, 1)
    require("sim.cooking").note_fresh(state, host, spec.harvest)
    say(ctx, state, p, string.format("Harvested %s: pet crumbs for the pantry.", spec.name), "bank")
  else
    require("sim.kitchen").stock(host, spec.harvest, 1)
    require("sim.cooking").note_fresh(state, host, spec.harvest)
    say(ctx, state, p, string.format("Harvested %s: 1 %s for the kitchen.", spec.name,
      require("sim.kitchen").name(spec.harvest)), "bank")
  end
end

local function clear_slot(host, id, slot_i)
  local _, rec = M.slot(host, id, slot_i)
  if not rec then return end
  rec[slot_i] = nil
  local any = false
  for i = 1, rec.n or 0 do if rec[i] then any = true end end
  if not any then host.home.pots.pieces[id] = nil end
end

function M.harvest(state, p, id, slot_i, ctx)
  local host = house_of(state, p)
  local slot = M.slot(host, id, slot_i)
  if not slot then return false end
  M.bake(state, host, id, slot_i)
  if M.stage(state, host, id, slot_i) < #plants().stages then return false end
  local spec = M.species(slot.species)
  if not spec then return false end
  give_yield(state, host, p, spec, ctx)
  if spec.perennial then
    slot.growth = 0
    slot.last = clock.minutes(state)
    slot.watered = clock.minutes(state)
    slot.compost = nil
    slot.harvests = (slot.harvests or 0) + 1
  else
    clear_slot(host, id, slot_i)
    M.drop_if_empty(host)
  end
  return true
end

function M.uproot(state, p, id, slot_i, ctx)
  local host = house_of(state, p)
  local slot = M.slot(host, id, slot_i)
  if not slot then return false end
  decor().buy_seeds(host, slot.species, 1)
  clear_slot(host, id, slot_i)
  M.drop_if_empty(host)
  say(ctx, state, p, "You lift the seedling back into the seed pouch.")
  return true
end

function M.scrap(state, p, ingredient, ctx)
  local host = house_of(state, p)
  local pan = host.pantry
  if not pan or (pan[ingredient] or 0) < 1 then return false, "no scraps" end
  if not require("sim.kitchen").ingredient(ingredient) then return false, "no scraps" end
  pan[ingredient] = pan[ingredient] - 1
  if pan[ingredient] <= 0 then pan[ingredient] = nil end
  local pots = M.ensure_pots(host)
  pots.compost = (pots.compost or 0) + 1
  say(ctx, state, p, string.format("Compost: %d from kitchen scraps.", pots.compost))
  return true
end

function M.feed(state, p, id, slot_i, ctx)
  local host = house_of(state, p)
  local pots = pots_of(host)
  local slot = M.slot(host, id, slot_i)
  if not slot or not pots or (pots.compost or 0) < 1 then return false, "no compost" end
  if slot.compost then return false, "already fed" end
  M.bake(state, host, id, slot_i)
  pots.compost = pots.compost - 1
  if pots.compost <= 0 then pots.compost = nil end
  slot.compost = true
  say(ctx, state, p, "You work compost into the soil. It will grow a quarter faster.")
  M.drop_if_empty(host)
  return true
end

function M.add_comfort(state, host, add)
  for id, rec in M.each_piece(host) do
    for i = 1, rec.n or 0 do
      local slot = rec[i]
      if slot then
        local spec = M.species(slot.species)
        local st = M.stage(state, host, id, i)
        add("g:" .. slot.species, (spec and spec.comfort or 1) * (st >= 3 and 1 or 0.5))
      end
    end
  end
end

-- ---------- seeds from a landing, a relic vault, a city market ----------

function M.planet_species(site)
  if not site or not site.city or not site.seed then return nil end
  return M.species_from(site.seed, "flora")
end

function M.relic_species(site)
  if not site or not site.relic or not site.seed then return nil end
  return M.species_from(site.seed, "dormant")
end

function M.city_species(site)
  if not site or not site.city or not site.seed then return nil end
  return M.species_from(site.seed, "market")
end

local function looted_site(p, idx)
  local pre = tostring(idx) .. ":"
  local keys = {}
  for k in pairs(p.looted or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    if k:sub(1, #pre) == pre then return true end
  end
  return false
end

-- offers the player could pocket. Read-only: nothing is written until claim.
function M.offers(state, p)
  local host = house_of(state, p)
  local out = {}
  local function add(key, species, source)
    if not species or M.claimed(host, key) then return end
    out[#out + 1] = { key = key, species = species, source = source }
  end
  local flora_id, flora_site = require("sim.landing").flora(state, p)
  if flora_id then add("flora:" .. flora_site, flora_id, "flora") end
  local sites = state.sector and state.sector.sites or {}
  for i = 1, #sites do
    local site = sites[i]
    if site.relic and looted_site(p, i) then
      add("relic:" .. i, require("sim.relicloot").dormant(site), "relic")
    end
    if site.city and p.site == i then
      add("market:" .. i, require("sim.cities").market_seed(site), "market")
    end
  end
  return out
end

function M.claimed(host, key)
  local pots = pots_of(host)
  return pots and pots.claimed and pots.claimed[key] or false
end

function M.claim(state, p, key, ctx)
  local host = house_of(state, p)
  if M.claimed(host, key) then return false, "already" end
  local species
  for _, o in ipairs(M.offers(state, p)) do
    if o.key == key then species = o.species end
  end
  if not species then return false, "none" end
  local pots = M.ensure_pots(host)
  pots.claimed = pots.claimed or {}
  pots.claimed[key] = species
  decor().buy_seeds(host, species, 1)
  local spec = M.species(species)
  say(ctx, state, p, string.format("Pocketed %s seeds.", spec and spec.name:lower() or species), "bank")
  return true
end

-- ---------- same-tick tie-break ----------

function M.request(state, actor, op)
  queue[#queue + 1] = { state = state, actor = actor, op = op }
end

local function op_key(state, actor, op)
  local host = house_of(state, actor)
  local hid = host and host.index or 0
  if op.kind == "scrap" then return hid .. ":scrap:" .. tostring(op.ingredient) end
  if op.kind == "claim" then return hid .. ":claim:" .. tostring(op.key) end
  return string.format("%s:%s:%s:%s", hid, op.kind, tostring(op.id), tostring(op.slot))
end

local function apply_op(state, actor, op, ctx)
  if op.kind == "plant" then return M.plant(state, actor, op.id, op.slot, op.species, ctx) end
  if op.kind == "water" then return M.water(state, actor, op.id, op.slot, ctx) end
  if op.kind == "harvest" then return M.harvest(state, actor, op.id, op.slot, ctx) end
  if op.kind == "feed" then return M.feed(state, actor, op.id, op.slot, ctx) end
  if op.kind == "uproot" then return M.uproot(state, actor, op.id, op.slot, ctx) end
  if op.kind == "scrap" then return M.scrap(state, actor, op.ingredient, ctx) end
  if op.kind == "claim" then return M.claim(state, actor, op.key, ctx) end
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
    local winner = #who == 1 and who[1] or require("sim.claims").winner(who, state.tick, n)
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

local function queue_row(text, ctx, op)
  return { text = text, act = function(st, pl) M.request(st, pl, op) end }
end

function M.more_rows(state, p, ctx)
  local host = house_of(state, p)
  local rows = {}
  local store = host.decor and decor().view(host) or { seeds = {} }
  local stages = plants().stages
  for _, id in ipairs(piece_ids(host)) do
    local o = placed(host, id)
    local cont = M.container(o.kind)
    for s = 1, cont.slots do
      local slot = M.slot(host, id, s)
      local label = string.format("%s %d slot %d", cont.name, id, s)
      if slot then
        local spec = M.species(slot.species)
        local st = M.stage(state, host, id, s)
        local why = select(2, M.light_factor(layout().of(host), host, o.deck, o.x, o.z))
        local extra = ""
        if M.dry(state, host, id, s) then extra = " (dry)" end
        if why == "dim" then extra = extra .. " (dim)" end
        if slot.compost then extra = extra .. " (compost)" end
        rows[#rows + 1] = { text = string.format("%s: %s, %s%s", label, spec and spec.name or slot.species,
          stages[st] or "?", extra), enabled = false }
        if st >= #stages then
          rows[#rows + 1] = queue_row("Harvest " .. label, ctx, { kind = "harvest", id = id, slot = s })
        else
          rows[#rows + 1] = queue_row("Water " .. label, ctx, { kind = "water", id = id, slot = s })
          rows[#rows + 1] = queue_row("Uproot " .. label, ctx, { kind = "uproot", id = id, slot = s })
          if (pots_of(host) and pots_of(host).compost or 0) > 0 and not slot.compost then
            rows[#rows + 1] = queue_row("Feed compost to " .. label, ctx, { kind = "feed", id = id, slot = s })
          end
        end
      else
        local any = false
        for _, sd in ipairs(M.seed_catalog()) do
          if (store.seeds[sd.id] or 0) > 0 then
            any = true
            rows[#rows + 1] = queue_row(string.format("Plant %s in %s (%d)", sd.name, label, store.seeds[sd.id]),
              ctx, { kind = "plant", id = id, slot = s, species = sd.id })
          end
        end
        if not any then
          rows[#rows + 1] = { text = label .. ": empty", enabled = false }
        end
      end
    end
  end
  local pan = host.pantry
  if pan then
    for _, ing in ipairs(saucer.util.sorted_keys(pan)) do
      if pan[ing] > 0 and require("sim.kitchen").ingredient(ing) then
        rows[#rows + 1] = queue_row(string.format("Compost 1 %s (%d left)", require("sim.kitchen").name(ing), pan[ing]),
          ctx, { kind = "scrap", ingredient = ing })
      end
    end
  end
  for _, o in ipairs(M.offers(state, p)) do
    local spec = M.species(o.species)
    local word = o.source == "flora" and "flora" or (o.source == "relic" and "vault" or "market")
    rows[#rows + 1] = queue_row(string.format("Pocket %s seeds (%s)", spec.name, word), ctx,
      { kind = "claim", key = o.key })
  end
  return rows
end

-- local offsets of each slot, in the container's mesh space (y up from the floor)
function M.slot_offsets(def)
  local n = def.slots or 1
  local y = (def.h or 0.4) * 0.95
  if def.look == "rack" then y = 0.58 end
  local out = {}
  if n == 1 then
    out[1] = { 0, y, 0 }
  else
    local w = (def.size and def.size[1] or 1) * 0.7
    for i = 1, n do
      out[i] = { -w / 2 + (i - 1) * w / math.max(1, n - 1), y, 0 }
    end
  end
  return out
end

return M
