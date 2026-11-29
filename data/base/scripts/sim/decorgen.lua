-- SPDX-License-Identifier: MIT
-- Decor from the trip home (OpenSpec add-decor-sources). Relic pieces and city
-- souvenirs are generated from a civ's design language. Planet souvenirs are
-- rocks, crystals and dried flora. The same seed always rebuilds the same
-- piece, so a save stores the id (source, set, seed) and never a mesh.
-- Offers are pure. Pocketing is what creates p.home.curios. Nothing here runs
-- per tick. Same-tick pockets of one offer use the loot tie-break. A docked
-- guest pockets and places into the host's store.
local data = require("lib.data")
local language = require("sim.language")
local M = {}

M.SET_NEED = 3
M.SET_BONUS = 1
M.COMFORT = 1

local queue = {}
local cache = {}

function M.reset_queue() queue = {} end
function M.reset_cache() cache = {} end

local FORMS = {
  { id = "urn", name = "urn", place = "floor", size = { 0.46, 0.46 }, h = 0.74, w = 4 },
  { id = "idol", name = "idol", place = "floor", size = { 0.42, 0.42 }, h = 0.96, w = 3 },
  { id = "lantern", name = "lantern", place = "floor", size = { 0.34, 0.34 }, h = 0.88, w = 3 },
  { id = "plaque", name = "plaque", place = "wall", size = { 0.72, 0.06 }, h = 0.58, w = 2 },
  { id = "hanging", name = "hanging", place = "wall", size = { 0.48, 0.06 }, h = 0.92, w = 2 },
}
local MOTIFS = { "banded", "pierced", "inlaid", "ribbed", "spiral", "glyph-cut" }
local FAMILIES = {
  { id = "stone", form = "rock", name = "basalt keepsake", set_name = "Stone shelf",
    color = { 0.35, 0.34, 0.36 }, accent = { 0.62, 0.48, 0.32 }, glow = 0 },
  { id = "crystal", form = "crystal", name = "amber keepsake", set_name = "Crystal shelf",
    color = { 1.0, 0.70, 0.22 }, accent = { 0.85, 0.90, 1.0 }, glow = 0.75 },
  { id = "flora", form = "frond", name = "dried frond", set_name = "Flora shelf",
    color = { 0.45, 0.62, 0.28 }, accent = { 0.72, 0.45, 0.22 }, glow = 0.15 },
}

function M.forms() return FORMS end
function M.families() return FAMILIES end

local function mats() return data.load("civs/materials.lua") end

local function round2(x) return math.floor(x * 100 + 0.5) / 100 end

local function clamp01(x)
  if x < 0 then return 0 end
  if x > 1 then return 1 end
  return x
end

local function jitter(rng, c, amt)
  local function ch(x)
    return round2(clamp01(x + rng:int(-amt, amt) / 100))
  end
  return { ch(c[1] or 0), ch(c[2] or 0), ch(c[3] or 0) }
end

local function copy_size(s)
  return { s[1], s[2] }
end

local function family_by(id)
  for _, f in ipairs(FAMILIES) do
    if f.id == id then return f end
  end
  return FAMILIES[1]
end

function M.parse(id)
  if type(id) ~= "string" then return nil end
  local source, set, seed = id:match("^dg:([a-z]+):([%w_]+):(-?%d+)$")
  if not source then return nil end
  return source, set, tonumber(seed)
end

local function cache_key(id)
  return tostring(require("sim.civs").current() or 0) .. ":" .. id
end

local function pick_form(rng)
  local w = {}
  for i, f in ipairs(FORMS) do w[i] = { f.w, f } end
  return rng:weighted(w)
end

