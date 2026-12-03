-- SPDX-License-Identifier: MIT
-- The second galley (OpenSpec add-galley-2). The stove keeps its six recipes
-- and its small buffs. Learned dishes, the oven, the grill and the ferment
-- crock live here. State is a lazy p.home.pantry2: it appears when someone
-- learns a recipe, marks a fresh harvest, starts a crock, plates a meal or
-- pockets a cookbook offer. A game that never does those has no pantry2.
--
-- Growth of a crock is a function of the sim clock. The step does not walk
-- the crocks. A docked guest cooks and plates into the host's pantry; the
-- recipe they learn is their own. A shared serving buffs everyone in the
-- villa and everyone docked to it, and never more than two meal buffs.
local clock = require("sim.clock")
local data = require("lib.data")
local M = {}

local queue = {}

function M.reset_queue() queue = {} end

function M.data() return data.load("home/kitchen.lua") end

local function kitchen() return require("sim.kitchen") end
local function layout() return require("sim.layout") end
local function buffs() return require("sim.buffs") end

function M.galley() return M.data().galley or {} end
function M.ferments() return M.data().ferments or {} end
function M.stations() return M.data().stations or {} end

function M.recipe(id)
  for _, r in ipairs(M.galley()) do
    if r.id == id then return r end
  end
  return kitchen().recipe(id)
end

function M.ferment(id)
  for _, f in ipairs(M.ferments()) do
    if f.id == id then return f end
  end
  return nil
end

function M.station_def(station)
  for _, s in ipairs(M.stations()) do
    if s.station == station or s.id == station then return s end
  end
  return nil
end

function M.piece_defs() return M.stations() end

function M.piece(id)
  for _, d in ipairs(M.stations()) do
    if d.id == id then return d end
  end
  return nil
end

