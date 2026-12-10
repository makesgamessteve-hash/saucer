-- SPDX-License-Identifier: MIT
-- Havens, debt and tiers (endless plane Phase 5, OpenSpec add-havens-debt). Fixes the retreat trap: a broke pilot
-- in danger 2 on a Tier-1 Fold Core paid each Fold Retreat (up to 4 x 80) out of Charge, which only regenerates in
-- open space, with no way to earn or get home.
--  * Havens: the lattice in sim/plane.lua (one per 3 x 3 block of cells out to ring 6); Home counts as one.
--  * Tow to a Haven: a solo Fold Retreat outside a Haven folds you to the nearest one, free of Charge.
--  * Debt: the unpaid part of a tow bill becomes p.debt, never Charge; half of every sale pays it off. Past
--    debt_bills top bills it blocks Fold Core upgrades, nothing else. (In home space, danger 1, it is forgiven.)
--  * Limp reserve: a tow never leaves you under the Charge of one Tier-1 jump.
--  * Drift Gleaning: every system but Home holds a sentry-free salvage field near arrival worth 60 to 120 c x
--    (1 + 0.25 x tier), anyone's to beam up (a cache with no owner), so there is always a way to earn.
--  * Relay beacons: docking at a Haven lights its relay (state.relays, saved); a jump from or to a lit relay costs
--    40% less Charge.
--  * Fold Core T4 to T6: the first arrival at a wonder system gives every player its aspect part (a lens in ring 3-4,
--    a keel in ring 5-6, a knot in ring 7 and out), which the upgrade uses up.
--  * Return reserve: the rail's CHG bar carries a tick for the Charge to reach the last Haven you docked at.
local M = {}

local function galaxy() return require("sim.galaxy") end
local function plane() return require("sim.plane") end

-- is system sid a Haven (Home counts)?
function M.is_haven(seed, sid)
  if sid == 1 then return true end
  local s = galaxy().sector(seed, sid)
  return s ~= nil and s.haven == true
end

-- nearest(seed, sid[, R]) -> the nearest Haven to system sid (itself when it is one), its distance in ly
function M.nearest(seed, sid, R)
  if M.is_haven(seed, sid) then return sid, 0 end
  local g = galaxy()
  local best, bd = 1, g.distance(seed, sid, 1)
  for _, s in ipairs(g.reach(seed, sid, R or 60)) do
    if (s.id == 1 or s.haven) then
      local d = g.distance(seed, sid, s.id)
      if d < bd then best, bd = s.id, d end
    end
  end
  return best, bd
end

-- relays: lit by docking at a Haven's trader
function M.lit(state, sid) return sid ~= nil and state.relays ~= nil and state.relays[tostring(sid)] == true end
function M.light(state, sid)
  if sid == 1 or not M.is_haven(state.seed, sid) or M.lit(state, sid) then return false end
  state.relays = state.relays or {}
  state.relays[tostring(sid)] = true
  return true
end

-- jump_charge(state, p, to) -> the Charge a jump to `to` costs this saucer (the tier's, 40% off along a lit relay)
function M.jump_charge(state, p, to)
  local g = galaxy()
  local c = g.core(p).charge
  local from = state.sector_id or 1
  if state.relays and (M.lit(state, from) or M.lit(state, to)) then
    c = math.floor(c * (1 - (g.tune().relay_discount or 0)) + 0.5)
  end
  -- add-wonders-coop: a Navigator's tune
  local k = require("sim.crew").discount(state, from)
  if k > 0 then c = math.floor(c * (1 - k) + 0.5) end
  return c
end

-- the limp reserve: one Tier-1 jump's Charge
function M.reserve() return galaxy().tune().core[1].charge end

-- debt
function M.debt_limit() return (galaxy().tune().debt_bills or 3) * require("sim.hull").tune().retreat_bill[3] end
function M.over_limit(p) return (p.debt or 0) > M.debt_limit() end
-- repay(p, price) -> what half of a sale of `price` paid off the debt
function M.repay(p, price)
  local d = p.debt or 0
  if d <= 0 or price <= 0 then return 0 end
  local r = math.min(d, price // 2)
  p.credits = (p.credits or 0) - r
  p.debt = d - r
  if p.debt <= 0 then p.debt = nil end
  return r
end

-- the Drift Gleaning of system sid -> a cache with no owner near the arrival point, or nil (Home has none)
function M.gleaning(seed, sid, sec)
  if not sid or sid == 1 then return nil end
  local info = galaxy().sector(seed, sid)
  if not info then return nil end
  local loot = require("sim.loot")
  local T = galaxy().tune().glean
  local tier = info.tier or math.max(1, info.danger or 1)
  local rng = saucer.rng.new(saucer.seed_child(seed, "glean", sid))
  local total = math.floor(rng:int(T[1], T[2]) * (1 + 0.25 * tier))
  local n = 3
  local items = {}
  for k = 1, n do
    local it = loot.roll(saucer.seed_child(seed, "glean_item", sid * 8 + k), 1, 1)
    it.value = total // n + (k == 1 and total % n or 0)
    it.name = "Drift " .. it.name
    it.glean = true
    items[k] = it
  end
  local a = sec.arrival
  return { site = 0, pos = { a[1] - 140, a[2] + 10, a[3] + 220 }, owner = nil, glean = true, items = items }
end

-- the aspect part a wonder system gives (nil for none): lens (ring 3-4), keel (5-6), knot (7 and out)
function M.part_of(seed, sid)
  local s = galaxy().sector(seed, sid)
  if not s or not s.wonder then return nil end
  local r = s.ring or 0
  local kind = r >= 7 and "knot" or r >= 5 and "keel" or r >= 3 and "lens" or nil
  if not kind then return nil end
  local w = s.wonder
  return { type = "wonder_part", part = kind, name = w:sub(1, 1):upper() .. w:sub(2) .. " " .. kind, size = 1, value = 0,
           rarity = "relic", category = "curio", ident = true, unique = true, hot = false }
end

function M.has_part(p, kind)
  for _, it in ipairs(p.hold or {}) do if it.type == "wonder_part" and it.part == kind then return it end end
  return nil
end

-- return_reserve(state, p) -> the Charge to reach the last Haven this saucer docked at (nil without one)
function M.return_reserve(state, p)
  local h = p.last_haven or 1 -- Home until you dock at another Haven
  if h == (state.sector_id or 1) then return nil end
  local g = galaxy()
  local d = g.distance(state.seed, state.sector_id or 1, h)
  if d == math.huge then return nil end
  local core = g.core(p)
  return math.ceil(d / core.reach) * core.charge
end

return M
