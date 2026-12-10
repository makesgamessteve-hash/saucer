-- SPDX-License-Identifier: MIT
-- add-fold-annex: the free stub, the first-visit message, unfurling, entry
-- and exit, anchor-only costs, the first-relic guarantee, and a fold refused
-- while anyone is in the Annex. A missing p.home.annex is the free stub.
-- VERSION is 26.
local annex = require("sim.annex")
local avatar = require("sim.avatar")
local galaxy = require("sim.galaxy")
local game = require("sim.game")
local garden = require("sim.garden")
local homeedit = require("sim.homeedit")
local items = require("sim.items")
local layout = require("sim.layout")
local save = require("sim.save")
local sector = require("sim.sector")
local walkgrid = require("sim.walkgrid")

local ctx = game.ctx

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  return st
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

local function stick(o)
  return {
    axis = function(_, k) return o[k] or 0 end,
    held = function(_, k) return o.held == k end,
    pressed = function() return false end,
  }
end

describe("annex", function()
  before_each(function() annex.reset_queue() end)

  it("a new game has the bedroom fold door and no annex table", function()
    local st = new_state()
    local p = st.players[1]
    local L = layout.base()
    expect(game.VERSION).to_be(27)
    expect(p.home).to_be(nil)
    expect(annex.segments(p)).to_be(1)
    expect(annex.room_of(p, "1:L")).to_be(nil)
    expect(L.annex_door ~= nil).to_be(true)
    expect(L.nav.nodes.annex_door ~= nil).to_be(true)
    expect(avatar.nav_path(L, "bed_door_n", "annex_door") ~= nil).to_be(true)
    expect(walkgrid.stations_ok(L)).to_be(true)
    local ids = {}
    for _, r in ipairs(annex.rooms()) do ids[r.id] = r.anchors end
    expect(ids.greenhouse).to_be(1)
    expect(ids.workshop).to_be(1)
    expect(ids.trophy).to_be(1)
    expect(ids.aquarium).to_be(1)
    expect(ids.observatory).to_be(1)
    expect(ids.larder).to_be(1)
    expect(ids.sauna).to_be(1)
    expect(ids.pool).to_be(2)
    expect(annex.cost("pool")).to_be(2)
    expect(annex.cost("greenhouse", true)).to_be(1)
    game.step(st, { { pressed = function() return false end, axis = function() return 0 end, held = function() return false end } }, 1 / 60)
    expect(p.home).to_be(nil)
  end)

  it("the first visit explains the fold, and the way back keeps the pose", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    p.body.pos = { 7.0, -3.0, 2.6 }
    p.body.yaw = 1.5708
    expect(annex.enter(st, p, ctx)).to_be(true)
    expect(p.annex_run ~= nil).to_be(true)
    expect(math.abs(p.annex_run.body.yaw) < 0.02).to_be(true)
    expect(math.abs(p.annex_run.body.pos[1]) < 0.05).to_be(true)
    expect(p.annex_run.body.pos[3] > 0.5).to_be(true)
    expect(heard(p, annex.GREET)).to_be(true)
    expect(p.home.annex.seen).to_be(true)
    expect(annex.segments(p)).to_be(1)
    expect(annex.exit(st, p, ctx)).to_be(true)
    expect(p.annex_run).to_be(nil)
    expect(math.abs(p.body.pos[1] - layout.base().annex_door.back[1]) < 0.05).to_be(true)
    expect(heard(p, "You step back into the bedroom.")).to_be(true)
    expect(annex.enter(st, p, ctx)).to_be(true)
    local n = 0
    for _, m in ipairs(p.msgs) do if m.text == annex.GREET then n = n + 1 end end
    expect(n).to_be(1)
  end)

  it("walking into the membrane enters, and walking back leaves", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    local door = layout.base().annex_door
    p.body.pos = { (door.opening[1] + door.opening[3]) / 2, -3, (door.opening[2] + door.opening[4]) / 2 }
    p.body.yaw = door.yaw
    expect(annex.try_enter(st, p, ctx)).to_be(true)
    expect(p.annex_run ~= nil).to_be(true)
    p.annex_run.body.pos = { 0, 0, 0.5 }
    p.annex_run.body.yaw = math.pi
    annex.step(st, p, stick({ move_z = 1 }), 1, ctx)
    expect(p.annex_run).to_be(nil)
  end)

  it("the shimmer stops you until an anchor unfurls a segment", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    expect(annex.unfurl(st, p, ctx)).to_be(false)
    expect(p.home == nil or p.home.annex == nil).to_be(true)
    expect(annex.enter(st, p, ctx)).to_be(true)
    p.annex_run.body.pos = { 0, 0, 7.9 }
    p.annex_run.body.yaw = 0
    annex.step(st, p, stick({ move_z = 1 }), 1, ctx)
    expect(heard(p, annex.STEADY)).to_be(true)
    expect(annex.segments(p)).to_be(1)
    local anchor = annex.item(p)
    p.hold[#p.hold + 1] = anchor
    expect(items.sellable(anchor)).to_be(false)
    local credits = p.credits
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.segments(p)).to_be(2)
    expect(annex.count(p)).to_be(0)
    expect(p.credits).to_be(credits)
    expect(#annex.bays(p)).to_be(4)
    expect(homeedit.undo(st, p, ctx)).to_be(true)
    expect(annex.segments(p)).to_be(1)
    expect(annex.count(p)).to_be(1)
    expect(heard(p, "The anchor is back.")).to_be(true)
  end)

  it("a greenhouse costs one anchor and is always lit; the pool costs two and can be fitted", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    p.credits = 80
    annex.enter(st, p, ctx)
    expect(annex.fit(st, p, "1:L", "greenhouse", ctx)).to_be(false)
    expect(annex.count(p)).to_be(0)
    annex.grant(p, 1)
    expect(annex.fit(st, p, "1:L", "greenhouse", ctx)).to_be(true)
    expect(annex.room_of(p, "1:L")).to_be("greenhouse")
    expect(p.credits).to_be(80)
    expect(annex.count(p)).to_be(0)
    local box = annex.room_box(p, "1:L")
    local cx = (box[1] + box[3]) / 2
    local cz = (box[2] + box[4]) / 2
    local _, why = garden.light_factor(layout.base(), p, annex.DECK, cx, cz)
    expect(why).to_be("greenhouse")
    local _, dim = garden.light_factor(layout.base(), p, 2, 2.2, 4.0)
    expect(dim).to_be("dim")
    annex.grant(p, 2)
    expect(annex.fit(st, p, "1:R", "pool", ctx)).to_be(true)
    expect(annex.room_of(p, "1:R")).to_be("pool")
    expect(annex.count(p)).to_be(0)
    expect(annex.room_box(p, "1:R") ~= nil).to_be(true)
    expect(annex.fit(st, p, "9:L", "workshop", ctx)).to_be(false)
    annex.grant(p, 1)
    expect(annex.fit(st, p, "1:L", "workshop", ctx)).to_be(true)
    expect(annex.room_of(p, "1:L")).to_be("workshop")
    expect(annex.count(p)).to_be(0)
    expect(homeedit.undo(st, p, ctx)).to_be(true)
    expect(annex.room_of(p, "1:L")).to_be("greenhouse")
    expect(annex.count(p)).to_be(1)
  end)

  it("the workshop spends a material and the trophy hall keeps a find", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 2)
    expect(annex.fit(st, p, "1:L", "workshop", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "trophy", ctx)).to_be(true)
    expect(annex.enter(st, p, ctx)).to_be(true)
    p.annex_run.room = "1:L"
    expect(annex.use_room(st, p, ctx)).to_be(false)
    p.hold[#p.hold + 1] = items.stamp(p, { type = "plate", name = "Hull Plate", size = 2, category = "material",
      value = 25, ident = true }, 1, nil)
    expect(annex.craft(st, p, ctx)).to_be(true)
    expect(p.decor.store.lamp >= 1).to_be(true)
    p.annex_run.room = "1:R"
    expect(annex.trophy_put(st, p, ctx)).to_be(false)
    p.hold[#p.hold + 1] = items.stamp(p, { type = "lens", name = "Lens", size = 1, category = "curio",
      value = 60, ident = true }, 1, nil)
    expect(annex.trophy_put(st, p, ctx)).to_be(true)
    expect(#p.home.annex.trophies).to_be(1)
    expect(p.home.annex.trophies[1].name).to_be("Lens")
  end)

  it("folding is refused while someone is in the Annex", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    expect(annex.enter(st, p, ctx)).to_be(true)
    local ok, why = galaxy.propose(st, p, 2, ctx)
    expect(ok).to_be(false)
    expect(why).to_be(annex.OCCUPIED)
    expect(heard(p, annex.OCCUPIED)).to_be(true)
    expect(select(2, galaxy.ready(st, p))).to_be(annex.OCCUPIED)
    expect(not st.jump).to_be(true)
    annex.exit(st, p, ctx)
    expect(galaxy.ready(st, p)).to_be(true)
  end)

  it("a guest fits the host's bay and spends the host's anchor", function()
    local st = new_state(2)
    local host, guest = st.players[1], st.players[2]
    on_foot(host)
    on_foot(guest)
    guest.visiting = 1
    guest.vbody = avatar.new(layout.base(), layout.base().nav.nodes.annex_door, 1.57)
    annex.grant(host, 2)
    local credits = host.credits
    expect(annex.enter(st, guest, ctx)).to_be(true)
    expect(guest.annex_run.host).to_be(host.index)
    expect(host.home.annex.seen).to_be(true)
    expect(guest.home).to_be(nil)
    expect(annex.unfurl(st, guest, ctx)).to_be(true)
    expect(annex.segments(host)).to_be(2)
    expect(annex.fit(st, guest, "1:L", "greenhouse", ctx)).to_be(true)
    expect(annex.room_of(host, "1:L")).to_be("greenhouse")
    expect(annex.count(host)).to_be(0)
    expect(host.credits).to_be(credits)
    expect(annex.occupied(st, host)).to_be(true)
    local ok, why = galaxy.propose(st, host, 2, ctx)
    expect(ok).to_be(false)
    expect(why).to_be(annex.OCCUPIED)
    expect(heard(host, annex.OCCUPIED)).to_be(true)
  end)

  it("two fits of one bay on one tick use the loot tie-break", function()
    local st = new_state(2)
    st.tick = 1
    local host, guest = st.players[1], st.players[2]
    on_foot(host)
    on_foot(guest)
    guest.visiting = 1
    annex.grant(host, 1)
    annex.queue_fit(host, "1:L", "greenhouse")
    annex.queue_fit(guest, "1:L", "workshop")
    annex.resolve(st, ctx)
    expect(annex.room_of(host, "1:L")).to_be("workshop")
    expect(heard(host, "That was taken.")).to_be(true)
    -- (add-wonders-coop: player 2's own bay 1:L shows the Navigator's free Observatory; nothing was fitted there)
    expect(annex.progress(guest).rooms["1:L"]).to_be(nil)
  end)

  it("the first relic out of the home sector always drops one anchor", function()
    for seed = 1, 24 do
      expect(annex.drop_count(1, seed, 1, 0)).to_be(1)
      expect(annex.drop_count(sector.RELIC_FIRST, seed, 3, 2)).to_be(1)
    end
    local zero, one, two = 0, 0, 0
    for seed = 1, 200 do
      local n = annex.drop_count(2, seed, 1, 1)
      if n == 0 then zero = zero + 1 elseif n == 1 then one = one + 1 else two = two + 1 end
    end
    expect(one > zero and one > two).to_be(true)
    local fz, ft = 0, 0
    for seed = 1, 200 do
      local n = annex.drop_count(6, seed * 3, 3, 4)
      if n == 0 then fz = fz + 1 elseif n == 2 then ft = ft + 1 end
    end
    expect(ft > fz).to_be(true)
    local st = new_state()
    local p = st.players[1]
    st.sector_id = sector.RELIC_FIRST
    local site = st.sector.sites[1]
    site.relic, site.seed = true, 99
    local ruin = { origin = { 0, 0, 0 }, slots = { { warren = true, pos = { 4, 1, 2 } } } }
    local cands = annex.loot_candidates(st, p, 1, ruin)
    expect(#cands).to_be(1)
    expect(cands[1].kind).to_be("fold_anchor")
    expect(cands[1].item.unique).to_be(true)
    game.pick_up(st, p, cands[1], 1)
    expect(annex.count(p)).to_be(1)
    expect(items.sellable(p.hold[#p.hold])).to_be(false)
    expect(heard(p, "Got a Fold Anchor")).to_be(true)
    expect(#annex.loot_candidates(st, p, 1, ruin)).to_be(0)
  end)

  it("a version 25 save with no annex table is the free stub", function()
    local st = new_state()
    local rec = save.record(st)
    rec.version = 25
    local st2 = { players = { {} } }
    expect(save.apply(st2, rec, game)).to_be(true)
    local p = st2.players[1]
    expect(p.home == nil or p.home.annex == nil).to_be(true)
    expect(annex.segments(p)).to_be(1)
    expect(#annex.bays(p)).to_be(2)
    expect(game.VERSION).to_be(27)
  end)

  it("the bay panel offers the rooms and queues the fit", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 1)
    p.annex_bay = "1:R"
    local rows = annex.rows(st, p)
    expect(rows[1].text:find("Greenhouse", 1, true) ~= nil).to_be(true)
    rows[1].act(st, p)
    expect(p.panel).to_be(false)
    annex.resolve(st, ctx)
    expect(annex.room_of(p, "1:R")).to_be("greenhouse")
  end)

  it("refuses a second fit, a full corridor, and a vault that is not a relic", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.reset_cache()
    expect(annex.cost("no-such-room")).to_be(nil)
    expect(annex.enter(st, p, ctx)).to_be(true)
    expect(annex.enter(st, p, ctx)).to_be(false)
    p.mode = "helm"
    expect(annex.try_enter(st, p, ctx)).to_be(false)
    p.mode = "walk"
    annex.exit(st, p, ctx)
    expect(annex.exit(st, p, ctx)).to_be(false)
    expect(annex.try_enter(st, p, ctx)).to_be(false)
    annex.grant(p, 1)
    expect(annex.fit(st, p, "nope", "greenhouse", ctx)).to_be(false)
    expect(annex.fit(st, p, "1:L", "nope", ctx)).to_be(false)
    expect(annex.fit(st, p, "1:L", "greenhouse", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:L", "greenhouse", ctx)).to_be(false)
    local a = annex.ensure(p)
    a.segments = annex.MAX_SEG
    expect(annex.unfurl(st, p, ctx)).to_be(false)
    expect(annex.revert(p, nil)).to_be(false)
    expect(annex.enter(st, p, ctx)).to_be(true)
    p.annex_run.room = "1:L"
    expect(annex.use_room(st, p, ctx)).to_be(true)
    expect(heard(p, "The light never goes out")).to_be(true)
    p.annex_run.body.pos = { 0, 0, 1.0 }
    p.annex_run.room = nil
    annex.use(st, p, ctx)
    expect(p.annex_run).to_be(nil)
    expect(#annex.loot_candidates(st, p, 1, { origin = { 0, 0, 0 }, slots = {} })).to_be(0)
    local _, yaw = annex.viewpoint(st, { annex_run = {} })
    expect(yaw).to_be(0)
    annex.queue_unfurl(p)
    annex.resolve(st, ctx)
    expect(annex.resolve(st, ctx) == nil).to_be(true)
  end)
end)
