-- SPDX-License-Identifier: MIT
-- add-zones-planner (endless plane Phase 3): influence zones cover most of the plane, a site planner decides who
-- built what and where in the setting, a variant lattice keeps nearby stations of one species apart, relic siblings
-- are neighbours, and the map shows the zones.
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local plane = require("sim.plane")
local influence = require("sim.influence")
local siteplan = require("sim.siteplan")
local sector = require("sim.sector")
local civs = require("sim.civs")
local sh = require("sim.stationhull")
local mapv = require("view.map")
local panel = require("sim.panel")

local function new_state()
  local st = {}
  game.init(st, { seed = 42, players = 1 })
  for _, p in ipairs(st.players) do p.mode, p.panel = "helm", false end
  return st
end
local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, texts = "" }
  for _, m in ipairs({ "rect", "text", "image" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "text" then
        local s = select(3, ...)
        self.texts = self.texts .. s .. "|"
        return #s * 8
      end
    end
  end
  return v
end
-- every plane system within R cells of Home
local function systems(seed, R)
  local out = {}
  for j = -R, R do
    for i = -R, R do
      local id = galaxy.id_of(seed, i, j)
      local s = id and galaxy.sector(seed, id)
      if s and s.plane then out[#out + 1] = s end
    end
  end
  return out
end
local function find(seed, R, pred)
  for _, s in ipairs(systems(seed, R)) do if pred(s) then return s end end
end

describe("zones and the site planner", function()
  it("puts most systems inside a zone, with contested borders and a few dead and ancient zones", function()
    for _, seed in ipairs({ 42, 7 }) do
      local n, dead, con, anc = 0, 0, 0, 0
      for _, s in ipairs(systems(seed, 25)) do
        n = n + 1
        if s.zone.state == "dead" then dead = dead + 1 end
        if s.zone.contested then con = con + 1 end
        if s.zone.ancient then anc = anc + 1 end
      end
      expect(dead / n < 0.2).to_be(true)
      expect(dead > 0).to_be(true)
      expect(con / n > 0.02).to_be(true)
      expect(anc > 0).to_be(true)
    end
    -- never ancient round Home
    for pj = -1, 0 do for pi = -1, 0 do expect(influence.seat(42, pi, pj).ancient).to_be(false) end end
  end)

  it("names a system by the aspect that drives its look", function()
    for _, s in ipairs(systems(42, 12)) do
      local A = plane.aspect_list()
      local mark = s.flavour and A[s.flavour].mark or "C"
      expect(s.name:sub(1, 1)).to_be(mark)
    end
  end)

  it("plans the hub, the derelicts, a city in the setting's body and a relic from the zone", function()
    expect(siteplan.plan(42, 1)).to_be(nil)
    expect(siteplan.plan(42, 5)).to_be(nil)
    local cities, relics, anchors, bodies = 0, 0, {}, {}
    for _, s in ipairs(systems(42, 14)) do
      local p = siteplan.plan(42, s.id)
      expect(p == siteplan.plan(42, s.id)).to_be(true) -- memoised
      expect(#p.sites >= 2 and #p.sites <= 5).to_be(true)
      expect(p.sites[1].civ).to_be(p.hub.civ)
      local z = s.zone
      if z.state ~= "dead" and not z.ancient then expect(p.hub.civ).to_be(civs.roster_of(42, z.civ[1])) end
      if z.ancient and z.civ[2] and civs.roster_of(42, z.civ[2]) ~= civs.roster_of(42, z.civ[1]) then
        expect(p.hub.civ).to_be(civs.roster_of(42, z.civ[2]))
      end
      for _, ps in ipairs(p.sites) do
        expect(siteplan.PLACE[ps.anchor] ~= nil).to_be(true)
        anchors[ps.anchor] = true
        expect(ps.variant >= 0 and ps.variant < 61).to_be(true)
      end
      if p.city then
        cities = cities + 1
        bodies[p.city.kit] = true
        local want = siteplan.CITY_BODY[s.setting]
        if want then expect(p.city.kit).to_be("city_" .. want) end
        expect(sector.city_of(42, s.id)).to_be(p.city.kit)
      else
        expect(sector.city_of(42, s.id)).to_be(nil)
      end
      if p.relic then relics = relics + 1 end
    end
    expect(cities > 10).to_be(true)
    expect(relics > 10).to_be(true)
    for _, a in ipairs({ "orbit", "belt", "ring", "star", "deep" }) do expect(anchors[a]).to_be(true) end
    for _, b in ipairs({ "city_planet", "city_moon", "city_asteroid" }) do expect(bodies[b]).to_be(true) end
  end)

  it("never repeats a species' blueprint within 4 cells", function()
    for ci = 1, 8 do
      for di = -4, 4 do
        for dj = -4, 4 do
          if di ~= 0 or dj ~= 0 then
            expect(siteplan.variant(10 + di, -3 + dj, ci) ~= siteplan.variant(10, -3, ci)).to_be(true)
          end
        end
      end
    end
    local P = { plate = { 0.5, 0.2, 0.1 }, trim = { 0.1, 0.6, 0.2 }, accent = { 0.2, 0.3, 0.9 }, panel = { 0, 0, 0 }, glow = { 1, 1, 1 } }
    local seen = {}
    for v = 0, 60 do
      local q = sh.variant_palette(P, v)
      local key = string.format("%.3f %.3f %.3f %.3f", q.plate[1], q.plate[2], q.trim[1], q.accent[3])
      expect(seen[key]).to_be(nil)
      seen[key] = true
      expect(q.glow).to_be(P.glow)
    end
  end)

  it("builds a plane locale from its plan, the hub's station wearing its blueprint", function()
    local s = find(42, 14, function(x) local p = siteplan.plan(42, x.id) return p.city and p.relic end)
    expect(s ~= nil).to_be(true)
    local p = siteplan.plan(42, s.id)
    local loc = sector.generate(42, s.id, s)
    expect(loc.sites[1].civ).to_be(p.hub.civ)
    for k, ps in ipairs(p.sites) do
      local site = loc.sites[k]
      expect(site.kit).to_be(ps.kit)
      expect(site.anchor).to_be(ps.anchor)
      local P = siteplan.PLACE[ps.anchor]
      local ext = sector.extent(ps.kit)
      local cy = site.pos[2] + ext[2] // 2
      expect(cy >= P[3] - 1 and cy <= P[4] + 1).to_be(true)
    end
    expect(loc.trader.variant).to_be(p.hub.variant)
    expect(loc.traders[2].outpost).to_be(true)
    local relic = loc.sites[#loc.sites]
    expect(relic.relic).to_be(true)
    expect(relic.civ).to_be(p.relic)
    expect(type(relic.siblings)).to_be("table")
    -- in play: the station's hull is built with the blueprint's palette
    local st = new_state()
    game.enter_sector(st, s.id)
    local L = sh.for_trader(st, 1)
    expect(L ~= nil).to_be(true)
    local L2 = sh.get(sh.seed_for(st, 1), "port", 1, nil, civs.get(42, p.hub.civ), nil)
    expect(L2 ~= L).to_be(true)
  end)

  it("makes relic siblings the same species' relics nearby that rank lower", function()
    local total = 0
    for _, s in ipairs(systems(42, 10)) do
      local p = siteplan.plan(42, s.id)
      if p.relic then
        local sib = sector.relic_siblings(42, s.id, p.relic)
        total = total + #sib
        for _, x in ipairs(sib) do expect(type(x)).to_be("number") end
      end
    end
    expect(total > 0).to_be(true)
    expect(#siteplan.siblings(42, 3, 1)).to_be(0)
    -- legacy sectors keep walking the sectors before them
    expect(type(sector.relic_siblings(42, 6, 1))).to_be("table")
  end)

  it("shows the zones on the map and names the zone you are in", function()
    local st = new_state()
    local p = st.players[1]
    local s = find(42, 3, function(x) return x.zone.state ~= "dead" end)
    game.enter_sector(st, s.id)
    local rows = galaxy.rows(st, p, { msg = function() end, fx = function() end })
    local zr
    for _, r in ipairs(rows) do if r.text:find("Zone: ", 1, true) == 1 then zr = r end end
    expect(zr ~= nil).to_be(true)
    panel.open(p, "map")
    p.panel.zoom = 3
    local v = fake_view()
    mapv.draw(v, st, 0, 0, 400, 300, p)
    expect(v.texts:find("STAR MAP ZONES", 1, true) ~= nil).to_be(true)
    expect(v.calls.rect > 30).to_be(true)
    -- the labels and colours of every kind of zone
    expect(mapv.zone_label(42, { state = "dead", civ = {} })).to_be("dead space")
    expect(mapv.zone_color(42, { state = "dead", civ = {} })).to_be(mapv.DEAD)
    expect(mapv.zone_label(42, { state = "march", civ = { 1 }, ancient = true }):find("ancient", 1, true) == 1).to_be(true)
    expect(mapv.zone_color(42, { state = "march", civ = { 1 }, ancient = true })).to_be(mapv.ANCIENT)
    local lab = mapv.zone_label(42, { state = "march", civ = { 1, 2 }, contested = true, relation = "war" })
    expect(lab:find("contested by", 1, true) ~= nil).to_be(true)
    local c, stripe = mapv.zone_color(42, { state = "core", civ = { 1, 2 }, contested = true })
    expect(stripe ~= nil and c ~= nil).to_be(true)
    -- a legacy sector's zone comes from the field (a legacy sector exists in the pinned layout only)
    galaxy.use(42, "pinned")
    expect(mapv.zone_of(42, galaxy.sector(42, 2)).state ~= nil).to_be(true)
  end)
end)
