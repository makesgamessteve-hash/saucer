-- SPDX-License-Identifier: MIT
-- add-aspects (endless plane Phase 2): a plane system's aspect drives its star, setting, palette, sky going-on,
-- music and a mild hazard (heat, cold, gravity). Home, the legacy sectors and the commons are unchanged.
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local plane = require("sim.plane")
local aspects = require("sim.aspects")
local settings = require("sim.settings")
local cities = require("sim.cities")
local hull = require("sim.hull")
local music = require("view.music")
local matv = require("view.materials")
local settingsv = require("view.settings")
local render = require("view.render")
local mapv = require("view.map")
local assets = require("view.assets")
local lights = require("view.lights")

local function cmd(t) return saucer.input.command(t or {}) end
local function new_state()
  local st = {}
  game.init(st, { seed = 42, players = 1 })
  for _, p in ipairs(st.players) do p.mode, p.panel = "helm", false end
  return st
end
local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, texts = "" }
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "light", "lighting", "materials" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "text" then
        local s = select(3, ...)
        self.texts = self.texts .. tostring(s) .. "|"
        return 8
      end
    end
  end
  return v
end

-- the first plane system (rings outward, then rows) whose flavour is aspect `id`, at least ring `r0`
local found = {}
local function system(id, r0)
  local key = id .. ":" .. (r0 or 0)
  if found[key] then return found[key] end
  for R = 1, 30 do
    for j = -R, R do
      for i = -R, R do
        if math.max(math.abs(i), math.abs(j)) == R then
          local sid = galaxy.id_of(42, i, j)
          local s = sid and galaxy.sector(42, sid)
          if s and s.plane and s.flavour and plane.aspect_list()[s.flavour].id == id and s.ring >= (r0 or 0) and not s.veil then
            found[key] = s
            return s
          end
        end
      end
    end
  end
end

