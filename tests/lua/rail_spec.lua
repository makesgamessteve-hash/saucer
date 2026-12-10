-- SPDX-License-Identifier: MIT
-- add-slim-rail-wrist: the rail along the top and the cuff on the left wrist (view/rail.lua).
local game = require("sim.game")
local eva = require("sim.eva")
local excursion = require("sim.excursion")
local visit = require("sim.visit")
local hud = require("view.hud")
local rail = require("view.rail")
local render = require("view.render")
local vec = require("lib.vec")

local function fake_view(opts)
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, said = {}, rects = {} }
  for k, x in pairs(opts or {}) do v[k] = x end
  for _, m in ipairs({ "camera", "fog", "mesh", "billboard", "image", "vignette" }) do
    v[m] = function(self) self.calls[m] = (self.calls[m] or 0) + 1 end
  end
  function v:rect(x, y, w, h, c)
    self.calls.rect = (self.calls.rect or 0) + 1
    self.rects[#self.rects + 1] = { x, y, w, h, c }
  end
  function v:text(x, y, s, c)
    self.calls.text = (self.calls.text or 0) + 1
    self.said[#self.said + 1] = { x = x, y = y, s = s, c = c }
    self.texts = (self.texts or "") .. s .. "|"
    return #s * 8
  end
  return v
end

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  for _, p in ipairs(st.players) do p.mode, p.panel = "helm", false end
  return st
end

local function walker(st, p, pitch)
  local avatar = require("sim.avatar")
  p.mode, p.panel = "walk", false
  p.body = avatar.new(avatar.layout(), { -2.0, 0.6, -1.0 }, 0)
  p.body.pitch = pitch or 0
end

local function outside()
  local st = new_state()
  local p = st.players[1]
  local pos = { 50, -500, 0 }
  p.mode, p.site, p.panel, p.suited = "foot", 0, false, true
  p.ship.size = excursion.pocket_size()
  p.excursion = { site = 0, t = 0, coin = "pocket", from = 1, hand_t = 0, held = false, work = false, warned = 0,
                  area = "hall", deploy = false, path = { vec.copy(pos) }, home = { pos = { 0, -500, 0 }, yaw = 0 },
                  body = { pos = pos, yaw = 0, pitch = 0, vy = 0, crouch = false, ground = true } }
  p.hands = {}
  eva.ensure(p)
  return st, p
end

local function joined(lines)
  local t = {}
  for _, l in ipairs(lines) do t[#t + 1] = l[1] end
  return table.concat(t, "|")
end

describe("the rail", function()
  it("draws three vitals bars, the credits, where you are and the nav item in one row", function()
    local st = new_state()
    local p = st.players[1]
    p.credits = 1234
    local v = fake_view()
    local where, nav = rail.rail(v, st, p, false)
    expect(where).to_be("AT THE HELM")
    expect(nav:find("SITE 1", 1, true) ~= nil).to_be(true)
    for _, t in ipairs(v.said) do expect(t.y < rail.RAIL_H).to_be(true) end
    expect(v.texts).to_contain("1234c|")
    -- every bar and its fill fit inside the rail
    for _, r in ipairs(v.rects) do expect(r[2] + r[4] <= rail.RAIL_H).to_be(true) end
    -- the nav sits right-aligned and nothing runs off the view
    for _, t in ipairs(v.said) do expect(t.x + #t.s * 8 <= v.width).to_be(true) end
    local keys = {}
    for _, b in ipairs(rail.bars(st, p)) do keys[#keys + 1] = b[3] end
    expect(table.concat(keys, " ")).to_be("CHG SH HU")
  end)
  it("goes red on low charge and hull, and marks hardcore", function()
    local st = new_state()
    local p = st.players[1]
    p.ship.charge, p.ship.hull = 1, 10
    local b = rail.bars(st, p)
    expect(b[1][2][2] < 0.5).to_be(true)
    expect(b[3][2][2] < 0.5).to_be(true)
    st.hardcore = true
    local v = fake_view()
    rail.rail(v, st, p, false)
    expect(v.texts).to_contain("HC|")
  end)
  it("cuts the nav, then the where line, to fit a narrow or split view, and drops the nav last", function()
    local st = new_state()
    local p = st.players[1]
    for _, w in ipairs({ 480, 400, 320, 240, 200, 160, 120 }) do
      local v = fake_view({ width = w, height = 135 })
      rail.rail(v, st, p, w < 400)
      for _, t in ipairs(v.said) do
        expect(t.x + #t.s * 8 <= w).to_be(true)
        expect(t.x >= 0).to_be(true)
      end
    end
    -- a long room name gives way to the nav
    p.mode = "walk"
    walker(st, p)
    local real = hud.status
    hud.status = function() return "A VERY LONG ROOM NAME THAT GOES ON AND ON" end
    local v = fake_view({ width = 320 })
    local where, nav = rail.rail(v, st, p, true)
    expect(#where >= 8).to_be(true)
    expect(nav ~= nil).to_be(true)
    local v2 = fake_view({ width = 200 })
    local _, nav2 = rail.rail(v2, st, p, true)
    expect(nav2).to_be(nil)
    hud.status = function() return nil end
    local w3 = rail.rail(fake_view(), st, p, false)
    expect(w3).to_be("")
    hud.status = real
  end)
end)

describe("what the wrist says", function()
  it("STAT lists the saucer, its bars, the hold, the bank, decoys, modules, lights, buffs and hardcore", function()
    local st = new_state()
    local p = st.players[1]
    p.decoys = 2
    p.hold = { { hot = true, value = 1 }, { hot = false, value = 1 } }
    st.hardcore = true
    local lines = rail.status_lines(st, p, 22)
    local t = joined(lines)
    expect(t).to_contain("VILLA")
    expect(t).to_contain("HOLD 2/")
    expect(t).to_contain("HOT 1")
    expect(t).to_contain("DECOYS 2")
    expect(t).to_contain("HARDCORE")
    expect(lines[1].ladder).to_be(true)
    expect(lines[2].bar ~= nil).to_be(true)
  end)
  it("STAT on foot: the suit and hands on a plain excursion, the EVA kit outside", function()
    local st, p = outside()
    local t = joined(rail.status_lines(st, p))
    expect(t).to_contain("SUIT")
    expect(t).to_contain("FUEL")
    expect(t).to_contain("HANDS - -")
    local keys = {}
    for _, b in ipairs(rail.bars(st, p)) do keys[#keys + 1] = b[3] end
    expect(table.concat(keys, " ")).to_be("O2 SUIT FUEL")
    p.eva.o2, p.eva.integrity, p.eva.fuel = 1, 1, 0
    local b = rail.bars(st, p)
    expect(b[1][2][2] < 0.5 and b[2][2][2] < 0.5).to_be(true)
    p.eva.o2, p.eva.integrity = 20, 20
    b = rail.bars(st, p)
    expect(b[1][2][1] > 0.9 and b[2][2][1] > 0.9).to_be(true)
    p.hands = { { name = "idol" } }
    p.eva.cool = 0
    t = joined(rail.status_lines(st, p))
    expect(t).to_contain("HANDS I")
    expect(t).to_contain("HOME READY")
    -- without the kit: the suit, the hands and the charge
    p.excursion.home = nil
    keys = {}
    for _, bb in ipairs(rail.bars(st, p)) do keys[#keys + 1] = bb[3] end
    expect(table.concat(keys, " ")).to_be("SUIT HANDS CHG")
    p.suit = 0
    expect(rail.bars(st, p)[1][2][2] < 0.5).to_be(true)
    p.suit = excursion.tune().suit.max * 0.2
    expect(rail.bars(st, p)[1][2][1] > 0.9).to_be(true)
    expect(joined(rail.status_lines(st, p))).to_contain("SUIT ")
  end)
  it("NAV: the site and its height at the helm, the derelict inside, the Villa and caches outside", function()
    local st = new_state()
    local p = st.players[1]
    expect(joined(rail.nav_lines(st, p))).to_contain("SITE 1")
    p.docked = true
    expect(joined(rail.nav_lines(st, p))).to_contain("DOCKED AT THE TRADER")
    p.docked = false
    p.site = 1
    p.scan_until = st.tick + 100
    local t = joined(rail.nav_lines(st, p))
    expect(t).to_contain("IN DERELICT 1")
    expect(t).to_contain("SCANNING")
    p.holo_run = true
    expect(#rail.nav_lines(st, p)).to_be(0)
    expect(rail.nav_item(st, p)).to_be(nil)
    p.holo_run = nil
    local st2, q = outside()
    st2.caches = { { owner = q.record_index, site = 0, pos = { 50, -500, 30 } },
                   { owner = q.record_index, site = 0, pos = { 50, -500, -30 } },
                   { owner = q.record_index, site = 0, pos = { 80, -500, 0 } },
                   { owner = 99, site = 0, pos = { 0, 0, 0 } } }
    local caches = rail.caches(st2, q)
    expect(#caches).to_be(2)
    expect(caches[1]).to_contain("AHEAD")
    expect(caches[2]).to_contain("BEHIND")
    q.excursion.body.yaw = 0
    st2.caches = { { owner = q.record_index, site = 0, pos = { 80, -500, 0 } } }
    expect(rail.caches(st2, q)[1]).to_contain("LEFT")
    q.excursion.body.yaw = 3.14
    expect(rail.caches(st2, q)[1]).to_contain("RIGHT")
    expect(#rail.caches(nil, q)).to_be(0)
    t = joined(rail.nav_lines(st2, q))
    expect(t).to_contain("VILLA 50M LEVEL")
    q.excursion.body.pos[2] = -480
    expect(joined(rail.nav_lines(st2, q))).to_contain("BELOW")
    q.excursion.body.pos[2] = -520
    expect(joined(rail.nav_lines(st2, q))).to_contain("ABOVE")
  end)
  it("NAV at the station: the coin, without the SAUCER: prefix", function()
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local p = st.players[1]
    p.mode, p.panel = "helm", false
    local tp = st.sector.trader.pos
    p.ship.pos = { tp[1] + 60, tp[2], tp[3] + 60 }
    p.site = 0
    expect(visit.pocket(st, p, visit.pocket_size(), game.ctx)).to_be(true)
    local t = rail.nav_item(st, p)
    expect(t:find("SAUCER: ", 1, true)).to_be(nil)
    expect(#t > 0).to_be(true)
  end)
  it("MSN: the mystery, the story, the hint and the sector; or the sandbox", function()
    local st = new_state()
    local p = st.players[1]
    local t = joined(rail.mission_lines(st, p, 22))
    expect(t).to_contain(st.mystery.title:upper():sub(1, 8))
    st.mystery.solved = true
    expect(#rail.mission_lines(st, p, 22) > 1).to_be(true)
    st.mystery.mode = "off"
    expect(rail.mission_lines(st, p, 22)[1][1]).to_be("SANDBOX")
    local old = st.sector_id
    st.sector_id = -5 -- an id that names no system
    expect(rail.sector(st)).to_be(nil)
    st.sector_id = old
  end)
  it("the strip's line: shroud, scanning, the home teleport, the lab, the mystery or the sandbox", function()
    local st = new_state()
    local p = st.players[1]
    local t, col = rail.strip_line(st, p)
    expect(t:find("/", 1, true) ~= nil).to_be(true)
    expect(#t <= 13).to_be(true)
    st.mystery.solved = true
    local _, c2 = rail.strip_line(st, p)
    expect(c2 ~= col).to_be(true)
    st.mystery.mode = "off"
    expect(rail.strip_line(st, p)).to_be("SANDBOX")
    p.scan_until = st.tick + 10
    expect(rail.strip_line(st, p)).to_be("SCANNING")
    p.shroud = true
    expect(rail.strip_line(st, p)).to_be("SHROUD")
    p.ship.vel = { 100, 0, 0 }
    expect(rail.strip_line(st, p)).to_be("SHROUD MOVING")
    local real = hud.lab_status
    hud.lab_status = function() return "LAB: BREWING" end
    local st3 = new_state()
    expect(rail.strip_line(st3, st3.players[1])).to_be("LAB: BREWING")
    hud.lab_status = real
    local st2, q = outside()
    q.eva.cool = 125
    expect(rail.strip_line(st2, q)).to_be("HOME 2:05")
    q.eva.cool = 0
    expect(rail.strip_line(st2, q)).to_be("HOME READY")
  end)
  it("the strip's lights follow the live messages, and LOG keeps the old ones", function()
    local st = new_state()
    local p = st.players[1]
    p.msgs = {}
    local red, amber = rail.leds(st, p)
    expect(red or amber).to_be(false)
    st.tick = 1000
    p.msgs = { { tick = 990, text = "SITE ALARM" } }
    local r2, a2 = rail.leds(st, p)
    expect(r2 and not a2).to_be(true)
    p.msgs = { { tick = 990, text = "TIP: look down" } }
    r2, a2 = rail.leds(st, p)
    expect(a2 and not r2).to_be(true)
    st.tick = 5000
    expect(#hud.message_lines(st, p, 60, 5)).to_be(0)
    expect(#rail.log_lines(st, p, 20, 8) >= 1).to_be(true)
  end)
end)

describe("raising the wrist", function()
  it("steps lowered -> STAT -> NAV -> MSN -> LOG -> HELP -> lowered with each Menu press", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    local v = fake_view()
    p.help = false
    expect(rail.state(v, st, p).raised).to_be(false)
    local seen = {}
    for i = 1, rail.STEPS do
      p.help = not p.help
      local s = rail.state(v, st, p)
      seen[i] = s.raised and rail.TABS[s.tab] or "-"
    end
    expect(table.concat(seen, " ")).to_be("STAT NAV MSN LOG HELP -")
    -- another player's view keeps its own count; an open panel lowers it
    p.help = not p.help
    expect(rail.state(fake_view({ player = 2 }), st, p).raised).to_be(false)
    expect(rail.state(v, st, p).raised).to_be(true)
    p.panel = { kind = "menu" }
    expect(rail.state(v, st, p).raised).to_be(false)
    p.panel = false
    -- a fresh game starts lowered
    local st2 = new_state()
    st2.players[1].help = true
    expect(rail.state(v, st2, st2.players[1]).raised).to_be(false)
    expect(rail.state(v, nil, p) ~= nil).to_be(true)
  end)
  it("looking down raises it on foot and walking the saucer, not at a console or in the holodeck", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    walker(st, p, 0)
    local v = fake_view()
    expect(rail.state(v, st, p).looking).to_be(false)
    walker(st, p, -1.2)
    local s = rail.state(v, st, p)
    expect(s.looking and s.raised).to_be(true)
    p.beam_console = true
    expect(rail.state(v, st, p).looking).to_be(false)
    p.beam_console = nil
    p.holo_run = true
    expect(rail.state(v, st, p).looking).to_be(false)
    p.holo_run = nil
    local st2, q = outside()
    q.excursion.body.pitch = -1.2
    expect(rail.state(fake_view(), st2, q).looking).to_be(true)
  end)
end)

describe("drawing the wrist", function()
  it("a strip at rest low-left with two lights and a line; a page with four tabs when raised", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    walker(st, p, 0)
    local v = fake_view()
    local ws = rail.wrist(v, st, p, false, nil)
    expect(ws.raised).to_be(false)
    local x, y, w, h = table.unpack(ws.box)
    expect(x < 40 and y + h < v.height).to_be(true)
    expect(w).to_be(rail.STRIP_W)
    for _, r in ipairs(v.rects) do
      expect(r[1] + r[3] <= v.width and r[2] >= rail.RAIL_H).to_be(true) -- the forearm may run off the left edge
    end
    for i = 1, 4 do
      rail.pin = i
      local pv = fake_view()
      local pws = rail.wrist(pv, st, p, false, nil)
      expect(pws.raised).to_be(true)
      expect(pws.tab).to_be(i)
      for _, name in ipairs(rail.TABS) do expect(pv.texts).to_contain(name .. "|") end
      local bx, by, bw, bh = table.unpack(pws.box)
      for _, t in ipairs(pv.said) do
        if t.y > by and t.x < bx + bw then
          expect(t.x >= bx and t.x + #t.s * 8 <= bx + bw).to_be(true)
          expect(t.y + 8 <= by + bh).to_be(true)
        end
      end
    end
    -- the LOG page with nothing on it, and with messages
    rail.pin = 4
    p.msgs = {}
    local lv = fake_view()
    rail.wrist(lv, st, p, false, nil)
    expect(lv.texts).to_contain("NO MESSAGES")
    st.tick = 100
    p.msgs = { { tick = 90, text = "Something happened" } }
    local lv2 = fake_view()
    rail.wrist(lv2, st, p, false, nil)
    expect(lv2.texts).to_contain("Something happened")
    -- HELP: the controls list on the cuff, wrapped, starting with the title
    rail.pin = 5
    local hv = fake_view()
    local hws = rail.wrist(hv, st, p, false, nil)
    expect(hws.tab).to_be(5)
    expect(hv.texts).to_contain("SAUCER - controls")
    expect(hv.texts).to_contain("HELP|")
    local bx, by, bw, bh = table.unpack(hws.box)
    for _, t in ipairs(hv.said) do
      if t.y > by and t.x < bx + bw then
        expect(t.x >= bx and t.x + #t.s * 8 <= bx + bw).to_be(true)
        expect(t.y + 8 <= by + bh).to_be(true)
      end
    end
    -- a later tick eases the list down, still on the cuff
    st.tick = 240
    local hv2 = fake_view()
    rail.wrist(hv2, st, p, false, nil)
    expect(hv2.texts).to_contain("HELP|")
    expect(#rail.help_lines(22) > 8).to_be(true)
    rail.pin = nil
  end)
  it("fits a compact or split view without overflow", function()
    local st = new_state()
    local p = st.players[1]
    for _, sz in ipairs({ { 240, 270 }, { 480, 135 }, { 240, 135 }, { 160, 90 } }) do
      for step = 0, 4 do
        rail.pin = step
        local v = fake_view({ width = sz[1], height = sz[2] })
        local ws = rail.wrist(v, st, p, true, nil)
        if ws.box then
          local x, y, w, h = table.unpack(ws.box)
          expect(x >= 0 and x + w <= sz[1]).to_be(true)
          expect(y >= rail.RAIL_H and y + h <= sz[2]).to_be(true)
        end
        for _, t in ipairs(v.said) do expect(t.x + #t.s * 8 <= sz[1] + 1).to_be(true) end
      end
    end
    rail.pin = nil
  end)
  it("shows new messages as toasts beside the strip, above it when narrow, and not under the LOG page", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    st.tick = 100
    p.msgs = { { tick = 99, text = "Fresh news" } }
    local v = fake_view()
    local ws = rail.wrist(v, st, p, false, nil)
    expect(ws.toasts).to_be(1)
    local at
    for _, t in ipairs(v.said) do if t.s == "Fresh news" then at = t end end
    expect(at.x > ws.box[1] + ws.box[3]).to_be(true)
    local cv = fake_view({ width = 240 })
    local cws = rail.wrist(cv, st, p, true, nil)
    for _, t in ipairs(cv.said) do if t.s == "Fresh news" then at = t end end
    expect(at.y < cws.box[2]).to_be(true)
    rail.pin = 1
    local rv = fake_view()
    expect(rail.wrist(rv, st, p, false, nil).toasts).to_be(1)
    rail.pin = 4
    local lv = fake_view()
    expect(rail.wrist(lv, st, p, false, nil).toasts).to_be(nil)
    rail.pin = nil
    p.panel = { kind = "menu" }
    expect(rail.wrist(fake_view(), st, p, false, nil).toasts).to_be(nil)
    p.panel = false
    st.tick = 100 + rail.TOAST_TICKS + 5
    expect(rail.wrist(fake_view(), st, p, false, nil).toasts).to_be(0)
  end)
  it("with the touch controls up: no strip, the raised page clear of the controls, toasts in the clear column", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    walker(st, p, 0)
    st.tick = 100
    p.msgs = { { tick = 99, text = "Touch news" } }
    local dm = saucer.input.device_mode
    saucer.input.device_mode = function() return "touch" end
    saucer.test.touch_metrics({ w = 640, h = 360 })
    local v = fake_view({ width = 640, height = 360 })
    hud.draw(v, st, p, nil)
    local tl = saucer.input.touch_layout()
    hud.clip = hud.touch_rects(v, tl)
    local wv = fake_view({ width = 640, height = 360 })
    local ws = rail.wrist(wv, st, p, false, tl)
    expect(ws.box).to_be(nil)
    expect(ws.toasts).to_be(1)
    rail.pin = 2
    local pws = rail.wrist(fake_view({ width = 640, height = 360 }), st, p, false, tl)
    expect(pws.toasts).to_be(nil)
    if pws.box then
      local x, y, w, h = table.unpack(pws.box)
      for _, r in ipairs(hud.clip) do
        local cx, cy, cw, ch = r[1], r[2], r[3], r[4]
        expect(x + w <= cx or cx + cw <= x or y + h <= cy or cy + ch <= y).to_be(true)
      end
    end
    hud.clip = nil
    local rv = fake_view({ width = 640, height = 360 })
    hud.draw(rv, st, p, nil)
    rail.pin = nil
    saucer.input.device_mode = dm
    expect(rv.texts).to_contain("NAV|")
  end)
  it("draws in the full HUD and keeps the old corner stacks off it", function()
    rail.reset()
    local st = new_state()
    local p = st.players[1]
    local v = fake_view()
    render.render(v, st, 1)
    expect(v.texts:find("AT THE HELM", 1, true) ~= nil).to_be(true)
    expect(v.texts:find("HOLD ", 1, true)).to_be(nil)
    expect(v.texts:find("BANK ", 1, true)).to_be(nil)
  end)
end)
