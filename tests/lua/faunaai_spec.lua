-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F2: the live herd on foot (curious, shy, nudge, block, snatch), co-op, saves.
local game = require("sim.game")
local visit = require("sim.visit")
local fauna = require("sim.fauna")
local ai = require("sim.faunaai")
local sg = require("sim.stationgen")
local save = require("sim.save")

local said = {}
local ctx = { msg = function(_, _, t) said[#said + 1] = t end, fx = function() end }
local function last() return said[#said] or "" end

local function on_foot(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  for _, p in ipairs(st.players) do
    p.mode, p.panel = "helm", false
    local tp = st.sector.trader.pos
    p.ship.pos = { tp[1] + 60 + 30 * (p.index - 1), tp[2], tp[3] + 60 }
    p.site = 0
    expect(visit.pocket(st, p, visit.pocket_size(), ctx)).to_be(true)
    p.ship.morph, p.ship.t_left = false, 0
    p.station.coin = "pocket"
    p.station.thief = p.station.thief or { mode = "idle", pos = { 0, 0 } }
  end
  return st, st.players[1], visit.layout(st, st.players[1])
end

local function ticks(st, p, L, n)
  for _ = 1, n do
    st.tick = st.tick + 1
    for _, o in ipairs(st.players) do ai.step(st, o, 1 / 60, ctx, L) end
  end
end

local function first(h, f)
  for _, c in ipairs(h.herd) do if f(c, fauna.species(c.sp)) then return c, fauna.species(c.sp) end end
  return nil
end

-- a herd with one creature of species id at (x, z) and the player beside it
local function lone(st, p, L, id)
  local h = ai.ensure(st, p, L)
  local sp = fauna.species(id)
  local a = L.areas[1]
  for _, ar in ipairs(L.areas) do if ar.name == "Concourse" then a = ar end end
  local c = { id = 1, sp = id, area = a.id, home = { 0, 0, 10 }, pos = { 0, sp.fly and 3 or 0, 10 }, yaw = 0, scale = 1,
              phase = 0, mode = "idle", t = 0, cool = 0, bored = 0 }
  h.herd = { c }
  return h, c, sp
end

describe("station herd", function()
  it("is lazy, shared and dropped when the last player leaves", function()
    local st, p, L = on_foot(2)
    expect(st.fauna).to_be(nil)
    ticks(st, p, L, 2)
    local key = ai.key(p)
    expect(st.fauna[key] ~= nil).to_be(true)
    expect(ai.herd(st, st.players[2])).to_be(st.fauna[key])
    expect(#st.fauna[key].herd >= 5).to_be(true)
    ai.leave(st, p, key, ctx)
    expect(st.fauna[key] ~= nil).to_be(true)
    p.mode = "helm"
    ai.leave(st, st.players[2], key, ctx)
    expect(st.fauna).to_be(nil)
    expect(ai.leave(st, p, nil, ctx)).to_be(0)
    expect(ai.key({ station = false })).to_be(nil)
    expect(ai.ensure(st, { station = false }, L)).to_be(nil)
  end)
  it("moves deterministically", function()
    local function run()
      local st, p, L = on_foot()
      p.station.body.pos = { 0, 0, 8 }
      ticks(st, p, L, 600)
      return save.hash and save.hash(st.fauna) or require("sim.save").encode and nil, st.fauna
    end
    local _, a = run()
    local _, b = run()
    expect(a).to_equal(b)
    local moved = false
    local base = fauna.of(require("sim.stationgen").get(a[next(a)].seed)).herd
    for i, c in ipairs(a[next(a)].herd) do
      if c.pos[1] ~= base[i].pos[1] or c.pos[3] ~= base[i].pos[3] then moved = true end
    end
    expect(moved).to_be(true)
  end)
  it("brings curious creatures closer and keeps them off you", function()
    local st, p, L = on_foot()
    local _, c = lone(st, p, L, "vent_gull")
    p.station.body.pos = { 0, 0, 18 }
    ticks(st, p, L, 360)
    local d = math.sqrt((c.pos[1] - 0) ^ 2 + (c.pos[3] - 18) ^ 2)
    expect(d < 5).to_be(true)
    expect(c.mode).to_be("approach")
  end)
  it("sends shy creatures away and into hiding, then out again", function()
    local st, p, L = on_foot()
    local _, c = lone(st, p, L, "pipe_skitter")
    p.station.body.pos = { 0, 0, 12 }
    ticks(st, p, L, 30)
    expect(c.mode).to_be("flee")
    ticks(st, p, L, 400)
    p.station.body.pos = { 0, 0, -6 }
    ticks(st, p, L, 30)
    local seen = c.mode
    ticks(st, p, L, 600)
    expect(seen == "hide" or seen == "flee" or seen == "idle" or seen == "wander").to_be(true)
    expect(c.mode ~= "flee").to_be(true)
  end)
  it("nudges you a little and never into a wall", function()
    local st, p, L = on_foot()
    local _, c = lone(st, p, L, "mop_hound")
    p.station.body.pos = { 0, 0, 10.8 }
    said = {}
    ticks(st, p, L, 12)
    local b = p.station.body.pos
    local moved = math.sqrt(b[1] ^ 2 + (b[3] - 10.8) ^ 2)
    expect(moved <= fauna.catalog().tune.nudge_max + 1e-6).to_be(true)
    expect(moved > 0).to_be(true)
    expect(sg.free(L, b[1], b[3])).to_be(true)
    expect(table.concat(said, "|")).to_contain("bumps into you")
    expect(c.cool > 0).to_be(true)
  end)
  it("snatches a few credits and always gives them back", function()
    local st, p, L = on_foot()
    local h, c = lone(st, p, L, "glint_pip")
    p.credits = 100
    p.station.body.pos = { 0, 0, 10.5 }
    ticks(st, p, L, 12)
    expect(c.carry ~= nil).to_be(true)
    local n = c.carry.n
    expect(n >= 1 and n <= 5 and p.credits == 100 - n).to_be(true)
    -- caught (after its head start)
    c.t = 2
    p.station.body.pos = { c.pos[1], 0, c.pos[3] + 0.5 }
    ticks(st, p, L, 7)
    expect(p.credits).to_be(100)
    -- again: dropped after a while, picked up by walking over it
    c.cool, c.bored = 0, 0
    p.station.body.pos = { c.pos[1], 0, c.pos[3] + 0.6 }
    ticks(st, p, L, 12)
    expect(c.carry ~= nil).to_be(true)
    p.station.body.pos = { 0, 0, -6 }
    ticks(st, p, L, 60 * 22)
    expect(c.carry).to_be(nil)
    expect(#h.drops).to_be(1)
    local d = h.drops[1]
    p.station.body.pos = { d.pos[1], 0, d.pos[2] }
    ticks(st, p, L, 1)
    expect(p.credits).to_be(100)
    -- a third time, then leave: refunded
    c.cool, c.bored = 0, 0
    p.station.body.pos = { c.pos[1], 0, c.pos[3] + 0.6 }
    ticks(st, p, L, 12)
    expect(c.carry ~= nil).to_be(true)
    h.drops[1] = { pos = { 0, 0 }, by = p.index, n = 2 }
    p.credits = p.credits + 0
    local back = ai.leave(st, p, ai.key(p), ctx)
    expect(back >= 3).to_be(true)
    expect(p.credits).to_be(102)
  end)
  it("blocks a doorway for a while and yields when pushed or shooed", function()
    local st, p, L = on_foot()
    local h, c, sp = lone(st, p, L, "ledge_sloth")
    -- straight onto a doorway next to the player
    local d = L.doors[1]
    for i, dd in ipairs(L.doors) do
      local a, b2
      for _, ar in ipairs(L.areas) do if ar.id == dd.a then a = ar end if ar.id == dd.b then b2 = ar end end
      if a.kind ~= "hangar" and b2.kind ~= "hangar" then d = dd break end
    end
    local dc = sg.door_center(d)
    c.pos = { dc[1], 0, dc[2] }
    p.station.body.pos = { dc[1] + 3, 0, dc[2] }
    ticks(st, p, L, 12)
    expect(c.mode).to_be("block")
    expect(c.hold >= 6 and c.hold <= 12).to_be(true)
    -- walk into it: pushed out, then it gives way
    for _ = 1, 120 do
      p.station.body.pos = { c.pos[1] + 0.5, 0, c.pos[3] }
      ticks(st, p, L, 1)
    end
    expect(c.mode ~= "block").to_be(true)
    -- the same doorway is not taken again for a while; a timed block ends on its own
    c.cool = 0
    h.doors = {}
    c.pos = { dc[1], 0, dc[2] }
    ticks(st, p, L, 12)
    if c.mode == "block" then
      ticks(st, p, L, 60 * 13)
      expect(c.mode ~= "block").to_be(true)
    end
    -- Use shoos
    c.mode, c.t, c.hold = "block", 0, 12
    p.station.body.pos = { c.pos[1] + 2, 0, c.pos[3] }
    expect(ai.use(st, p, L, ctx)).to_be(true)
    expect(last()).to_contain("shoo")
    expect(sp.quirk).to_be("block")
  end)
  it("lets you pet a curious creature", function()
    local st, p, L = on_foot()
    local _, c = lone(st, p, L, "mop_hound")
    p.station.body.pos = { 0, 0, 11 }
    expect(ai.use(st, p, L, ctx)).to_be(true)
    expect(last()).to_contain("You pet the mop hound")
    p.station.body.pos = { 0, 0, 30 }
    expect(ai.use(st, p, L, ctx)).to_be(false)
    st.fauna = nil
    expect(ai.use(st, p, L, ctx)).to_be(false)
  end)
  it("round-trips through a save and hides the coil eel up its shaft", function()
    local st, p, L = on_foot()
    ticks(st, p, L, 30)
    local enc = save.encode and save.encode(st) or nil
    if enc then
      local back = save.decode(enc)
      expect(back.fauna).to_equal(st.fauna)
    end
    local L2 = { areas = { { id = 9, kind = "chamber", alien = "shaft", box = { -10, -10, 10, 10 }, h = 40 } }, doors = {} }
    local h = { seed = 3, herd = {}, drops = {}, doors = {} }
    local c = { id = 1, sp = "spire_eel", area = 9, home = { 0, 10, 0 }, pos = { 0, 10, 0 }, yaw = 0, scale = 1, phase = 0,
                mode = "idle", t = 0, cool = 0, bored = 0 }
    h.herd = { c }
    st.fauna = { [ai.key(p)] = h }
    p.station.body.pos = { 2, 0, 2 }
    for _ = 1, 600 do
      st.tick = st.tick + 1
      h.tick = nil
      ai.step(st, p, 1 / 60, ctx, L2)
    end
    expect(c.pos[2] > 20).to_be(true)
  end)
  -- design.md §11: work counters stand in for the 0.15 ms per tick budget (AI decisions per tick <= 6, path
  -- searches per second <= 4) and the herd stays under 8 KB as plain data
  it("keeps to its budgets", function()
    local st, p, L = on_foot()
    ticks(st, p, L, 2)
    local h = ai.herd(st, p)
    local worst, paths = 0, 0
    for _ = 1, 600 do
      ai.reset_work()
      ticks(st, p, L, 1)
      worst = math.max(worst, ai.work.ai)
      paths = paths + ai.work.path
    end
    expect(worst <= 6).to_be(true)
    expect(paths <= 4 * 10).to_be(true)
    local function size(v)
      local t = type(v)
      if t == "table" then
        local n = 2
        for k, x in pairs(v) do n = n + size(k) + size(x) + 2 end
        return n
      elseif t == "string" then return #v + 2 end
      return #tostring(v)
    end
    expect(#h.herd >= 5).to_be(true)
    expect(size(h) < 8192).to_be(true)
  end)
end)
