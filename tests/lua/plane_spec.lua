-- SPDX-License-Identifier: MIT
-- add-endless-plane (Phase 0): the plane (sim/plane.lua) and influence zones (sim/influence.lua) are pure functions
-- of the universe seed and a cell, with a known-answer vector (tests/data/plane_kat.txt) so every platform agrees.
-- Regenerate the vector (only on purpose): SAUCER_PLANE_KAT_WRITE=1 with this spec alone.
local plane = require("sim.plane")
local influence = require("sim.influence")
local civs = require("sim.civs")

local KAT_FILE = "tests/data/plane_kat.txt"

-- the 64 known-answer cells: 48 round Home, 16 far out (rings in the hundreds, later civ cohorts)
local function kat_cells()
  local out = {}
  for k = 0, 63 do
    if k < 48 then
      out[#out + 1] = { (k * 37) % 61 - 30, (k * 53) % 67 - 33 }
    else
      local q = k - 48
      out[#out + 1] = { q * 7919 - 60000, 700000 - q * 104729 }
    end
  end
  return out
end

local function kat_line(seed, i, j)
  local s = plane.stub(seed, i, j)
  if not s then return string.format("%d %d %d none", seed, i, j) end
  local z = s.zone
  return string.format("%d %d %d %s %d %d %d %d %d %d %d %s %s %d %d %s %s %s %s", seed, i, j, s.name, s.ring,
    s.aspect, s.aspect2, math.floor(s.x * 65536), math.floor(s.y * 65536), z.civ[1] or 0, z.civ[2] or 0, z.state,
    z.relation or "-", s.danger, s.haven and 1 or 0, s.star, s.setting, s.wonder or "-", z.ancient and "A" or "-")
end

local function kat_lines()
  local lines = {}
  for _, seed in ipairs({ 42, 7 }) do
    for _, c in ipairs(kat_cells()) do lines[#lines + 1] = kat_line(seed, c[1], c[2]) end
    lines[#lines + 1] = string.format("hash %d %d", seed, plane.hash(seed))
  end
  return lines
end

describe("endless plane", function()
  it("matches the known-answer vector (64 stubs and the ring 0-3 hash, seeds 42 and 7)", function()
    plane.reset()
    influence.reset()
    local got = kat_lines()
    if os.getenv("SAUCER_PLANE_KAT_WRITE") then
      local fh = assert(io.open(KAT_FILE, "wb"))
      fh:write(table.concat(got, "\n") .. "\n")
      fh:close()
    end
    local fh = assert(io.open(KAT_FILE, "rb"))
    local want = {}
    for l in fh:lines() do want[#want + 1] = l end
    fh:close()
    expect(#got).to_be(#want)
    for k = 1, #want do expect(got[k]).to_be(want[k]) end
  end)

  it("is pure: caches only change speed, never results", function()
    local before = {}
    for _, c in ipairs(kat_cells()) do before[#before + 1] = kat_line(42, c[1], c[2]) end
    local T = plane.tune()
    local keep = T.cache
    T.cache = 5 -- evict constantly
    plane.reset()
    influence.reset()
    for k, c in ipairs(kat_cells()) do expect(kat_line(42, c[1], c[2])).to_be(before[k]) end
    expect(plane.cache_size() <= 5).to_be(true)
    T.cache = keep
    plane.reset()
    -- another seed in between does not leak into this one
    plane.stub(7, 3, 4)
    expect(kat_line(42, 3, 4)).to_be(kat_line(42, 3, 4))
    local s = plane.stub(42, 2, 1)
    expect(plane.stub(42, 2, 1)).to_be(s)
    local b = plane.build(42, 2, 1)
    expect(b.name).to_be(s.name)
    expect(b.x).to_be(s.x)
  end)

  it("keeps Home at the origin, ring 0, danger 1, and in a zone's reach", function()
    for _, seed in ipairs({ 1, 7, 42, 99991 }) do
      local h = plane.stub(seed, 0, 0)
      expect(h.home).to_be(true)
      expect(h.key).to_be("0,0")
      expect(h.x).to_be(0)
      expect(h.y).to_be(0)
      expect(h.ring).to_be(0)
      expect(h.danger).to_be(1)
      expect(h.haven).to_be(false)
      expect(h.name:sub(1, 2)).to_be("C0")
      expect(plane.cell_of(h.x, h.y)).to_be(0)
    end
    local i, j = plane.cell_of(23.4, -16)
    expect(i).to_be(2)
    expect(j).to_be(-2)
  end)

  it("puts rings at 8, 32, 72, 128, 200 ly, tiers on them, and a Veil every 7th ring", function()
    expect(plane.ring(7.9)).to_be(0)
    expect(plane.ring(8)).to_be(1)
    expect(plane.ring(31.9)).to_be(1)
    expect(plane.ring(32)).to_be(2)
    expect(plane.ring(72)).to_be(3)
    expect(plane.ring(128)).to_be(4)
    expect(plane.ring(200)).to_be(5)
    expect(plane.ring(392)).to_be(7)
    local tiers = {}
    for r = 0, 10 do tiers[#tiers + 1] = plane.tier(r) end
    expect(tiers).to_equal({ 0, 0, 1, 1, 2, 2, 3, 3, 3, 4, 4 })
    expect(plane.veil(0)).to_be(false)
    expect(plane.veil(7)).to_be(true)
    expect(plane.veil(8)).to_be(false)
    expect(plane.veil(14)).to_be(true)
    expect(plane.reach(1)).to_be(18)
    expect(plane.reach(6)).to_be(140)
    expect(plane.reach(9)).to_be(140)
  end)

  it("walks the nine aspects round the compass in their fixed order, rotated by the seed", function()
    local A = plane.aspect_list()
    local ids = {}
    for k, a in ipairs(A) do ids[k] = a.id end
    expect(ids).to_equal({ "ember", "stone", "weight", "hush", "frost", "prism", "abstract", "tide", "verdant" })
    expect(plane.compass(1) ~= plane.compass(2)).to_be(true)
    for _, seed in ipairs({ 3, 42 }) do
      local c0 = plane.compass(seed)
      for k = 1, 9 do
        -- the centre bearing of wedge k, far out (r = 100 ly keeps the warp small against a 40 degree wedge)
        local th = c0 + (k - 0.5) * saucer.math.tau / 9
        local x, y = 100 * saucer.math.cos(th), 100 * saucer.math.sin(th)
        local a = plane.aspects(seed, x, y)
        expect(a.top).to_be(k)
        expect(a.purity > 0.5).to_be(true)
        local sum = 0
        for q = 1, 9 do sum = sum + a.w[q] end
        expect(sum).to_be_near(1, 1e-9)
      end
    end
    -- the commons round Home: all nine even
    local h = plane.aspects(42, 3, 4)
    expect(h.s).to_be(0)
    expect(h.purity).to_be_near(1 / 9, 1e-9)
    -- the Veil (ring 7) blurs the compass
    local th = plane.compass(42) + 0.5 * saucer.math.tau / 9
    local v = plane.aspects(42, 450 * saucer.math.cos(th), 450 * saucer.math.sin(th))
    expect(v.veil).to_be(true)
    expect(v.purity < 0.4).to_be(true)
    expect(v.second ~= v.top).to_be(true)
  end)

  it("gives every system a Tier-1 jump (lifelines), even across voids and far out", function()
    local forced = 0
    for _, seed in ipairs({ 1, 42 }) do
      for _, o in ipairs({ { 0, 0 }, { 400, -250 }, { -2000000, 1500000 } }) do
        for j = o[2] - 18, o[2] + 18 do
          for i = o[1] - 18, o[1] + 18 do
            local s = plane.stub(seed, i, j)
            if s then
              if not plane.raw_exists(seed, i, j) then forced = forced + 1 end
              local near = plane.reach_set(seed, s.x, s.y, plane.reach(1))
              expect(#near >= 2).to_be(true) -- itself and at least one more
            end
          end
        end
      end
    end
    expect(forced > 0).to_be(true)
  end)

  it("reveals what a Fold Core reaches, plus a dim halo, in a fixed order", function()
    local list, dim = plane.reach_set(42, 0, 0, plane.reach(2), plane.tune().halo)
    expect(#list > 10).to_be(true)
    expect(#dim > 10).to_be(true)
    for _, s in ipairs(list) do expect(saucer.math.sqrt(s.x * s.x + s.y * s.y) <= 30).to_be(true) end
    for _, s in ipairs(dim) do
      local d = saucer.math.sqrt(s.x * s.x + s.y * s.y)
      expect(d > 30 and d <= 40).to_be(true)
    end
    for k = 2, #list do
      local a, b = list[k - 1], list[k]
      expect(a.j < b.j or (a.j == b.j and a.i < b.i)).to_be(true)
    end
    local only = plane.reach_set(42, 0, 0, 30)
    expect(#only).to_be(#list)
    expect(plane.hash(42) ~= plane.hash(7)).to_be(true)
    expect(plane.hash(42, 40)).to_be(plane.hash(42, 40))
  end)

  it("grows stranger outward: danger rises by ring and stays capped at 3", function()
    local by = {}
    local wonders, havens = 0, 0
    for _, s in ipairs(plane.reach_set(42, 0, 0, 250)) do
      expect(s.danger >= 1 and s.danger <= 3).to_be(true)
      by[s.ring] = by[s.ring] or { n = 0, sum = 0 }
      by[s.ring].n = by[s.ring].n + 1
      by[s.ring].sum = by[s.ring].sum + s.danger
      if s.wonder then
        wonders = wonders + 1
        expect(s.ring >= 3).to_be(true)
      end
      if s.haven then havens = havens + 1 end
      expect(s.star ~= nil and s.setting ~= nil).to_be(true)
      expect(#s.name >= 4).to_be(true)
    end
    expect(by[1].sum / by[1].n < by[3].sum / by[3].n).to_be(true)
    expect(by[3].sum / by[3].n < by[5].sum / by[5].n).to_be(true)
    expect(wonders > 0).to_be(true)
    expect(havens > 0).to_be(true)
  end)

  it("seats civs in provinces, always round Home, from the roster first and new cohorts further out", function()
    local roster = civs.universe(42)
    for _, p in ipairs({ { 0, 0 }, { -1, 0 }, { 0, -1 }, { -1, -1 } }) do
      local s = influence.seat(42, p[1], p[2])
      expect(s ~= nil).to_be(true)
      expect(s.cohort).to_be(0)
      expect(s.civ >= 1 and s.civ <= #roster).to_be(true)
      local d = saucer.math.sqrt(s.x * s.x + s.y * s.y)
      expect(d > 20 and d < 100).to_be(true)
    end
    local empty, later = 0, 0
    for pj = -20, 20 do
      for pi = -20, 20 do
        local s = influence.seat(42, pi, pj)
        if not s then empty = empty + 1
        else
          if s.cohort > 0 then
            later = later + 1
            local k, m = influence.split(s.civ)
            expect(k).to_be(s.cohort)
            expect(influence.civ(42, s.civ).num).to_be(s.civ)
            expect(m >= 1 and m <= #roster).to_be(true)
          end
        end
      end
    end
    expect(empty > 0).to_be(true)
    expect(later > 0).to_be(true)
    -- every social axis shapes a zone somewhere (searching a few universes), and its seat holds its ground
    for _, soc in ipairs({ "hive", "caste", "council", "nomad", "gestalt", "solitary" }) do
      local found = nil
      for seed = 42, 60 do
        for pj = -12, 12 do
          for pi = -12, 12 do
            local st = influence.seat(seed, pi, pj)
            if not found and st and st.social == soc then found = { seed, st } end
          end
        end
        if found then break end
      end
      expect(found ~= nil).to_be(true)
      local st = found[2]
      local z = influence.at(found[1], st.x + 3, st.y - 2)
      expect(z.v1 > 0).to_be(true)
      expect(z.state ~= "dead").to_be(true)
    end
    expect(influence.cohort_of(5)).to_be(0)
    expect(influence.cohort_of(6)).to_be(1)
    expect(influence.civ_number(2, 3)).to_be(35)
  end)

  it("shapes zones by depth and contests, with history relations between civs", function()
    local seen, contested, rels = {}, 0, {}
    for y = -400, 400, 8 do
      for x = -400, 400, 8 do
        local z = influence.at(42, x, y)
        seen[z.state] = true
        if z.contested then
          contested = contested + 1
          rels[z.relation] = true
          expect(z.v2 >= 0.6 * z.v1).to_be(true)
        end
        if z.state ~= "dead" then expect(z.civ[1] ~= nil).to_be(true) end
      end
    end
    for _, st in ipairs({ "core", "march", "fringe", "dead" }) do expect(seen[st]).to_be(true) end
    expect(contested > 0).to_be(true)
    expect(influence.depth(0.7)).to_be("core")
    expect(influence.depth(0.4)).to_be("march")
    expect(influence.depth(0.2)).to_be("fringe")
    expect(influence.depth(0.05)).to_be("dead")
    -- roster civs use the universe's history; later cohorts draw a relation of their own, the same both ways
    expect(influence.relation(42, 1, 2)).to_be(civs.relation(42, 1, 2))
    local r = influence.relation(42, 17, 3)
    expect(r).to_be(influence.relation(42, 3, 17))
    local ok = { trade = true, war = true, alliance = true, tutelage = true, conquest = true, ignorance = true }
    expect(ok[r]).to_be(true)
    -- a seat's core is its own civ's
    local s = influence.seat(42, 0, 0)
    local z = influence.at(42, s.x, s.y)
    expect(z.v1 > 0).to_be(true)
  end)

  it("reaches the endless far out: billions of cells per axis, same answer every time", function()
    local far = { 2000000000, -2000000000 }
    local a = kat_line(42, far[1], far[2])
    plane.reset()
    influence.reset()
    expect(kat_line(42, far[1], far[2])).to_be(a)
    local list = plane.reach_set(42, far[1] * 10, far[2] * 10, 45)
    expect(#list > 5).to_be(true)
    expect(list[1].ring > 1000).to_be(true)
  end)
end)
