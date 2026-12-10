-- SPDX-License-Identifier: MIT
-- plane-under-the-game (endless plane Phase 1): sector ids are coordinate keys on the plane, the 7 legacy sectors
-- are pinned next to their parents, a jump reaches by light years, the atlas reveals on arrival and is saved,
-- VERSION 26 saves migrate, the star map pans with the cursor, and the plane's hash is in the state.
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local atlas = require("sim.atlas")
local plane = require("sim.plane")
local panel = require("sim.panel")
local save = require("sim.save")
local sector = require("sim.sector")
local trade = require("sim.trade")
local mapv = require("view.map")

local function cmd(t) return saucer.input.command(t or {}) end
local said = {}
local ctx = { msg = function(_, _, t) said[#said + 1] = t end, fx = function() end }
local function new_state(n)
  local st = {}
  game.init(st, { legacy_pins = true, seed = 42, players = n or 1 })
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
-- the nearest plane system in reach of the current one
local function nearest_plane(st, R)
  for _, s in ipairs(galaxy.reach(st.seed, st.sector_id, R or 18)) do
    if s.plane then return s end
  end
end

describe("the plane under the game", function()
  it("pins the 7 legacy sectors next to their parents, Home on 0,0", function()
    for _, seed in ipairs({ 1, 7, 42 }) do
      local g = galaxy.generate(seed)
      local pins = galaxy.pins(seed)
      expect(pins.at[1][1]).to_be(0)
      expect(pins.at[1][2]).to_be(0)
      local seen = {}
      for _, s in ipairs(g.sectors) do
        local c = pins.at[s.id]
        local k = plane.key(c[1], c[2])
        expect(seen[k]).to_be(nil)
        seen[k] = true
        expect(galaxy.id_of(seed, c[1], c[2])).to_be(s.id)
        local i, j = galaxy.cell_of_id(seed, s.id)
        expect(i).to_be(c[1])
        expect(j).to_be(c[2])
        if s.id ~= 1 then -- one Tier-1 jump from its parent
          expect(galaxy.distance(seed, s.id, s.links[1]) <= 18).to_be(true)
        end
        local info = galaxy.sector(seed, s.id)
        expect(info.key).to_be(k)
        expect(info.plane).to_be(nil)
      end
    end
  end)

  it("gives every other system an id that encodes its cell", function()
    local seen = 0
    for j = -6, 6 do
      for i = -6, 6 do
        local id = galaxy.id_of(42, i, j)
        local s = galaxy.sector(42, id)
        if id > 7 then
          local ci, cj = galaxy.cell_of_id(42, id)
          expect(ci).to_be(i)
          expect(cj).to_be(j)
          expect((s ~= nil)).to_be(plane.stub(42, i, j) ~= nil)
          if s then
            seen = seen + 1
            expect(s.plane).to_be(true)
            expect(s.key).to_be(plane.key(i, j))
            expect(#s.civs >= 1).to_be(true)
            expect(s.danger >= 1 and s.danger <= 3).to_be(true)
            expect(galaxy.sector(42, id)).to_be(s) -- memoised
          end
        end
      end
    end
    expect(seen > 50).to_be(true)
    -- far out, and ids that name nothing
    local far = galaxy.id_of(42, 3000000, -2500000)
    local fi, fj = galaxy.cell_of_id(42, far)
    expect(fi).to_be(3000000)
    expect(fj).to_be(-2500000)
    expect(galaxy.sector(42, -1)).to_be(nil)
    expect(galaxy.sector(42, 2.5)).to_be(nil)
    expect(galaxy.cell_of_id(42, "x")).to_be(nil)
    local pc = galaxy.pins(42).at[2]
    local alias = 8 + (((pc[1] >= 0 and pc[1] << 1 or ((-pc[1]) << 1) - 1) << 24) |
      (pc[2] >= 0 and pc[2] << 1 or ((-pc[2]) << 1) - 1))
    expect(galaxy.cell_of_id(42, alias)).to_be(nil) -- a pinned cell answers to its legacy id only
    expect(galaxy.distance(42, 1, -1)).to_be(math.huge)
    expect(#galaxy.reach(42, -1, 30)).to_be(0)
  end)

  it("reaches by light years: nearest first, the Fold Core tier sets how far", function()
    local list = galaxy.reach(42, 1, 30)
    expect(#list > 5).to_be(true)
    local last = -1
    for _, s in ipairs(list) do
      local d = galaxy.distance(42, 1, s.id)
      expect(d <= 30).to_be(true)
      expect(d >= last).to_be(true)
      last = d
    end
    local st = new_state()
    local p = st.players[1]
    expect(galaxy.core(p).reach).to_be(18)
    local far = list[#list]
    expect(galaxy.in_range(st, p, far.id)).to_be(galaxy.distance(42, 1, far.id) <= 18)
    p.fold_tier = 2
    expect(galaxy.core(p).reach).to_be(30)
    expect(galaxy.in_range(st, p, far.id)).to_be(true)
  end)

  it("reveals Home's neighbourhood at the start and puts the plane's hash in the state", function()
    local st = new_state()
    expect(st.version).to_be(27)
    expect(st.plane_hash).to_be(plane.hash(42))
    expect(atlas.visited(st, galaxy.sector(42, 1))).to_be(true)
    local n = atlas.count(st.atlas.rev)
    expect(n).to_be(#galaxy.reach(42, 1, 28) + 1)
    for _, s in ipairs(galaxy.reach(42, 1, 28)) do
      expect(atlas.revealed(st, s)).to_be(true)
      expect(atlas.visited(st, s)).to_be(false)
    end
    expect(atlas.revealed(st, nil)).to_be(false)
  end)

  it("folds to a plane system: generated on the first jump, the new frontier revealed on arrival", function()
    local st = new_state(2)
    local p, q = st.players[1], st.players[2]
    local to = nearest_plane(st)
    expect(to ~= nil).to_be(true)
    local before = atlas.count(st.atlas.rev)
    expect(galaxy.propose(st, p, to.id, ctx)).to_be(true)
    expect(galaxy.agree(st, q, ctx)).to_be(true)
    for _ = 1, 400 do
      game.step(st, { cmd(), cmd() }, 1 / 60)
      if not st.jump then break end
    end
    expect(st.sector_id).to_be(to.id)
    expect(st.sector.id).to_be(to.id)
    expect(#st.sector.sites >= 3).to_be(true)
    expect(atlas.visited(st, to)).to_be(true)
    expect(atlas.count(st.atlas.rev) > before).to_be(true)
    for _, s in ipairs(galaxy.reach(42, to.id, 28)) do expect(atlas.revealed(st, s)).to_be(true) end
    local found = false
    for _, m in ipairs(p.msgs or {}) do if m.text:find("new system", 1, true) then found = true end end
    expect(found).to_be(true)
    -- a plane system's trader stock comes from its ring
    expect(#trade.stock(st, 1) > 0).to_be(true)
    -- the relic siblings walk only the legacy sectors
    expect(type(sector.relic_siblings(42, to.id, 1))).to_be("table")
    -- and back home: the stash keeps the world, Home is still visited
    expect(galaxy.in_range(st, p, 1)).to_be(galaxy.distance(42, to.id, 1) <= 18)
    game.enter_sector(st, 1)
    expect(st.sector_id).to_be(1)
    expect(st.visited[tostring(to.id)] ~= nil).to_be(true)
  end)

  it("lists the known sectors, then the nearest systems; the zoom row steps the star map", function()
    local st = new_state()
    local p = st.players[1]
    panel.open(p, "map")
    local rows = panel.rows(st, p)
    expect(rows[1].text:find("Here: Home Drift", 1, true) ~= nil).to_be(true)
    expect(rows[1].text:find("18ly", 1, true) ~= nil).to_be(true)
    expect(rows[1].hint:find("18 ly a jump", 1, true) ~= nil).to_be(true)
    local legacy, plane_rows = 0, 0
    for _, r in ipairs(rows) do
      if r.sector then
        if r.sector <= 7 then legacy = legacy + 1 else plane_rows = plane_rows + 1 end
        expect(r.enabled).to_be(galaxy.distance(42, 1, r.sector) <= 18)
      end
    end
    expect(legacy).to_be(6)
    expect(plane_rows >= 1 and plane_rows <= galaxy.NEAREST).to_be(true)
    local zi = panel.find(st, p, "Map zoom: Reach")
    expect(zi ~= nil).to_be(true)
    rows[zi].act(st, p)
    expect(p.panel.zoom).to_be(2)
    expect(panel.find(st, p, "Map zoom: Region") ~= nil).to_be(true)
    rows = panel.rows(st, p)
    rows[panel.find(st, p, "Map zoom: Region")].act(st, p)
    expect(p.panel.zoom).to_be(3)
    rows = panel.rows(st, p)
    rows[panel.find(st, p, "Map zoom: Zones")].act(st, p)
    expect(p.panel.zoom).to_be(1)
    -- picking a plane system proposes the jump
    local first
    for k, r in ipairs(rows) do if r.sector and r.sector > 7 and r.enabled then first = k break end end
    p.panel.sel = first
    rows[first].act(st, p)
    expect(st.jump.to).to_be(rows[first].sector)
    -- while voting, the rows show the jump
    panel.open(p, "map")
    expect(panel.find(st, p, "Jump to ") ~= nil).to_be(true)
    local q = { index = 2 }
    st.players[2] = nil
    expect(galaxy.rows(st, q, ctx)[2].text:find("Agree", 1, true) ~= nil).to_be(true)
  end)

  it("draws the star map round the cursor's system, coloured by aspect", function()
    local st = new_state()
    local p = st.players[1]
    st.tick = 3
    local v = fake_view()
    mapv.draw(v, st, 0, 0, 220, 160, p) -- no panel: centred on here
    expect(v.texts:find("STAR MAP REACH", 1, true) ~= nil).to_be(true)
    expect(v.texts:find("Home Drift", 1, true) ~= nil).to_be(true)
    panel.open(p, "map")
    local rows = panel.rows(st, p)
    local k
    for i, r in ipairs(rows) do if r.sector and r.sector > 7 then k = i break end end
    p.panel.sel = k
    expect(mapv.focus(st, p)).to_be(rows[k].sector)
    p.panel.zoom = 2
    local v2 = fake_view()
    mapv.draw(v2, st, 0, 0, 220, 160, p)
    expect(v2.texts:find("STAR MAP REGION", 1, true) ~= nil).to_be(true)
    expect(v2.texts:find(galaxy.sector(42, rows[k].sector).name, 1, true) ~= nil).to_be(true)
    expect(v2.calls.rect > 20).to_be(true)
    -- a jump being voted on draws its line; narrow boxes shorten the card
    galaxy.propose(st, p, rows[k].sector, ctx)
    p.panel.sel = 1
    local v3 = fake_view()
    mapv.draw(v3, st, 0, 0, 120, 100, p)
    expect(v3.calls.rect > 20).to_be(true)
    local v4 = fake_view()
    mapv.spare(v4, st)
    expect(v4.texts:find("STAR MAP", 1, true) ~= nil).to_be(true)
  end)

  it("keeps the atlas as sorted run-length rows", function()
    local rows = {}
    expect(atlas.add(rows, 5, 1)).to_be(true)
    expect(atlas.add(rows, 5, 1)).to_be(false)
    expect(atlas.add(rows, 7, 1)).to_be(true)
    expect(atlas.add(rows, 6, 1)).to_be(true) -- joins 5 and 7
    expect(rows["1"]).to_equal({ 5, 7 })
    expect(atlas.add(rows, 4, 1)).to_be(true) -- grows left
    expect(atlas.add(rows, 1, 1)).to_be(true) -- before
    expect(atlas.add(rows, 10, 1)).to_be(true) -- after
    expect(rows["1"]).to_equal({ 1, 1, 4, 7, 10, 10 })
    expect(atlas.has(rows, 3, 1)).to_be(false)
    expect(atlas.has(rows, 6, 1)).to_be(true)
    expect(atlas.has(rows, 11, 1)).to_be(false)
    expect(atlas.has(rows, 6, 2)).to_be(false)
    expect(atlas.has(nil, 6, 2)).to_be(false)
    expect(atlas.count(rows)).to_be(6)
    local st = { seed = 42, players = {} }
    expect(atlas.reveal(st, -1)).to_be(0)
    expect(atlas.reveal(st, 1, 12) > 0).to_be(true)
  end)

  it("saves the atlas and migrates a VERSION 26 save with its sectors pinned", function()
    local st = new_state()
    local to = nearest_plane(st)
    game.enter_sector(st, to.id)
    local rec = save.record(st)
    expect(rec.version).to_be(27)
    local st2 = { players = { {} } }
    save.apply(st2, rec, game)
    expect(st2.sector_id).to_be(to.id)
    expect(atlas.count(st2.atlas.rev)).to_be(atlas.count(st.atlas.rev))
    expect(atlas.visited(st2, to)).to_be(true)
    -- an old save: made in legacy sector 2 with sector 2 left behind, no atlas
    local old = new_state()
    local two = galaxy.generate(42).spine[2]
    game.enter_sector(old, two)
    old.atlas = nil
    local r26 = save.record(old)
    r26.version = 26
    r26.world.diff.d.atlas = nil
    local st3 = { players = { {} } }
    save.apply(st3, r26, game)
    expect(st3.sector_id).to_be(two)
    expect(atlas.visited(st3, galaxy.sector(42, two))).to_be(true)
    expect(atlas.visited(st3, galaxy.sector(42, 1))).to_be(true)
    for _, s in ipairs(galaxy.reach(42, two, 28)) do expect(atlas.revealed(st3, s)).to_be(true) end
    -- migrate26 also walks the sectors left behind
    local st4 = { seed = 42, players = {}, sector_id = 1, visited = { ["3"] = {}, nope = {} } }
    atlas.migrate26(st4)
    expect(atlas.visited(st4, galaxy.sector(42, 3))).to_be(true)
  end)
end)
