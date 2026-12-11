-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F3: creature bodies, flora reactions, culling and the draw cap (fake view).
local fauna = require("sim.fauna")
local vf = require("view.fauna")
local sg = require("sim.stationgen")
local game = require("sim.game")
local visit = require("sim.visit")
local ai = require("sim.faunaai")

local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false }
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "lighting", "light" }) do
    v[m] = function(self) self.calls[m] = (self.calls[m] or 0) + 1 end
  end
  return v
end

describe("fauna view", function()
  it("builds a body for every species in every mode and family", function()
    for _, sp in ipairs(fauna.catalog().fauna) do
      for _, mode in ipairs({ "idle", "wander", "flee", "hide", "block", "approach" }) do
        for _, fam in ipairs({ "coral", "crystal", "spiral", "shells", "nope" }) do
          local c = { pos = { 0, sp.fly and 4 or 0, 0 }, yaw = 0.5, scale = 1, phase = 3, mode = mode,
                      carry = sp.quirk == "snatch" and { n = 1 } or nil }
          local parts = vf.parts(c, sp, 120, fam)
          expect(#parts >= 2).to_be(true)
          for _, q in ipairs(parts) do expect(q.pos[1] == q.pos[1] and q.tint ~= nil).to_be(true) end
        end
      end
    end
    -- the giants are really big
    local ray = vf.parts({ pos = { 0, 10, 0 }, yaw = 0, scale = 1, mode = "wander" }, fauna.species("hangar_ray"), 0)
    expect(ray[2].scale[1] > 6).to_be(true)
  end)
  it("drops detail far off and draws whole creatures nearest first under the cap", function()
    for _, sp in ipairs(fauna.catalog().fauna) do
      local c = { pos = { 0, 2, 0 }, yaw = 0, scale = 1, mode = "wander" }
      expect(#vf.parts(c, sp, 30, nil, true) <= #vf.parts(c, sp, 30)).to_be(true)
    end
    local A = require("view.assets").init()
    local calls = 0
    local v = { mesh = function() calls = calls + 1 end, billboard = function() calls = calls + 1 end }
    local hound = fauna.species("mop_hound")
    local list = {}
    for i = 1, 12 do list[#list + 1] = { c = { pos = { i, 0, 0 }, yaw = 0, mode = "wander" }, sp = hound, d2 = (13 - i) ^ 2 } end
    local full = #vf.parts(list[1].c, hound, 0)
    local lod = #vf.parts(list[1].c, hound, 0, nil, true)
    local n = vf.draw_herd(v, A, list, full + lod, function(c, sp, l) return vf.parts(c, sp, 0, nil, l) end)
    expect(n).to_be(full + lod)
    expect(calls).to_be(n)
    expect(list[1].d2 <= list[2].d2).to_be(true)
    -- a creature that only fits without its detail
    local one = { { c = { pos = { 0, 0, 0 }, yaw = 0, mode = "idle" }, sp = hound, d2 = 1 } }
    expect(vf.draw_herd(v, A, one, lod, function(c, sp, l) return vf.parts(c, sp, 0, nil, l) end)).to_be(lod)
  end)
  it("lets the plants react to the eye", function()
    for _, f in ipairs(fauna.catalog().flora) do
      local pl = { pos = { 0, 0, 0 }, scale = 1, phase = 1 }
      local far = vf.flora_parts(pl, f, 60, { 30, 1.6, 0 })
      local near = vf.flora_parts(pl, f, 60, { 0.5, 1.6, 0.5 })
      expect(#far >= 1 and #near >= 1).to_be(true)
    end
    local lily = fauna.flora("lamp_lily")
    local open = vf.flora_parts({ pos = { 0, 0, 0 } }, lily, 0, { 30, 1.6, 0 })[2].scale[1]
    local shut = vf.flora_parts({ pos = { 0, 0, 0 } }, lily, 0, { 0.5, 1.6, 0 })[2].scale[1]
    expect(shut < open).to_be(true)
  end)
  it("draws the herd and the plants under the caps, culled by distance", function()
    local A = require("view.assets").init()
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local p = st.players[1]
    local tp = st.sector.trader.pos
    p.mode, p.panel, p.site = "helm", false, 0
    p.ship.pos = { tp[1] + 60, tp[2], tp[3] + 60 }
    expect(visit.pocket(st, p, visit.pocket_size(), { msg = function() end, fx = function() end })).to_be(true)
    local L = visit.layout(st, p)
    local v = fake_view()
    local n = vf.draw(v, A, st, p, L, { 0, 1.6, 10 })
    expect(n > 0).to_be(true)
    expect(n <= vf.CAP + vf.FLORA_CAP + 10).to_be(true)
    local h = ai.ensure(st, p, L)
    h.drops[1] = { pos = { 0, 10 }, by = 1, n = 2 }
    h.herd[1].carry = { by = 1, n = 1 }
    local v2 = fake_view()
    expect(vf.draw(v2, A, st, p, L, { 0, 1.6, 10 }) > 0).to_be(true)
    local v3 = fake_view()
    expect(vf.draw(v3, A, st, p, L, { 5000, 1.6, 5000 })).to_be(1)
    -- the station view draws them too
    local v4 = fake_view()
    p.station.coin = "pocket"
    expect(require("view.station").render(v4, st, p) > 0).to_be(true)
    expect(sg.get(L.seed) ~= nil).to_be(true)
  end)
end)
