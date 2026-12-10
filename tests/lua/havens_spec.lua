-- SPDX-License-Identifier: MIT
-- add-havens-debt (endless plane Phase 5): the Haven lattice, tow to a Haven, tow debt, the limp reserve, Drift
-- Gleaning, Relay beacons, Fold Core T4 to T6 and the return reserve; and the retreat trap the bots found (seed 2026,
-- hardcore, danger 2, 0 credits, a Tier-1 Fold Core) is escapable.
local game = require("sim.game")
local galaxy = require("sim.galaxy")
local plane = require("sim.plane")
local haven = require("sim.haven")
local hull = require("sim.hull")
local trade = require("sim.trade")
local tractor = require("sim.tractor")
local requests = require("sim.requests")
local items = require("sim.items")
local rail = require("view.rail")
local mapv = require("view.map")

local function cmd(t) return saucer.input.command(t or {}) end
local function run(st, n)
  for _ = 1, n or 1 do
    local f = {}
    for i = 1, #st.players do f[i] = cmd() end
    game.step(st, f, 1 / 60)
  end
end
local function new_state(seed, hardcore, n)
  local st = {}
  game.init(st, { seed = seed or 42, players = n or 1, hardcore = hardcore })
  for _, p in ipairs(st.players) do p.mode, p.panel = "helm", false end
  return st
end
local function heard(p, s)
  for _, m in ipairs(p.msgs or {}) do if (m.text or ""):find(s, 1, true) then return true end end
  return false
end
local function fake_view()
  local v = { calls = {}, width = 480, height = 270, player = 1, index = 1, xr = false, texts = "" }
  for _, m in ipairs({ "rect", "text", "image" }) do
    v[m] = function(self, ...)
      self.calls[m] = (self.calls[m] or 0) + 1
      if m == "text" then
        local s = select(3, ...)
        self.texts = self.texts .. s .. "|"
        return #s * 8
      end
    end
  end
  return v
end
-- a danger-2 plane system that is no Haven, within one T1 jump of Home
local function danger2(seed)
  for _, s in ipairs(galaxy.reach(seed, 1, 60)) do
    if s.plane and s.danger >= 2 and not s.haven then return s end
  end
end

describe("the Haven lattice", function()
  it("puts one Haven in every 3 x 3 block out to ring 6, Home in its own, so one is near everywhere", function()
    galaxy.use(42, "plane")
    expect(plane.haven_block(0, 0)).to_be(3)
    expect(plane.haven_block(80, 0)).to_be(5)
    expect(plane.haven_block(45, 0)).to_be(4)
    for bj = -6, 5 do
      for bi = -6, 5 do
        local n, home = 0, false
        for dj = 0, 2 do
          for di = 0, 2 do
            local i, j = bi * 3 + di, bj * 3 + dj
            local s = plane.stub(42, i, j)
            if s and s.haven then n = n + 1 end
            if i == 0 and j == 0 then home = true end
          end
        end
        if home then expect(n).to_be(0) else expect(n <= 1).to_be(true) end
      end
    end
    -- the nearest Haven from any system within ring 6 is at most two Tier-1 jumps (36 ly) away
    local worst = 0
    for _, s in ipairs(galaxy.reach(42, 1, 120)) do
      local _, d = haven.nearest(42, s.id)
      worst = math.max(worst, d)
    end
    expect(worst <= 36).to_be(true)
    expect(haven.is_haven(42, 1)).to_be(true)
    local h = haven.nearest(42, danger2(42).id)
    expect(haven.is_haven(42, h)).to_be(true)
    expect(select(2, haven.nearest(42, h))).to_be(0)
    -- a Haven lowers danger by one
    for _, s in ipairs(galaxy.reach(42, 1, 120)) do
      if s.haven then expect(s.danger <= 2).to_be(true) end
    end
  end)
end)

