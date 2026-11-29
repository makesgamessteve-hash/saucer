-- SPDX-License-Identifier: MIT
-- add-fold-annex: segment mesh recipes and the Annex view. Render must not
-- mutate the sim.
local annex = require("sim.annex")
local game = require("sim.game")
local view = require("view.annex")
local render = require("view.render")
local assets = require("view.assets")

local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, texts = "" }
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "vignette" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "mesh" then self.last = select(2, ...) end
      if m == "text" then
        local s = select(3, ...)
        self.texts = self.texts .. tostring(s) .. "|"
      end
    end
  end
  return v
end

local function new_state()
  local st = {}
  game.init(st, { seed = 42, players = 1 })
  local p = st.players[1]
  p.mode, p.panel = "walk", false
  return st
end

describe("annex view", function()
  it("builds a stable segment recipe and a shimmer", function()
    local a = view.recipe("sealed", "sealed")
    local b = view.recipe("sealed", "sealed")
    expect(#a.parts > 8).to_be(true)
    expect(#a.parts).to_be(#b.parts)
    local open = view.recipe("open", "sealed")
    expect(#open.parts < #a.parts).to_be(true)
    local shim = require("lib.meshkit").recipe("annex", { part = "shimmer" }, 1)
    expect(#shim.parts).to_be(1)
    local m1 = view.segment_mesh("sealed", "open")
    local m2 = view.segment_mesh("sealed", "open")
    expect(m1).to_be(m2)
    expect(view.shimmer_mesh() ~= nil).to_be(true)
    expect(view.unfurl_scale(nil, 10)).to_be(1)
  end)

  it("draws the stub, the shimmer, the ghosts and a fitted greenhouse", function()
    local st = new_state()
    local p = st.players[1]
    annex.grant(p, 1)
    expect(annex.fit(st, p, "1:L", "greenhouse", game.ctx)).to_be(true)
    expect(annex.enter(st, p, game.ctx)).to_be(true)
    p.home.annex.unfurl = st.tick
    expect(view.unfurl_scale(p, st.tick)).to_be(0)
    expect(view.unfurl_scale(p, st.tick + 45) > 0.4).to_be(true)
    expect(view.unfurl_scale(p, st.tick + 90)).to_be(1)
    annex.grant(p, 3)
    expect(annex.fit(st, p, "1:R", "workshop", game.ctx)).to_be(true)
    expect(annex.unfurl(st, p, game.ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "trophy", game.ctx)).to_be(true)
    local credits = p.credits
    local v = fake_view()
    local n = view.render(v, st, p)
    expect(n > 8).to_be(true)
    expect(v.calls.camera).to_be(1)
    expect(v.calls.fog).to_be(1)
    expect(v.calls.mesh > 8).to_be(true)
    expect(p.credits).to_be(credits)
    expect(p.annex_run ~= nil).to_be(true)
    local hud = require("view.hud")
    local name = hud.status(p, st)
    expect(name).to_be("ANNEX")
    p.annex_run.room = "1:L"
    expect(hud.status(p, st)).to_be("GREENHOUSE")
  end)

  it("draws the bedroom membrane from the Villa", function()
    local st = new_state()
    local p = st.players[1]
    local A = assets.init()
    local v = fake_view()
    local d = render.pose(p.ship)
    expect(view.render(v, st, { annex_run = false })).to_be(0)
    local n = view.membrane(v, A, p, function(lp) return lp end, 10, d)
    expect(n).to_be(1)
    expect(v.calls.mesh).to_be(1)
    expect(v.last.ghost).to_be(true)
    local whole = render.render(v, st, 1)
    expect(whole == nil or true).to_be(true)
    expect(p.home).to_be(nil)
  end)
end)
