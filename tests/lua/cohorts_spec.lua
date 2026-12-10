-- SPDX-License-Identifier: MIT
-- add-civ-cohorts (endless plane Phase 7): a new cohort of civs every cohort_rings rings, each a full roster with
-- its own names, design language and an older, stranger look; Veil rings that show; brighter wonders.
local civs = require("sim.civs")
local galaxy = require("sim.galaxy")
local influence = require("sim.influence")
local plane = require("sim.plane")
local gon = require("sim.goingons")
local game = require("sim.game")
local view = require("view.goingons")
local map = require("view.map")

local function heard(p, s)
  for _, m in ipairs(p.msgs or {}) do if (m.text or ""):find(s, 1, true) then return true end end
  return false
end
local function far(seed, ring_lo, ring_hi, pred)
  for i = 0, 140 do
    for _, j in ipairs({ 0, 7, -9 }) do
      local s = galaxy.sector(seed, galaxy.id_of(seed, i, j))
      if s and (s.ring or 0) >= ring_lo and (s.ring or 0) <= ring_hi and pred(s) then return s end
    end
  end
end

describe("civ cohorts", function()
  it("gives every later cohort a full roster of its own, found again by index and id", function()
    local u = civs.universe(42)
    local n = #u
    local names = {}
    for _, c in ipairs(u) do names[c.name] = true end
    for k = 1, 3 do
      local list = civs.cohort(42, k)
      expect(#list).to_be(n)
      for m, c in ipairs(list) do
        expect(c.index).to_be(16 * k + m)
        expect(c.cohort).to_be(k)
        expect(c.look).to_be(civs.cohort_look(k).name)
        expect(c.id:match("_c(%d+)$")).to_be(tostring(c.index))
        expect(names[c.name]).to_be(nil)
        names[c.name] = true
        expect(civs.get(42, c.index)).to_be(c)
        expect(civs.by_id(42, c.id)).to_be(c)
        expect(civs.roster_of(42, c.index)).to_be(c.index)
        expect(civs.wing(42, c.index, 1)).to_be(nil)
        expect(type(civs.lore(42, c.index, 1))).to_be("string")
        expect(type(civs.relation(42, 1, c.index))).to_be("string")
        expect(c.language and c.language.palette ~= nil).to_be(true)
      end
    end
    -- cohort 0 is untouched
    for i = 1, n do
      expect(civs.get(42, i)).to_be(u[i])
      expect(civs.roster_of(42, i)).to_be(i)
    end
    expect(civs.roster_of(42, 9)).to_be((9 - 1) % n + 1)
  end)

  it("is a pure function of the seed", function()
    local a = civs.cohort(42, 2)
    local names = {}
    for m, c in ipairs(a) do names[m] = c.name .. "/" .. c.axes.biology .. "/" .. c.language.materials.dominant.id end
    civs.cohort(7, 1) -- another seed drops the memo
    local b = civs.cohort(42, 2)
    expect(b ~= a).to_be(true)
    for m, c in ipairs(b) do expect(c.name .. "/" .. c.axes.biology .. "/" .. c.language.materials.dominant.id).to_be(names[m]) end
  end)

  it("makes later cohorts older and stranger, and no two civs look alike", function()
    local old = { primordial = true, ancient = true, old = true }
    for k = 1, 3 do
      local look = civs.cohort_look(k)
      local seen = {}
      for _, c in ipairs(civs.cohort(42, k)) do
        expect(old[c.axes.era]).to_be(true)
        expect(look.biology[c.axes.biology] ~= nil).to_be(true)
        expect(c.language.light.lamp_colors[1]).to_be(look.lamp)
        local L = c.language
        local key = table.concat({ L.materials.dominant.id, L.materials.accent.id, L.materials.rare.id,
          c.shape, c.axes.social }, "|")
        expect(seen[key]).to_be(nil)
        seen[key] = true
      end
    end
    expect(civs.cohort_look(1).name ~= civs.cohort_look(2).name).to_be(true)
    expect(civs.cohort_look(4).name).to_be(civs.cohort_look(1).name)
  end)

  it("shapes a later cohort's zones from its own civs, and puts those civs in its systems", function()
    galaxy.use(42, "plane")
    local s = far(42, 6, 11, function(s)
      for _, ci in ipairs(s.civs or {}) do if ci > 16 then return true end end
      return false
    end)
    expect(s ~= nil).to_be(true)
    local hit
    for _, ci in ipairs(s.civs) do if ci > 16 then hit = civs.get(42, ci) end end
    expect(hit ~= nil and hit.cohort >= 1).to_be(true)
    -- near Home (out of every cohort seat's reach) every civ is a roster civ
    for _, q in ipairs(galaxy.reach(42, 1, 120)) do
      for _, ci in ipairs(q.civs or {}) do expect(ci <= #civs.universe(42)).to_be(true) end
    end
    -- a cohort seat's zone shape follows that civ's axes
    local seats = 0
    for pi = -6, 6 do
      for pj = -6, 6 do
        local seat = influence.seat(42, pi, pj)
        if seat and seat.civ and seat.civ > 16 then
          local c = civs.get(42, seat.civ)
          if seat.social then expect(seat.social).to_be(c.axes.social) end
          seats = seats + 1
        end
      end
    end
    expect(seats > 0).to_be(true)
  end)

  it("tells you when you meet a far cohort's builders", function()
    galaxy.use(42, "plane")
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local s = far(42, 6, 11, function(s)
      for _, ci in ipairs(s.civs or {}) do if ci > 16 then return true end end
      return false
    end)
    game.enter_sector(st, s.id)
    expect(heard(st.players[1], "cohort, older and stranger")).to_be(true)
    -- a far civ met is listed in the Xenoarchive
    local cv
    for _, ci in ipairs(s.civs) do if ci > 16 then cv = civs.get(42, ci) end end
    local p = st.players[1]
    p.met = p.met or {}
    p.met[cv.id] = true
    local found = false
    for _, r in ipairs(require("sim.archive").rows(st, p)) do
      if r.text:find(cv.name, 1, true) then found = true end
    end
    expect(found).to_be(true)
  end)
end)

describe("Veil rings", function()
  it("shows the Veil in the system, in its message, its rows and on the map", function()
    galaxy.use(42, "plane")
    local s = far(42, 7, 7, function(s) return s.veil end)
    expect(s ~= nil).to_be(true)
    expect(plane.veil(s.ring)).to_be(true)
    local kinds = {}
    for _, g in ipairs(gon.of(42, s.id)) do kinds[g.kind] = true end
    expect(kinds.veil).to_be(true)
    local parts = view.pose("veil", { 0, 0, 0 }, 1000, 3, 5, { 3000, 0, 0 })
    expect(#parts >= 21).to_be(true)
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    game.enter_sector(st, s.id)
    expect(heard(st.players[1], "You cross the Veil")).to_be(true)
    local v = { n = 0 }
    function v:rect() self.n = self.n + 1 end
    expect(map.veil_bands(v, st, s, 200, 200, 0.5, 300)).to_be(1)
    expect(v.n > 64).to_be(true)
    expect(map.veil_bands(v, st, galaxy.sector(42, 1), 200, 200, 0.5, 60)).to_be(0)
    -- a non-Veil system has no Veil going-on
    for _, g in ipairs(gon.of(42, 1)) do expect(g.kind ~= "veil").to_be(true) end
  end)
end)

describe("brighter wonders", function()
  it("glazes and rings every wonder over-bright in its own hue", function()
    for k in pairs(gon.WONDERS) do
      local parts = view.wonder_pose({ kind = k, pos = { 0, 500, 3000 }, size = 450, seed = 5, bearing = 1 }, 3, { 0, 0, 0 })
      local bright, coloured = 0, 0
      for _, o in ipairs(parts) do
        if (o.ring or o.ghost) and o.tint then
          local mx = math.max(o.tint[1], o.tint[2], o.tint[3])
          local mn = math.min(o.tint[1], o.tint[2], o.tint[3])
          if mx > 1.5 then bright = bright + 1 end
          if mx - mn > 0.4 then coloured = coloured + 1 end
        end
      end
      expect(bright >= 2).to_be(true)
      expect(coloured >= 2).to_be(true)
    end
  end)
end)

describe("ruin and city meshes over a long trip", function()
  it("frees the meshes of ruins and cities left behind, so many far systems never run the engine out", function()
    local assets = require("view.assets")
    galaxy.use(42, "plane")
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local live = 0
    local idle = assets.CHUNK_IDLE
    assets.CHUNK_IDLE = 50 -- (a system's 250 frames below are then well past idle; the game keeps 400 calls)
    local mb, mf = saucer.mesh.build, saucer.mesh.free
    saucer.mesh.build = function(...) live = live + 1 return mb(...) end
    saucer.mesh.free = function(id, ...) live = live - 1 return mf(id, ...) end
    local ok, err = pcall(function()
      local visited, peak, first_sets = 0, 0, nil
      local shapes = {}
      for d = 33, 140, 2 do
        if visited >= 14 then break end
        local s = galaxy.sector(42, galaxy.id_of(42, d, 0))
        if s and s.plane then
          game.enter_sector(st, s.id)
          visited = visited + 1
          local here = 0
          for _ = 1, 250 do -- frames (a few seconds in the system)
            here = 0
            for i, site in ipairs(st.sector.sites) do
              local r = game.ruin(i)
              if r and not r.relic then
                local set = assets.ruin_chunks(r, site.pos)
                here = here + 1
                if set.chunks[1] then assets.chunk_lights(set.chunks[1]) end
                shapes[r.hash] = shapes[r.hash] or #set.chunks
                expect(#set.chunks).to_be(shapes[r.hash])
              end
            end
          end
          expect(assets.chunk_sets() <= assets.CHUNK_KEEP + here).to_be(true)
          if live > peak then peak = live end
        end
      end
      expect(visited >= 10).to_be(true)
      expect(peak < 3000).to_be(true)
    end)
    saucer.mesh.build, saucer.mesh.free = mb, mf
    assets.CHUNK_IDLE = idle
    if not ok then error(err, 0) end
  end)
end)