function M.learnable()
  local list = {}
  for _, r in ipairs(M.galley()) do
    if r.learn then list[#list + 1] = r end
  end
  return list
end

function M.civ_recipes()
  local list = {}
  for _, r in ipairs(M.galley()) do
    if r.civ then list[#list + 1] = r end
  end
  return list
end

-- a child of `seed`, never the loot or request stream
function M.offer_from(seed, salt)
  local list = M.learnable()
  if #list == 0 then return nil end
  local rng = saucer.rng.new(saucer.seed_child(seed or 0, salt or "galley", 1))
  return list[rng:int(1, #list)].id
end

local function say(ctx, state, p, text, sound)
  if not ctx then return end
  if text then ctx.msg(state, p, text) end
  if sound then ctx.fx(state, p, sound) end
end

local function house_of(state, p) return layout().house(state, p) end

local function pantry_of(p)
  local h = p and p.home
  if not h or not h.pantry2 then return nil end
  return h.pantry2
end

function M.view(p) return pantry_of(p) end

function M.ensure(p)
  local h = layout().ensure(p)
  if not h.pantry2 then h.pantry2 = {} end
  return h.pantry2
end

local function empty_map(t)
  if not t then return true end
  for _ in pairs(t) do return false end
  return true
end

function M.drop_if_empty(p)
  local g = pantry_of(p)
  if not g then return end
  if not empty_map(g.known) or not empty_map(g.fresh) or not empty_map(g.crocks) then return end
  if not empty_map(g.plates) or not empty_map(g.plate_fresh) or not empty_map(g.claimed) then return end
  if not empty_map(g.logged) then return end
  p.home.pantry2 = nil
  layout().tidy(p)
end

function M.known(p, id)
  local r = M.recipe(id)
  if not r then return false end
  if not r.learn then return true end
  local g = pantry_of(p)
  return g and g.known and g.known[id] and true or false
end

function M.learn(state, p, id, ctx)
  local r = M.recipe(id)
  if not r or not r.learn then return false, "no recipe" end
  if M.known(p, id) then
    say(ctx, state, p, "You already know " .. r.name .. ".")
    return false, "known"
  end
  local g = M.ensure(p)
  g.known = g.known or {}
  g.known[id] = true
  say(ctx, state, p, "Learned " .. r.name .. ".", "bank")
  return true
end

function M.claimed(p, key)
  local g = pantry_of(p)
  return g and g.claimed and g.claimed[key] or false
end

-- ---------- tags and the pantry ----------

local function tags_of(id)
  local g = kitchen().ingredient(id)
  local out = {}
  if g and g.tags then
    for _, t in ipairs(g.tags) do out[t] = true end
  end
  return out
end

function M.has_tag(id, tag) return tags_of(id)[tag] == true end

function M.tagged(tag)
  local ids = {}
  for _, g in ipairs(kitchen().data().ingredients) do
    if M.has_tag(g.id, tag) then ids[#ids + 1] = g.id end
  end
  table.sort(ids)
  return ids
end

-- how a need would be met from this pantry. -> list of { id, n } or nil, missing
function M.plan_take(pan, needs, any)
  local take = {}
  local function add(id, n)
    for _, t in ipairs(take) do
      if t.id == id then t.n = t.n + n return end
    end
    take[#take + 1] = { id = id, n = n }
  end
  local left = {}
  for _, id in ipairs(saucer.util.sorted_keys(needs or {})) do
    local n = needs[id]
    if (pan[id] or 0) < n then return nil, id end
    add(id, n)
    left[id] = (pan[id] or 0) - n
  end
  for _, tag in ipairs(saucer.util.sorted_keys(any or {})) do
    local need = any[tag]
    local ids = M.tagged(tag)
    for _, id in ipairs(ids) do
      if need <= 0 then break end
      local have = left[id]
      if have == nil then have = pan[id] or 0 end
      if have > 0 then
        local n = math.min(have, need)
        add(id, n)
        left[id] = have - n
        need = need - n
      end
    end
    if need > 0 then return nil, tag end
  end
  table.sort(take, function(a, b) return a.id < b.id end)
  return take
end

local function pan_of(host) return kitchen().ensure(host) end

function M.can_make(host, needs, any)
  return M.plan_take(pan_of(host), needs, any) ~= nil
end

function M.station_in_use(state, host, station)
  for _, o in ipairs(state.players or {}) do
    local c = o.cooking
    if c and (c.station or (c.galley and c.station) or "stove") == (station or "stove") then
      if house_of(state, o) == host then return true end
    end
  end
  return false
end

function M.can_cook(state, p, id)
  local r = M.recipe(id)
  if not r or not r.learn then return false, "no recipe" end
  if not M.known(p, id) then return false, "unknown" end
  local host = house_of(state, p)
  local station = r.station or "stove"
  if not M.station_ready(host, station) then return false, "no station" end
  if M.station_in_use(state, host, station) then return false, "busy" end
  local take, missing = M.plan_take(pan_of(host), r.needs, r.any)
  if not take then return false, missing end
  return true
end

function M.fresh(state, host, id)
  local g = pantry_of(host)
  local at = g and g.fresh and g.fresh[id]
  if not at then return false end
  return clock.minutes(state) - at <= (M.data().fresh_minutes or 480)
end

function M.note_fresh(state, host, id)
  if not state or not host or not id then return false end
  if not kitchen().ingredient(id) then return false end
  local g = M.ensure(host)
  g.fresh = g.fresh or {}
  g.fresh[id] = clock.minutes(state)
  return true
end

function M.clear_fresh(host, id)
  local g = pantry_of(host)
  if not g or not g.fresh or g.fresh[id] == nil then return false end
  g.fresh[id] = nil
  if empty_map(g.fresh) then g.fresh = nil end
  M.drop_if_empty(host)
  return true
end

function M.quality_for(state, host, needs, any)
  local take = M.plan_take(pan_of(host), needs, any)
  if not take then return 1 end
  for _, t in ipairs(take) do
    if M.fresh(state, host, t.id) then return M.data().quality or 1.5 end
  end
  return 1
end

local function consume(host, take)
  for _, t in ipairs(take) do kitchen().stock(host, t.id, -t.n) end
end

-- ---------- stations ----------

function M.station_ready(host, station)
  if not station or station == "stove" then return true end
  if not host.decor then return false end
  for _, o in ipairs(host.decor.placed) do
    local d = M.piece(o.kind)
    if d and d.station == station then return true, o end
  end
  return false
end

function M.nearest(host, body)
  if not host or not host.decor or not body or not body.pos then return nil end
  local best, bd
  for _, o in ipairs(host.decor.placed) do
    if M.piece(o.kind) and (not body.deck or o.deck == body.deck) then
      local dx, dz = o.x - body.pos[1], o.z - body.pos[3]
      local dd = dx * dx + dz * dz
      if dd <= 2.2 * 2.2 and (not bd or dd < bd) then best, bd = o, dd end
    end
  end
  return best
end

function M.seconds(r)
  local st = r and M.station_def(r.station or "stove")
  if st and st.seconds then return st.seconds end
  return M.data().cook_seconds or 3
end

function M.busy(host, id)
  local g = pantry_of(host)
  return g and g.crocks and g.crocks[id] ~= nil or false
end

-- ---------- cooking, plating, sharing ----------

function M.company(state, host, cook)
  local seen, out = {}, {}
  local function add(q)
    if q and q.index and not seen[q.index] then
      seen[q.index] = true
      out[#out + 1] = q
    end
  end
  add(cook)
  add(host)
  local coop = require("sim.coop")
  for _, o in ipairs(state.players or {}) do
    if o.visiting == host.index then add(o) end
    if o ~= host and coop.docked(state, host, o) then add(o) end
  end
  table.sort(out, function(a, b) return a.index < b.index end)
  return out
end

function M.apply_meal(state, people, recipes, scale)
  local order, seen = {}, {}
  for _, r in ipairs(recipes) do
    for _, b in ipairs(saucer.util.sorted_keys(r.buffs or {})) do
      if not seen[b] then
        seen[b] = true
        order[#order + 1] = { id = b, minutes = r.buffs[b] }
      end
    end
  end
  local cap = M.data().max_meal_buffs or 2
  local n = math.min(cap, #order)
  for i = 1, n do
    local mins = (order[i].minutes or 0) * (scale or 1)
    for _, q in ipairs(people) do buffs().give(state, q, order[i].id, mins) end
  end
  return n
end

local function log_cook(state, p, r)
  if not r or not r.learn then return end
  local g = M.ensure(p)
  g.logged = g.logged or {}
  if g.logged[r.id] then return end
  g.logged[r.id] = true
  require("sim.books").add(p, "cookbook:" .. r.id)
end

function M.start(state, p, id, ctx)
  local ok, why = M.can_cook(state, p, id)
  local r = M.recipe(id)
  if not ok then
    local missing = why
    if why == "unknown" then say(ctx, state, p, "You have not learned " .. (r and r.name or id) .. " yet.", "denied")
    elseif why == "no station" then say(ctx, state, p, "Place a " .. (r and r.station or "station") .. " first.", "denied")
    elseif why == "no recipe" then say(ctx, state, p, "No such recipe.", "denied")
    elseif why == "busy" then say(ctx, state, p, "Someone is already at that station.", "denied")
    else say(ctx, state, p, "Missing " .. kitchen().name(missing) .. " for " .. (r and r.name or id), "denied") end
    return false, why
  end
  local host = house_of(state, p)
  local take = M.plan_take(pan_of(host), r.needs, r.any)
  local scale = M.quality_for(state, host, r.needs, r.any)
  consume(host, take)
  local s = M.seconds(r)
  p.cooking = { recipe = id, courses = { id }, left = s, total = s, galley = true, quality = scale, station = r.station or "stove" }
  p.panel = false
  local note = scale > 1 and " Home-grown: it will last longer." or ""
  say(ctx, state, p, "Cooking " .. r.name .. "..." .. note)
  return true
end

function M.plate(state, p, id, ctx)
  local ok, why = M.can_cook(state, p, id)
  local r = M.recipe(id)
  if not ok then
    if why == "unknown" then say(ctx, state, p, "You have not learned " .. (r and r.name or id) .. " yet.", "denied")
    elseif why == "no station" then say(ctx, state, p, "Place a " .. (r and r.station or "station") .. " first.", "denied")
    elseif why == "no recipe" then say(ctx, state, p, "No such recipe.", "denied")
    elseif why == "busy" then say(ctx, state, p, "Someone is already at that station.", "denied")
    else say(ctx, state, p, "Missing " .. kitchen().name(why) .. " for " .. (r and r.name or id), "denied") end
    return false, why
  end
  local host = house_of(state, p)
  local take = M.plan_take(pan_of(host), r.needs, r.any)
  local scale = M.quality_for(state, host, r.needs, r.any)
  consume(host, take)
  local g = M.ensure(host)
  g.plates = g.plates or {}
  g.plates[id] = (g.plates[id] or 0) + 1
  if scale > 1 then
    g.plate_fresh = g.plate_fresh or {}
    g.plate_fresh[id] = true
  end
  log_cook(state, p, r)
  say(ctx, state, p, "Plated " .. r.name .. " into the pantry.", "bank")
  return true
end

function M.serve(state, p, ids, ctx)
  if type(ids) ~= "table" or #ids == 0 then return false, "empty" end
  local host = house_of(state, p)
  local recipes, scale = {}, 1
  local slow = M.data().cook_seconds or 3
  for _, id in ipairs(ids) do
    local ok, why = M.can_cook(state, p, id)
    if not ok then
      say(ctx, state, p, "The course is not ready.", "denied")
      return false, why
    end
    local r = M.recipe(id)
    recipes[#recipes + 1] = r
    local s = M.seconds(r)
    if s > slow then slow = s end
    local q = M.quality_for(state, host, r.needs, r.any)
    if q > scale then scale = q end
  end
  -- take every course only after all of them fit, so a failed course
  -- leaves the pantry alone
  local plans = {}
  for _, r in ipairs(recipes) do
    plans[#plans + 1] = M.plan_take(pan_of(host), r.needs, r.any)
  end
  -- re-check against a running pantry so two courses cannot share one item
  local shadow = {}
  for k, v in pairs(pan_of(host)) do shadow[k] = v end
  for i, r in ipairs(recipes) do
    local take, missing = M.plan_take(shadow, r.needs, r.any)
    if not take then
      say(ctx, state, p, "Missing " .. kitchen().name(missing) .. " for " .. r.name, "denied")
      return false, missing
    end
    plans[i] = take
    for _, t in ipairs(take) do shadow[t.id] = (shadow[t.id] or 0) - t.n end
  end
  for _, take in ipairs(plans) do consume(host, take) end
  p.cooking = { recipe = ids[1], courses = ids, left = slow, total = slow, galley = true, quality = scale,
                station = recipes[1].station or "stove" }
  p.panel = false
  say(ctx, state, p, string.format("Cooking %d courses...", #ids))
  return true
end

function M.finish(state, p, c, ctx)
  local ids = c.courses or { c.recipe }
  local recipes = {}
  for _, id in ipairs(ids) do
    local r = M.recipe(id)
    if r then recipes[#recipes + 1] = r end
  end
  local host = house_of(state, p)
  local people = M.company(state, host, p)
  local scale = c.quality or 1
  M.apply_meal(state, people, recipes, scale)
  for _, r in ipairs(recipes) do log_cook(state, p, r) end
  p.meals = (p.meals or 0) + 1
  local name = recipes[1] and recipes[1].name or "the meal"
  local shared = #people > 1
  local text = (recipes[1] and recipes[1].text) or ("You eat " .. name .. ".")
  if #recipes > 1 then text = string.format("A %d-course meal. %s", #recipes, text) end
  if shared then text = text .. " Shared with everyone here." end
  if scale > 1 then text = text .. " Home-grown: it lasts longer." end
  say(ctx, state, p, text, "pickup")
  return recipes[1]
end

function M.serve_plates(state, p, ids, ctx)
  local host = house_of(state, p)
  local g = pantry_of(host)
  if not g or not g.plates or #ids == 0 then
    say(ctx, state, p, "That plate is not in the pantry.", "denied")
    return false, "empty"
  end
  for _, id in ipairs(ids) do
    if (g.plates[id] or 0) < 1 then
      say(ctx, state, p, "That plate is not in the pantry.", "denied")
      return false, id
    end
  end
  local scale = 1
  local recipes = {}
  for _, id in ipairs(ids) do
    g.plates[id] = g.plates[id] - 1
    if g.plates[id] <= 0 then g.plates[id] = nil end
    if g.plate_fresh and g.plate_fresh[id] then
      scale = M.data().quality or 1.5
      g.plate_fresh[id] = nil
    end
    recipes[#recipes + 1] = M.recipe(id)
  end
  if empty_map(g.plates) then g.plates = nil end
  if g.plate_fresh and empty_map(g.plate_fresh) then g.plate_fresh = nil end
  local people = M.company(state, host, p)
  M.apply_meal(state, people, recipes, scale)
  p.meals = (p.meals or 0) + 1
  local shared = #people > 1
  say(ctx, state, p, string.format("Served %d plated course%s.%s", #ids, #ids == 1 and "" or "s",
    shared and " Shared with everyone here." or ""), "pickup")
  M.drop_if_empty(host)
  return true
end

-- ---------- the crock ----------

function M.crock_job(host, id)
  local g = pantry_of(host)
  return g and g.crocks and g.crocks[id] or nil
end

function M.crock_fraction(state, job)
  if not job then return 0 end
  local f = M.ferment(job.ferment)
  local need = (f and f.minutes) or 20
  if need <= 0 then return 1 end
  local gone = clock.minutes(state) - (job.start or 0)
  if gone < 0 then return 0 end
  if gone >= need then return 1 end
  return gone / need
end

function M.crock_ready(state, host, id)
  local job = M.crock_job(host, id)
  return job ~= nil and M.crock_fraction(state, job) >= 1
end

function M.start_crock(state, p, id, ferment_id, ctx)
  local host = house_of(state, p)
  local o = nil
  if host.decor then
    for _, pc in ipairs(host.decor.placed) do
      if pc.id == id then o = pc end
    end
  end
  local def = o and M.piece(o.kind)
  if not def or def.station ~= "crock" then
    say(ctx, state, p, "That is not a ferment crock.", "denied")
    return false, "no crock"
  end
  if M.busy(host, id) then
    say(ctx, state, p, "That crock is already working.", "denied")
    return false, "busy"
  end
  local f = M.ferment(ferment_id)
  if not f then return false, "no ferment" end
  local take, missing = M.plan_take(pan_of(host), f.needs, f.any)
  if not take then
    say(ctx, state, p, "Missing " .. kitchen().name(missing) .. " for " .. f.name, "denied")
    return false, missing
  end
  consume(host, take)
  local g = M.ensure(host)
  g.crocks = g.crocks or {}
  g.crocks[id] = { ferment = ferment_id, start = clock.minutes(state), makes = f.makes, n = f.n or 1 }
  say(ctx, state, p, f.name .. " is fermenting.")
  return true
end

function M.collect_crock(state, p, id, ctx)
  local host = house_of(state, p)
  local job = M.crock_job(host, id)
  if not job then return false, "empty" end
  if not M.crock_ready(state, host, id) then
    say(ctx, state, p, "It is not ready yet.", "denied")
    return false, "early"
  end
  kitchen().stock(host, job.makes, job.n or 1)
  host.home.pantry2.crocks[id] = nil
  if empty_map(host.home.pantry2.crocks) then host.home.pantry2.crocks = nil end
  say(ctx, state, p, string.format("The crock gives %d %s.", job.n or 1, kitchen().name(job.makes)), "bank")
  M.drop_if_empty(host)
  return true
end

-- add-annex-rooms: each fitted larder adds pantry capacity. The cap is not
-- enforced on stock() so existing pantries stay valid; tests and the larder
-- Use path read it.
M.BASE_CAP = 24
M.LARDER_CAP = 16

function M.capacity(host)
  local n = 0
  local ok, annex = pcall(require, "sim.annex")
  if ok and annex.larder_count then n = annex.larder_count(host) end
  return M.BASE_CAP + M.LARDER_CAP * n
end

function M.used(host)
  local n = 0
  local pan = pantry_of(host)
  -- the original pantry plus pantry2 plated goods live in p.pantry
  local raw = host and host.pantry
  if raw then
    for _, id in ipairs(saucer.util.sorted_keys(raw)) do n = n + (raw[id] or 0) end
  end
  return n
end

-- a house crock that does not need a placed furniture piece (the larder's bins)
function M.start_larder(state, p, id, ferment_id, ctx)
  local host = house_of(state, p)
  if M.busy(host, id) then
    say(ctx, state, p, "That crock is already working.", "denied")
    return false, "busy"
  end
  local f = M.ferment(ferment_id)
  if not f then return false, "no ferment" end
  local take, missing = M.plan_take(pan_of(host), f.needs, f.any)
  if not take then
    say(ctx, state, p, "Missing " .. kitchen().name(missing) .. " for " .. f.name, "denied")
    return false, missing
  end
  consume(host, take)
  local g = M.ensure(host)
  g.crocks = g.crocks or {}
  g.crocks[id] = { ferment = ferment_id, start = clock.minutes(state), makes = f.makes, n = f.n or 1 }
  say(ctx, state, p, f.name .. " is fermenting in the larder.")
  return true
end

-- ---------- discovery ----------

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

function M.offers(state, p)
  local out = {}
  local function add(key, id, source)
    if not id or M.claimed(p, key) or M.known(p, id) then return end
    out[#out + 1] = { key = key, id = id, source = source }
  end
  local flora_id, flora_site = require("sim.landing").flora(state, p)
  if flora_id and flora_site then
    local site = state.sector and state.sector.sites and state.sector.sites[flora_site]
    if site and site.seed then add("flora:" .. flora_site, M.offer_from(site.seed, "galley_flora"), "flora") end
  end
  local sites = state.sector and state.sector.sites or {}
  for i = 1, #sites do
    local site = sites[i]
    if site.relic and site.seed and looted_site(p, i) then
      add("relic:" .. i, M.offer_from(site.seed, "galley_relic"), "relic")
    end
    if site.city and site.seed and p.site == i then
      add("market:" .. i, M.offer_from(site.seed, "galley_market"), "market")
    end
  end
  local bar = require("sim.visit").cookbook(state, p)
  if bar then add("bar:" .. tostring(p.station and p.station.seed or 0), bar, "bar") end
  return out
end

function M.claim(state, p, key, ctx)
  if M.claimed(p, key) then return false, "already" end
  local id
  for _, o in ipairs(M.offers(state, p)) do
    if o.key == key then id = o.id end
  end
  if not id then return false, "none" end
  local g = M.ensure(p)
  g.claimed = g.claimed or {}
  g.claimed[key] = id
  M.learn(state, p, id, ctx)
  return true
end

function M.study(state, p, ctx)
  if not require("sim.books").has(p, "star_cookbook") then
    say(ctx, state, p, "The cookbook is not on the shelf.", "denied")
    return false, "no book"
  end
  for _, r in ipairs(M.learnable()) do
    if not M.known(p, r.id) then return M.learn(state, p, r.id, ctx) end
  end
  say(ctx, state, p, "The cookbook has nothing new.")
  return false, "done"
end

function M.study_row(state, p, ctx)
  if not p or not require("sim.books").has(p, "star_cookbook") then return nil end
  local any = false
  for _, r in ipairs(M.learnable()) do
    if not M.known(p, r.id) then any = true break end
  end
  if not any then return nil end
  return { text = "Study Cooking Under the Stars", act = function(st, pl) M.request(st, pl, { kind = "study" }) end }
end

-- ---------- dish requests (do not touch the posted request list) ----------

function M.request_recipes()
  local list = {}
  for _, r in ipairs(M.galley()) do list[#list + 1] = r end
  return list
end

function M.dish_rows(state, p, ti, ctx)
  local rows = {}
  local id = require("sim.requests").dish(state, ti)
  local r = id and M.recipe(id)
  if not r then return rows end
  local host = house_of(state, p)
  local g = pantry_of(host)
  local have = g and g.plates and (g.plates[id] or 0) or 0
  rows[#rows + 1] = { text = string.format("Galley dish: %s%s", r.name, have > 0 and " - deliver" or ""),
    enabled = have > 0, act = function(st, pl)
      M.request(st, pl, { kind = "dish", ti = ti })
    end }
  return rows
end

-- ---------- panel ----------

local function queue_row(text, op, enabled)
  return { text = text, enabled = enabled ~= false, act = function(st, pl) M.request(st, pl, op) end }
end

function M.extra_rows(state, p, ctx)
  local rows = {}
  local host = house_of(state, p)
  local seen = {}
  if host.decor then
    for _, o in ipairs(host.decor.placed) do
      local d = M.piece(o.kind)
      if d and not seen[d.station] then
        seen[d.station] = true
        rows[#rows + 1] = { text = d.name .. " is in the galley", enabled = false }
      end
    end
  end
  for _, r in ipairs(M.galley()) do
    if M.known(p, r.id) and M.station_ready(host, r.station or "stove") then
      local id = r.id
      local ok = M.can_cook(state, p, id)
      rows[#rows + 1] = queue_row(string.format("Cook %s", r.name), { kind = "cook", id = id }, ok)
      rows[#rows + 1] = queue_row(string.format("Plate %s", r.name), { kind = "plate", id = id }, ok)
    end
  end
  if host.decor then
    for _, o in ipairs(host.decor.placed) do
      local d = M.piece(o.kind)
      if d and d.station == "crock" then
        local id = o.id
        local job = M.crock_job(host, id)
        if job then
          local ready = M.crock_ready(state, host, id)
          local f = M.ferment(job.ferment)
          rows[#rows + 1] = queue_row(string.format("%s: %s", d.name, ready and "ready" or "fermenting"),
            { kind = "collect", id = id }, ready)
          if f then rows[#rows].text = string.format("%s (%s)", rows[#rows].text, f.name) end
        else
          for _, f in ipairs(M.ferments()) do
            local fid = f.id
            local can = M.can_make(host, f.needs, f.any)
            rows[#rows + 1] = queue_row(string.format("Start %s", f.name), { kind = "crock", id = id, ferment = fid }, can)
          end
        end
      end
    end
  end
  local g = pantry_of(host)
  if g and g.plates then
    local ids = saucer.util.sorted_keys(g.plates)
    if #ids > 0 then
      local take = {}
      for i = 1, math.min(2, #ids) do take[i] = ids[i] end
      rows[#rows + 1] = queue_row(string.format("Serve plated meal (%d)", #take), { kind = "plates", ids = take }, true)
    end
  end
  -- a two-course sitting from the first two stove dishes the cook knows
  local courses = {}
  for _, r in ipairs(M.galley()) do
    if r.station == "stove" and M.known(p, r.id) and M.can_cook(state, p, r.id) then
      courses[#courses + 1] = r.id
      if #courses == 2 then break end
    end
  end
  if #courses == 2 then
    rows[#rows + 1] = queue_row("Cook a shared two-course meal", { kind = "serve", ids = courses }, true)
  end
  for _, o in ipairs(M.offers(state, p)) do
    local key, name = o.key, (M.recipe(o.id) or {}).name or o.id
    rows[#rows + 1] = queue_row(string.format("Learn %s (%s)", name, o.source), { kind = "claim", key = key }, true)
  end
  local study = M.study_row(state, p, ctx)
  if study then rows[#rows + 1] = study end
  return rows
end

function M.use_near(state, p, ctx)
  if p.mode ~= "walk" and not p.visiting then return false end
  local host = house_of(state, p)
  local body = layout().body(p)
  if not body or not host.decor then return false end
  local deck = require("sim.avatar").deck_of(layout().of(host), body)
  body = { pos = body.pos, deck = deck }
  local piece = M.nearest(host, body)
  if not piece then return false end
  require("sim.panel").open(p, "kitchen")
  say(ctx, state, p, "The " .. (M.piece(piece.kind).name or "galley") .. ".")
  return true
end

-- what the view may draw on a placed piece. Read-only.
function M.accent(state, host, pc)
  if not state or not host or not pc then return nil end
  local d = M.piece(pc.kind)
  if not d then return nil end
  local job = M.crock_job(host, pc.id)
  if job then
    local f = M.crock_fraction(state, job)
    return { kind = "crock", tint = { 0.45 + 0.4 * f, 0.75, 0.35, 1 } }
  end
  for _, o in ipairs(state.players or {}) do
    local c = o.cooking
    if c and c.galley and (c.station == d.station) then
      return { kind = "steam", tint = { 1, 0.95, 0.8, 1 } }
    end
  end
  return nil
end

-- ---------- same-tick tie-break ----------

function M.request(state, actor, op)
  queue[#queue + 1] = { state = state, actor = actor, op = op }
end

local function op_key(state, actor, op)
  local host = house_of(state, actor)
  local hid = host and host.index or 0
  if op.kind == "crock" or op.kind == "collect" then
    return hid .. ":crock:" .. tostring(op.id)
  end
  if op.kind == "dish" then return hid .. ":dish:" .. tostring(op.ti) end
  if op.kind == "claim" then return tostring(actor.index or 0) .. ":claim:" .. tostring(op.key) end
  if op.kind == "study" or op.kind == "learn" then
    return tostring(actor.index or 0) .. ":" .. op.kind
  end
  local station = "stove"
  if op.id then
    local r = M.recipe(op.id)
    station = r and r.station or "stove"
  elseif op.ids and op.ids[1] then
    local r = M.recipe(op.ids[1])
    station = r and r.station or "stove"
  end
  return hid .. ":station:" .. station
end

local function apply_op(state, actor, op, ctx)
  if op.kind == "cook" then return M.start(state, actor, op.id, ctx) end
  if op.kind == "plate" then return M.plate(state, actor, op.id, ctx) end
  if op.kind == "serve" then return M.serve(state, actor, op.ids, ctx) end
  if op.kind == "plates" then return M.serve_plates(state, actor, op.ids, ctx) end
  if op.kind == "crock" then return M.start_crock(state, actor, op.id, op.ferment, ctx) end
  if op.kind == "collect" then return M.collect_crock(state, actor, op.id, ctx) end
  if op.kind == "claim" then return M.claim(state, actor, op.key, ctx) end
  if op.kind == "study" then return M.study(state, actor, ctx) end
  if op.kind == "learn" then return M.learn(state, actor, op.id, ctx) end
  if op.kind == "dish" then return require("sim.requests").deliver_dish(state, actor, op.ti, ctx) end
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
  if n < 1 then n = 1 end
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

return M
