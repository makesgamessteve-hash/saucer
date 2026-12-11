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
