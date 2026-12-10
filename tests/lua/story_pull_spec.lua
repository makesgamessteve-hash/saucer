-- SPDX-License-Identifier: MIT
-- add-story-pull (endless plane Phase 4): a new universe pins only Home and lays the mystery on plane clue cells
-- chosen by bearing and ring; the map draws a beacon cone, the rail a signal badge; the atlas logs discoveries and
-- fills atlas pages; a pacing director injects leads after quiet minutes. Old saves keep the 7 pinned sectors.
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local beacon = require("sim.beacon")
local pacing = require("sim.pacing")
local atlas = require("sim.atlas")
local archive = require("sim.archive")
local mystery = require("sim.mystery")
local sector = require("sim.sector")
local save = require("sim.save")
local civs = require("sim.civs")
local mapv = require("view.map")
local rail = require("view.rail")
local hud = require("view.hud")

local function new_state(seed, legacy, n)
  local st = {}
  game.init(st, { seed = seed or 42, players = n or 1, legacy_pins = legacy })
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
local function ctx()
  local c = { said = {} }
  c.msg = function(_, p, t) c.said[#c.said + 1] = (p and p.index or 0) .. ":" .. t end
  c.fx = function() end
  return c
end
local function said(c, pat)
  for _, t in ipairs(c.said) do if t:find(pat, 1, true) then return t end end
  return nil
end
local function bearing(s) return (saucer.math.atan2(s.y, s.x) * 360 / saucer.math.tau) % 360 end
local function dist(s) return saucer.math.sqrt(s.x * s.x + s.y * s.y) end

describe("the plane layout of a new universe", function()
  it("pins Home only; the legacy ids name no system; an old layout keeps all 7", function()
    local st = new_state(42)
    expect(st.layout).to_be("plane")
    expect(galaxy.layout(42)).to_be("plane")
    expect(galaxy.sector(42, 1).name).to_be("Home Drift")
    for id = 2, 7 do expect(galaxy.sector(42, id)).to_be(nil) end
    expect(galaxy.id_of(42, 0, 0)).to_be(1)
    local pins = galaxy.pins(42)
    local n = 0
    for _ in pairs(pins.at) do n = n + 1 end
    expect(n).to_be(1)
    expect(galaxy.hops(42, 1, galaxy.generate(42).spine[2])).to_be(math.huge)
    local old = new_state(42, true)
    expect(old.layout).to_be(nil)
    expect(galaxy.layout(42)).to_be("pinned")
    for id = 2, 7 do expect(galaxy.sector(42, id) ~= nil).to_be(true) end
    expect(galaxy.generate(42).spine[2]).to_be(2)
    -- a restore brings the layout back; reset_layouts drops them all
    game.rebuild(st)
    expect(galaxy.layout(42)).to_be("plane")
    galaxy.reset_layouts()
    expect(galaxy.layout(42)).to_be("pinned")
    galaxy.use(42, "plane")
    galaxy.use(42, "plane") -- the same layout again keeps the memo
    expect(galaxy.generate(42).layout).to_be("plane")
  end)

  it("puts the clue cells on the story's bearing: clue 2 in rings 1-2, clue 3 in rings 3-4, the Heart in ring 5", function()
    local T = beacon.tune()
    expect(T.heart_ring).to_be(5)
    for _, seed in ipairs({ 42, 7, 1234 }) do
      galaxy.use(seed, "plane")
      local c = beacon.cells(seed)
      expect(c.bearing >= 0 and c.bearing < 360).to_be(true)
      local s2, s3, h = galaxy.sector(seed, c.clue2), galaxy.sector(seed, c.clue3), galaxy.sector(seed, c.heart)
      expect(dist(s2) >= T.clue2[1] and dist(s2) < T.clue2[2]).to_be(true)
      expect(beacon.t1_hops(seed, c.clue2, T.clue2_hops) <= T.clue2_hops).to_be(true)
      expect(s3.ring >= 3 and s3.ring <= 4).to_be(true)
      expect(h.ring).to_be(5)
      expect(beacon.angdiff(bearing(h), c.bearing) <= 2 * T.bearing_half).to_be(true)
      expect(h.heart).to_be(true)
      expect(h.name).to_be("The Heart")
      expect(#require("sim.siteplan").plan(seed, c.clue2).sites >= 3).to_be(true)
      -- the same cells every time
      beacon.reset()
      expect(beacon.cells(seed).heart).to_be(c.heart)
    end
    -- seed 42: the Witness waits in a city of a civ's core, on the bearing
    local c = beacon.cells(42)
    local s2 = galaxy.sector(42, c.clue2)
    expect(require("sim.siteplan").plan(42, c.clue2).city ~= nil).to_be(true)
    expect(beacon.angdiff(bearing(s2), c.bearing) <= beacon.tune().bearing_half).to_be(true)
    expect(beacon.angdiff(10, 350)).to_be(20)
    expect(beacon.t1_hops(42, c.heart, 1)).to_be(math.huge)
  end)

  it("binds the mystery and the story to those cells; the Heart system's first site is the Heart", function()
    local st = new_state(42)
    local g = galaxy.generate(42)
    local c = beacon.cells(42)
    expect(g.spine[2]).to_be(c.clue2)
    expect(g.spine[3]).to_be(c.clue3)
    expect(g.heart).to_be(c.heart)
    local m = st.mystery
    expect(m.echoes[mystery.index_of(m, "witness")].sector).to_be(c.clue2)
    expect(m.echoes[mystery.index_of(m, "heart_key")].sector).to_be(c.clue3)
    expect(m.heart_sector).to_be(c.heart)
    expect(m.echoes[mystery.index_of(m, "witness")].gate_civ ~= nil).to_be(true)
    local hs = sector.generate(42, c.heart, galaxy.sector(42, c.heart))
    expect(hs.sites[1].heart).to_be(true)
    for k = 2, #hs.sites do expect(hs.sites[k].heart).to_be(nil) end
    expect(sector.relic_of(42, c.heart, galaxy.sector(42, c.heart))).to_be(nil)
    for _, b in ipairs(st.story.beats) do expect(galaxy.sector(42, b.sector) ~= nil).to_be(true) end
  end)
end)

describe("the beacon pull", function()
  it("follows the story: nothing in Act I, the Witness, then the Heart Key, then the Heart", function()
    local st = new_state(42)
    local m = st.mystery
    local c = beacon.cells(42)
    expect(beacon.target(st)).to_be(nil)
    expect(beacon.cone(st)).to_be(nil)
    expect(beacon.signal(st)).to_be(nil)
    expect(hud.signal_line(st)).to_be(nil)
    m.vault_open = true
    local sid, kind = beacon.target(st)
    expect(sid).to_be(c.clue2)
    expect(kind).to_be("witness")
    local cone = beacon.cone(st)
    expect(cone.half).to_be(20)
    expect(beacon.angdiff(cone.bearing, bearing(galaxy.sector(42, c.clue2))) <= beacon.tune().cone_jitter).to_be(true)
    expect(cone.r0 <= dist(galaxy.sector(42, c.clue2)) and dist(galaxy.sector(42, c.clue2)) < cone.r1).to_be(true)
    -- the Witness's civ blocks it until someone's Xenoarchive holds a quarter of it
    expect(cone.blocker ~= nil).to_be(true)
    local line = hud.signal_line(st)
    expect(line:find("NEEDS UNMET", 1, true) ~= nil).to_be(true)
    st.players[1].met = { [cone.blocker.id] = true }
    expect(hud.signal_line(st):find("UNMET", 1, true)).to_be(nil)
    -- Home reads the signal; the target reads 5; a system far off the cone reads 0
    local n = beacon.signal(st)
    expect(n >= 1 and n <= 5).to_be(true)
    expect(beacon.signal(st, c.clue2)).to_be(5)
    local opposite
    for _, s in ipairs(galaxy.reach(42, 1, 40)) do
      if beacon.angdiff(bearing(s), cone.bearing) > 90 and dist(s) > 15 then opposite = s break end
    end
    expect(beacon.signal(st, opposite.id)).to_be(0)
    expect(hud.signal_line(st, opposite.id) ~= nil).to_be(true)
    expect(beacon.signal(st, 3)).to_be(0) -- no such system
    -- the Witness decoded: the Heart Key; found: the Heart
    local wi, ki = mystery.index_of(m, "witness"), mystery.index_of(m, "heart_key")
    m.echoes[wi].found_by = 1
    expect(beacon.target(st)).to_be(nil) -- decode it first
    mystery.decode(m, wi)
    sid, kind = beacon.target(st)
    expect(sid).to_be(c.clue3)
    expect(kind).to_be("heart_key")
    m.echoes[ki].found_by = 1
    sid, kind = beacon.target(st)
    expect(sid).to_be(c.heart)
    expect(kind).to_be("heart")
    expect(beacon.words(beacon.cone(st)):match("^BRG %d%d%d R5$") ~= nil).to_be(true)
    m.ending = "seal"
    expect(beacon.target(st)).to_be(nil)
  end)

  it("draws the cone on the map, the badge on the rail, the line on the MSN page and the map list", function()
    local st = new_state(42)
    st.mystery.vault_open = true
    local p = st.players[1]
    local v = fake_view()
    p.panel = { kind = "map", sel = 1, zoom = 1 }
    mapv.draw(v, st, 0, 0, 400, 300, p)
    expect(v.texts:find("CLUE BRG", 1, true) ~= nil).to_be(true)
    local plain = fake_view()
    local st0 = new_state(42)
    st0.mystery.vault_open = true
    st0.mystery.mode = "off"
    mapv.draw(plain, st0, 0, 0, 400, 300, st0.players[1])
    expect(v.calls.rect > plain.calls.rect).to_be(true)
    -- the diamond once the target is revealed
    local t = galaxy.sector(42, beacon.cells(42).clue2)
    atlas.add(st.atlas.rev, t.i, t.j)
    local v2 = fake_view()
    mapv.draw(v2, st, 0, 0, 400, 300, p)
    expect(v2.calls.rect > v.calls.rect).to_be(true)
    local rv = fake_view()
    rail.rail(rv, st, p, false)
    expect(rv.texts:find("SIG", 1, true) ~= nil).to_be(true)
    local lines = rail.mission_lines(st, p, 30)
    local found = false
    for _, l in ipairs(lines) do if l[1]:find("SIGNAL", 1, true) then found = true end end
    expect(found).to_be(true)
    local rows = galaxy.rows(st, p, game.ctx)
    local sig, lead = false, false
    for _, r in ipairs(rows) do
      if r.text:find("SIGNAL", 1, true) then sig = true end
      if r.sector == beacon.cells(42).clue2 and r.text:find("RESONANT", 1, true) then lead = true end
    end
    expect(sig).to_be(true)
    expect(lead).to_be(true)
  end)
end)

describe("the atlas log and the atlas pages", function()
  it("logs each discovery once, newest first, and keeps the newest", function()
    local st = new_state(42)
    expect(atlas.last_discovery(st)).to_be(0)
    st.tick = 3600 * 3
    expect(atlas.note(st, "site", "1:2", "starship 2")).to_be(true)
    expect(atlas.note(st, "site", "1:2", "starship 2")).to_be(false)
    expect(atlas.last_discovery(st)).to_be(3600 * 3)
    for k = 1, 70 do atlas.note(st, "system", k, "s" .. k) end
    expect(#st.atlas_log.e).to_be(beacon.tune().log)
    expect(st.atlas_log.n).to_be(71)
    local rows = atlas.log_rows(st, 3)
    expect(#rows).to_be(3)
    expect(rows[1].text:find("s70", 1, true) ~= nil).to_be(true)
    expect(atlas.zone_key(nil)).to_be("dead")
    expect(atlas.zone_key({ state = "core", civ = { 3 } })).to_be("core:3")
    expect(atlas.zone_key({ state = "march", civ = { 3 }, ancient = true })).to_be("ancient:3")
  end)

  it("arriving logs the system, its civs and the zone border, and grows the zone owner's atlas page", function()
    local st = new_state(42)
    local c2 = beacon.cells(42).clue2
    local s = galaxy.sector(42, c2)
    local grew = atlas.arrive(st, 1, c2)
    expect(st.atlas_log.seen["system:" .. c2]).to_be(true)
    for _, ci in ipairs(s.civs) do expect(st.atlas_log.seen["civ:" .. civs.get(42, ci).id]).to_be(true) end
    expect(st.atlas_log.seen["zone:" .. atlas.zone_key(s.zone)]).to_be(true)
    expect(#grew).to_be(1)
    expect(archive.survey_count(st, grew[1].id)).to_be(1)
    -- a second arrival is no new system
    atlas.reveal(st, c2)
    expect(#atlas.arrive(st, 1, c2)).to_be(0)
    expect(#atlas.arrive(st, 1, 2)).to_be(0) -- no such system in a plane universe
  end)

  it("a fold jump logs and pages through the game, and the pages pay the Xenoarchive's rewards", function()
    local st = new_state(42)
    local c2 = beacon.cells(42).clue2
    game.enter_sector(st, c2)
    expect(st.sector_id).to_be(c2)
    expect(st.atlas_log.seen["system:" .. c2]).to_be(true)
    local civ = civs.get(42, civs.roster_of(42, galaxy.sector(42, c2).zone.civ[1]))
    expect(archive.survey(st, civ.id)).to_be(100 // beacon.tune().survey)
    -- fill the page: 25 / 50 / 100% give the lore page, the blueprint and the signature piece
    local c = ctx()
    local p = st.players[1]
    st.atlas_log.survey[civ.id] = 3
    expect(archive.survey_record(st, civ, c)).to_be(25)
    expect(said(c, "Atlas 25%") ~= nil).to_be(true)
    expect(archive.has_blueprint(p, civ.id)).to_be(false)
    st.atlas_log.survey[civ.id] = 6
    archive.survey_record(st, civ, c)
    expect(archive.has_blueprint(p, civ.id)).to_be(true)
    st.atlas_log.survey[civ.id] = 40
    expect(archive.survey_record(st, civ, c)).to_be(100)
    expect(said(c, "signature piece") ~= nil).to_be(true)
    local n = #c.said
    archive.survey_record(st, civ, c)
    expect(#c.said).to_be(n) -- each step once
    -- the Xenoarchive panel shows the page and the log
    p.met = { [civ.id] = true }
    local texts = ""
    for _, r in ipairs(archive.rows(st, p)) do texts = texts .. r.text .. "|" end
    expect(texts:find("atlas page 100%", 1, true) ~= nil).to_be(true)
    expect(texts:find("ATLAS LOG", 1, true) ~= nil).to_be(true)
  end)

  it("the log, the pages and the pacing director survive a save; a save keeps its layout", function()
    local st = new_state(42)
    atlas.note(st, "wonder", 5, "a wonder")
    st.pacing = { stage = 1, from = 0, lead = 9, mark = 0 }
    local rec = save.record(st)
    expect(rec.layout).to_be("plane")
    local st2 = { players = {} }
    save.apply(st2, rec, game)
    expect(st2.layout).to_be("plane")
    expect(st2.atlas_log.seen["wonder:5"]).to_be(true)
    expect(st2.pacing.stage).to_be(1)
    -- a save from before add-story-pull has no layout: its 7 sectors stay pinned
    rec.layout = nil
    local st3 = { players = {} }
    save.apply(st3, rec, game)
    expect(st3.layout).to_be(nil)
    expect(galaxy.sector(42, 2) ~= nil).to_be(true)
  end)
end)

describe("the pacing director", function()
  it("injects a signal fragment after 10 quiet minutes and a trader tip after 15; a discovery resets it", function()
    local st = new_state(42)
    local c = ctx()
    st.tick = 3600 * 20
    expect(pacing.step(st, c)).to_be(nil) -- Act I: no pull, no lead
    st.mystery.vault_open = true
    st.tick = 3600 * 5
    expect(pacing.step(st, c)).to_be(nil)
    st.tick = 3600 * 10
    expect(pacing.step(st, c)).to_be("fragment")
    expect(said(c, "Signal fragment: the beacon reads BRG") ~= nil).to_be(true)
    st.tick = 3600 * 10 + 60
    expect(pacing.step(st, c)).to_be(nil)
    st.tick = 3600 * 15
    expect(pacing.step(st, c)).to_be("tip")
    expect(said(c, "Trader tip:") ~= nil).to_be(true)
    expect(st.pacing.lead).to_be(beacon.cells(42).clue2)
    -- the count starts again from the tip
    st.tick = 3600 * 24
    expect(pacing.step(st, c)).to_be(nil)
    st.tick = 3600 * 25
    expect(pacing.step(st, c)).to_be("fragment")
    -- a discovery starts the count again
    st.tick = 3600 * 26
    atlas.note(st, "site", "x", "x")
    expect(pacing.quiet(st)).to_be(0)
    st.tick = 3600 * 30
    expect(pacing.step(st, c)).to_be(nil)
    st.tick = 3600 * 36
    expect(pacing.step(st, c)).to_be("fragment")
    st.tick = 3600 * 36 + 1
    expect(pacing.step(st, c)).to_be(nil) -- once a second
  end)
end)
