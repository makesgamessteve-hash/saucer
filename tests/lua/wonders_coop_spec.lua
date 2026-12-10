-- SPDX-License-Identifier: MIT
-- add-wonders-coop (endless plane Phase 6): going-ons and the wonder library (render only), a Haven's light, and the
-- co-op roles that give player 2 work (Navigator in the Observatory, Archivist, Lookout, Salvager).
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local gon = require("sim.goingons")
local crew = require("sim.crew")
local annex = require("sim.annex")
local haven = require("sim.haven")
local atlas = require("sim.atlas")
local panel = require("sim.panel")
local view = require("view.goingons")

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  for _, p in ipairs(st.players) do p.mode, p.panel = "helm", false end
  return st
end
local function heard(p, s)
  for _, m in ipairs(p.msgs or {}) do if (m.text or ""):find(s, 1, true) then return true end end
  return false
end
local function find_wonder(seed)
  for _, s in ipairs(galaxy.reach(seed, 1, 420)) do if s.wonder then return s end end
end
local function fake_3d()
  local v = { meshes = 0, boards = 0 }
  function v:mesh() self.meshes = self.meshes + 1 end
  function v:billboard() self.boards = self.boards + 1 end
  return v, { tex = { glow = 1 }, pal = { base = 1 } }
end
local function copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, x in pairs(t) do o[k] = copy(x) end
  return o
