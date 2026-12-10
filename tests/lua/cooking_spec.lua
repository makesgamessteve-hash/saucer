-- SPDX-License-Identifier: MIT
-- add-galley-2: learned recipes, oven, grill, ferment crock, home-grown
-- quality, shared meals, guest cooking on the host pantry. A game that never
-- uses the galley does not create p.home.pantry2. VERSION stays 25.
local game = require("sim.game")
local cooking = require("sim.cooking")
local kitchen = require("sim.kitchen")
local buffs = require("sim.buffs")
local books = require("sim.books")
local clock = require("sim.clock")
local decor = require("sim.decor")
local layout = require("sim.layout")
local home = require("sim.home")
local homeedit = require("sim.homeedit")
local requests = require("sim.requests")
local visit = require("sim.visit")
local coop = require("sim.coop")
local avatar = require("sim.avatar")
local render = require("view.render")
local data = require("lib.data")

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  for _, p in ipairs(st.players) do p.mode, p.panel = "walk", false end
  return st
end
local function cmd(t) return saucer.input.command(t or {}) end
local function run(st, c, n)
  for _ = 1, n or 1 do
    local cs = {}
    for i = 1, #st.players do cs[i] = c or cmd() end
    game.step(st, cs, 1 / 60)
  end
end
local said = {}
local ctx = { msg = function(_, _, t) said[#said + 1] = t end, fx = function() end }
local function heard(s)
  for _, m in ipairs(said) do if m:find(s, 1, true) then return true end end
  return false
end
local function row(rows, prefix)
  for _, r in ipairs(rows) do
    if r.text:find(prefix, 1, true) then return r end
  end
  return nil
end
local function put(p, id, kind, deck, x, z)
  local D = decor.ensure(p)
  D.placed[#D.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = 0 }
end
local function stock(p, id, n) kitchen.stock(p, id, n or 1) end
local function learn(st, p, id)
  if cooking.known(p, id) then return end
  expect(cooking.learn(st, p, id, ctx)).to_be(true)
end

describe("galley data", function()
  it("lists twenty ingredients, twenty-five recipes and three stations", function()
    local d = cooking.data()
    expect(#d.ingredients).to_be(20)
    expect(#d.recipes + #d.galley).to_be(25)
    expect(#cooking.stations()).to_be(3)
    expect(#cooking.ferments()).to_be(3)
    expect(#cooking.civ_recipes()).to_be(4)
    expect(cooking.recipe("snack").learn).to_be(nil)
    expect(cooking.recipe("pear_salad").learn).to_be(true)
    expect(cooking.recipe("nope")).to_be(nil)
    expect(cooking.ferment("pickles").makes).to_be("pickle")
    expect(cooking.ferment("nope")).to_be(nil)
    expect(cooking.station_def("oven").seconds).to_be(8)
    expect(cooking.piece("grill").station).to_be("grill")
    expect(cooking.piece("nope")).to_be(nil)
    expect(cooking.has_tag("sunfruit", "fruit")).to_be(true)
    expect(cooking.has_tag("noodles", "fruit")).to_be(false)
    expect(#cooking.tagged("fruit") >= 2).to_be(true)
    local a = cooking.offer_from(42, "galley")
    expect(a).to_be(cooking.offer_from(42, "galley"))
    expect(cooking.offer_from(99, "galley") ~= nil).to_be(true)
    expect(decor.furniture("oven").price).to_be(70)
    local seen = false
    for _, def in ipairs(decor.catalog()) do
      if def.id == "crock" then seen = true end
    end
    expect(seen).to_be(true)
    local fm = data.load("meshes/furniture.lua")
    for _, id in ipairs({ "oven", "grill", "crock" }) do
      local built = saucer.mesh.build(fm.furniture(cooking.piece(id)))
      expect(built ~= nil).to_be(true)
    end
    -- the stove buffs are unchanged: fed is still 1.5, not a stronger meal
    expect(buffs.defs().fed.stats.charge_regen).to_be(1.5)
    expect(buffs.defs().steady.stats.hull_regen).to_be(2)
    expect(cooking.recipe("sunfruit_tart").buffs.fed).to_be(cooking.recipe("sunfruit_omelette").buffs.fed)
    expect(cooking.recipe("sunfruit_tart").buffs.steady).to_be(10)
    expect(game.VERSION).to_be(27)
  end)
end)

describe("lazy pantry", function()
  it("stepping an untouched game does not create p.home.pantry2", function()
    local st = new_state()
    local p = st.players[1]
    expect(p.home).to_be(nil)
    run(st, nil, 3)
    expect(p.home).to_be(nil)
    expect(cooking.view(p)).to_be(nil)
    expect(cooking.known(p, "snack")).to_be(true)
    expect(cooking.known(p, "pear_salad")).to_be(false)
    expect(cooking.note_fresh(nil, p, "tea")).to_be(false)
    expect(cooking.note_fresh(st, p, "nope")).to_be(false)
    expect(cooking.clear_fresh(p, "tea")).to_be(false)
    expect(p.home).to_be(nil)
    local rows = kitchen.rows(st, p, ctx)
    expect(row(rows, "Cook Quick snack")).to_be_truthy()
    expect(row(rows, "Cook Two-fruit")).to_be(nil)
    expect(row(rows, "Close")).to_be_truthy()
    expect(p.home).to_be(nil)
  end)
end)

describe("quality and tags", function()
  it("a fresh harvest lengthens a meal and does not raise the buff", function()
    local st = new_state()
    local p = st.players[1]
    stock(p, "velari_spice", 1)
    expect(cooking.quality_for(st, p, { velari_spice = 1 }, nil)).to_be(1)
    expect(cooking.note_fresh(st, p, "velari_spice")).to_be(true)
    expect(cooking.fresh(st, p, "velari_spice")).to_be(true)
    expect(p.home.pantry2.fresh.velari_spice).to_be(0)
    expect(kitchen.start(st, p, "spiced_noodles", ctx)).to_be(true)
    expect(p.cooking.quality).to_be(1.5)
    expect(kitchen.step(st, p, 5, ctx).id).to_be("spiced_noodles")
    local want = math.floor(10 * 1.5 * buffs.TICKS_PER_MINUTE)
    expect(p.buffs.fed).to_be(want)
    expect(p.buffs.keen).to_be(want)
    expect(buffs.factor(st, p, "charge_regen")).to_be(1.5)
    -- past a sim day the stamp is stale
    clock.skip(st, 481)
    stock(p, "velari_spice", 1)
    cooking.note_fresh(st, p, "moonpear")
    clock.skip(st, 500)
    expect(cooking.fresh(st, p, "moonpear")).to_be(false)
    expect(cooking.clear_fresh(p, "moonpear")).to_be(true)
    expect(cooking.clear_fresh(p, "moonpear")).to_be(false)
  end)

  it("tags match any fruit, and a missing spice is named", function()
    local st = new_state()
    local p = st.players[1]
    local take, missing = cooking.plan_take(p.pantry, nil, { fruit = 1 })
    expect(take).to_be(nil)
    expect(missing).to_be("fruit")
    stock(p, "sunfruit", 1)
    stock(p, "moonpear", 1)
    take = cooking.plan_take(kitchen.ensure(p), { tea = 1 }, { fruit = 2 })
    expect(take[1].id).to_be("moonpear")
    expect(cooking.can_make(p, nil, { fruit = 1 })).to_be(true)
    expect(cooking.can_cook(st, p, "nope")).to_be(false)
    expect(cooking.learn(st, p, "nope", ctx)).to_be(false)
    expect(cooking.learn(st, p, "snack", ctx)).to_be(false)
    learn(st, p, "pear_salad")
    expect(cooking.learn(st, p, "pear_salad", ctx)).to_be(false)
    expect(heard("already know")).to_be(true)
    expect(cooking.can_cook(st, p, "pear_salad")).to_be(true)
    learn(st, p, "sunfruit_tart")
    expect(cooking.start(st, p, "sunfruit_tart", ctx)).to_be(false)
    expect(heard("Place a oven")).to_be(true)
    put(p, 3, "oven", 1, 0, 2)
    stock(p, "eggs", 1)
    stock(p, "sunfruit", 1)
    stock(p, "velari_spice", 1)
    learn(st, p, "ember_loaf")
    expect(cooking.start(st, p, "sunfruit_tart", ctx)).to_be(true)
    expect(p.cooking.station).to_be("oven")
    expect(p.cooking.total).to_be(8)
    expect(cooking.start(st, p, "ember_loaf", ctx)).to_be(false)
    expect(heard("already at that station")).to_be(true)
    kitchen.step(st, p, 8, ctx)
    expect(p.cooking).to_be(false)
  end)
end)

describe("meals", function()
  it("a learned recipe can be cooked, plated and served", function()
    local st = new_state()
    local p = st.players[1]
    learn(st, p, "moon_tea")
    learn(st, p, "crumb_mash")
    stock(p, "moonpear", 2)
    stock(p, "pet_crumbs", 1)
    expect(cooking.plate(st, p, "moon_tea", ctx)).to_be(true)
    expect(p.home.pantry2.plates.moon_tea).to_be(1)
    expect(books.has(p, "cookbook:moon_tea")).to_be_truthy()
    local page = books.resolve(st, "cookbook:moon_tea")
    expect(page.title).to_contain("Moonpear")
    expect(page.pages[1][1]).to_contain("First cooked")
    expect(cooking.plate(st, p, "nope", ctx)).to_be(false)
    expect(cooking.serve(st, p, {}, ctx)).to_be(false)
    expect(cooking.serve(st, p, { "crumb_mash" }, ctx)).to_be(true)
    expect(kitchen.step(st, p, 1, ctx)).to_be(nil)
    expect(kitchen.step(st, p, 5, ctx).id).to_be("crumb_mash")
    expect(p.meals).to_be(1)
    expect(buffs.active(st, p, "fed")).to_be(true)
    expect(cooking.serve_plates(st, p, { "moon_tea" }, ctx)).to_be(true)
    expect(buffs.active(st, p, "calm")).to_be(true)
    expect(cooking.serve_plates(st, p, { "moon_tea" }, ctx)).to_be(false)
    expect(heard("not in the pantry")).to_be(true)
    -- home-grown plate lasts longer
    cooking.note_fresh(st, p, "moonpear")
    stock(p, "moonpear", 1)
    expect(cooking.plate(st, p, "moon_tea", ctx)).to_be(true)
    expect(p.home.pantry2.plate_fresh.moon_tea).to_be(true)
    local before = p.buffs.calm
    expect(cooking.serve_plates(st, p, { "moon_tea" }, ctx)).to_be(true)
    expect(p.buffs.calm > before).to_be(true)
  end)

  it("at most two meal buffs, and a docked guest shares them", function()
    local st = new_state(2)
    local a, b = st.players[1], st.players[2]
    b.ship.pos = { a.ship.pos[1] + 20, a.ship.pos[2], a.ship.pos[3] }
    b.ship.vel = { 0, 0, 0 }
    coop.dock(st, a, b, ctx)
    expect(coop.dock(st, b, a, ctx)).to_be(true)
    for _, id in ipairs({ "moon_tea", "crumb_mash", "spice_broth" }) do learn(st, a, id) end
    stock(a, "moonpear", 1)
    stock(a, "pet_crumbs", 1)
    stock(a, "velari_spice", 1)
    expect(cooking.serve(st, a, { "moon_tea", "crumb_mash", "spice_broth" }, ctx)).to_be(true)
    expect(kitchen.step(st, a, 4, ctx)).to_be_truthy()
    expect(buffs.active(st, a, "calm")).to_be(true)
    expect(buffs.active(st, a, "fed")).to_be(true)
    expect(buffs.active(st, a, "keen")).to_be(false)
    expect(buffs.active(st, b, "calm")).to_be(true)
    expect(buffs.active(st, b, "fed")).to_be(true)
    expect(buffs.active(st, b, "keen")).to_be(false)
    expect(heard("Shared with everyone")).to_be(true)
    expect(#cooking.company(st, a, a) >= 2).to_be(true)
  end)

  it("a guest cooks and plates into the host pantry", function()
    local st = new_state(2)
    local h, g = st.players[1], st.players[2]
    g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
    g.ship.vel = { 0, 0, 0 }
    coop.dock(st, h, g, ctx)
    coop.dock(st, g, h, ctx)
    expect(coop.visit(st, g, h, ctx)).to_be(true)
    learn(st, g, "garden_bowl")
    stock(h, "sunfruit", 1)
    stock(h, "glowcap", 1)
    expect(g.home.pantry2.known.garden_bowl).to_be(true)
    expect(h.home == nil or h.home.pantry2 == nil or h.home.pantry2.known == nil).to_be(true)
    expect(cooking.start(st, g, "garden_bowl", ctx)).to_be(true)
    expect((h.pantry.sunfruit or 0)).to_be(0)
    expect(g.pantry.sunfruit).to_be(nil)
    kitchen.step(st, g, 4, ctx)
    expect(buffs.active(st, g, "fed")).to_be(true)
    expect(buffs.active(st, h, "fed")).to_be(true)
    expect(home.sleep(st, g, ctx)).to_be(false)
    expect(heard("Only the host")).to_be(true)
    expect(homeedit.guest_may("lab")).to_be(false)
    expect(homeedit.guest_may("kitchen")).to_be(true)
    expect(homeedit.guest_may("trade")).to_be(false)
    expect(homeedit.guest_may("hatch")).to_be(false)
  end)
end)

describe("crock", function()
  it("a crock finishes on the clock, not on the tick", function()
    local st = new_state()
    local p = st.players[1]
    expect(cooking.start_crock(st, p, 1, "pickles", ctx)).to_be(false)
    put(p, 1, "crock", 1, 1, 1)
    expect(cooking.start_crock(st, p, 1, "nope", ctx)).to_be(false)
    expect(cooking.start_crock(st, p, 1, "pickles", ctx)).to_be(false)
    expect(heard("Missing")).to_be(true)
    stock(p, "sunfruit", 1)
    expect(cooking.start_crock(st, p, 1, "pickles", ctx)).to_be(true)
    expect(cooking.busy(p, 1)).to_be(true)
    expect(cooking.start_crock(st, p, 1, "leaf_brew", ctx)).to_be(false)
    expect(heard("already working")).to_be(true)
    local started = cooking.crock_job(p, 1).start
    run(st, nil, 30)
    expect(cooking.crock_job(p, 1).start).to_be(started)
    expect(cooking.crock_fraction(st, cooking.crock_job(p, 1)) < 0.01).to_be(true)
    expect(cooking.collect_crock(st, p, 1, ctx)).to_be(false)
    expect(heard("not ready")).to_be(true)
    clock.skip(st, 20)
    expect(cooking.crock_ready(st, p, 1)).to_be(true)
    expect(cooking.crock_fraction(st, cooking.crock_job(p, 1))).to_be(1)
    expect(cooking.collect_crock(st, p, 1, ctx)).to_be(true)
    expect(p.pantry.pickle).to_be(1)
    expect(cooking.busy(p, 1)).to_be(false)
    expect(cooking.collect_crock(st, p, 1, ctx)).to_be(false)
    expect(cooking.crock_fraction(st, nil)).to_be(0)
    -- tea brew, then the crock record is the only galley state and can be dropped
    stock(p, "tea", 1)
    -- starter tea may already be there; use one
    expect(cooking.start_crock(st, p, 1, "leaf_brew", ctx)).to_be(true)
    clock.skip(st, 30)
    expect(cooking.collect_crock(st, p, 1, nil)).to_be(true)
    expect(p.pantry.brew).to_be(1)
  end)

  it("a fermenting crock cannot be packed away", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 4, "crock", 1, 0, 1.2)
    stock(p, "sunfruit", 1)
    expect(cooking.start_crock(st, p, 4, "pickles", ctx)).to_be(true)
    p.body = avatar.new(layout.of(p), { 0, 0.6, 1.2 }, 0)
    expect(decor.pick_up(st, p, ctx)).to_be(false)
    expect(heard("still fermenting")).to_be(true)
    expect(homeedit.pick_now(st, p, ctx, { typ = "placed", id = 4 })).to_be(false)
    p.edit = { on = true, hold = { typ = "placed", id = 4, kind = "crock", from = { deck = 1, x = 0, z = 1.2, turn = 0 } } }
    expect(homeedit.pack(st, p, ctx)).to_be(false)
    -- a free crock can be lifted
    clock.skip(st, 20)
    cooking.collect_crock(st, p, 4, ctx)
    p.edit = nil
    expect(homeedit.pick_now(st, p, ctx, { typ = "placed", id = 4 })).to_be(true)
    expect(homeedit.holding(p).kind).to_be("crock")
  end)
end)

describe("discovery and requests", function()
  it("a cookbook, a bar, a market and a relic teach a recipe", function()
    local st = new_state()
    local p = st.players[1]
    expect(cooking.study(st, p, ctx)).to_be(false)
    expect(heard("not on the shelf")).to_be(true)
    expect(cooking.study_row(st, p, ctx)).to_be(nil)
    books.add(p, "star_cookbook")
    local study = cooking.study_row(st, p, ctx)
    expect(study.text).to_contain("Study")
    expect(cooking.study(st, p, ctx)).to_be(true)
    expect(cooking.known(p, cooking.learnable()[1].id)).to_be(true)
    local rows = books.rows(st, p, ctx)
    expect(row(rows, "Study Cooking Under the Stars")).to_be_truthy()
    expect(visit.cookbook(st, p)).to_be(nil)
    p.station = { seed = 7, trader = 1 }
    local bar = visit.cookbook(st, p)
    expect(cooking.recipe(bar)).to_be_truthy()
    expect(visit.cookbook(st, p)).to_be(bar)
    -- offers: a landed flora, a looted relic, a city the player is in
    p.berth = { phase = "landed", site = 1 }
    st.sector.sites[1].city = true
    st.sector.sites[1].seed = 4242
    p.site = 1
    st.sector.sites[2] = { relic = true, seed = 77, id = 2 }
    p.looted["2:1"] = true
    local offers = cooking.offers(st, p)
    expect(#offers >= 2).to_be(true)
    local key = offers[1].key
    expect(cooking.claim(st, p, key, ctx)).to_be(true)
    expect(cooking.claim(st, p, key, ctx)).to_be(false)
    expect(cooking.claim(st, p, "nope", ctx)).to_be(false)
    expect(cooking.claimed(p, key)).to_be_truthy()
    for _, r in ipairs(cooking.learnable()) do cooking.learn(st, p, r.id, nil) end
    expect(cooking.study(st, p, nil)).to_be(false)
    expect(cooking.study_row(st, p, ctx)).to_be(nil)
  end)

  it("a trader can ask for a plated dish", function()
    local st = new_state()
    local p = st.players[1]
    requests.ensure(st)
    local id = requests.dish(st, 1)
    expect(id).to_be(requests.dish(st, 1))
    expect(cooking.recipe(id).learn).to_be(true)
    expect(#st.traders[1].requests).to_be(requests.PER_TRADER)
    learn(st, p, id)
    local rows = requests.rows(st, p, 1, ctx)
    local dish = row(rows, "Galley dish:")
    expect(dish).to_be_truthy()
    expect(dish.enabled).to_be(false)
    expect(requests.deliver_dish(st, p, 1, ctx)).to_be(false)
    -- stock whatever that recipe needs, plate it, deliver it
    local r = cooking.recipe(id)
    for _, k in ipairs(saucer.util.sorted_keys(r.needs or {})) do stock(p, k, r.needs[k]) end
    for _, tag in ipairs(saucer.util.sorted_keys(r.any or {})) do
      local ids = cooking.tagged(tag)
      stock(p, ids[1], r.any[tag])
    end
    if r.station ~= "stove" then put(p, 9, r.station == "oven" and "oven" or "grill", 1, 2, 2) end
    expect(cooking.plate(st, p, id, ctx)).to_be(true)
    rows = requests.rows(st, p, 1, ctx)
    dish = row(rows, "Galley dish:")
    expect(dish.enabled).to_be(true)
    local credits = p.credits or 0
    dish.act(st, p)
    cooking.resolve(st, ctx)
    expect(p.credits).to_be(credits + requests.MIN_PAY)
    expect(requests.rep(st, p, 1)).to_be(1)
    expect(requests.deliver_dish(st, p, 1, ctx)).to_be(false)
  end)

  it("one same-tick cook wins", function()
    local st = new_state(2)
    local a, b = st.players[1], st.players[2]
    learn(st, a, "spice_broth")
    learn(st, b, "spice_broth")
    b.visiting = 1
    b.vbody = avatar.new(layout.base(), { 0, 0.6, 0 }, 0)
    stock(a, "velari_spice", 1)
    -- one spice: both ask on the same tick
    cooking.request(st, a, { kind = "cook", id = "spice_broth" })
    cooking.request(st, b, { kind = "cook", id = "spice_broth" })
    cooking.resolve(st, ctx)
    local winner = (a.cooking and a) or (b.cooking and b)
    expect(winner ~= nil).to_be(true)
    expect(heard("That was taken.")).to_be(true)
    expect((a.pantry.velari_spice or 0)).to_be(0)
    -- a request for another state is ignored
    local other = new_state()
    cooking.request(other, other.players[1], { kind = "learn", id = "moon_tea" })
    cooking.resolve(st, ctx)
    expect(cooking.known(other.players[1], "moon_tea")).to_be(false)
    cooking.reset_queue()
  end)
end)

describe("panel", function()
  it("queues a working crock, a plated meal and a shared course", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "lamp", 1, 0, 0)
    learn(st, p, "sunfruit_tart")
    expect(cooking.can_cook(st, p, "sunfruit_tart")).to_be(false)
    p.berth = { phase = "landed", site = 1 }
    st.sector.sites[1].city = true
    st.sector.sites[1].seed = 99
    p.site = 1
    st.sector.sites[3] = { relic = true, seed = 5 }
    local early = cooking.extra_rows(st, p, ctx)
    local learn_row = row(early, "Learn ")
    expect(learn_row).to_be_truthy()
    learn_row.act(st, p)
    cooking.resolve(st, ctx)
    p.berth, p.site = false, 0
    put(p, 2, "oven", 1, 1, 0)
    expect(cooking.start(st, p, "sunfruit_tart", ctx)).to_be(false)
    expect(heard("Missing")).to_be(true)
    stock(p, "eggs", 1)
    stock(p, "sunfruit", 1)
    expect(cooking.start(st, p, "sunfruit_tart", ctx)).to_be(true)
    learn(st, p, "ember_loaf")
    stock(p, "velari_spice", 1)
    expect(cooking.plate(st, p, "ember_loaf", ctx)).to_be(false)
    expect(heard("already at that station")).to_be(true)
    kitchen.step(st, p, 8, ctx)
    learn(st, p, "rice_bake")
    expect(cooking.plate(st, p, "rice_bake", ctx)).to_be(false)
    expect(heard("Missing")).to_be(true)
    -- two courses that share the last of the tea
    learn(st, p, "moon_tea")
    learn(st, p, "spice_broth")
    p.pantry.tea = 1
    stock(p, "moonpear", 1)
    expect(cooking.serve(st, p, { "nope" }, ctx)).to_be(false)
    expect(cooking.serve(st, p, { "moon_tea", "spice_broth" }, ctx)).to_be(false)
    expect(heard("Missing")).to_be(true)
    p.pantry.tea = 2
    stock(p, "velari_spice", 1)
    -- a plate of one and a missing second plate
    expect(cooking.plate(st, p, "moon_tea", ctx)).to_be(true)
    expect(cooking.serve_plates(st, p, { "moon_tea", "spice_broth" }, ctx)).to_be(false)
    local rows = cooking.extra_rows(st, p, ctx)
    expect(row(rows, "Serve plated meal")).to_be_truthy()
    row(rows, "Serve plated meal").act(st, p)
    cooking.resolve(st, ctx)
    expect(buffs.active(st, p, "calm")).to_be(true)
    -- crock rows, then a queued start
    put(p, 3, "crock", 1, 2, 0)
    stock(p, "sunfruit", 1)
    rows = cooking.extra_rows(st, p, ctx)
    expect(row(rows, "Start Pickled")).to_be_truthy()
    row(rows, "Start Pickled").act(st, p)
    cooking.resolve(st, ctx)
    expect(cooking.busy(p, 3)).to_be(true)
    rows = cooking.extra_rows(st, p, ctx)
    expect(row(rows, "fermenting")).to_be_truthy()
    clock.skip(st, 20)
    rows = cooking.extra_rows(st, p, ctx)
    expect(row(rows, "ready")).to_be_truthy()
    row(rows, "ready").act(st, p)
    cooking.resolve(st, ctx)
    expect(p.pantry.pickle).to_be(1)
    -- two cookable stove dishes offer a shared course; an offer can be learned from the row
    learn(st, p, "crumb_mash")
    stock(p, "pet_crumbs", 1)
    stock(p, "moonpear", 1)
    p.pantry.tea = 3
    rows = cooking.extra_rows(st, p, ctx)
    expect(row(rows, "Cook a shared two-course meal")).to_be_truthy()
    row(rows, "Cook a shared two-course meal").act(st, p)
    cooking.resolve(st, ctx)
    expect(p.cooking and p.cooking.galley).to_be(true)
    kitchen.step(st, p, 4, ctx)
    books.add(p, "star_cookbook")
    local study = cooking.study_row(st, p, ctx)
    if study then
      study.act(st, p)
      cooking.resolve(st, ctx)
    end
    cooking.request(st, p, { kind = "nope" })
    cooking.resolve(st, ctx)
    expect(cooking.station_in_use(st, p, "grill")).to_be(false)
  end)
end)

describe("view", function()
  it("the galley draws a working crock and a meal on the stove", function()
    local st = new_state()
    local p = st.players[1]
    put(p, 1, "crock", 1, 0, 0)
    put(p, 2, "oven", 1, 1, 0)
    stock(p, "sunfruit", 1)
    cooking.start_crock(st, p, 1, "pickles", ctx)
    local function fake()
      local v = { calls = {} }
      for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image" }) do
        v[m] = function(self) self.calls[m] = (self.calls[m] or 0) + 1 end
      end
      return v
    end
    local d = { pos = { 0, 0, 0 }, yaw = 0, roll = 0, scale = 1 }
    local n = render.decor(fake(), nil, p, d, st)
    expect(n >= 3).to_be(true)
    local acc = cooking.accent(st, p, p.decor.placed[1])
    expect(acc.kind).to_be("crock")
    expect(cooking.accent(nil, p, p.decor.placed[1])).to_be(nil)
    clock.skip(st, 20)
    cooking.collect_crock(st, p, 1, ctx)
    learn(st, p, "sunfruit_tart")
    stock(p, "sunfruit", 1)
    stock(p, "eggs", 1)
    cooking.start(st, p, "sunfruit_tart", ctx)
    acc = cooking.accent(st, p, p.decor.placed[2])
    expect(acc.kind).to_be("steam")
    expect(render.decor(fake(), nil, p, d, st) > n).to_be(false)
    -- standing at the oven opens the galley; standing nowhere does not
    expect(cooking.use_near(st, { mode = "helm" }, ctx)).to_be(false)
    expect(cooking.nearest(p, nil)).to_be(nil)
    p.body = avatar.new(layout.of(p), { 1, 0.6, 0 }, 0)
    expect(cooking.use_near(st, p, ctx)).to_be(true)
    expect(p.panel.kind).to_be("kitchen")
    local rows = kitchen.rows(st, p, ctx)
    expect(row(rows, "Deck oven")).to_be_truthy()
    expect(row(rows, "Ferment crock") or row(rows, "Start ")).to_be_truthy()
    -- and through the real Use path, away from every station
    p.cooking = false
    p.panel = false
    p.body = avatar.new(layout.of(p), { 0, 0.6, 2.2 }, 0)
    put(p, 8, "grill", 1, 0, 2.2)
    run(st, cmd({ pressed = { "use" } }))
    expect(p.panel and p.panel.kind).to_be("kitchen")
  end)
end)
