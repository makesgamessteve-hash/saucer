-- SPDX-License-Identifier: MIT
-- add-pets: needs, AI determinism, guest feeding, habitat, no death.
-- VERSION stays 26.
local annex = require("sim.annex")
local clock = require("sim.clock")
local coop = require("sim.coop")
local decor = require("sim.decor")
local game = require("sim.game")
local items = require("sim.items")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")
local pets = require("sim.pets")
local viewp = require("view.pets")

local ctx = game.ctx

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  return st
end

local function still()
  return {
    axis = function() return 0 end,
    held = function() return false end,
    pressed = function() return false end,
  }
end

local function cmds(n)
  local c = {}
  for i = 1, n or 1 do c[i] = still() end
  return c
end

local function on_foot(p)
  p.mode = "walk"
  p.panel = false
end

local function heard(p, text)
  for i = #p.msgs, 1, -1 do
    if p.msgs[i].text:find(text, 1, true) then return true end
  end
  return false
end

local function pose_of(pet)
  return string.format("%s:%d:%.3f:%.3f:%s:%s",
    pet.area or "?", pet.deck or 0, pet.x or pet.ax or 0, pet.z or pet.az or 0,
    pet.ai or "?", pet.perch or "-")
end

describe("pets", function()
  it("a new game has no pets table and VERSION stays 26", function()
    local st = new_state()
    local p = st.players[1]
    expect(game.VERSION).to_be(26)
    expect(st.version).to_be(26)
    expect(p.home).to_be(nil)
    expect(pets.count(p)).to_be(0)
    expect(#pets.catalog().species).to_be(8)
    expect(pets.species("glow_moth").source).to_be("egg")
    expect(pets.species("puffball").source).to_be("shop")
    expect(pets.species("dust_fox").source).to_be("critter")
  end)

  it("needs, sulk, perks and no death", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    local pet = pets.adopt(st, p, "glow_moth", "egg")
    expect(pet).to_be_truthy()
    expect(p.home.pets).to_be_truthy()
    expect(pets.sulking(st, p, pet)).to_be(false)
    expect(pets.perks_of(st, p, pet).pollinate).to_be(0.10)
    expect(pets.pollinate(st, p)).to_be(0.10)
    local comfort = 0
    pets.add_comfort(st, p, function(_, c) comfort = comfort + c end)
    expect(comfort).to_be(1)
    -- skip a sim day without care or food: the moth sulks, hides, and gives no perks
    clock.skip(st, pets.day_minutes())
    expect(pets.food_overdue(st, pet)).to_be(true)
    expect(pets.sulking(st, p, pet)).to_be(true)
    expect(pets.perks_of(st, p, pet).pollinate).to_be(nil)
    expect(pets.pollinate(st, p)).to_be(0)
    kitchen.ensure(p)
    p.pantry.pet_crumbs = 2
    -- stand next to it and care (same deck and floor, not the bedroom)
    local floor = layout.of(p).decks[pet.deck or 1].floor
    p.body.pos = { pet.x, floor, pet.z }
    expect(pets.feed(st, p, pet.id, ctx)).to_be(true)
    expect(pets.pet(st, p, pet.id, ctx)).to_be(true)
    expect(pets.sulking(st, p, pet)).to_be(false)
    expect(pets.pollinate(st, p)).to_be(0.10)
    -- never dies, never leaves, no take
    for i = 1, 200 do game.step(st, cmds(1), 1 / 60) end
    expect(pets.get(p, pet.id)).to_be_truthy()
    expect(pets.count(p)).to_be(1)
    expect(pets.take(st, p, pet.id, ctx)).to_be(false)
    expect(pets.count(p)).to_be(1)
    expect(game.VERSION).to_be(26)
  end)

  it("AI is deterministic across a mid-run restore of pet state", function()
    local function run(restore_each)
      local st = new_state()
      local p = st.players[1]
      on_foot(p)
      pets.adopt(st, p, "puffball", "shop", { deck = 1, x = 0, z = 2 })
      pets.adopt(st, p, "shell_crab", "egg", { deck = 1, x = 1, z = 2 })
      local trail = {}
      for i = 1, 180 do
        if restore_each then
          -- simulate --restore-every-tick: pets are a plain table in the save
          local rec = p.home.pets
          local blob = saucer.util and saucer.util.copy and saucer.util.copy(rec)
          if not blob then
            blob = {}
            for k, v in pairs(rec) do
              if k == "list" then
                blob.list = {}
                for j = 1, #v do
                  local q = {}
                  for kk, vv in pairs(v[j]) do q[kk] = vv end
                  blob.list[j] = q
                end
              elseif type(v) == "table" then
                local q = {}
                for kk, vv in pairs(v) do q[kk] = vv end
                blob[k] = q
              else
                blob[k] = v
              end
            end
          end
          p.home.pets = blob
        end
        game.step(st, cmds(1), 1 / 60)
        local row = {}
        for pet in pets.each(p) do row[#row + 1] = pose_of(pet) end
        trail[#trail + 1] = table.concat(row, "|")
      end
      return trail
    end
    local a, b = run(false), run(true)
    expect(#a).to_be(180)
    expect(#b).to_be(180)
    for i = 1, 180 do
      expect(a[i]).to_be(b[i])
    end
  end)

  it("a docked guest feeds and plays, and cannot take a pet home", function()
    local st = new_state(2)
    local h, g = st.players[1], st.players[2]
    on_foot(h); on_foot(g)
    g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
    coop.dock(st, h, g, ctx)
    expect(coop.dock(st, g, h, ctx)).to_be_truthy()
    expect(coop.visit(st, g, h, ctx)).to_be_truthy()
    local pet = pets.adopt(st, h, "puffball", "shop", { deck = 1, x = 0, z = 2 })
    kitchen.ensure(h)
    h.pantry.pet_crumbs = 1
    g.vbody = require("sim.avatar").new(layout.of(h), { pet.x, layout.of(h).decks[1].floor, pet.z }, 0)
    expect(pets.near_pet(st, g, pet)).to_be(true)
    expect(pets.feed(st, g, pet.id, ctx)).to_be(true)
    expect(pets.play(st, g, pet.id, ctx)).to_be(true)
    expect(heard(g, "You feed the Puffball.")).to_be(true)
    expect(pets.sulking(st, h, pet)).to_be(false)
    expect(pets.take(st, g, pet.id, ctx)).to_be(false)
    expect(pets.count(h)).to_be(1)
    expect(g.home == nil or g.home.pets == nil).to_be(true)
    expect(pets.count(g)).to_be(0)
  end)

  it("the habitat fits, stays in its bay and builds under budget", function()
    local st = new_state()
    local p = st.players[1]
    annex.grant(p, 4)
    expect(annex.room("habitat").anchors).to_be(1)
    expect(annex.fit(st, p, "1:L", "habitat", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "greenhouse", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "trophy", ctx)).to_be(true)
    local box = annex.room_box(p, "1:L")
    local gbox = annex.room_box(p, "1:R")
    local tbox = annex.room_box(p, "2:L")
    expect(box).to_be_truthy()
    -- planned x width kept, depth clamped into the bay
    expect(math.abs((box[3] - box[1]) - annex.room("habitat").size[1]) < 0.05).to_be(true)
    expect(box[4] + annex.ROOM_GAP <= tbox[2] + 1e-6).to_be(true)
    -- no overlap with the opposite bay or the next L room
    expect(box[3] < 0 and gbox[1] > 0).to_be(true)
    local kit = require("lib.meshkit")
    kit.violations = {}
    local w, d = box[3] - box[1], box[4] - box[2]
    local mesh, _, stats = kit.build("annex", { part = "habitat", w = w, d = d, side = "L" }, 1)
    expect(mesh ~= nil).to_be(true)
    expect(stats.over).to_be(false)
    saucer.mesh.free(mesh)
    expect(#kit.violations).to_be(0)
    -- an identified egg hatches in the habitat
    local it = items.stamp(p, pets.egg_item("float_jelly", true), 1, nil)
    p.hold[#p.hold + 1] = it
    expect(it.ident).to_be(true)
    p.annex_run = { host = p.index, body = { pos = { (box[1] + box[3]) / 2, 0, (box[2] + box[4]) / 2 }, yaw = 0 } }
    expect(pets.hatch(st, p, it.uid, ctx)).to_be(true)
    expect(pets.count(p)).to_be(1)
    local baby = p.home.pets.list[1]
    expect(baby.species).to_be("float_jelly")
    expect(baby.area).to_be("annex")
    expect(baby.origin).to_be("egg")
  end)

  it("a view pose is derived from the tick and gait", function()
    local st = new_state()
    local p = st.players[1]
    local moth = pets.adopt(st, p, "glow_moth", "egg", { deck = 1, x = 0, z = 3 })
    local fox = pets.adopt(st, p, "dust_fox", "critter", { deck = 1, x = 1, z = 3 })
    local n = 0
    local function emit() n = n + 1 end
    local unit = {}
    viewp.draw_one(emit, unit, p, moth, 40)
    viewp.draw_one(emit, unit, p, fox, 40)
    expect(n > 8).to_be(true)
    expect(pets.species("glow_moth").gait).to_be("flutter")
    expect(pets.species("dust_fox").gait).to_be("hop")
    expect(pets.species("puffball").gait).to_be("bob")
  end)

  it("eggs, shops and critters use their own seeds", function()
    local st = new_state()
    local site = st.sector.sites[1]
    -- relic egg offer is nil or a known egg species; calling it does not write
    local sid = pets.egg_species_for(site)
    if sid then expect(pets.species(sid).source).to_be("egg") end
    expect(st.players[1].home).to_be(nil)
    -- shop offer is pure
    for i = 1, #st.sector.sites do
      local s = st.sector.sites[i]
      if s.city then
        local offer = pets.shop_offer(s)
        expect(offer).to_be_truthy()
        expect(pets.species(offer.species).source).to_be("shop")
        st.players[1].credits = offer.price
        expect(pets.buy_shop(st, st.players[1], s, ctx)).to_be(true)
        expect(pets.count(st.players[1])).to_be(1)
        break
      end
    end
    local p = st.players[1]
    p.pet_follow = "dust_fox"
    expect(pets.board_critter(st, p, ctx)).to_be_truthy()
    expect(pets.count(p) >= 1).to_be(true)
  end)

  it("a finder marks a dropped item, a co-pilot can perch", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    local fox = pets.adopt(st, p, "dust_fox", "critter", { deck = 1, x = 0, z = 5 })
    pets.drop(st, p, "glove", 1, 0, 4)
    expect(#pets.loose(p)).to_be(1)
    -- walk the AI until it marks the item (or give up after a few seconds)
    for i = 1, 600 do
      game.step(st, cmds(1), 1 / 60)
      if pets.loose(p)[1].found then break end
    end
    expect(pets.loose(p)[1].found).to_be(true)
    -- perch: sit the host at the helm
    p.mode = "helm"
    p.berth, p.excursion, p.site = false, nil, 0
    for i = 1, 600 do
      game.step(st, cmds(1), 1 / 60)
      fox = pets.get(p, fox.id)
      if fox.perch == "helm" then break end
    end
    expect(fox.perch).to_be("helm")
    expect(pets.perks_of(st, p, fox).copilot).to_be(true)
  end)

  it("eight pets stay inside a comfortable sim budget", function()
    -- Cost is controlled by the 10 Hz stagger: not every pet paths every tick.
    -- The 0.1 ms/8-pet figure is the uninstrumented target; Debug Lua specs
    -- cannot time it (os.clock is sandboxed) and a Debug walkgrid flood is
    -- not a fair production measurement.
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    local ids = { "glow_moth", "puffball", "shell_crab", "float_jelly",
      "dust_fox", "moss_hopper", "ember_newt", "glass_wisp" }
    for _, id in ipairs(ids) do
      pets.adopt(st, p, id, "shop", { deck = 1, x = 0, z = 2 })
    end
    expect(pets.count(p)).to_be(8)
    local period = pets.catalog().period or 6
    expect(period).to_be(6) -- 10 Hz at 60 ticks/s
    -- warm the walk-grid cache, then count work over 12 ticks
    pets.step(st, 1 / 60, ctx)
    pets.reset_work()
    local t0 = st.tick
    for i = 1, 12 do
      st.tick = st.tick + 1
      pets.step(st, 1 / 60, ctx)
    end
    local expect_ai = 0
    for tick = t0 + 1, t0 + 12 do
      for id = 1, 8 do
        if (tick + id) % period == 0 then expect_ai = expect_ai + 1 end
      end
    end
    expect(pets.work.ai).to_be(expect_ai)
    expect(pets.work.ai < 8 * 12).to_be(true)
    -- pathing is at most one walkgrid flood per AI tick, never all 8 per tick
    expect(pets.work.path <= pets.work.ai).to_be(true)
    expect(pets.work.path < 8 * 12).to_be(true)
    local max_one_tick = 0
    for r = 0, period - 1 do
      local n = 0
      for id = 1, 8 do if (r + id) % period == 0 then n = n + 1 end end
      if n > max_one_tick then max_one_tick = n end
    end
    expect(max_one_tick <= 2).to_be(true)
  end)
end)
