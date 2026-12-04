-- SPDX-License-Identifier: MIT
-- View code against a recording fake viewport (render must not mutate state).
local game = require("sim.game")
local render = require("view.render")
local hud = require("view.hud")
local assets = require("view.assets")
local tractor = require("sim.tractor")
local shipm = require("sim.ship")
local vec = require("lib.vec")

local function fake_view(opts)
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false }
  for k, x in pairs(opts or {}) do v[k] = x end
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "rect", "text", "image", "vignette" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "text" then
        local s = select(3, ...)
        self.texts = (self.texts or "") .. s .. "|"
        return #s * 8
      end
    end
  end
  return v
end

local function new_state(n, raw)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  if not raw then
    local avatar = require("sim.avatar")
    for _, p in ipairs(st.players) do
      p.mode, p.panel = "walk", false
      p.body = avatar.new(avatar.layout(), { -2.0, 0.6, -1.0 }, 0)
    end
  end
  return st
end

describe("render", function()
  it("draws sky, derelicts, saucers and the HUD", function()
    local st = new_state(2)
    local v = fake_view()
    local before = require("lib.meshkit").copy(st)
    require("view.rail").pin = 1 -- the wrist's STAT page names the saucer
    render.render(v, saucer.util.readonly(st), 1)
    require("view.rail").pin = nil
    expect(v.calls.camera).to_be(1)
    expect(v.calls.mesh).to_be_greater(4)
    expect(v.texts).to_contain("VILLA")
    expect(st).to_equal(before)
  end)
  it("skips missing players and the HUD in XR", function()
    local st = new_state()
    local v = fake_view({ player = 3 })
    render.render(v, st, 1)
    expect(v.calls.camera).to_be(nil)
    local x = fake_view({ xr = true })
    render.render(x, st, 1)
    expect(x.calls.text).to_be(nil)
  end)
  it("looks through the player's eyes; chase sits behind and above", function()
    local st = new_state()
    local p = st.players[1]
    local eye = game.viewpoint(p)
    local c0 = render.camera(p, false)
    expect(c0.pos).to_equal(eye)
    expect(c0.pos[2]).to_be_greater(p.ship.pos[2]) -- standing on the dome deck
    p.cam = "chase"
    local c = render.camera(p, false)
    expect(c.pos[3]).to_be_less(p.ship.pos[3])
    expect(c.pos[2]).to_be_greater(p.ship.pos[2])
    expect(render.camera(p, true).pos).to_equal(eye)
    p.mode = "helm"
    expect(render.camera(p, true).pos[3]).to_be_greater(p.ship.pos[3] + 7)
  end)
  it("folds the saucer around the pilot during size changes", function()
    local s = shipm.new({ 0, 0, 0 }, 0, 1)
    expect(render.pose(s).scale).to_be(1)
    expect(render.morph_scale(s)).to_be(1)
    shipm.request(s, 2, function() return false end)
    s.t_left = s.morph.total * 0.8 -- 20% in: still the Villa at full size, rooms packing
    local a = render.pose(s)
    expect(a.size).to_be(1)
    expect(a.scale).to_be(1)
    s.t_left = s.morph.total * 0.4 -- 60% in: rooms gone, the hull shrinks about the eye
    local a2 = render.pose(s)
    expect(a2.size).to_be(1)
    expect(a2.scale).to_be_less(1)
    expect(a2.iscale).to_be_less(a2.scale)
    s.t_left = s.morph.total * 0.1 -- 90% in: the Seat, rooms gone
    local b = render.pose(s)
    expect(b.size).to_be(2)
    expect(b.iscale).to_be(0)
    shipm.update(s, 10, false)
    shipm.request(s, 1, function() return false end)
    s.t_left = s.morph.total * 0.8 -- growing, 20% in: the hull grows first (the Seat swells)
    local g = render.pose(s)
    expect(g.size).to_be(2)
    expect(g.scale).to_be_greater(1)
    s.t_left = s.morph.total * 0.25 -- 75% in: full-size Villa, rooms unpacking
    local g2 = render.pose(s)
    expect(g2.size).to_be(1)
    expect(g2.scale).to_be(1)
    expect(render.hull_t(s, 0.75)).to_be(1)
  end)
  it("plays each sound cue once", function()
    local st = new_state()
    local p = st.players[1]
    st.tick = 10
    p.fx = { { tick = 10, sound = "pickup" }, { tick = 10, sound = "nope" } }
    render.audio(st, p)
    st.tick = 11
    render.audio(st, p)
    st.tick = 2 -- after a restore to an earlier tick
    p.fx = { { tick = 2, sound = "grow" } }
    render.audio(st, p)
  end)
  it("shows loot, echoes, tractor beam, ghost hull and messages inside a derelict", function()
    local st = new_state(2)
    local p = st.players[1]
    local r = game.ruin(1)
    local c = tractor.candidates(st, p, 1, r)[1]
    p.site = 1
    p.ship.size = 2
    p.mode = "helm"
    p.ship.pos = require("sim.autopilot").beam_spot(c.pos, 2)
    p.tractor = { key = c.key, site = 1, t = 0.25, total = 1, from = c.pos, size = 2, console = false }
    p.ghost, p.ghost_size = 10, 1
    p.help = true
    p.cam = "chase"
    st.mystery.mode = "off"
    st.players[2].ship.pos = { p.ship.pos[1] + 40, p.ship.pos[2], p.ship.pos[3] }
    local v = fake_view()
    render.render(v, st, 1)
    expect(v.calls.billboard).to_be_greater(3)
    expect(v.texts).to_contain("IN DERELICT 1")
    expect(v.texts).to_contain("SEAT")
    -- the wrist's MSN page and the HELP page (the controls list, on the cuff)
    local rail = require("view.rail")
    for step, want in pairs({ [3] = "SANDBOX", [5] = "controls" }) do
      rail.pin = step
      local pv = fake_view()
      render.render(pv, st, 1)
      expect(pv.texts).to_contain(want)
    end
    rail.pin = nil
    -- mid-fold: both the hull and the folding rooms are drawn
    p.ship.size, p.mode = 1, "helm"
    shipm.request(p.ship, 2, function() return false end)
    p.ship.t_left = p.ship.morph.total * 0.9
    local v2 = fake_view()
    render.render(v2, st, 1)
    expect(v2.calls.mesh).to_be_greater(6)
  end)
end)

