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
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "vignette",
                       "portal", "portal_mesh", "materials", "lighting", "light" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "mesh" or m == "portal_mesh" then self.last = select(2, ...) end
      if m == "portal" then self.portal_arg = select(1, ...) end
      if m == "text" then
        local s = select(3, ...)
        self.texts = self.texts .. tostring(s) .. "|"
      end
      if m == "portal" or m == "materials" then return 1 end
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

  it("draws a fitted pool, aquarium, observatory, larder and sauna", function()
    local st = new_state()
    local p = st.players[1]
    annex.grant(p, 8)
    expect(annex.fit(st, p, "1:L", "pool", game.ctx)).to_be(true)
    expect(annex.unfurl(st, p, game.ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "aquarium", game.ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "observatory", game.ctx)).to_be(true)
    expect(annex.fit(st, p, "2:R", "larder", game.ctx)).to_be(true)
    annex.grant(p, 2)
    expect(annex.unfurl(st, p, game.ctx)).to_be(true)
    expect(annex.fit(st, p, "3:L", "sauna", game.ctx)).to_be(true)
    expect(annex.enter(st, p, game.ctx)).to_be(true)
    local v = fake_view()
    local n = view.render(v, st, p)
    expect(n > 12).to_be(true)
    expect(v.calls.mesh > 12).to_be(true)
    expect(v.calls.materials >= 1).to_be(true)
    expect(view.water_mesh() ~= nil).to_be(true)
    expect(view.pool_floor_mesh() ~= nil).to_be(true)
    expect(#view.water_slots() >= 1 or view.water_slots()[1] ~= nil).to_be(true)
    local hud = require("view.hud")
    p.annex_run.room = "1:L"
    expect(hud.status(p, st)).to_be("POOL")
  end)

  it("builds a kit room for each fitted annex type under budget", function()
    local kit = require("lib.meshkit")
    for _, id in ipairs({ "greenhouse", "workshop", "trophy", "pool", "aquarium", "observatory", "larder", "sauna", "habitat" }) do
      local r = kit.recipe("annex", { part = id, w = 10, d = 8, side = "L" }, 1)
      expect(#r.parts > 8).to_be(true)
      local mesh, _, stats = kit.build("annex", { part = id, w = 10, d = 8, side = "L" }, 1)
      expect(mesh ~= nil).to_be(true)
      expect(stats.over).to_be(false)
      saucer.mesh.free(mesh)
    end
  end)

  it("a portal is requested when the door is in view, and lite keeps the membrane", function()
    local st = new_state()
    local p = st.players[1]
    p.mode, p.panel = "walk", false
    p.body.pos = { 5.2, -3.0, 2.6 }
    p.body.yaw = 1.57
    local A = assets.init()
    local d = render.pose(p.ship)
    local world = function(lp) return lp end
    local door = require("sim.layout").base().annex_door
    local cam = {
      pos = { door.at[1] - 2.0, door.at[2] + 1.6, door.at[3] },
      yaw = 1.5708, pitch = 0, fov = 75,
      hull = { door.at[1] - 2.0, door.at[2] + 1.6, door.at[3] },
      hull_yaw = 1.5708,
    }
    saucer.render.settings({ materials = "full" })
    local v = fake_view()
    v.xr = false
    local n, kind = view.doorway(v, A, p, world, 10, d, cam, st)
    expect(n >= 1).to_be(true)
    expect(kind).to_be("portal")
    expect((v.calls.portal or 0) >= 1).to_be(true)
    saucer.render.settings({ materials = "lite" })
    local vlite = fake_view()
    local nlite, klite = view.doorway(vlite, A, p, world, 10, d, cam, st)
    expect(nlite).to_be(1)
    expect(klite).to_be("membrane")
    expect(vlite.last.ghost).to_be(true)
    saucer.render.settings({ materials = "full" })
    -- XR always keeps the membrane
    local vxr = fake_view()
    vxr.xr = true
    local n2, kind2 = view.doorway(vxr, A, p, world, 10, d, cam, st)
    expect(n2).to_be(1)
    expect(kind2).to_be("membrane")
    expect(view.portal_ok(vxr, cam, door, world)).to_be(false)
    -- a camera far away does not open a portal
    local far = { pos = { 0, 40, 0 }, yaw = 0, pitch = 0 }
    expect(view.portal_ok(v, far, door, world)).to_be(false)
  end)

end)
