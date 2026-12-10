-- SPDX-License-Identifier: MIT
-- add-station-settings: every sector's station has a seeded setting (sim/settings.lua) drawn round it
-- (view/settings.lua), and the frame no longer stands in your way when you walk out of the docked Villa.
local settings = require("sim.settings")
local sector = require("sim.sector")
local galaxy = require("sim.galaxy")
local game = require("sim.game")
local lights = require("view.lights")
local settingsv = require("view.settings")
local render = require("view.render")
local assets = require("view.assets")
local sh = require("sim.stationhull")

local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, meshes = {} }
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "light", "lighting" }) do
    v[m] = function(self, a, b)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "mesh" then self.meshes[#self.meshes + 1] = { id = a, opts = b } end
      if m == "text" then return 8 end
    end
  end
  return v
end

describe("station settings", function()
  it("lists the fourteen settings, each with a name and stars that exist", function()
    expect(#settings.LIST).to_be(14)
    local need = { "moon", "planet", "belt", "ring_edge", "trojan", "ring_gap", "hot_jupiter", "binary", "terminator",
                   "comet", "nebula", "lagrange", "rogue", "debris" }
    for _, id in ipairs(need) do
      local s = settings.BY_ID[id]
      expect(s ~= nil).to_be(true)
      expect(#s.name > 5).to_be(true)
      for _, k in ipairs(s.stars) do expect(settings.STARS[k] ~= nil).to_be(true) end
    end
  end)

  it("deals every universe a shuffle, so the legacy sectors all differ; plane systems take their stub's setting", function()
    local galaxy = require("sim.galaxy")
    for _, seed in ipairs({ 1, 7, 42, 99991 }) do
      local seen = {}
      for sid = 1, 7 do
        local k = settings.kind_of(seed, sid)
        expect(seen[k.id]).to_be(nil)
        seen[k.id] = true
      end
      -- add-aspects: a plane system's setting is the one its aspect (or the commons) drew in sim/plane.lua
      for _, s in ipairs(galaxy.reach(seed, 1, 30)) do
        if s.plane then expect(settings.kind_of(seed, s.id).id).to_be(s.setting) end
      end
    end
    local a, b = settings.order(1), settings.order(2)
    local same = true
    for i = 1, #a do if a[i] ~= b[i] then same = false end end
    expect(same).to_be(false)
  end)

  it("is a pure function of the seed and sector, laid out round the station's anchor", function()
    settings.reset()
    local s1 = settings.of(42, 3)
    expect(settings.of(42, 3)).to_be(s1)
    settings.reset()
    local s2 = settings.of(42, 3)
    expect(s2.id).to_be(s1.id)
    expect(s2.star.kind).to_be(s1.star.kind)
    expect(s2.main[1]).to_be_near(s1.main[1], 1e-9)
    local sec = settings.sector_of(42, 3)
    expect(s2.anchor[1]).to_be(sec.trader.pos[1])
    for k = 1, 3 do expect(math.abs(s2.star.dir[1] ^ 2 + s2.star.dir[2] ^ 2 + s2.star.dir[3] ^ 2 - 1) < 1e-6).to_be(true) end
  end)

  it("gives every setting its bodies, star and air, and keeps rocks clear of the dock, arrival and sites", function()
    for _, k in ipairs(settings.LIST) do
      settings.force = k.id
      settings.reset()
      local s = settings.of(42, 5)
      expect(s.id).to_be(k.id)
      expect(#s.bodies).to_be(#(k.bodies or {}))
      if k.id == "rogue" then expect(s.star.size).to_be(0) else expect(s.star.size > 0).to_be(true) end
      if s.field then
        local sec = settings.sector_of(42, 5)
        local tp = sec.trader.pos
        expect(#s.field.rocks >= math.min(30, k.field.count // 2)).to_be(true)
        for _, r in ipairs(s.field.rocks) do
          local c = { tp[1] + 70, tp[2] + 20, tp[3] }
          local dx, dy, dz = r.pos[1] - c[1], r.pos[2] - c[2], r.pos[3] - c[3]
          expect(dx * dx + dy * dy + dz * dz > settings.CLEAR_DOCK * settings.CLEAR_DOCK).to_be(true)
          local a = sec.arrival
          dx, dy, dz = r.pos[1] - a[1], r.pos[2] - a[2], r.pos[3] - a[3]
          expect(dx * dx + dy * dy + dz * dz > settings.CLEAR_ARRIVAL * settings.CLEAR_ARRIVAL).to_be(true)
        end
      end
    end
    settings.force = nil
    settings.reset()
  end)

  it("leaves the sector itself untouched (nothing saved, the station where it was)", function()
    settings.reset()
    local before = sector.generate(42, 5, galaxy.sector(42, 5))
    local tp = { before.trader.pos[1], before.trader.pos[2], before.trader.pos[3] }
    settings.of(42, 5)
    local after = sector.generate(42, 5, galaxy.sector(42, 5))
    expect(after.trader.pos[1]).to_be(tp[1])
    expect(after.trader.pos[3]).to_be(tp[3])
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local h0 = saucer.hash and saucer.hash(st) or nil
    settingsv.current(st)
    if h0 then expect(saucer.hash(st)).to_be(h0) end
    expect(st.settings).to_be(nil)
  end)

  it("keeps the home star and gives far sectors their setting's star", function()
    lights.forget_stars()
    local home = lights.star(42, 1)
    expect(home.size).to_be(nil)
    local far = lights.star(42, 3)
    expect(far.kind).to_be(settings.of(42, 3).star.kind)
    expect(far.dir).to_be(settings.of(42, 3).star.dir)
  end)

  it("draws each setting's sky, rocks and fog cheaply", function()
    local A = assets.init()
    for _, k in ipairs(settings.LIST) do
      settings.force = k.id
      settings.reset()
      lights.forget_stars()
      local s = settings.of(42, 6)
      local v = fake_view()
      local star = lights.star(42, 6)
      local n = settingsv.sky(v, A, { 0, 0, 0 }, s, star)
      expect(n > 0).to_be(true)
      local cam = { pos = settings.sector_of(42, 6).arrival }
      expect(settingsv.rocks(v, A, cam, s, star) <= 300).to_be(true)
      local f = settingsv.fog(s, { color = { 0, 0, 0 }, density = 1 })
      if k.fog then expect(f.density).to_be(k.fog.k) else expect(f.density).to_be(1) end
      lights.sky(v, A, { 0, 0, 0 }, star)
    end
    settings.force = nil
    settings.reset()
    lights.forget_stars()
    expect(settingsv.current({})).to_be(nil)
    expect(settingsv.band_light(3.0)).to_be(0)
    expect(settingsv.band_light(0)).to_be_near(1, 1e-9)
  end)

  it("hides a rock you fly into instead of showing its inside", function()
    settings.force = "belt"
    settings.reset()
    local s = settings.of(42, 6)
    local r = s.field.rocks[1]
    local v = fake_view()
    local A = assets.init()
    local all = settingsv.rocks(v, A, { pos = { r.pos[1] + r.r * 2, r.pos[2], r.pos[3] } }, s, nil)
    local inside = settingsv.rocks(v, A, { pos = r.pos }, s, nil)
    expect(inside < all).to_be(true)
    settings.force = nil
    settings.reset()
  end)
end)

describe("walking out of the docked Villa", function()
  it("sees only the dome deck's rooms from outside the hull", function()
    local d = { pos = { 0, 0, 0 }, yaw = 0, roll = 0, scale = 1 }
    expect(render.eye_outside(d, { 0, -2.5, -10 })).to_be(false)   -- on the lower deck, by the door
    expect(render.eye_outside(d, { 0, -4.5, -16 })).to_be(true)    -- on the stairs below the belly
    expect(render.eye_outside(d, { 20, 0, 0 })).to_be(true)        -- on the bay floor beside it
    expect(render.eye_outside(d, { 0, -7, 0 })).to_be(true)        -- under the belly
    expect(render.eye_outside(d, { 0, 1, 0 })).to_be(false)        -- under the dome
    expect(render.eye_outside(d, nil)).to_be(false)
    expect(render.eye_outside({ pos = { 0, 0, 0 }, yaw = 1, roll = 0.2, scale = 0 }, { 50, 0, 0 })).to_be(false)
    expect(render.eye_outside({ pos = { 0, 0, 0 }, yaw = 1, roll = 0.2, scale = 1 }, { 50, 0, 0 })).to_be(true)
    expect(render.room_visible({ deck = 2 }, true)).to_be(false)
    expect(render.room_visible({ deck = 1 }, true)).to_be(true)
    expect(render.room_visible({ deck = 2 }, false)).to_be(true)
  end)

  it("draws no lower-deck room, engine or tractor console for an eye outside the hull", function()
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local o = st.players[1]
    local A = assets.init()
    local d = render.pose(o.ship)
    local inside, outside = fake_view(), fake_view()
    render.rooms(inside, A, o, d, st, false)
    render.rooms(outside, A, o, d, st, true)
    expect(#outside.meshes < #inside.meshes).to_be(true)
  end)

  it("leaves the doorway clear of hull seams", function()
    local m = require("lib.data").load("meshes/saucer.lua")
    expect(m.in_door_gap(saucer.math.pi, 0)).to_be(true)
    expect(m.in_door_gap(0, 0)).to_be(false)
    expect(m.in_door_gap(saucer.math.pi + 0.15, 0.06)).to_be(true)
    expect(m.in_door_gap(saucer.math.pi + 0.3, 0.06)).to_be(false)
  end)

  it("hangs no crane hook over the pad or the way to the back door", function()
    local pad = { 70, 0 }
    expect(math.abs(sh.hook_clear(55, 0, pad))).to_be(sh.HOOK_CLEAR)
    expect(sh.hook_clear(55, -3, pad)).to_be(-sh.HOOK_CLEAR)
    expect(sh.hook_clear(55, 25, pad)).to_be(25)
    expect(sh.hook_clear(20, 0, pad)).to_be(0)
    expect(sh.hook_clear(95, 2, pad)).to_be(2)
  end)
end)