end
local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, x in pairs(a) do if not same(x, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

describe("going-ons and wonders", function()
  it("gives every system a going-on from its aspect and one from its zone's fate, all with poses", function()
    galaxy.use(42, "plane")
    expect(#gon.ASPECT).to_be(9)
    local kinds = {}
    for _, s in ipairs(galaxy.reach(42, 1, 120)) do
      local list = gon.of(42, s.id)
      expect(#list >= 1).to_be(true)
      for _, g in ipairs(list) do kinds[g.kind] = true expect(gon.NAMES[g.kind] ~= nil).to_be(true) end
    end
    local n = 0
    for _ in pairs(kinds) do n = n + 1 end
    expect(n >= 6).to_be(true)
    -- every kind poses something round its anchor, as a pure function of (t, eye)
    local all = {}
    for _, k in ipairs(gon.ASPECT) do all[#all + 1] = k end
    for _, k in pairs(gon.FATE) do all[#all + 1] = k end
    for _, k in ipairs(all) do
      local a = view.pose(k, { 0, 0, 0 }, 1000, 7, 12.5, { 3000, 200, 0 })
      local b = view.pose(k, { 0, 0, 0 }, 1000, 7, 12.5, { 3000, 200, 0 })
      expect(#a > 0).to_be(true)
      expect(same(a, b)).to_be(true)
      for _, o in ipairs(a) do expect(require("lib.vec").dist(o.pos, { 0, 0, 0 }) < 1000 * 8).to_be(true) end
    end
    -- shadows are gone when you come near
    expect(#view.pose("shadows", { 0, 0, 0 }, 1000, 7, 0, { 9000, 0, 0 })).to_be(4)
    expect(#view.pose("shadows", { 0, 0, 0 }, 200, 7, 0, { 0, 0, 0 })).to_be(0)
  end)

  it("draws a wonder big and slow far off in a wonder system, with a lead, and never touches the state", function()
    galaxy.use(42, "plane")
    local st = new_state()
    local w = find_wonder(42)
    expect(w ~= nil).to_be(true)
    game.enter_sector(st, w.id)
    local wd = gon.wonder(st)
    expect(wd.kind).to_be(w.wonder)
    expect(require("lib.vec").dist(wd.pos, st.sector.arrival) > 1200).to_be(true)
    expect(heard(st.players[1], "A wonder: " .. wd.name)).to_be(true)
    expect(gon.lead(st, w.id) ~= nil).to_be(true)
    for k in pairs(gon.WONDERS) do
      expect(#view.wonder_pose({ kind = k, pos = { 0, 500, 3000 }, size = 450, seed = 5, bearing = 1 }, 3, { 0, 0, 0 }) > 3).to_be(true)
    end
    local before = copy(st)
    local v, A = fake_3d()
    local n = view.draw(v, A, st, { pos = st.sector.arrival }, 10)
    expect(n > 0).to_be(true)
    expect(v.meshes + v.boards).to_be(n)
    expect(same(before, st)).to_be(true)
    -- a system with no wonder has none
    game.enter_sector(st, 1)
    expect(gon.wonder(st)).to_be(nil)
  end)

  it("marks a Haven station from outside with its light, white once its relay is lit", function()
    local p = view.haven_pose({ 0, 0, 0 }, 1000, 1, false)
    local q = view.haven_pose({ 0, 0, 0 }, 1000, 1, true)
    expect(#p >= 10).to_be(true)
    expect(p[#p].tint[2]).to_be(1)
    expect(p[#p].tint[1] < 1).to_be(true)
    expect(q[#q].tint[1]).to_be(1)
    galaxy.use(42, "plane")
    local st = new_state()
    local hv
    for _, s in ipairs(galaxy.reach(42, 1, 60)) do if s.haven and s.id ~= 1 then hv = s break end end
    game.enter_sector(st, hv.id)
    local v, A = fake_3d()
    local with = view.draw(v, A, st, { pos = st.sector.arrival }, 1)
    local list = gon.all(st)
    local n = 0
    local L = require("sim.stationhull").for_trader(st, 1)
    for _, g in ipairs(list) do
      local c, r = gon.anchor(st, g, g.anchor == "station" and L.info.extent or nil)
      n = n + #view.pose(g.kind, c, r, g.seed, 1, st.sector.arrival)
    end
    expect(with).to_be(n + #view.haven_pose({ 0, 0, 0 }, 1, 1, false))
  end)
end)

describe("co-op roles", function()
  it("gives players 2 to 4 a free Observatory whose console is the Navigator's", function()
    local st = new_state(2)
    local p1, p2 = st.players[1], st.players[2]
    expect(annex.room_of(p1, "1:L")).to_be(nil)
    expect(annex.room_of(p2, "1:L")).to_be("observatory")
    expect(annex.rooms_map(p2)["1:L"]).to_be("observatory")
    p2.annex_run = { host = 2, room = "1:L", body = { pos = { -3, 0, 4 }, yaw = 0 } }
    expect(crew.in_observatory(st, p2)).to_be(true)
    annex.use_room(st, p2, game.ctx)
    expect(p2.panel and p2.panel.kind).to_be("navigator")
    expect(panel.find(st, p2, "Resolve past sight") ~= nil).to_be(true)
    expect(panel.find(st, p2, "Tune the Fold Core") ~= nil).to_be(true)
    expect(panel.find(st, p2, "Scan the sky") ~= nil).to_be(true)
  end)

  it("resolves the systems past sight and tunes the Fold Core while the Navigator stays at the Observatory", function()
    galaxy.use(42, "plane")
    local st = new_state(2)
    local p2 = st.players[2]
    local n = crew.halo_count(st, 1)
    expect(n > 0).to_be(true)
    local before = atlas.count(st.atlas.rev)
    crew.start(st, p2, "resolve", game.ctx)
    crew.step(st, p2, 10, game.ctx) -- not in the Observatory: paused
    expect(crew.job(st, p2).left).to_be(crew.tune().resolve_seconds)
    p2.annex_run = { host = 2, room = "1:L", body = { pos = { -3, 0, 4 }, yaw = 0 } }
    crew.step(st, p2, crew.tune().resolve_seconds + 1, game.ctx)
    expect(crew.job(st, p2)).to_be(nil)
    expect(atlas.count(st.atlas.rev)).to_be(before + n)
    expect(crew.halo_count(st, 1)).to_be(0)
    expect(heard(st.players[1], "resolved")).to_be(true)
    -- the tune: 10% off the next jump from here, spent on arrival
    local to = galaxy.reach(42, 1, 18)[1]
    local full = haven.jump_charge(st, st.players[1], to.id)
    crew.start(st, p2, "tune", game.ctx)
    crew.step(st, p2, crew.tune().tune_seconds + 1, game.ctx)
    expect(haven.jump_charge(st, st.players[1], to.id)).to_be(math.floor(full * 0.9 + 0.5))
    p2.annex_run = nil
    game.enter_sector(st, to.id)
    expect(st.crew.tuned).to_be(nil)
  end)

  it("plots a route of several jumps and drops each hop as it is flown", function()
    galaxy.use(42, "plane")
    local st = new_state(2)
    local far
    for _, s in ipairs(galaxy.reach(42, 1, 70)) do
      if galaxy.distance(42, 1, s.id) > 50 then far = s break end
    end
    local hops = copy(crew.plot(st, st.players[2], far.id, "there", game.ctx))
    expect(#hops >= 3).to_be(true)
    expect(hops[#hops]).to_be(far.id)
    local R = crew.reach(st)
    local cur = 1
    for _, h in ipairs(hops) do
      expect(galaxy.distance(42, cur, h) <= R + 1e-9).to_be(true)
      cur = h
    end
    expect(crew.next_hop(st)).to_be(hops[1])
    local tagged = false
    for _, r in ipairs(galaxy.rows(st, st.players[1], game.ctx)) do if r.text:find("ROUTE", 1, true) then tagged = true end end
    expect(tagged).to_be(true)
    game.enter_sector(st, hops[1])
    expect(crew.next_hop(st)).to_be(hops[2])
    expect(#crew.targets(st) >= 1).to_be(true)
  end)

  it("files new discoveries at the lab (Archivist) and logs going-ons from the map (Lookout), once each", function()
    galaxy.use(42, "plane")
    local st = new_state(2)
    local p2 = st.players[2]
    game.enter_sector(st, galaxy.reach(42, 1, 18)[1].id)
    local n = crew.unfiled(st)
    expect(n > 0).to_be(true)
    expect(crew.lab_row(st, p2, game.ctx) ~= nil).to_be(true)
    local c0 = p2.credits or 0
    crew.file(st, p2, game.ctx)
    expect(p2.credits).to_be(c0 + n * crew.tune().file_credits)
    expect(crew.unfiled(st)).to_be(0)
    expect(crew.lab_row(st, p2, game.ctx)).to_be(nil)
    -- the Lookout: near the station, in open space
    p2.site = 0
    p2.ship.pos = gon.anchor(st, { anchor = "station" })
    local seen = #crew.in_sight(st, p2)
    expect(seen >= 1).to_be(true)
    expect(crew.map_row(st, p2, game.ctx) ~= nil).to_be(true)
    local c1 = p2.credits
    expect(crew.log(st, p2, game.ctx)).to_be(seen)
    expect(p2.credits).to_be(c1 + seen * crew.tune().log_credits)
    expect(#crew.in_sight(st, p2)).to_be(0)
    -- the new discoveries file again
    expect(crew.unfiled(st)).to_be(seen)
  end)

  it("regrows the Drift Gleaning in co-op only (the Salvager's field), up to three finds", function()
    galaxy.use(42, "plane")
    local solo = new_state(1)
    local sid = galaxy.reach(42, 1, 18)[1].id
    game.enter_sector(solo, sid)
    solo.caches = {}
    solo.tick = crew.tune().regrow_seconds * 60
    crew.regrow(solo)
    expect(#solo.caches).to_be(0)
    local st = new_state(2)
    game.enter_sector(st, sid)
    st.caches = {}
    local every = crew.tune().regrow_seconds * 60
    for k = 1, 5 do
      st.tick = every * k
      crew.regrow(st)
    end
    expect(#st.caches).to_be(1)
    expect(#st.caches[1].items).to_be(crew.tune().glean_max)
    expect(st.caches[1].glean).to_be(true)
    st.tick = every * 6 + 1
    expect(crew.regrow(st)).to_be(nil)
  end)

  it("says the tow debt in two short lines", function()
    galaxy.use(42, "plane")
    local st = new_state(1, nil)
    local d2
    for _, s in ipairs(galaxy.reach(42, 1, 60)) do if s.plane and s.danger >= 2 and not s.haven then d2 = s break end end
    game.enter_sector(st, d2.id)
    local p = st.players[1]
    p.credits, p.ship.hull, p.site = 0, 0, 0
    local f = { saucer.input.command({}) }
    game.step(st, f, 1 / 60)
    local line
    for _, m in ipairs(p.msgs) do if m.text:find("is tow debt", 1, true) then line = m.text end end
    expect(line ~= nil).to_be(true)
    expect(#line <= 88).to_be(true)
  end)
end)

describe("the co-op role on the rail", function()
  it("names player 2's role and shows a Navigator job's progress", function()
    local st = new_state(2)
    local rail = require("view.rail")
    local function has(p, s)
      for _, l in ipairs(rail.status_lines(st, p, 19)) do if l[1]:find(s, 1, true) then return true end end
      return false
    end
    expect(has(st.players[2], "NAVIGATOR")).to_be(true)
    expect(has(st.players[1], "NAVIGATOR")).to_be(false)
    crew.start(st, st.players[2], "tune", nil)
    expect(has(st.players[2], "NAV TUNE 0%")).to_be(true)
  end)
end)