describe("hud", function()
  it("bearing points toward targets", function()
    local p = { ship = { pos = { 0, 0, 0 }, yaw = 0 } }
    expect(hud.bearing(p, { 0, 0, 10 })).to_be("^")
    expect(hud.bearing(p, { 10, 0, 0 })).to_be("<")
    expect(hud.bearing(p, { -10, 0, 0 })).to_be(">")
  end)
  it("nav only outside sites", function()
    local st = new_state()
    local p = st.players[1]
    expect(hud.nav(st, p).id).to_be(1)
    p.site = 1
    expect(hud.nav(st, p)).to_be(nil)
  end)
  it("says where you are and what Use does", function()
    local st = new_state()
    local p = st.players[1]
    local L = require("sim.avatar").layout()
    local where, hint = hud.status(p)
    expect(where).to_be("DOME DECK")
    expect(hint).to_be(nil)
    p.body.pos = { L.helm.stand[1], L.helm.stand[2], L.helm.stand[3] }
    where, hint = hud.status(p)
    expect(where).to_be("HELM")
    expect(hint).to_contain("TAKE THE HELM")
    p.mode = "helm"
    expect(select(2, hud.status(p))).to_contain("STAND UP")
    p.ship.size = 2
    expect(hud.status(p)).to_be("SEAT")
  end)
  it("marks too-big targets and draws touch widgets", function()
    local st = new_state()
    local p = st.players[1]
    p.ship.size = 2
    p.mode = "helm"
    p.ship.charge = 10
    p.hold = { { hot = true, value = 1 } }
    st.mystery.solved = true
    local v = fake_view()
    local cand = { pos = { 0, -20, 0 }, item = { name = "Idol", size = 3 }, axis = 0.4 }
    local status, info = tractor.check(p.ship, cand)
    hud.draw(v, st, p, { cand = cand, status = status, info = info })
    expect(v.texts).to_contain("NEEDS A SIZE")
    expect(v.texts).to_contain("BEAM")
    hud.touch(v)
    expect(v.calls.rect).to_be_greater(5)
    st.tick = 10000
    p.msgs = { { tick = 1, text = "old" } }
    local v2 = fake_view()
    hud.draw(v2, st, p, nil)
    expect((v2.texts or ""):find("old", 1, true)).to_be(nil)
  end)
end)

