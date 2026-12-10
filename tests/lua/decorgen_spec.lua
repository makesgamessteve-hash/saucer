-- SPDX-License-Identifier: MIT
-- add-decor-sources: seeded relic decor, planet souvenirs, city stalls, set bonuses.
-- Pocketing is what creates p.home.curios. VERSION stays 25.
local game = require("sim.game")
local decorgen = require("sim.decorgen")
local decor = require("sim.decor")
local layout = require("sim.layout")
local homeedit = require("sim.homeedit")
local landing = require("sim.landing")
local cities = require("sim.cities")
local relicloot = require("sim.relicloot")
local civs = require("sim.civs")
local coop = require("sim.coop")
local render = require("view.render")
local data = require("lib.data")
local home = require("sim.home")

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  decorgen.reset_queue()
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
local function heard(s)
  for _, m in ipairs(said) do if m:find(s, 1, true) then return true end end
  return false
end
local function wake(st)
  for _, p in ipairs(st.players) do p.mode, p.panel = "walk", false end
end
local function velari() return civs.get(42, 1) end
local function oquun() return civs.get(42, 2) end
local function put(p, id, kind, deck, x, z)
  local D = decor.ensure(p)
  D.placed[#D.placed + 1] = { id = id, kind = kind, deck = deck, x = x, z = z, q = 0, turn = 0 }
end
local function fake_view()
  local v = { calls = 0 }
  v.mesh = function(self) self.calls = self.calls + 1 end
  return v
end
local function row(rows, prefix)
  for _, r in ipairs(rows) do
    if r.text:find(prefix, 1, true) then return r end
  end
  return nil
end
local function roll(seed, salt, index)
  local rng = saucer.rng.new(saucer.seed_child(seed, salt, index or 0))
  local t = {}
  for i = 1, 5 do t[#t + 1] = rng:int(1, 1000000) end
  return table.concat(t, ",")
end

describe("seeded pieces", function()
  it("the same seed rebuilds the same piece, and two civs differ", function()
    civs.use(42)
    local a = decorgen.from_civ(11, "relic", velari())
    local b = decorgen.from_civ(11, "relic", velari())
    expect(a.id).to_be(b.id)
    expect(decorgen.signature(a)).to_be(decorgen.signature(b))
    decorgen.reset_cache()
    expect(decorgen.signature(decorgen.def(a.id))).to_be(decorgen.signature(a))
    decorgen.reset_cache()
    local rebuilt = decorgen.def("dg:relic:not_a_civ:3")
    expect(rebuilt.set).to_be("velari")
    local keep = decorgen.keepsake(4)
    local kid = keep.id
    decorgen.reset_cache()
    expect(decorgen.def(kid).source).to_be("keep")
    expect(decorgen.signature(decorgen.def(kid))).to_be(decorgen.signature(keep))
    expect(a.comfort).to_be(1)
    expect(a.price).to_be(0)
    expect(a.source).to_be("relic")
    expect(a.set).to_be("velari")
    expect(a.set_name).to_be("Velari corner")
    local oq = decorgen.from_civ(11, "relic", oquun())
    expect(decorgen.signature(oq) == decorgen.signature(a)).to_be(false)
    expect(oq.set_name).to_be("Oquun corner")
    local again = decorgen.keepsake(4)
    expect(decorgen.signature(decorgen.def(again.id))).to_be(decorgen.signature(again))
    expect(decorgen.signature(nil)).to_be("")
    expect(decorgen.parse(nil)).to_be(nil)
    expect(decorgen.parse("lamp")).to_be(nil)
    expect(decorgen.def("lamp")).to_be(nil)
    expect(decorgen.def("nope")).to_be(nil)
    expect(#decorgen.forms()).to_be(5)
    expect(#decorgen.families()).to_be(3)
    -- an undressed civ, a civ with no axes, and a nil civ still build
    local bare = { id = "bare", name = "Bare", index = 3, massing = "cluster", generated = true,
      axes = velari().axes,
      language = { edge = "hard", aperture = "slot", symmetry = { n = 0 }, primitives = {} },
      materials = { dominant = {}, accent = {}, rare = { id = "amethyst" } } }
    local piece = decorgen.from_civ(3, "stall", bare)
    expect(piece.prim).to_be("box")
    expect(piece.sym).to_be(1)
    expect(piece.glow >= 0.55).to_be(true)
    local capped = decorgen.from_civ(4, "relic", { id = "wide", name = "Wide", index = 1, massing = "ring",
      axes = velari().axes, language = { materials = velari().language.materials, symmetry = { n = 9 },
        primitives = velari().language.primitives, edge = "serrated", aperture = "hex" } })
    expect(capped.sym).to_be(7)
    expect(decorgen.from_civ(8, "relic", { id = "plain", name = "Plain" }).edge).to_be("chamfer")
    expect(decorgen.from_civ(9, "relic", nil).set).to_be("velari")
    local stone = decorgen.keepsake(2, "nope")
    expect(stone.set).to_be("stone")
    local seen = {}
    for s = 1, 40 do seen[decorgen.keepsake(1000 + s).set] = true end
    expect(seen.stone and seen.crystal and seen.flora).to_be_truthy()
    local fm = data.load("meshes/furniture.lua")
    local forms = {}
    for s = 1, 80 do
      local d = decorgen.from_civ(2000 + s, "relic", velari())
      forms[d.form] = d
      expect(saucer.mesh.build(fm.furniture(d)) ~= nil).to_be(true)
    end
    expect(forms.urn and forms.idol and forms.lantern and forms.plaque and forms.hanging).to_be_truthy()
    for _, fam in ipairs(decorgen.families()) do
      expect(saucer.mesh.build(fm.furniture(decorgen.keepsake(50, fam.id))) ~= nil).to_be(true)
    end
  end)

  it("many seeds of one civ are all different", function()
    civs.use(42)
    local seen = {}
    for s = 1, 48 do
      local sig = decorgen.signature(decorgen.from_civ(3000 + s, "relic", velari()))
      expect(seen[sig]).to_be(nil)
      seen[sig] = true
    end
    local site = { relic = true, relic_civ = true, seed = 77 }
    local vy = decorgen.relic_piece(site)
    expect(vy.set).to_be("vyrr")
    expect(decorgen.signature(decorgen.def(vy.id))).to_be(decorgen.signature(vy))
    -- (add-civ-cohorts: 999 is now a real far-cohort civ, 62 * 16 + 7; 992 = 62 * 16 + 0 is no civ at all)
    expect(decorgen.relic_piece({ relic = true, seed = 5, civ = 999 }).set).to_be(civs.get(42, 999).id)
    local odd = { relic = true, seed = 5, civ = 992 }
    expect(decorgen.relic_piece(odd).set).to_be("velari")
  end)
end)

describe("lazy curios", function()
  it("stepping an untouched game does not create p.home.curios", function()
    local st = new_state()
    local p = st.players[1]
    expect(game.VERSION).to_be(27)
    expect(p.home).to_be(nil)
    run(st, 5)
    expect(p.home).to_be(nil)
    expect(landing.souvenir(st, p)).to_be(nil)
    expect(relicloot.decor(nil)).to_be(nil)
    expect(relicloot.decor({ relic = true })).to_be(nil)
    expect(cities.souvenir(nil)).to_be(nil)
    expect(cities.souvenir({ city = true })).to_be(nil)
    expect(decorgen.planet_piece(nil)).to_be(nil)
    expect(decorgen.stall_piece({ seed = 1 })).to_be(nil)
    expect(decorgen.relic_piece({ seed = 1 })).to_be(nil)
    expect(decorgen.claim(st, p, "decor:relic:1", ctx)).to_be(false)
    expect(p.home).to_be(nil)
    local bits = decorgen.planner_bits(st, p, ctx)
    expect(#bits.sets).to_be(0)
    expect(#bits.rest).to_be(0)
    expect(p.home).to_be(nil)
  end)
end)

describe("sources", function()
  it("relic, landing and stall offers use their own child seeds", function()
    civs.use(42)
    local site = { relic = true, city = true, seed = 4242, civ = 1 }
    local salts = { { "relic_loot", 0 }, { "request", 1 }, { "dish", 1 }, { "dormant", 1 }, { "flora", 1 }, { "market", 1 } }
    local before = {}
    for i, s in ipairs(salts) do before[i] = roll(site.seed, s[1], s[2]) end
    local relic = decorgen.relic_piece(site)
    local stall = decorgen.stall_piece(site)
    local keep = decorgen.planet_piece(site)
    expect(relic.source).to_be("relic")
    expect(stall.source).to_be("stall")
    expect(keep.source).to_be("keep")
    expect(relic.seed ~= stall.seed and stall.seed ~= keep.seed and relic.seed ~= keep.seed).to_be(true)
    expect(relicloot.decor(site).id).to_be(relic.id)
    expect(cities.souvenir(site).id).to_be(stall.id)
    for i, s in ipairs(salts) do
      expect(roll(site.seed, s[1], s[2])).to_be(before[i])
    end
    local st = new_state()
    local posted = ""
    for i, tr in ipairs(st.traders or {}) do
      for _, r in ipairs(tr.requests or {}) do
        posted = posted .. i .. (r.cat or "") .. tostring(r.civ) .. "|"
      end
    end
    decorgen.offers(st, st.players[1])
    local after = ""
    for i, tr in ipairs(st.traders or {}) do
      for _, r in ipairs(tr.requests or {}) do
        after = after .. i .. (r.cat or "") .. tostring(r.civ) .. "|"
      end
    end
    expect(after).to_be(posted)
    expect(st.players[1].home).to_be(nil)
  end)

  it("a relic piece and a souvenir are pocketed once", function()
    local st = new_state()
    local p = st.players[1]
    p.berth = { phase = "landed", kind = "surface", site = 1 }
    expect(landing.souvenir(st, p)).to_be(nil)
    st.sector.sites[1].city = true
    st.sector.sites[1].seed = 4242
    st.sector.sites[1].civ = 2
    local keep, idx = landing.souvenir(st, p)
    expect(idx).to_be(1)
    expect(keep.source).to_be("keep")
    expect(decorgen.claim(st, p, "decor:keep:1", nil)).to_be(true)
    expect(p.home.curios.claimed["decor:keep:1"]).to_be(keep.id)
    expect(p.decor.store[keep.id]).to_be(1)
    expect(decorgen.claim(st, p, "decor:keep:1", ctx)).to_be(false)
    expect(heard("You already pocketed that.")).to_be(true)
    expect(#decorgen.offers(st, p)).to_be(0)
    st.sector.sites[2] = { relic = true, seed = 77, civ = 1, id = 2, pos = st.sector.sites[2].pos }
    p.looted["9:1"] = true
    p.site = 1
    expect(#decorgen.offers(st, p)).to_be(1) -- stall only; relic not looted
    p.looted["2:1"] = true
    local relic = relicloot.decor(st.sector.sites[2])
    local offers = decorgen.offers(st, p)
    expect(#offers).to_be(2)
    expect(offers[1].key < offers[2].key).to_be(true)
    expect(decorgen.claim(st, p, "decor:relic:2", ctx)).to_be(true)
    expect(heard("Pocketed a ")).to_be(true)
    expect(decorgen.claim(st, p, "decor:stall:1", ctx)).to_be(true)
    expect(p.decor.store[relic.id]).to_be(1)
    expect(decorgen.claim(st, p, "decor:nope", ctx)).to_be(false)
    expect(p.home.curios.claimed["decor:nope"]).to_be(nil)
  end)
end)

describe("sets", function()
  it("three matching pieces in one room add one comfort", function()
    civs.use(42)
    local st = new_state()
    local p = st.players[1]
    local picked, seen = {}, {}
    for s = 1, 80 do
      local d = decorgen.from_civ(4000 + s, "relic", velari())
      if d.place == "floor" and not seen[d.form] then
        seen[d.form] = d
        picked[#picked + 1] = d
        if #picked == 3 then break end
      end
    end
    expect(#picked).to_be(3)
    for i, d in ipairs(picked) do put(p, i, d.id, 1, -6.5 + i, 1.2) end
    expect(decorgen.room_of(p, 1, -6, 1.2)).to_be("Living room")
    expect(decorgen.room_of(p, 1, 0, 0)).to_be("deck1")
    local sets = decorgen.sets(st, p)
    expect(#sets).to_be(1)
    expect(sets[1].name).to_be("Velari corner")
    expect(sets[1].bonus).to_be(1)
    expect(sets[1].room).to_be("Living room")
    expect(decor.comfort(st, p)).to_be(4)
    local defs = decor.defs()
    expect(defs.regen_per_point).to_be(0.02)
    expect(defs.regen_cap).to_be(0.5)
    expect(decor.regen_factor(st, p)).to_be(1 + math.min(0.5, 4 * 0.02))
    -- stored pieces do not count, and two in the room is not a set
    p.decor.placed[3].deck, p.decor.placed[3].x, p.decor.placed[3].z = 2, 3, 4
    expect(decorgen.room_of(p, 2, 3, 4)).to_be("Bedroom")
    expect(#decorgen.sets(st, p)).to_be(0)
    expect(decor.comfort(st, p)).to_be(3)
    p.decor.placed[3].deck, p.decor.placed[3].x, p.decor.placed[3].z = 1, -3.2, 1.2
    local before = decor.comfort(st, p)
    -- a different civ is its own corner
    local oq = {}
    local got = {}
    for s = 1, 80 do
      local d = decorgen.from_civ(5000 + s, "stall", oquun())
      if not got[d.form] then
        got[d.form] = d
        oq[#oq + 1] = d
        if #oq == 3 then break end
      end
    end
    for i, d in ipairs(oq) do put(p, 10 + i, d.id, 1, -6.5 + i, -1.5) end
    local both = decorgen.sets(st, p)
    expect(#both).to_be(2)
    expect(decor.comfort(st, p) > before).to_be(true)
    -- an unknown placed kind is ignored
    put(p, 30, "not-a-piece", 1, -4, 3)
    expect(#decorgen.sets(st, p)).to_be(2)
    local v = fake_view()
    local n = render.decor(v, nil, p, { pos = { 0, 0, 0 }, yaw = 0, roll = 0, scale = 1 }, st)
    expect(n >= #picked).to_be(true)
  end)

  it("a second of the same form counts half, and a fourth piece does not add another bonus", function()
    civs.use(42)
    local st = new_state()
    local p = st.players[1]
    local urns = {}
    for s = 1, 200 do
      local d = decorgen.from_civ(6000 + s, "relic", velari())
      if d.form == "urn" then urns[#urns + 1] = d end
      if #urns == 4 then break end
    end
    expect(#urns).to_be(4)
    for i = 1, 3 do put(p, i, urns[i].id, 1, -6.5 + i, 1.2) end
    expect(decor.comfort(st, p)).to_be(2) -- 1 + 1/2 + 1/4 + 1, floored
    expect(decorgen.sets(st, p)[1].bonus).to_be(1)
    put(p, 4, urns[4].id, 1, -3.2, 1.2)
    expect(#decorgen.sets(st, p)).to_be(1)
    expect(decor.comfort(st, p)).to_be(2)
    expect(#decorgen.sets(st, { decor = nil })).to_be(0)
  end)
end)

describe("guests and the panel", function()
  it("a guest pockets into the host store and may place it", function()
    local st = new_state(2)
    wake(st)
    local h, g = st.players[1], st.players[2]
    g.ship.pos = { h.ship.pos[1] + 20, h.ship.pos[2], h.ship.pos[3] }
    g.ship.vel = { 0, 0, 0 }
    coop.dock(st, h, g, ctx)
    expect(coop.dock(st, g, h, ctx)).to_be(true)
    expect(coop.visit(st, g, h, ctx)).to_be(true)
    local site = st.sector.sites[1]
    local saved = { relic = site.relic, seed = site.seed, civ = site.civ }
    site.relic, site.seed, site.civ = true, 77, 1
    g.looted["1:1"] = true
    expect(decorgen.claim(st, g, "decor:relic:1", ctx)).to_be(true)
    local id = h.home.curios.claimed["decor:relic:1"]
    expect(id).to_be_truthy()
    expect(h.decor.store[id]).to_be(1)
    expect(g.home).to_be(nil)
    expect(g.decor).to_be(nil)
    site.relic, site.seed, site.civ = saved.relic, saved.seed, saved.civ
    g.vbody.pos = { 0, layout.base().decks[1].floor, 30 }
    homeedit.enter(st, g, ctx)
    expect(homeedit.start_store(st, g, id, ctx)).to_be(true)
    expect(homeedit.place_now(st, g, ctx, 1, -6, 1.2, 0)).to_be(true)
    expect(h.decor.placed[#h.decor.placed].kind).to_be(id)
    expect(h.decor.store[id]).to_be(nil)
    expect(home.sleep(st, g, ctx)).to_be(false)
    expect(homeedit.guest_may("lab")).to_be(false)
    expect(homeedit.guest_may("trade")).to_be(false)
    expect(homeedit.guest_may("hatch")).to_be(false)
    expect(homeedit.guest_may("kitchen")).to_be(true)
  end)

  it("one same-tick pocket wins", function()
    local st = new_state(2)
    wake(st)
    local h, g = st.players[1], st.players[2]
    g.visiting = 1
    st.sector.sites[1].relic = true
    st.sector.sites[1].seed = 99
    st.sector.sites[1].civ = 1
    h.looted["1:4"] = true
    g.looted["1:4"] = true
    st.tick = 3
    local key = "decor:relic:1"
    decorgen.request(st, h, { kind = "claim", key = key })
    decorgen.request(st, g, { kind = "claim", key = key })
    decorgen.request({ players = {} }, h, { kind = "nope" })
    decorgen.resolve(st, ctx)
    expect(h.decor.store[h.home.curios.claimed[key]]).to_be(1)
    expect(heard("That was taken.")).to_be(true)
    decorgen.reset_queue()
    decorgen.resolve(st, ctx)
    decorgen.request(st, h, { kind = "nope" })
    decorgen.resolve(st, ctx)
    expect(h.decor.store[h.home.curios.claimed[key]]).to_be(1)
  end)

  it("the planner lists a pocket, a stored piece and a corner", function()
    civs.use(42)
    local st = new_state()
    wake(st)
    local p = st.players[1]
    local urns = {}
    for s = 1, 200 do
      local d = decorgen.from_civ(7000 + s, "relic", velari())
      if d.form == "idol" then urns[#urns + 1] = d end
      if #urns == 3 then break end
    end
    for i = 1, 3 do put(p, i, urns[i].id, 1, -6.5 + i, 1.2) end
    st.sector.sites[1].city = true
    st.sector.sites[1].seed = 15
    st.sector.sites[1].civ = 1
    p.site = 1
    local rows = decor.planner_rows(st, p, ctx)
    local corner = row(rows, "Velari corner")
    expect(corner).to_be_truthy()
    expect(corner.enabled).to_be(false)
    local pocket = row(rows, "Pocket ")
    expect(pocket).to_be_truthy()
    expect(pocket.text:find("(stall)", 1, true)).to_be_truthy()
    pocket.act(st, p)
    expect(p.home).to_be(nil)
    decorgen.resolve(st, ctx)
    expect(p.home.curios.claimed["decor:stall:1"]).to_be_truthy()
    local id = p.home.curios.claimed["decor:stall:1"]
    local place = row(decor.planner_rows(st, p, ctx), "Place " .. decor.furniture(id).name)
    expect(place).to_be_truthy()
    place.act(st, p)
    expect(homeedit.holding(p).kind).to_be(id)
    expect(p.panel).to_be(false)
  end)
end)

describe("the stall", function()
  it("a city stall is drawn up close and not from far away", function()
    civs.use(42)
    local site = { city = true, seed = 42, civ = 1 }
    expect(decorgen.stall_at(nil, nil)).to_be(nil)
    expect(decorgen.stall_at(site, { city = { districts = { { id = 1 } } } })).to_be(nil)
    local ruin = { city = { port = 2, districts = {
      { id = 1, kind = "residential", pos = { 0, 1, 0 } },
      { id = 2, kind = "market", role = "market", pos = { 100, 2, 400 } },
    } } }
    local spot = decorgen.stall_at(site, ruin)
    expect(spot.district).to_be(2)
    expect(spot.pos[3]).to_be(400 - 72)
    expect(#decorgen.stall_parts(nil)).to_be(0)
    expect(#decorgen.stall_parts(decorgen.stall_piece(site)) > 0).to_be(true)
    local near = fake_view()
    expect(render.draw_stall(near, nil, site, ruin, { pos = spot.pos })).to_be(1)
    expect(near.calls).to_be(1)
    local far = fake_view()
    expect(render.draw_stall(far, nil, site, ruin, { pos = { 0, 0, 0 } })).to_be(0)
    expect(far.calls).to_be(0)
    expect(render.draw_stall(near, nil, { city = true }, ruin, { pos = spot.pos })).to_be(0)
    expect(render.draw_stall(nil, nil, site, ruin, { pos = spot.pos })).to_be(0)
    local port_only = { city = { port = 1, districts = { { id = 1, kind = "spaceport", pos = { 5, 0, 9 } } } } }
    expect(decorgen.stall_at(site, port_only).district).to_be(1)
  end)
end)
