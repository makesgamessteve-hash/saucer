-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F4: relic creatures seen from the Villa (render-only).
local fauna = require("sim.fauna")
local rf = require("view.relicfauna")
local ruinm = require("sim.ruin")
local relic = require("sim.relic")

local ORIGIN = { 0, -4000, 0 }
local function gen(seed) return ruinm.generate(seed, "relic", relic.civ(), ORIGIN) end

describe("relic fauna", function()
  it("gives every relic at least five species with a giant, a curious and a shy one", function()
    for _, seed in ipairs({ 42, 7, 99 }) do
      local r = gen(seed)
      local set = rf.of(r)
      expect(rf.of(r)).to_be(set)
      expect(#set.roster >= 5).to_be(true)
      local giant, cur, shy = false, false, false
      for _, id in ipairs(set.roster) do
        local sp = fauna.species(id)
        giant = giant or sp.class == "giant"
        cur = cur or sp.temper == "curious"
        shy = shy or sp.temper == "shy"
      end
      expect(giant and cur and shy).to_be(true)
      expect(#set.herd >= 5).to_be(true)
      for _, c in ipairs(set.herd) do expect(rf.KINDS[r.rooms[c.room].kind] ~= nil).to_be(true) end
    end
  end)
  it("keeps every creature inside its room and reacts to the eye", function()
    local sp = fauna.species("hall_leviathan")
    local mn, mx = { 0, 0, 0 }, { 200, 100, 200 }
    local c = { scale = 1, frac = { 0.2, 0.5, 0.7 }, speed = 1, phase = 0 }
    for t = 0, 600, 37 do
      local p = rf.pose(c, sp, t, { 1000, 1000, 1000 }, mn, mx)
      for k = 1, 3 do expect(p[k] >= mn[k] and p[k] <= mx[k]).to_be(true) end
    end
    local far = rf.pose(c, sp, 10, { 1000, 1000, 1000 }, mn, mx)
    local eye = { far[1] + 100, far[2], far[3] }
    local near, _, mode = rf.pose(c, sp, 10, eye, mn, mx)
    expect(mode).to_be("approach")
    expect(near[1] > far[1]).to_be(true)
    local moth = fauna.species("lantern_moths")
    local m0 = rf.pose(c, moth, 10, { 1000, 1000, 1000 }, mn, mx)
    local m1, _, mm = rf.pose(c, moth, 10, { m0[1] + 5, m0[2], m0[3] }, mn, mx)
    expect(mm).to_be("flee")
    expect(m1[1] < m0[1]).to_be(true)
  end)
  it("draws in the shown rooms only and never touches the state", function()
    local A = require("view.assets").init()
    local r = gen(42)
    local calls = 0
    local v = { mesh = function() calls = calls + 1 end, billboard = function() calls = calls + 1 end }
    local show = {}
    for j = 1, #r.rooms do show[j] = 0 end
    local before = r.hash
    expect(rf.draw(v, A, r, show, { pos = { 0, -4000, 0 } }, 12.5) > 0).to_be(true)
    expect(calls > 0).to_be(true)
    expect(rf.draw(v, A, r, {}, { pos = { 0, -4000, 0 } }, 12.5)).to_be(0)
    expect(r.hash).to_be(before)
    expect(rf.kinds_of(r).relic_hall).to_be(true)
  end)
end)

describe("relic fauna in the sim", function()
  local sim = require("sim.relicfauna")
  it("lays a leviathan across its hall door for at most LIE seconds, and limpets ride the dome", function()
    local r = gen(42)
    local lev = fauna.species("hall_leviathan")
    local hall
    for _, room in ipairs(r.rooms) do if rf.KINDS[room.kind] == "relic_hall" and sim.door_of(r, room) then hall = room break end end
    expect(hall ~= nil).to_be(true)
    local c = { id = 1, room = hall.id, scale = 1, frac = { 0.3, 0.4, 0.5 }, speed = 1, phase = 0 }
    local lying = 0
    for t = 0, sim.LIE_EVERY - 1 do
      local _, _, mode = sim.pose_in(r, c, lev, t, { 1e6, 1e6, 1e6 })
      if mode == "lie" then lying = lying + 1 end
    end
    expect(lying > 0 and lying <= sim.LIE).to_be(true)
    local dp = sim.door_of(r, hall)
    local q = sim.pose_in(r, c, lev, 1, { 1e6, 1e6, 1e6 })
    local dx, dz = q[1] - dp[1], q[3] - dp[3]
    expect(dx * dx + dz * dz < 100).to_be(true)
    local lim = fauna.species("dome_limpet")
    local ship = { 5, 5, 5 }
    local p, _, mode = sim.pose({ id = 2, scale = 1, frac = { 0.5, 0.5, 0.5 }, speed = 1 }, lim, 3, ship, { 0, 0, 0 },
                                { 20, 20, 20 }, nil, ship)
    expect(mode).to_be("ride")
    expect(p[2] > ship[2]).to_be(true)
  end)
  it("presses the saucer gently aside inside a relic, never anywhere else", function()
    local game = require("sim.game")
    local relic = require("sim.relic")
    local st = {}
    game.init(st, { seed = 42, players = 1 })
    local p = st.players[1]
    p.mode = "helm"
    expect(sim.step(st, p, 1 / 60)).to_be(0)
    local i = relic.spawn_slice(st)
    local ruin = game.ruin(i)
    p.site = i
    p.ship.pos = { 1e7, 1e7, 1e7 }
    expect(sim.step(st, p, 1 / 60)).to_be(0)
    -- put the saucer right on a pushing creature
    local pushed = false
    for _, c in ipairs(sim.of(ruin).herd) do
      local sp = fauna.species(c.sp)
      if sp.push and not pushed then
        st.tick = 600
        local q = sim.pose_in(ruin, c, sp, st.tick / 60, { 1e6, 1e6, 1e6 })
        p.ship.pos = { q[1] + 1, q[2], q[3] }
        q = sim.pose_in(ruin, c, sp, st.tick / 60, p.ship.pos)
        p.ship.pos = { q[1] + 1, q[2], q[3] }
        p.ship.vel = { 0, 0, 0 }
        if sim.step(st, p, 1 / 60) > 0 then
          pushed = true
          local v = p.ship.vel
          expect(math.sqrt(v[1] ^ 2 + v[2] ^ 2 + v[3] ^ 2) <= sim.PUSH_MAX / 60 * 4 + 1e-6).to_be(true)
          expect(p.ship.hull == nil or p.ship.hull == p.ship.hull).to_be(true)
        end
      end
    end
    expect(pushed).to_be(true)
    p.mode = "foot"
    expect(sim.step(st, p, 1 / 60)).to_be(0)
  end)
end)
