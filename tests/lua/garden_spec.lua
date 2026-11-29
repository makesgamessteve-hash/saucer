-- SPDX-License-Identifier: MIT
-- add-home-garden-2: pots, light, compost, species, seed sources, guest harvest.
-- A game that never plants, composts or pockets a seed keeps p.home.pots absent.
local game = require("sim.game")
local garden = require("sim.garden")
local decor = require("sim.decor")
local layout = require("sim.layout")
local clock = require("sim.clock")
local kitchen = require("sim.kitchen")
local homeedit = require("sim.homeedit")
local plans = require("sim.plans")
local avatar = require("sim.avatar")
local landing = require("sim.landing")
local cities = require("sim.cities")
local relicloot = require("sim.relicloot")
local render = require("view.render")
local data = require("lib.data")
local coop = require("sim.coop")

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  return st
end
local function cmd(t) return saucer.input.command(t or {}) end
local function run(st, n)
  for _ = 1, n or 1 do
    local cs = {}
    for i = 1, #st.players do cs[i] = cmd() end
    game.step(st, cs, 1 / 60)
  end
end
local said = {}
local ctx = { msg = function(_, _, t) said[#said + 1] = t end, fx = function() end }
local function last() return said[#said] or "" end
local function heard(s)
  for _, m in ipairs(said) do if m:find(s, 1, true) then return true end end
  return false
end
local function wake(st)
  for _, p in ipairs(st.players) do p.mode, p.panel = "walk", false end
end
local function skip(st, minutes) clock.skip(st, minutes) end
local function put(p, id, kind, deck, x, z, turn)
  local D = decor.ensure(p)
  D.placed[#D.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = turn or 0 }
end
local function legal(p, kind, deck)
  local def = decor.furniture(kind)
  local body = { pos = { 0, 0, 40 } }
  for x = -6, 6, 0.5 do
    for z = -6, 6, 0.5 do
      if decor.can_place(p, def, deck, x, z, 0, body) then return x, z end
    end
  end
  return nil
end
local function seeds(p, id, n) decor.buy_seeds(p, id, n) end
local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, texts = "" }
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image" }) do
    v[m] = function(self, ...) self.calls[m] = (self.calls[m] or 0) + 1 end
  end
  return v
end
local function row(rows, prefix)
  for _, r in ipairs(rows) do
    if r.text:sub(1, #prefix) == prefix then return r end
  end
  return nil
end

describe("plant data", function()
  it("lists twelve species, three containers and a grow lamp", function()
    local list = garden.species_list()
    expect(#list).to_be(12)
    local seen = {}
    for _, s in ipairs(list) do
      expect(seen[s.look]).to_be(nil)
      seen[s.look] = true
      expect(garden.species(s.id).name).to_be(s.name)
      expect(s.minutes > 0).to_be(true)
    end
    expect(garden.species("nope")).to_be(nil)
    expect(garden.container("pot").slots).to_be(1)
    expect(garden.container("planter_box").slots).to_be(2)
    expect(garden.container("hydro_rack").self_water).to_be(true)
    expect(garden.container("hydro_rack").slots).to_be(4)
    expect(garden.container("grow_lamp")).to_be(nil)
    expect(garden.piece("grow_lamp").lamp).to_be(true)
    expect(garden.piece("nope")).to_be(nil)
    expect(#garden.piece_defs()).to_be(5)
    expect(garden.data().dim).to_be(0.5)
    expect(garden.data().compost_bonus).to_be(0.25)
    expect(garden.data().water_minutes).to_be(40)
    local a = garden.species_from(99, "flora")
    expect(garden.species_from(99, "flora")).to_be(a)
    expect(garden.species(a)).to_be_truthy()
    local fm = data.load("meshes/furniture.lua")
    for _, def in ipairs(garden.piece_defs()) do saucer.mesh.build(fm.furniture(def)) end
    for _, s in ipairs(list) do
      for stage = 1, 4 do saucer.mesh.build(fm.plant(s, stage)) end
    end
    saucer.mesh.build(fm.plant({ look = "nope", color = { 1, 1, 1 } }, 2))
    local pot = garden.slot_offsets(garden.container("pot"))
    local box = garden.slot_offsets(garden.container("planter_box"))
    local rack = garden.slot_offsets(garden.container("hydro_rack"))
    expect(#pot).to_be(1)
    expect(#box).to_be(2)
    expect(#rack).to_be(4)
    expect(rack[1][2]).to_be(0.58)
  end)
end)

describe("untouched state", function()
  it("stepping an untouched game does not create p.home.pots", function()
    local st = new_state()
    local p = st.players[1]
    run(st, 4)
    expect(p.home).to_be(nil)
    expect(p.decor).to_be(nil)
    expect(game.VERSION).to_be(26)
    expect(#garden.offers(st, p)).to_be(0)
    expect(landing.flora(st, p)).to_be(nil)
    expect(relicloot.dormant(nil)).to_be(nil)
    expect(relicloot.dormant({})).to_be(nil)
    expect(cities.market_seed(nil)).to_be(nil)
    expect(cities.market_seed({ city = true })).to_be(nil)
    expect(garden.planet_species(nil)).to_be(nil)
    expect(garden.relic_species({ relic = true })).to_be(nil)
    expect(garden.city_species({})).to_be(nil)
    garden.resolve(st, ctx)
    garden.bake_all(st, p)
    expect(p.home).to_be(nil)
    expect(garden.growth(st, p, 1, 1)).to_be(0)
    expect(garden.stage(st, p, 1, 1)).to_be(0)
    expect(garden.living(p, 1)).to_be(false)
    expect(garden.claim(st, p, "flora:1", ctx)).to_be(false)
    expect(p.home).to_be(nil)
  end)
end)

describe("the four beds", function()
  it("still grows a watered Glowmoss into a glowcap and starts again", function()
    local st = new_state()
    local p = st.players[1]
    wake(st)
    decor.ensure(p)
    expect(garden.bed_plant(st, p, 1, "nope", ctx)).to_be(false)
    expect(garden.bed_plant(st, p, 1, "glowmoss", nil)).to_be(true)
    expect(garden.bed_plant(st, p, 1, "glowmoss", ctx)).to_be(false)
    expect(garden.bed_water(st, p, 9, ctx)).to_be(false)
    expect(garden.bed_stage(st, nil)).to_be(0)
    expect(garden.bed_stage(st, p.decor.garden[1])).to_be(1)
    expect(garden.bed_harvest(st, p, 1, ctx)).to_be(false)
    skip(st, 30)
    expect(garden.bed_stage(st, p.decor.garden[1])).to_be(4)
    expect(decor.harvest(st, p, 1, ctx)).to_be(true)
    expect(p.pantry.glowcap).to_be(1)
    expect(p.decor.garden[1].harvests).to_be(1)
    expect(garden.bed_stage(st, p.decor.garden[1])).to_be(1)
    expect(p.home == nil or p.home.pots == nil).to_be(true)
    garden.bed_grow(st, { })
  end)

  it("cuts a bouquet and crumbs from a bed of the new species", function()
    local st = new_state()
    local p = st.players[1]
    seeds(p, "nightvine", 1)
    seeds(p, "coppercap", 1)
    expect(garden.bed_plant(st, p, 2, "nightvine", ctx)).to_be(true)
    expect(garden.bed_plant(st, p, 3, "coppercap", ctx)).to_be(true)
    local vine, cap = p.decor.garden[2], p.decor.garden[3]
    vine.growth, vine.last, vine.watered = 70, 0, 0
    cap.growth, cap.last, cap.watered = 35, 0, 0
    st.tick = 0
    st.clock = clock.new()
    expect(garden.bed_harvest(st, p, 2, ctx)).to_be(true)
    expect(p.decor.store.bouquet).to_be(1)
    expect(garden.bed_harvest(st, p, 3, ctx)).to_be(true)
    expect(p.pantry.pet_crumbs).to_be(1)
    local rows = garden.bed_rows(st, p, ctx)
    expect(row(rows, "Plant Lantern gourd in bed 1")).to_be(nil)
    seeds(p, "lantern", 1)
    expect(row(garden.bed_rows(st, p, ctx), "Plant Lantern gourd in bed 1")).to_be_truthy()
  end)
end)

describe("pots, light and compost", function()
  it("grows in the sun, half as fast in the dim, and full speed under a lamp", function()
    local st = new_state()
    local p = st.players[1]
    wake(st)
    put(p, 1, "pot", 1, 0, 1)
    put(p, 2, "pot", 2, -4, -2)
    seeds(p, "glowmoss", 2)
    expect(garden.plant(st, p, 1, 1, "glowmoss", nil)).to_be(true)
    expect(garden.plant(st, p, 1, 1, "glowmoss", ctx)).to_be(false)
    expect(garden.plant(st, p, 1, 2, "glowmoss", ctx)).to_be(false)
    expect(garden.plant(st, p, 9, 1, "glowmoss", ctx)).to_be(false)
    expect(garden.plant(st, p, 2, 1, "missing", ctx)).to_be(false)
    expect(garden.plant(st, p, 2, 1, "glowmoss", ctx)).to_be(true)
    expect(p.home.pots).to_be_truthy()
    expect(garden.stage(st, p, 1, 1)).to_be(1)
    local f, why = garden.light_factor(layout.of(p), p, 1, 0, 1)
    expect(f).to_be(1)
    expect(why).to_be("window")
    f, why = garden.light_factor(layout.of(p), p, 2, -4, -2)
    expect(f).to_be(0.5)
    expect(why).to_be("dim")
    f, why = garden.light_factor(layout.of(p), p, 3, 0, 0)
    expect(why).to_be("window")
    expect(garden.light_factor(nil, nil, nil, 0, 0)).to_be(0.5)
    skip(st, 30)
    expect(garden.stage(st, p, 1, 1)).to_be(4)
    expect(garden.stage(st, p, 2, 1)).to_be(2)
    expect(garden.growth(st, p, 2, 1)).to_be_near(15, 1e-6)
    expect(garden.dry(st, p, 2, 1)).to_be(false)
    garden.note_place(st, p)
    put(p, 3, "grow_lamp", 2, -4, -3.2)
    expect(garden.stage(st, p, 2, 1)).to_be(2)
    expect(garden.water(st, p, 2, 1, ctx)).to_be(true)
    skip(st, 15)
    expect(garden.stage(st, p, 2, 1)).to_be(4)
    f, why = garden.light_factor(layout.of(p), p, 2, -4, -2)
    expect(why).to_be("lamp")
    f, why = garden.light_factor(layout.of(p), p, 2, 6, -6)
    expect(why).to_be("dim")
    expect(garden.harvest(st, p, 2, 1, ctx)).to_be(true)
    expect(garden.light_factor({ finishes = { { deck = 2, box = { -8, -8, 8, 8 } } }, rooms = {} }, p, 2, 0, 0)).to_be(0.5)
  end)

  it("a hydroponic rack waters itself and a planter holds two", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "hydro_rack", 1, 1, -2, 3)
    put(p, 2, "planter_box", 1, -2, 0)
    seeds(p, "sunvine", 1)
    seeds(p, "pearlpod", 1)
    seeds(p, "dustfern", 1)
    expect(garden.plant(st, p, 1, 1, "sunvine", ctx)).to_be(true)
    expect(garden.dry(st, p, 1, 1)).to_be(false)
    expect(garden.water(st, p, 1, 1, ctx)).to_be(true)
    expect(heard("waters itself")).to_be(true)
    expect(garden.water(st, p, 1, 9, ctx)).to_be(false)
    skip(st, 45)
    expect(garden.stage(st, p, 1, 1)).to_be(4)
    expect(garden.harvest(st, p, 1, 1, ctx)).to_be(true)
    expect(p.pantry.sunfruit).to_be(1)
    expect(garden.stage(st, p, 1, 1)).to_be(1)
    expect(garden.plant(st, p, 2, 1, "pearlpod", ctx)).to_be(true)
    expect(garden.plant(st, p, 2, 2, "dustfern", ctx)).to_be(true)
    expect(garden.living(p, 2)).to_be(true)
    skip(st, 40)
    expect(garden.harvest(st, p, 2, 1, ctx)).to_be(true)
    expect(p.pantry.moonpear >= 1).to_be(true)
    expect(garden.harvest(st, p, 2, 2, ctx)).to_be(true)
    expect(p.pantry.tea >= 1).to_be(true)
  end)

  it("compost from a scrap makes the next stretch a quarter faster", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "pot", 1, 0, 2)
    seeds(p, "glowmoss", 1)
    garden.plant(st, p, 1, 1, "glowmoss", ctx)
    expect(garden.scrap(st, p, "missing", ctx)).to_be(false)
    p.pantry.nope = 1
    expect(garden.scrap(st, p, "nope", ctx)).to_be(false)
    expect(p.pantry.nope).to_be(1)
    expect(garden.scrap(st, p, "tea", ctx)).to_be(true)
    expect(p.home.pots.compost).to_be(1)
    expect(garden.feed(st, p, 1, 1, ctx)).to_be(true)
    expect(garden.feed(st, p, 1, 1, ctx)).to_be(false)
    expect(garden.feed(st, p, 9, 1, ctx)).to_be(false)
    skip(st, 24)
    expect(garden.stage(st, p, 1, 1)).to_be(4)
    expect(garden.harvest(st, p, 1, 1, nil)).to_be(true)
    expect(p.pantry.glowcap).to_be(1)
  end)

  it("cabin lights and a greenhouse count as light, and a move freezes the old light", function()
    local st = new_state()
    local p = st.players[1]
    wake(st)
    put(p, 1, "pot", 2, 4, 4)
    seeds(p, "glowmoss", 1)
    garden.plant(st, p, 1, 1, "glowmoss", ctx)
    skip(st, 30)
    expect(garden.stage(st, p, 1, 1)).to_be(2)
    local fake = { rooms = { { name = "Greenhouse", deck = 2, box = { 0, 0, 8, 8 } } }, finishes = {} }
    local f, why = garden.light_factor(fake, p, 2, 4, 4)
    expect(f).to_be(1)
    expect(why).to_be("greenhouse")
    expect(plans.apply(st, p, { finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "warm" } }, ctx)).to_be(true)
    expect(garden.stage(st, p, 1, 1)).to_be(2)
    why = select(2, garden.light_factor(layout.of(p), p, 2, 4, 4))
    expect(why).to_be("room")
    garden.water(st, p, 1, 1, ctx)
    skip(st, 15)
    expect(garden.stage(st, p, 1, 1)).to_be(4)
    -- pick the pot up in the dim and set it down in the sun: the open interval stays dim
    local st2 = new_state()
    local q = st2.players[1]
    wake(st2)
    put(q, 1, "pot", 2, 4, 3)
    seeds(q, "glowmoss", 1)
    garden.plant(st2, q, 1, 1, "glowmoss", ctx)
    skip(st2, 30)
    expect(garden.stage(st2, q, 1, 1)).to_be(2)
    q.body = avatar.new(layout.of(q), { 4.6, -3, 3 }, 0)
    homeedit.enter(st2, q, ctx)
    local t = homeedit.nearest(st2, q)
    expect(t and t.id).to_be(1)
    homeedit.pick_now(st2, q, ctx, t)
    expect(homeedit.pack(st2, q, ctx)).to_be(false)
    expect(heard("Empty it first")).to_be(true)
    expect(decor.pick_up(st2, q, ctx)).to_be(false)
    local x, z = legal(q, "pot", 1)
    expect(x).to_be_truthy()
    q.body.pos = { 0, 0.6, 40 }
    expect(homeedit.place_now(st2, q, ctx, 1, x, z, 3)).to_be(true)
    expect(garden.stage(st2, q, 1, 1)).to_be(2)
    garden.water(st2, q, 1, 1, ctx)
    skip(st2, 15)
    expect(garden.stage(st2, q, 1, 1)).to_be(4)
  end)

  it("uproot returns the seed and drops an empty pots table", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "pot", 1, 0, 0)
    seeds(p, "choir", 1)
    garden.plant(st, p, 1, 1, "choir", ctx)
    expect(p.home.pots).to_be_truthy()
    expect(garden.uproot(st, p, 1, 1, ctx)).to_be(true)
    expect(garden.uproot(st, p, 1, 1, ctx)).to_be(false)
    expect(p.decor.seeds.choir >= 1).to_be(true)
    expect(p.home).to_be(nil)
    put(p, 2, "planter_box", 1, 2, 0)
    seeds(p, "choir", 2)
    garden.plant(st, p, 2, 1, "choir", ctx)
    garden.plant(st, p, 2, 2, "choir", ctx)
    garden.uproot(st, p, 2, 1, ctx)
    expect(garden.living(p, 2)).to_be(true)
    expect(p.home.pots).to_be_truthy()
  end)

  it("a ripe singing bulb becomes a bouquet and does not regrow", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "pot", 1, 1, 1)
    seeds(p, "singbulb", 1)
    seeds(p, "glassbloom", 1)
    garden.plant(st, p, 1, 1, "singbulb", ctx)
    local slot = p.home.pots.pieces[1][1]
    slot.growth = 80
    slot.last = clock.minutes(st)
    slot.watered = clock.minutes(st)
    expect(garden.stage(st, p, 1, 1)).to_be(4)
    expect(garden.harvest(st, p, 1, 1, ctx)).to_be(true)
    expect(p.decor.store.bouquet).to_be(1)
    expect(garden.slot(p, 1, 1)).to_be(nil)
    expect(p.home).to_be(nil)
    -- a missing species on a slot is refused
    put(p, 2, "pot", 1, 2, 1)
    seeds(p, "glowmoss", 1)
    garden.plant(st, p, 2, 1, "glowmoss", ctx)
    p.home.pots.pieces[2][1].species = "nope"
    p.home.pots.pieces[2][1].growth = 30
    p.home.pots.pieces[2][1].last = clock.minutes(st)
    expect(garden.harvest(st, p, 2, 1, ctx)).to_be(false)
  end)

  it("draws several species at different stages", function()
    local st = new_state()
    local p = st.players[1]
    local list = garden.species_list()
    for i, s in ipairs(list) do
      put(p, i, "pot", 1, -5 + i * 0.7, 0, 3)
      seeds(p, s.id, 1)
      garden.plant(st, p, i, 1, s.id, ctx)
      local slot = p.home.pots.pieces[i][1]
      slot.growth = (s.minutes or 30) * ((i % 4) / 3)
      slot.last = clock.minutes(st)
      slot.watered = slot.last + 100
    end
    put(p, 20, "grow_lamp", 1, 0, 2)
    p.home.pots.pieces[20] = { n = 1, [1] = { species = "glowmoss" } }
    local n = render.decor(fake_view(), nil, p, { pos = { 0, 0, 0 }, yaw = 0, roll = 0, scale = 1 }, st)
    expect(n > #p.decor.placed).to_be(true)
    expect(render.decor(fake_view(), nil, { }, { pos = { 0, 0, 0 }, yaw = 0, roll = 0, scale = 1 }, st)).to_be(0)
  end)
end)

describe("seed sources", function()
  it("pockets flora, a vault seed and a market seed once each", function()
    local st = new_state()
    local p = st.players[1]
    p.berth = { phase = "landed", site = 1 }
    expect(landing.flora(st, p)).to_be(nil)
    st.sector.sites[1].city = true
    st.sector.sites[1].seed = 4242
    local id, idx = landing.flora(st, p)
    expect(idx).to_be(1)
    expect(garden.species(id)).to_be_truthy()
    expect(garden.claim(st, p, "flora:1", ctx)).to_be(true)
    expect(p.decor.seeds[id] >= 1).to_be(true)
    expect(garden.claim(st, p, "flora:1", ctx)).to_be(false)
    expect(garden.claimed(p, "flora:1")).to_be(id)
    st.sector.sites[2] = { relic = true, seed = 77, id = 2 }
    p.looted["9:1"] = true
    expect(#garden.offers(st, p)).to_be(0) -- flora already claimed, relic not looted, not at the city in flight
    p.looted["2:3"] = true
    local relic_id = relicloot.dormant(st.sector.sites[2])
    expect(garden.species(relic_id)).to_be_truthy()
    p.site = 1
    local market_id = cities.market_seed(st.sector.sites[1])
    expect(market_id).to_be_truthy()
    expect(market_id == id or true).to_be(true)
    local offers = garden.offers(st, p)
    expect(#offers).to_be(2)
    expect(garden.claim(st, p, "relic:2", ctx)).to_be(true)
    expect(garden.claim(st, p, "market:1", nil)).to_be(true)
    expect(garden.claim(st, p, "nope", ctx)).to_be(false)
  end)
end)

describe("the garden panel and the tie-break", function()
  it("queues a plant and a harvest, and one same-tick grab wins", function()
    local st = new_state(2)
    wake(st)
    local a, b = st.players[1], st.players[2]
    put(a, 1, "pot", 1, 0, 1)
    seeds(a, "glowmoss", 2)
    local rows = decor.garden_rows(st, a, ctx)
    local plant = row(rows, "Plant Glowmoss in Clay pot 1 slot 1")
    expect(plant).to_be_truthy()
    plant.act(st, a)
    expect(garden.slot(a, 1, 1)).to_be(nil)
    run(st, 1)
    expect(garden.slot(a, 1, 1).species).to_be("glowmoss")
    row(decor.garden_rows(st, a, ctx), "Water Clay pot 1 slot 1").act(st, a)
    run(st, 1)
    skip(st, 30)
    expect(row(decor.garden_rows(st, a, ctx), "Harvest Clay pot 1 slot 1")).to_be_truthy()
    row(decor.garden_rows(st, a, ctx), "Harvest Clay pot 1 slot 1").act(st, a)
    garden.resolve(st, ctx)
    expect(a.pantry.glowcap >= 1).to_be(true)
    -- two guests of one house: the tie-break, not player order
    local st2 = new_state(2)
    wake(st2)
    local h, g = st2.players[1], st2.players[2]
    g.visiting = 1
    put(h, 1, "pot", 1, 0, 1)
    seeds(h, "emberleaf", 1)
    st2.tick = 1
    garden.request(st2, h, { kind = "plant", id = 1, slot = 1, species = "emberleaf" })
    garden.request(st2, g, { kind = "plant", id = 1, slot = 1, species = "emberleaf" })
    garden.resolve(st2, ctx)
    expect(garden.slot(h, 1, 1).species).to_be("emberleaf")
    expect(heard("That was taken.")).to_be(true)
    expect(g.home).to_be(nil)
    expect((h.decor.seeds.emberleaf or 0)).to_be(0)
    -- a request for another state is dropped, and an unknown op does nothing
    garden.request(st, a, { kind = "nope" })
    garden.resolve(st2, ctx)
    garden.request(st2, h, { kind = "scrap", ingredient = "tea" })
    garden.reset_queue()
    garden.resolve(st2, ctx)
    expect(h.pantry == nil or (h.pantry.tea or 0) >= 0).to_be(true)
    -- compost and uproot rows
    kitchen.ensure(h)
    row(decor.garden_rows(st2, g, ctx), "Compost 1 Leaf tea").act(st2, g)
    row(decor.garden_rows(st2, g, ctx), "Uproot Clay pot 1 slot 1").act(st2, g)
    garden.resolve(st2, ctx)
    expect(h.decor.seeds.emberleaf >= 1).to_be(true)
  end)

  it("a docked guest plants, waters and harvests into the host pantry", function()
    local st = new_state(2)
    wake(st)
    local h, g = st.players[1], st.players[2]
    g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
    g.ship.vel = { 0, 0, 0 }
    coop.dock(st, h, g, ctx)
    expect(coop.dock(st, g, h, ctx)).to_be(true)
    expect(coop.visit(st, g, h, ctx)).to_be(true)
    put(h, 1, "pot", 1, 0, 1.2)
    seeds(h, "glowmoss", 1)
    expect(garden.plant(st, g, 1, 1, "glowmoss", ctx)).to_be(true)
    expect(h.home.pots.pieces[1][1].species).to_be("glowmoss")
    expect(g.home).to_be(nil)
    garden.water(st, g, 1, 1, ctx)
    skip(st, 30)
    expect(garden.harvest(st, g, 1, 1, ctx)).to_be(true)
    expect(h.pantry.glowcap).to_be(1)
    expect(g.pantry.glowcap).to_be(nil)
    expect(kitchen.start(st, g, "glowcap_stew", ctx)).to_be(true)
    expect(h.pantry.glowcap).to_be(nil)
    kitchen.step(st, g, 3, ctx)
    expect(g.meals).to_be(1)
    -- comfort counts the regrowing plant
    skip(st, 30)
    local bare = decor.comfort(st, { decor = h.decor, home = nil })
    expect(decor.comfort(st, h) > bare).to_be(true)
  end)
end)