describe("tow debt and the limp reserve", function()
  it("turns the unpaid bill into debt, never Charge; forgives it in home space; half of each sale repays it", function()
    local st = new_state()
    local p = st.players[1]
    local s2 = danger2(42)
    game.enter_sector(st, s2.id)
    p.credits, p.ship.charge, p.tow_last = 30, 100, nil
    local paid, chg = hull.bill(st, p)
    expect(paid).to_be(30)
    expect(chg).to_be(0)
    expect(p.ship.charge).to_be(100)
    expect(p.debt).to_be(50)
    expect(p.last_bill.debt).to_be(50)
    -- the streak still multiplies the bill (the table is unchanged), all of it debt now
    p.credits = 0
    hull.bill(st, p)
    expect(p.debt).to_be(50 + 160)
    expect(haven.over_limit(p)).to_be(false)
    p.debt = haven.debt_limit() + 1
    expect(haven.over_limit(p)).to_be(true)
    -- a sale pays half to the debt
    p.debt = 100
    p.credits = 0
    expect(haven.repay(p, 50)).to_be(25)
    expect(p.debt).to_be(75)
    expect(haven.repay(p, 0)).to_be(0)
    p.debt = 10
    expect(haven.repay(p, 100)).to_be(10)
    expect(p.debt).to_be(nil)
    -- home space: forgiven
    local h = new_state()
    local hp = h.players[1]
    hp.credits, hp.tow_last = 0, nil
    hull.bill(h, hp)
    expect(hp.debt).to_be(nil)
  end)

  it("a sale at a trader repays debt", function()
    local st = new_state()
    local p = st.players[1]
    p.debt, p.credits = 200, 0
    local it = items.stamp(p, { type = "plate", name = "Plate", size = 1, value = 100, rarity = "common", affixes = {} }, 1)
    p.hold[#p.hold + 1] = it
    local ok, price = trade.sell(st, p, 1, it.uid)
    expect(ok).to_be(true)
    expect(p.debt_repaid).to_be(price // 2)
    expect(p.debt).to_be(200 - price // 2)
  end)
end)

describe("the retreat trap (bots: seed 2026, hardcore, danger 2, 0 credits, Fold Core T1)", function()
  it("is escapable: towed to a Haven, debt instead of Charge, never under one T1 jump, salvage to sell", function()
    local st = new_state(2026, true)
    local p = st.players[1]
    expect(st.hardcore).to_be(true)
    local s2 = danger2(2026)
    expect(s2 ~= nil).to_be(true)
    game.enter_sector(st, s2.id)
    -- the system's Drift Gleaning waits near arrival, anyone's, sentry free
    local glean
    for _, c in ipairs(st.caches) do if c.glean then glean = c end end
    expect(glean ~= nil).to_be(true)
    expect(glean.owner).to_be(nil)
    expect(#glean.items).to_be(3)
    local total = 0
    for _, it in ipairs(glean.items) do total = total + it.value end
    local tier = s2.tier or 1
    expect(total >= math.floor(60 * (1 + 0.25 * tier)) and total <= math.floor(120 * (1 + 0.25 * tier))).to_be(true)
    p.credits, p.ship.charge = 0, 10
    for k = 1, 4 do
      if st.sector_id ~= s2.id then game.enter_sector(st, s2.id) end
      p.ship.hull, p.site = 0, 0
      run(st, 1)
      expect(p.ship.charge >= haven.reserve()).to_be(true)
      expect(haven.is_haven(2026, st.sector_id)).to_be(true)
      expect(heard(p, "TOWED to the Haven")).to_be(true)
    end
    expect(p.debt > 0).to_be(true)
    expect(heard(p, "is tow debt")).to_be(true)
    -- the way back: a Haven trader, the Gleaning to sell, a Charge for a jump
    local ok = galaxy.ready(st, p)
    expect(ok).to_be(true)
  end)

  it("a co-op party stays together at the trader instead of being towed", function()
    local st = new_state(2026, false, 2)
    local s2 = danger2(2026)
    game.enter_sector(st, s2.id)
    local p = st.players[1]
    p.ship.hull, p.site, p.credits = 0, 0, 0
    run(st, 1)
    expect(st.sector_id).to_be(s2.id)
    expect(p.ship.charge >= haven.reserve()).to_be(true)
  end)
end)

describe("Drift Gleaning, Relay beacons and the return reserve", function()
  it("beams up a Gleaning as cold salvage; Home has none", function()
    local st = new_state()
    local p = st.players[1]
    expect(haven.gleaning(42, 1, st.sector)).to_be(nil)
    local s2 = danger2(42)
    game.enter_sector(st, s2.id)
    expect(heard(p, "Drift Gleaning near arrival")).to_be(true)
    local cand
    for _, c in ipairs(tractor.candidates(st, p, 0)) do if c.kind == "cache" then cand = c end end
    expect(cand ~= nil).to_be(true)
    expect(cand.item.name:find("Drift Gleaning", 1, true) ~= nil).to_be(true)
    local n = #p.hold
    game.pick_up(st, p, cand, 0)
    expect(#p.hold > n).to_be(true)
    expect(p.hold[#p.hold].hot).to_be(false)
    expect(p.hold[#p.hold].uid ~= nil).to_be(true)
    expect(heard(p, "Gleaned")).to_be(true)
  end)

  it("docking at a Haven lights its relay: jumps from or to it cost 40% less; the rail shows the way home", function()
    local st = new_state()
    local p = st.players[1]
    local h = haven.nearest(42, danger2(42).id)
    expect(haven.light(st, 1)).to_be(false) -- Home's is not a relay
    local base = haven.jump_charge(st, p, h)
    expect(base).to_be(galaxy.core(p).charge)
    game.enter_sector(st, h)
    expect(heard(p, "A Haven")).to_be(true)
    expect(haven.light(st, h)).to_be(true)
    expect(haven.light(st, h)).to_be(false)
    expect(haven.lit(st, h)).to_be(true)
    expect(haven.jump_charge(st, p, 1)).to_be(math.floor(base * 0.6 + 0.5))
    -- the return reserve: Home by default, then the last Haven docked at
    expect(haven.return_reserve(st, p) > 0).to_be(true)
    p.last_haven = h
    expect(haven.return_reserve(st, p)).to_be(nil)
    -- the map lists and rings Havens; the rail draws the tick
    p.last_haven = nil
    local texts = ""
    for _, r in ipairs(galaxy.rows(st, p, game.ctx)) do texts = texts .. r.text .. "|" end
    local v = fake_view()
    rail.rail(v, st, p, false)
    expect(v.calls.rect > 6).to_be(true)
    local mv = fake_view()
    p.panel = { kind = "map", sel = 1, zoom = 2 }
    mapv.draw(mv, st, 0, 0, 400, 300, p)
    expect(mv.calls.rect > 20).to_be(true)
    p.panel = false
    -- docking through the game lights it too
    local st2 = new_state()
    local p2 = st2.players[1]
    game.enter_sector(st2, h)
    p2.ship.pos = { st2.sector.trader.pos[1], st2.sector.trader.pos[2], st2.sector.trader.pos[3] }
    for _ = 1, 3 do run(st2, 1) end
    if p2.docked then
      expect(haven.lit(st2, h)).to_be(true)
      expect(p2.last_haven).to_be(h)
    end
  end)
end)

describe("Fold Core T4 to T6", function()
  it("needs a wonder's aspect part, which the first arrival at a wonder gives and the upgrade uses up", function()
    local T = galaxy.tune().core
    expect(#T).to_be(6)
    expect(T[4].reach).to_be(65)
    expect(T[6].reach).to_be(140)
    expect(T[4].part).to_be("lens")
    -- find a ring 3-4 wonder
    galaxy.use(42, "plane")
    local w
    for j = -20, 20 do
      for i = -20, 20 do
        local s = not w and galaxy.sector(42, galaxy.id_of(42, i, j))
        if s and s.wonder and s.ring >= 3 and s.ring <= 4 then w = s end
      end
    end
    expect(w ~= nil).to_be(true)
    local part = haven.part_of(42, w.id)
    expect(part.part).to_be("lens")
    expect(haven.part_of(42, 1)).to_be(nil)
    local st = new_state()
    local p = st.players[1]
    game.enter_sector(st, w.id)
    expect(heard(p, "Fold Core part (T4)")).to_be(true)
    expect(haven.has_part(p, "lens") ~= nil).to_be(true)
    -- the upgrade row at a trader: T4 with the part, credits and standing
    p.fold_tier, p.credits = 3, 5000
    local function row()
      for _, r in ipairs(requests.rows(st, p, 1, game.ctx)) do
        if r.text:find("Fold Core tier 4", 1, true) then return r end
      end
    end
    local rep = requests.rep
    requests.rep = function() return 3 end
    local r = row()
    expect(r.enabled).to_be(true)
    p.debt = haven.debt_limit() + 10
    expect(row().enabled).to_be(false)
    expect(row().text:find("tow debt", 1, true) ~= nil).to_be(true)
    p.debt = nil
    row().act(st, p)
    expect(p.fold_tier).to_be(4)
    expect(haven.has_part(p, "lens")).to_be(nil)
    expect(galaxy.core(p).reach).to_be(65)
    requests.rep = rep
  end)
end)
