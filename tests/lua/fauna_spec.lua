-- SPDX-License-Identifier: MIT
-- add-station-fauna: the catalog, station rosters and spawning (phase F1).
local fauna = require("sim.fauna")
local sg = require("sim.stationgen")

describe("station fauna catalog", function()
  it("lists no hostile species", function()
    local C = fauna.catalog()
    local quirks = { swarm = 1, flee_vent = 1, snatch = 1, perch = 1, follow = 1, nudge = 1, flee = 1, block = 1, drift = 1,
                     glide = 1, coil = 1, ride = 1, scatter = 1, part = 1, swim = 1 }
    local classes = { tiny = 1, small = 1, medium = 1, big = 1, giant = 1 }
    local ids = {}
    for _, sp in ipairs(C.fauna) do
      expect(sp.temper == "curious" or sp.temper == "shy").to_be(true)
      expect(quirks[sp.quirk]).to_be(1)
      expect(classes[sp.class]).to_be(1)
      expect(sp.damage == nil and sp.hostile == nil).to_be(true)
      expect(#sp.homes > 0 and sp.count[1] <= sp.count[2]).to_be(true)
      expect(ids[sp.id]).to_be(nil)
      ids[sp.id] = true
      expect(fauna.species(sp.id)).to_be(sp)
    end
    expect(fauna.species("nope")).to_be(nil)
    expect(fauna.flora("frond_tree").size >= 20).to_be(true)
    expect(fauna.flora("nope")).to_be(nil)
    local giants = 0
    for _, sp in ipairs(C.fauna) do if sp.class == "giant" and sp.size >= 18 then giants = giants + 1 end end
    expect(giants >= 3).to_be(true)
  end)
end)

describe("station rosters", function()
  it("gives every station at least five species with the guarantees", function()
    local fams = {}
    for s = 1, 64 do
      local L = sg.generate(s)
      fams[L.family] = true
      local ids = fauna.station_roster(L)
      expect(#ids >= fauna.size_for(L)).to_be(true)
      expect(#ids >= 5).to_be(true)
      local cur, shy, small, giant, snatch, block = 0, 0, 0, 0, 0, 0
      for _, id in ipairs(ids) do
        local sp = fauna.species(id)
        if sp.temper == "curious" then cur = cur + 1 else shy = shy + 1 end
        if fauna.SMALL[sp.class] then small = small + 1 end
        if sp.class == "giant" then giant = giant + 1 end
        if sp.quirk == "snatch" then snatch = snatch + 1 end
        if sp.quirk == "block" then block = block + 1 end
      end
      expect(cur >= 1 and shy >= 1 and small >= 1 and giant >= 1).to_be(true)
      expect(snatch <= 1 and block <= 1).to_be(true)
    end
    local n = 0
    for _ in pairs(fams) do n = n + 1 end
    expect(n >= 3).to_be(true)
  end)
  it("is a pure function of the seed", function()
    local a = fauna.station_roster(sg.generate(7))
    local b = fauna.station_roster(sg.generate(7))
    expect(a).to_equal(b)
    local seen = {}
    for s = 1, 24 do seen[table.concat(fauna.station_roster(sg.generate(s)), ",")] = true end
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    expect(n >= 6).to_be(true)
    local L = sg.generate(7)
    local h = L.hash
    local h1 = fauna.spawn(L)
    expect(sg.hash(L)).to_be(h)
    expect(fauna.spawn(L)).to_equal(h1)
  end)
  it("honours the family's favour and handles thin kinds", function()
    local ids = fauna.roster(3, "coral", { bar = true }, 5)
    expect(#ids >= 2).to_be(true)
    expect(#fauna.roster(3, nil, {}, 5)).to_be(0)
    local r = fauna.roster(9, "crystal", { relic_hall = true, relic_trunk = true, relic_shaft = true, relic_core = true }, 5)
    expect(#r >= 4).to_be(true)
    local lev = false
    for _, id in ipairs(r) do if id == "hall_leviathan" or id == "spire_eel" then lev = true end end
    expect(lev).to_be(true)
  end)
end)

describe("station spawning", function()
  it("spawns every creature in one of its homes on a free spot", function()
    for s = 1, 24 do
      local L = sg.generate(s)
      local herd, fl = fauna.spawn(L)
      expect(#herd >= 5).to_be(true)
      expect(#herd <= fauna.catalog().rules.max_creatures).to_be(true)
      local by = {}
      for _, a in ipairs(L.areas) do by[a.id] = a end
      local present = {}
      for _, c in ipairs(herd) do
        local sp, a = fauna.species(c.sp), by[c.area]
        present[c.sp] = true
        local ok = false
        for _, h in ipairs(sp.homes) do if h == fauna.area_kind(a) then ok = true end end
        expect(ok).to_be(true)
        local b = a.box
        expect(c.pos[1] >= b[1] and c.pos[1] <= b[3] and c.pos[3] >= b[2] and c.pos[3] <= b[4]).to_be(true)
        if sp.fly then
          expect(c.pos[2] > 0 and c.pos[2] < a.h).to_be(true)
        else
          expect(sg.free(L, c.pos[1], c.pos[3], fauna.radius(sp))).to_be(true)
        end
      end
      for _, id in ipairs(fauna.station_roster(L)) do expect(present[id]).to_be(true) end
      expect(#fl >= 1).to_be(true)
      for _, f in ipairs(fl) do expect(fauna.flora(f.sp) ~= nil).to_be(true) end
    end
  end)
  it("caches per layout", function()
    fauna.reset_cache()
    local L = sg.get(42)
    local a = fauna.of(L)
    expect(fauna.of(L)).to_be(a)
    expect(#a.roster >= 5).to_be(true)
  end)
end)