describe("aspects in play", function()
  it("gives Home, the legacy sectors and the commons no aspect", function()
    for sid = 1, 7 do expect(aspects.of(42, sid)).to_be(nil) end
    expect(aspects.of(42, nil)).to_be(nil)
    expect(aspects.of(42, -3)).to_be(nil)
    for _, s in ipairs(galaxy.reach(42, 1, 18)) do
      if s.plane and not s.flavour then expect(aspects.of(42, s.id)).to_be(nil) end
    end
    expect(aspects.hazard(42, 1)).to_be(nil)
    expect(aspects.describe(nil)).to_be(nil)
  end)

  it("draws a far system's star and setting from its aspect, and scales its hazard with the ring", function()
    local T = plane.tune()
    for _, id in ipairs({ "ember", "frost", "weight", "prism" }) do
      local s = system(id, 4)
      expect(s ~= nil).to_be(true)
      local a = aspects.of(42, s.id)
      expect(a.id).to_be(id)
      expect(T.aspects[a.index].settings[s.setting] ~= nil).to_be(true)
      expect(T.aspects[a.index].stars[s.star] ~= nil).to_be(true)
      expect(settings.kind_of(42, s.id).id).to_be(s.setting)
      if a.hazard then
        expect(a.k).to_be_near(math.min(1, s.strength * s.ring / T.hazard_full_ring), 1e-9)
      end
    end
    -- the Veil halves a hazard
    local veil
    for i = -40, 40 do
      local sid = galaxy.id_of(42, i, 23)
      local s = sid and galaxy.sector(42, sid)
      if s and s.veil and s.flavour and aspects.ACTIVE[T.aspects[s.flavour].hazard] then veil = s break end
    end
    if veil then
      local a = aspects.of(42, veil.id)
      expect(a.k).to_be_near(math.min(1, veil.strength * veil.ring / T.hazard_full_ring) * 0.5, 1e-9)
    end
    -- hazards off: nothing acts
    T.hazards = false
    expect(aspects.hazard(42, system("frost", 4).id)).to_be(nil)
    expect(aspects.of(42, system("frost", 4).id).hazard).to_be(nil)
    T.hazards = true
  end)

  it("turns heat, cold and gravity into mild factors, and only those three", function()
    local cold = aspects.hazard(42, system("frost", 4).id)
    expect(cold.kind).to_be("cold")
    expect(cold.charge < 1 and cold.charge >= 0.6).to_be(true)
    expect(cold.shield < 1 and cold.shield >= 0.6).to_be(true)
    expect(cold.drain).to_be(0)
    local heat = aspects.hazard(42, system("ember", 4).id)
    expect(heat.kind).to_be("heat")
    expect(heat.charge > 1 and heat.charge <= 1.3).to_be(true)
    expect(heat.shield < 1).to_be(true)
    local grav = aspects.hazard(42, system("weight", 4).id)
    expect(grav.kind).to_be("gravity")
    expect(grav.drain > 0 and grav.drain <= 0.6).to_be(true)
    expect(grav.city > 1 and grav.city <= 3).to_be(true)
    expect(aspects.hazard(42, system("prism", 4).id)).to_be(nil)
    expect(aspects.describe(cold):find("Frost", 1, true) == 1).to_be(true)
    expect(aspects.describe(cold):find("recharge slower", 1, true) ~= nil).to_be(true)
    expect(aspects.mix(nil, { 1, 1, 1 }, 0.5)).to_be(nil)
    local m = aspects.mix({ 0, 0, 0, 0.5 }, { 1, 1, 1 }, 0.25)
    expect(m[1]).to_be_near(0.25, 1e-9)
    expect(m[4]).to_be(0.5)
  end)

  it("slows Charge and shields in the cold, drains Charge in a gravity well, and says so on arrival", function()
    local function run(sid, ticks)
      local st = new_state()
      if sid ~= 1 then game.enter_sector(st, sid) end
      local p = st.players[1]
      p.ship.charge, p.ship.shield, p.ship.since_hit = 10, 10, 100
      p.ship.pos = { st.sector.arrival[1], st.sector.arrival[2], st.sector.arrival[3] }
      for _ = 1, ticks do game.step(st, { cmd() }, 1 / 60) end
      return st, p
    end
    local _, home = run(1, 60)
    local frost = system("frost", 4)
    local cst, cold = run(frost.id, 60)
    expect(cold.ship.charge < home.ship.charge).to_be(true)
    expect(cold.ship.shield < home.ship.shield).to_be(true)
    local said = false
    for _, m in ipairs(cold.msgs or {}) do if m.text:find("Frost", 1, true) == 1 then said = true end end
    expect(said).to_be(true)
    -- the map rows show it
    local rows = galaxy.rows(cst, cold, { msg = function() end, fx = function() end })
    expect(rows[2].text:find("Cold", 1, true) ~= nil).to_be(true)
    local _, hot = run(system("ember", 4).id, 60)
    expect(hot.ship.charge > home.ship.charge).to_be(true)
    local _, heavy = run(system("weight", 4).id, 60)
    expect(heavy.ship.charge < home.ship.charge).to_be(true)
    -- hull regen keeps working without a factor
    local ship = { shield = 0, hull = 50, since_hit = 100 }
    hull.regen(ship, 1, true)
    expect(ship.shield > 0).to_be(true)
  end)

  it("makes a body city's pull heavier in a gravity well", function()
    local ruin = { kit = "city_planet", city = { body = "planet" } }
    local g0 = cities.gravity(ruin)
    local weight = system("weight", 4)
    local st = { seed = 42, sector_id = weight.id }
    local g1 = cities.gravity(ruin, st)
    expect(g1 > g0).to_be(true)
    expect(cities.gravity(ruin, { seed = 42, sector_id = 1 })).to_be(g0)
    local c0 = cities.pull(ruin, 100, 1)
    local c1 = cities.pull(ruin, 100, 1, st)
    expect(c1 > c0).to_be(true)
    expect(cities.gravity({ kit = "city_asteroid", city = {} }, st)).to_be(0)
  end)

  it("tints a far system's worlds, sky and air, and leaves Home's setting as it was", function()
    settings.reset()
    local home = settings.of(42, 1)
    expect(home.aspect).to_be(nil)
    for _, id in ipairs({ "ember", "frost", "prism", "weight", "hush", "stone", "abstract", "tide", "verdant" }) do
      local s = system(id, 4)
      if s then
        local set = settings.of(42, s.id)
        expect(set.aspect.id).to_be(id)
        expect(set.aspect.s > 0.35).to_be(true)
        local row = plane.aspect_list()[s.flavour]
        if row.fog then expect(set.fog ~= nil).to_be(true) end
        expect(settings.star(42, s.id).kind).to_be(set.star.kind)
      end
    end
    -- every kind of tinted piece: lanes, bands, comae, disks, fields, binary pairs
    local out = { bodies = { { color = { 0, 0, 0 }, atmo = { 0, 0, 0 } } }, star = { color = { 1, 1, 1 }, pair = { 1, 1, 1 } },
                  band = { 0, 0, 0 }, lane = { { 0, 0, 0 }, { 0, 0, 0 } }, coma = { color = { 0, 0, 0 }, tail = 3 },
                  disk = { color = { 0, 0, 0 } }, field = { color = { 0, 0, 0 }, rocks = {} }, fog = { color = { 0, 0, 0 }, k = 1.4 } }
    settings.tint(out, aspects.of(42, system("ember", 4).id))
    expect(out.bodies[1].color[1] > 0).to_be(true)
    expect(out.star.pair[1] < 1 or out.star.pair[2] < 1).to_be(true)
    expect(out.coma.tail).to_be(3)
    expect(out.fog.k).to_be(1.4)
    expect(settings.tint(out, nil)).to_be(out)
  end)

  it("draws each aspect's going-on in the sky, and tints the nebulae", function()
    local A = assets.init()
    lights.forget_stars()
    for _, id in ipairs({ "ember", "frost", "prism", "weight", "hush", "stone", "abstract", "tide", "verdant" }) do
      local s = system(id, 3)
      if s then
        local set = settings.of(42, s.id)
        local v = fake_view()
        local n = settingsv.aura(v, A, { 0, 0, 0 }, set, lights.star(42, s.id), 12.5)
        if id ~= "hush" then expect(n > 0).to_be(true) end
        expect(settingsv.sky(fake_view(), A, { 0, 0, 0 }, set, lights.star(42, s.id), 3) >= n).to_be(true)
        local v2 = fake_view()
        expect(render.sky(v2, A, { 0, 0, 0 }, set.yaw, set.aspect) > 0).to_be(true)
      end
    end
    -- the hush lane: lights go out one by one (some on, some off over time)
    local set = settings.of(42, system("hush", 3).id)
    local counts = {}
    for t = 0, 8 do counts[#counts + 1] = settingsv.aura(fake_view(), A, { 0, 0, 0 }, set, nil, t) end
    local lo, hi = math.huge, 0
    for _, c in ipairs(counts) do lo, hi = math.min(lo, c), math.max(hi, c) end
    expect(hi > lo).to_be(true)
    expect(settingsv.aura(fake_view(), A, { 0, 0, 0 }, settings.of(42, 1), nil, 0)).to_be(0)
    expect(settingsv.aura(fake_view(), A, { 0, 0, 0 }, { aspect = { aura = "none", s = 1, tint = { 1, 1, 1 } }, main = { 0, 0, 1 }, bodies = {} }, nil)).to_be(0)
  end)

  it("plays the aspect's mood in space and reflects its sky on metal", function()
    local st = new_state()
    local p = st.players[1]
    local stem, civ = music.stem(st, p)
    expect(stem).to_be("space")
    local home_tempo = civ.music.tempo
    local ember = system("ember", 4)
    game.enter_sector(st, ember.id)
    stem, civ = music.stem(st, p)
    expect(civ.music.scale).to_be("phrygian")
    expect(music.beat(st, stem, civ) >= 0).to_be(true)
    expect(#music.notes("space", civ, 8) > 0).to_be(true)
    expect(music.mood(nil, aspects.of(42, ember.id)).music.tempo).to_be(52)
    expect(music.mood(civ, nil)).to_be(civ)
    expect(home_tempo > 0).to_be(true)
    local sky = matv.sky(st)
    expect(sky.key:find("ember", 1, true) ~= nil).to_be(true)
    expect(sky.sun_k > 1).to_be(true)
    local hs = matv.sky({ seed = 42, sector_id = 1 })
    expect(hs.sun_k).to_be(1)
    expect(hs.ambient).to_be(0.04)
    local hush = matv.sky({ seed = 42, sector_id = system("hush", 4).id })
    expect(hush.ambient < 0.04).to_be(true)
  end)

  it("keeps the map readable: one header line, a thicker reach ring", function()
    local st = new_state()
    local p = st.players[1]
    local rows = galaxy.rows(st, p, { msg = function() end, fx = function() end })
    expect(#rows[1].text <= 40).to_be(true)
    local v = fake_view()
    mapv.draw(v, st, 0, 0, 220, 160, p)
    expect(v.calls.rect > 60).to_be(true)
  end)
end)