local function pick_prim(rng, lang)
  local w = {}
  if lang and lang.primitives then
    for k, v in saucer.util.sorted_pairs(lang.primitives) do
      local n = math.floor((v or 0) * 100 + 0.5)
      if n > 0 then w[#w + 1] = { n, k } end
    end
  end
  if #w == 0 then return "box" end
  return rng:weighted(w)
end

local function language_of(civ)
  if not civ then return nil end
  if civ.language and civ.language.materials then return civ.language end
  if not civ.axes then return nil end
  local lang = language.generate(civ.generated and (require("sim.civs").current() or 0) or 0, civ)
  if civ.language then
    for k, v in pairs(civ.language) do lang[k] = v end
  end
  if civ.materials then lang.materials = civ.materials end
  return lang
end

local function pigment(id, fallback)
  local rec = id and mats()[id]
  local c = (rec and (rec.hi or rec.lo)) or fallback
  return { c[1], c[2], c[3] }
end

local function finish(def)
  def.look = def.look or "curio"
  def.comfort = M.COMFORT
  def.price = 0
  def.walk = false
  local key = cache_key(def.id)
  cache[key] = def
  return def
end

-- a civ piece. `seed` is the piece seed (already a child of the site). The
-- same seed and civ always return the same def.
function M.from_civ(seed, source, civ)
  seed = seed or 0
  source = source or "relic"
  local set = civ and civ.id or "velari"
  local id = string.format("dg:%s:%s:%d", source, set, seed)
  local hit = cache[cache_key(id)]
  if hit then return hit end
  local rng = saucer.rng.new(saucer.seed_child(seed, "piece", 1))
  local form = pick_form(rng)
  local lang = language_of(civ)
  local prim = pick_prim(rng, lang)
  local motif = MOTIFS[rng:int(1, #MOTIFS)]
  local edge = (lang and lang.edge) or "chamfer"
  local aperture = (lang and lang.aperture) or "arch"
  local sym = (lang and lang.symmetry and lang.symmetry.n) or 1
  if sym < 1 then sym = 1 end
  if sym > 7 then sym = 7 end
  local marks = rng:int(2, 5)
  local scale = 85 + rng:int(0, 30)
  local base, accent = { 0.72, 0.66, 0.55 }, { 0.45, 0.62, 0.85 }
  local glow = 0.08
  if lang and lang.materials then
    base = pigment(lang.materials.dominant and lang.materials.dominant.id, base)
    accent = pigment(lang.materials.accent and lang.materials.accent.id, accent)
    local rare = lang.materials.rare and mats()[lang.materials.rare.id]
    if rare and rare.kind == "crystal" then glow = 0.55 end
  end
  base, accent = jitter(rng, base, 6), jitter(rng, accent, 6)
  local who = civ and civ.name or set
  return finish({
    id = id, name = string.format("%s %s %s", who, motif, form.name),
    source = source, set = set, seed = seed, form = form.id,
    set_name = who .. " corner", place = form.place,
    size = copy_size(form.size), h = round2(form.h * scale / 100),
    color = base, accent = accent, prim = prim, edge = edge, aperture = aperture,
    motif = motif, sym = sym, marks = marks, glow = glow, civ = set,
  })
end

function M.keepsake(seed, family)
  seed = seed or 0
  local rng = saucer.rng.new(saucer.seed_child(seed, "piece", 1))
  local rolled = FAMILIES[rng:int(1, #FAMILIES)]
  local fam = family and family_by(family) or rolled
  local id = string.format("dg:keep:%s:%d", fam.id, seed)
  local hit = cache[cache_key(id)]
  if hit then return hit end
  local motif = MOTIFS[rng:int(1, #MOTIFS)]
  local scale = 85 + rng:int(0, 30)
  return finish({
    id = id, name = motif .. " " .. fam.name, source = "keep", set = fam.id, seed = seed,
    form = fam.form, set_name = fam.set_name, place = "floor",
    size = { 0.40, 0.40 }, h = round2(0.55 * scale / 100),
    color = jitter(rng, fam.color, 8), accent = jitter(rng, fam.accent, 8),
    prim = fam.form == "crystal" and "shard" or (fam.form == "frond" and "blob" or "box"),
    edge = "round", aperture = "arch", motif = motif, sym = 1, marks = rng:int(2, 4),
    glow = fam.glow or 0, look = "keepsake", civ = nil,
  })
end

function M.def(id)
  local source, set, seed = M.parse(id)
  if not source then return nil end
  local hit = cache[cache_key(id)]
  if hit then return hit end
  if source == "keep" then return M.keepsake(seed, set) end
  local civs = require("sim.civs")
  local civ = civs.by_id(civs.current() or 0, set) or civs.get(civs.current() or 0, 1)
  return M.from_civ(seed, source, civ)
end

function M.signature(def)
  if not def then return "" end
  local c = def.color or { 0, 0, 0 }
  return string.format("%s|%s|%s|%s|%s|%d|%d|%d|%d|%d",
    def.form or "", def.prim or "", def.edge or "", def.aperture or "", def.motif or "",
    math.floor((c[1] or 0) * 100 + 0.5), math.floor((c[2] or 0) * 100 + 0.5),
    math.floor((c[3] or 0) * 100 + 0.5), math.floor((def.h or 0) * 100 + 0.5), def.marks or 0)
end

local function civ_of(site)
  local civs = require("sim.civs")
  local seed = civs.current() or 0
  if site and site.relic_civ then return civs.vyrr() end
  local idx = site and site.civ or 1
  return civs.get(seed, idx) or civs.get(seed, 1)
end

function M.relic_piece(site)
  if not site or not site.relic or not site.seed then return nil end
  local seed = saucer.seed_child(site.seed, "relic_decor", 1)
  return M.from_civ(seed, "relic", civ_of(site))
end

function M.stall_piece(site)
  if not site or not site.city or not site.seed then return nil end
  local seed = saucer.seed_child(site.seed, "stall", 1)
  return M.from_civ(seed, "stall", civ_of(site))
end

function M.planet_piece(site)
  if not site or not site.city or not site.seed then return nil end
  local seed = saucer.seed_child(site.seed, "keepsake", 1)
  return M.keepsake(seed)
end

-- where a city's souvenir stall stands: on the street in front of the market
-- district (a lot is 128 m, the street beside it is wide). View only.
function M.stall_at(site, ruin)
  if not site or not ruin or not ruin.city or not ruin.city.districts then return nil end
  local market, port
  for _, d in ipairs(ruin.city.districts) do
    if d.kind == "market" or d.role == "market" then market = market or d end
    if ruin.city.port and d.id == ruin.city.port then port = d end
  end
  local d = market or port or ruin.city.districts[1]
  if not d or not d.pos then return nil end
  local pos = { d.pos[1], d.pos[2] + 0.4, d.pos[3] - 72 }
  local yaw = saucer.math.atan2(0, -1)
  return { pos = pos, yaw = yaw, district = d.id }
end

function M.stall_parts(piece)
  if not piece then return {} end
  local kit = require("lib.meshkit")
  local P = kit.part
  local c = piece.color or { 0.8, 0.55, 0.25 }
  local a = piece.accent or { 0.95, 0.8, 0.4 }
  local cloth = { math.min(1, c[1] + 0.25), math.min(1, c[2] * 0.55), math.min(1, c[3] * 0.4) }
  local wood = { 0.55, 0.36, 0.2 }
  local out = {
    P("box", { min = { -2.4, 0, -1.3 }, max = { 2.4, 0.16, 1.3 }, color = wood, emissive = 0.15 }),
    P("box", { min = { -2.2, 0.16, -1.0 }, max = { 2.2, 1.25, 0.85 }, color = c, emissive = 0.35 }),
    P("box", { min = { -2.3, 1.2, -1.05 }, max = { 2.3, 1.38, 1.0 }, color = a, emissive = 0.7 }),
    P("cylinder", { c = { -2.15, 0, -1.0 }, r = 0.1, h = 3.3, seg = 6, color = wood, emissive = 0.1 }),
    P("cylinder", { c = { 2.15, 0, -1.0 }, r = 0.1, h = 3.3, seg = 6, color = wood, emissive = 0.1 }),
    P("box", { min = { -2.5, 3.05, -1.5 }, max = { 2.5, 3.35, 1.15 }, color = cloth, emissive = 0.85 }),
    P("box", { min = { -1.3, 3.35, -0.2 }, max = { 1.3, 4.15, 0.08 }, color = a, emissive = 1 }),
  }
  for i = 0, 2 do
    local x = -1.2 + i * 1.2
    out[#out + 1] = P("box", { min = { x - 0.22, 1.38, -0.22 }, max = { x + 0.22, 1.9, 0.22 }, color = i == 1 and a or c,
      emissive = 0.8 })
  end
  return out
end

-- ---------- pocketing (lazy p.home.curios) ----------

local function say(ctx, state, p, text, sound)
  if not ctx then return end
  if text then ctx.msg(state, p, text) end
  if sound then ctx.fx(state, p, sound) end
end

local function house_of(state, p)
  return require("sim.layout").house(state, p)
end

local function box_of(host)
  return host and host.home and host.home.curios or nil
end

function M.claimed(host, key)
  local box = box_of(host)
  return box and box.claimed and box.claimed[key] or false
end

local function ensure(host)
  host.home = host.home or {}
  host.home.curios = host.home.curios or { claimed = {} }
  host.home.curios.claimed = host.home.curios.claimed or {}
  return host.home.curios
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

function M.offers(state, p)
  local host = house_of(state, p)
  local out = {}
  local function add(key, piece, source)
    if not piece or M.claimed(host, key) then return end
    out[#out + 1] = { key = key, piece = piece, source = source }
  end
  local keep, keep_site = require("sim.landing").souvenir(state, p)
  if keep then add("decor:keep:" .. tostring(keep_site), keep, "keep") end
  local sites = state.sector and state.sector.sites or {}
  for i = 1, #sites do
    local site = sites[i]
    if site.relic and looted_site(p, i) then
      add("decor:relic:" .. i, require("sim.relicloot").decor(site), "relic")
    end
    if site.city and p.site == i then
      add("decor:stall:" .. i, require("sim.cities").souvenir(site), "stall")
    end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

function M.claim(state, p, key, ctx)
  local host = house_of(state, p)
  if M.claimed(host, key) then
    say(ctx, state, p, "You already pocketed that.")
    return false, "already"
  end
  local piece
  for _, o in ipairs(M.offers(state, p)) do
    if o.key == key then piece = o.piece end
  end
  if not piece then return false, "none" end
  local box = ensure(host)
  box.claimed[key] = piece.id
  require("sim.decor").buy_furniture(host, piece.id)
  say(ctx, state, p, "Pocketed a " .. piece.name .. ".", "bank")
  return true
end

function M.request(state, actor, op)
  queue[#queue + 1] = { state = state, actor = actor, op = op }
end

local function op_key(state, actor, op)
  local host = house_of(state, actor)
  local hid = host and host.index or 0
  if op.kind == "claim" then return hid .. ":claim:" .. tostring(op.key) end
  return hid .. ":" .. tostring(op.kind)
end

local function apply_op(state, actor, op, ctx)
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

-- ---------- sets (comfort, not a new multiplier) ----------

function M.room_of(p, deck, x, z)
  local L = require("sim.layout").of(p)
  for _, r in ipairs(L.rooms or {}) do
    local b = r.box
    if r.deck == deck and b and x >= b[1] and x <= b[3] and z >= b[2] and z <= b[4] then
      return r.name
    end
  end
  return "deck" .. tostring(deck)
end

function M.sets(state, p)
  local D = p and p.decor
  if not D then return {} end
  local counts, order = {}, {}
  for _, o in ipairs(D.placed or {}) do
    local def = require("sim.decor").furniture(o.kind)
    if def and def.source and def.set then
      local room = M.room_of(p, o.deck, o.x, o.z)
      local key = def.set .. "\0" .. room
      local g = counts[key]
      if not g then
        g = { set = def.set, room = room, n = 0, name = def.set_name or (def.set .. " corner") }
        counts[key] = g
        order[#order + 1] = key
      end
      g.n = g.n + 1
    end
  end
  table.sort(order)
  local out = {}
  for _, key in ipairs(order) do
    local g = counts[key]
    if g.n >= M.SET_NEED then
      out[#out + 1] = { set = g.set, room = g.room, n = g.n, name = g.name, bonus = M.SET_BONUS }
    end
  end
  return out
end

function M.add_sets(state, p, add)
  for _, s in ipairs(M.sets(state, p)) do
    add("set:" .. s.set .. ":" .. s.room, s.bonus)
  end
end

function M.planner_bits(state, actor, ctx)
  local host = house_of(state, actor)
  local sets, rest = {}, {}
  for _, s in ipairs(M.sets(state, host)) do
    sets[#sets + 1] = { text = string.format("%s (+%d comfort)", s.name, s.bonus), enabled = false }
  end
  local D = require("sim.decor").view(host)
  local ids = {}
  for id, n in pairs(D.store or {}) do
    if n > 0 and M.parse(id) then ids[#ids + 1] = id end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local def = M.def(id)
    local kind = id
    rest[#rest + 1] = { text = string.format("Place %s (%d)", def and def.name or id, D.store[id]),
      act = function(st, pl)
        if require("sim.homeedit").start_store(st, pl, kind, ctx) then require("sim.panel").close(pl) end
      end }
  end
  for _, o in ipairs(M.offers(state, actor)) do
    local word = o.source == "relic" and "relic" or (o.source == "keep" and "landing" or "stall")
    local key = o.key
    rest[#rest + 1] = { text = string.format("Pocket %s (%s)", o.piece.name, word),
      act = function(st, pl) M.request(st, pl, { kind = "claim", key = key }) end }
  end
  return { sets = sets, rest = rest }
end

return M