describe("the belly beam on screen", function()
  local ap = require("sim.autopilot")
  local avatar = require("sim.avatar")
  local L = avatar.layout()
  local function long_target(st, p, r)
    for _, c in ipairs(tractor.candidates(st, p, 1, r)) do
      if c.kind == "slot" and r.rooms[c.room].class >= 4 then return c end
    end
  end
  local function at_console(st, p, c)
    p.site, p.ship.size, p.ship.morph = 1, 1, false
    p.ship.pos = ap.beam_spot(c.pos, 1)
    p.ship.yaw, p.ship.bank, p.ship.vel = ap.beam_yaw(c, 0), 0, { 0, 0, 0 }
    p.mode, p.beam_console = "walk", true
    p.body = avatar.new(L, avatar.station_by_id(L, "tractor").pos, 0)
    p.body.pitch = L.tractor.pitch
  end
  it("shows the cone, the target ring and the console readouts in the Tractor Room", function()
    local st = new_state(2)
    local p = st.players[1]
    local r = game.ruin(1)
    local c = long_target(st, p, r)
    c.axis = c.axis or 0.5
    at_console(st, p, c)
    p.hold = { { hot = true, value = 1, name = "a" }, { hot = false, value = 1, name = "b" } }
    local v = fake_view()
    render.render(v, st, 1)
    local scan = render.last_scan[1]
    expect(scan ~= nil).to_be(true)
    expect(v.texts).to_contain("TRACTOR ROOM")
    expect(v.texts).to_contain("D")
    -- the pieces on their own
    local A = assets.init()
    local d = render.pose(p.ship)
    local w = fake_view()
    expect(render.draw_beam(w, A, p, scan, 10)).to_be(1)
    expect(render.draw_beam(w, A, p, nil, 10)).to_be(1)
    expect(render.draw_target(w, A, p, { cand = c, status = "yaw", info = scan.info })).to_be(12 + 18)
    expect(render.draw_target(w, A, p, nil)).to_be(0)
    expect(render.status_tint("lock")[2]).to_be(1)
    expect(render.status_tint("far")[1]).to_be(1)
    p.hatch = 0.5
    expect(render.draw_hatch(w, A, p, d)).to_be(7)
    expect(render.beam_console(w, A, st, p, d)).to_be_greater(12)
    expect(render.beam_view(p)).to_be(true)
    expect(render.beam_heading(p)).to_be_near(p.ship.yaw + L.tractor.yaw, 1e-9)
    -- the hud's scope while lining up, from the helm too
    local h = fake_view()
    expect(hud.beam(h, st, p, scan)).to_be(3)
    p.beam_console, p.mode = false, "helm"
    local h2 = fake_view()
    hud.beam(h2, st, p, { cand = c, status = "lock", info = scan.info })
    expect(h2.texts).to_contain("GO DOWN TO THE TRACTOR ROOM")
    expect(render.beam_view(p)).to_be(false)
    p.mode = "walk"
    expect(hud.beam(fake_view(), st, p, scan)).to_be(0)
    expect(hud.beam(fake_view(), st, p, nil)).to_be(0)
  end)
  it("draws the item rising and shrinking up the beam while the hatch opens", function()
    local st = new_state(2)
    local p = st.players[1]
    local r = game.ruin(1)
    local c = long_target(st, p, r)
    at_console(st, p, c)
    p.tractor = { key = c.key, site = 1, t = 0.5, total = 1, from = c.pos, size = 1, console = true }
    p.hatch = 1
    -- the other player watches it from outside
    local o = st.players[2]
    o.tractor = { key = "none", site = 1, t = 0.9, total = 1, from = c.pos, size = 1, console = true }
    o.ship.pos = vec.add(p.ship.pos, { 30, 0, 0 })
    local v = fake_view()
    render.render(v, st, 1)
    expect(v.texts).to_contain("BEAM PULLING")
    local A = assets.init()
    local w = fake_view()
    expect(render.draw_beam(w, A, p, nil, 5)).to_be(2 + 18)
    expect(render.draw_target(w, A, p, render.last_scan[1])).to_be(0)
    expect(render.beam_console(w, A, st, p, render.pose(p.ship))).to_be_greater(12)
    p.tractor.t = 0.9
    local h = fake_view()
    expect(hud.beam(h, st, p, nil)).to_be(2)
    expect(h.texts).to_contain("INTO THE HOLD")
    p.ship.morph = { total = 1 }
    expect(render.draw_beam(w, A, p, nil, 5)).to_be(0)
  end)
end)

describe("assets", function()
  it("builds once and caches derelict meshes", function()
    local A = assets.init()
    expect(assets.init()).to_be(A)
    local st = new_state()
    local m1 = assets.ruin_mesh(game.ruin(1), st.sector.sites[1].pos)
    expect(assets.ruin_mesh(game.ruin(1), st.sector.sites[1].pos)).to_be(m1)
    expect(A.tex.hull).to_be_greater(1)
  end)
end)
