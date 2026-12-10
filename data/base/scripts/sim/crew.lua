-- SPDX-License-Identifier: MIT
-- Co-op roles (endless plane Phase 6, OpenSpec add-wonders-coop). The bot runs found the second player idle 33 to 37
-- minutes an hour; these give every other player real work while player 1 flies:
--  * Navigator, at the Observatory in the Fold Annex (players 2 to 4 find one in their first bay, free, until they fit
--    another room there): resolves the systems past sight (they join the star map), plots routes of several jumps to
--    the signal, the nearest Haven or a wonder (the map marks the next hop ROUTE), and tunes the Fold Core so the next
--    jump from this system costs 10% less Charge. Resolving and tuning are timed jobs that run while the Navigator
--    stays in the Observatory (they pause when you leave).
--  * Archivist, at the lab bench: files the atlas log's new discoveries as survey reports for credits.
--  * Salvager: in co-op the Drift Gleaning regrows one find every few minutes (up to three), so the tractor beam always
--    has work while player 1 is inside a site.
--  * Lookout, from the star map in open space: logs the going-ons in sight (sim/goingons.lua) once each, for credits.
-- State: state.crew (saved, created on first use) = { jobs = { [idx] = { kind, left, total, sid } }, resolved = { [sid] },
-- tuned = sid, route = { to, hops = { sid ... } }, filed = n }. Nothing is created until a role is used.
local data = require("lib.data")
local M = {}

function M.tune() return data.load("galaxy/crew.lua") end

local function galaxy() return require("sim.galaxy") end
local function annex() return require("sim.annex") end
local function atlas() return require("sim.atlas") end

function M.of(state)
  state.crew = state.crew or { jobs = {}, resolved = {}, filed = 0 }
  return state.crew
end

-- the Navigator's free Observatory: players 2 to 4 have one in bay 1:L until they fit another room there
M.FREE_BAY = "1:L"
function M.free_room(p, bay)
  if bay == M.FREE_BAY and p and (p.index or 1) > 1 then return "observatory" end
  return nil
end

-- is p standing in an Observatory (their own or a docked host's)?
function M.in_observatory(state, p)
  local run = p and p.annex_run
  if not run or not run.room then return false end
  return annex().room_of(annex().host_of(state, p), run.room) == "observatory"
end

-- ---------- Navigator ----------
-- the systems past sight a resolve would bring onto the map
function M.halo_count(state, sid)
  sid = sid or state.sector_id or 1
  local R = atlas().radius(state) + M.tune().resolve
  local n = 0
  for _, s in ipairs(galaxy().reach(state.seed, sid, R)) do
    if not atlas().revealed(state, s) then n = n + 1 end
  end
  return n
end

function M.job(state, p)
  return state.crew and state.crew.jobs and state.crew.jobs[tostring(p.index)] or nil
end

function M.start(state, p, kind, ctx)
  local c = M.of(state)
  local secs = M.tune()[kind .. "_seconds"]
  c.jobs[tostring(p.index)] = { kind = kind, left = secs, total = secs, sid = state.sector_id or 1 }
  if ctx then
    ctx.msg(state, p, kind == "resolve" and string.format("Resolving the systems past sight (%d s): stay at the Observatory.", secs)
      or string.format("Tuning the Fold Core (%d s): stay at the Observatory.", secs))
    ctx.fx(state, p, "scan")
  end
  return true
end

local function everyone(state, ctx, text)
  if not ctx then return end
  for _, o in ipairs(state.players) do ctx.msg(state, o, text) end
end

-- finish a Navigator job -> what it did
function M.finish(state, p, j, ctx)
  local c = M.of(state)
  local sid = state.sector_id or 1
  if j.kind == "resolve" then
    local n = atlas().reveal(state, sid, atlas().radius(state) + M.tune().resolve)
    c.resolved[tostring(sid)] = true
    atlas().note(state, "survey", sid, "systems past sight resolved")
    everyone(state, ctx, string.format("Navigator P%d resolved %d system%s past sight: they are on the star map.", p.index, n,
      n == 1 and "" or "s"))
    return n
  end
  c.tuned = sid
  everyone(state, ctx, string.format("Navigator P%d tuned the Fold Core: the next jump from here costs %d%% less Charge.",
    p.index, math.floor(M.tune().tune_discount * 100 + 0.5)))
  return true
end

-- the jobs run while their Navigator stays in an Observatory in the system they started in
function M.step(state, p, dt, ctx)
  local j = M.job(state, p)
  if j then
    if j.sid ~= (state.sector_id or 1) then
      state.crew.jobs[tostring(p.index)] = nil
    elseif M.in_observatory(state, p) then
      j.left = j.left - dt
      if j.left <= 0 then
        state.crew.jobs[tostring(p.index)] = nil
        M.finish(state, p, j, ctx)
      end
    end
  end
  if p.index == 1 then M.regrow(state) end
end

-- the Fold Core tune's discount on a jump from system `from`
function M.discount(state, from)
  if state.crew and state.crew.tuned == from then return M.tune().tune_discount end
  return 0
end

-- a route from system `from` to `to` for a Fold Core of reach R: greedy hops, each the system in reach nearest the
-- target (ties by id). -> { sid ... } ending at `to`, or nil when it stalls or runs past max_hops
function M.route(seed, from, to, R)
  local g = galaxy()
  local hops, cur = {}, from
  for _ = 1, M.tune().max_hops do
    if g.distance(seed, cur, to) <= R then
      hops[#hops + 1] = to
      return hops
    end
    local best, bd
    for _, s in ipairs(g.reach(seed, cur, R)) do
      if s.id ~= cur then
        local d = g.distance(seed, s.id, to)
        if not bd or d < bd - 1e-9 or (math.abs(d - bd) <= 1e-9 and s.id < best) then best, bd = s.id, d end
      end
    end
    if not best or bd >= g.distance(seed, cur, to) then return nil end
    hops[#hops + 1] = best
    cur = best
  end
  return nil
end

-- the party's best reach (any saucer may propose the jump)
function M.reach(state)
  local R = 0
  for _, o in ipairs(state.players) do R = math.max(R, galaxy().core(o).reach) end
  return R
end

-- what a Navigator can plot to: the signal, the nearest Haven, the nearest wonder on the map not yet visited
function M.targets(state)
  local g = galaxy()
  local sid = state.sector_id or 1
  local out = {}
  local bc = require("sim.beacon").cone(state)
  if bc and bc.sid ~= sid then out[#out + 1] = { sid = bc.sid, what = "the signal" } end
  local best, bd
  for _, s in ipairs(g.reach(state.seed, sid, 60)) do
    if s.id ~= sid and (s.haven or s.id == 1) then
      local d = g.distance(state.seed, sid, s.id)
      if not bd or d < bd then best, bd = s.id, d end
    end
  end
  if best then out[#out + 1] = { sid = best, what = "the Haven " .. g.sector(state.seed, best).name } end
  local wb, wd
  for _, s in ipairs(g.reach(state.seed, sid, 120)) do
    if s.wonder and s.id ~= sid and atlas().revealed(state, s) and not atlas().visited(state, s) then
      local d = g.distance(state.seed, sid, s.id)
      if not wd or d < wd then wb, wd = s.id, d end
    end
  end
  if wb then out[#out + 1] = { sid = wb, what = "the wonder at " .. g.sector(state.seed, wb).name } end
  return out
end

function M.plot(state, p, to, what, ctx)
  local hops = M.route(state.seed, state.sector_id or 1, to, M.reach(state))
  if not hops then
    if ctx then ctx.msg(state, p, "No route the party's Fold Core can fly to " .. what .. ".") ctx.fx(state, p, "denied") end
    return false
  end
  M.of(state).route = { to = to, hops = hops }
  everyone(state, ctx, string.format("Navigator P%d plotted %d jump%s to %s: the map marks the next one ROUTE.", p.index, #hops,
    #hops == 1 and "" or "s", what))
  return hops
end

-- the next hop of the plotted route (nil without one)
function M.next_hop(state)
  local r = state.crew and state.crew.route
  return r and r.hops[1] or nil
end

-- on arrival: drop the hops flown (the route ends at its target) and the Fold Core's tune
function M.arrived(state, sid)
  local c = state.crew
  if not c then return end
  c.tuned = nil
  local r = c.route
  if r then
    for k, h in ipairs(r.hops) do
      if h == sid then
        for _ = 1, k do table.remove(r.hops, 1) end
        break
      end
    end
    if #r.hops == 0 or sid == r.to then c.route = nil end
  end
end

function M.rows(state, p, ctx)
  local rows = {}
  local sid = state.sector_id or 1
  local j = M.job(state, p)
  if j then
    rows[#rows + 1] = { text = string.format("%s: %d%%", j.kind == "resolve" and "Resolving past sight" or "Tuning the Fold Core",
      math.floor((1 - j.left / j.total) * 100)), enabled = false }
  end
  local c = state.crew or {}
  local resolved = c.resolved and c.resolved[tostring(sid)]
  local n = resolved and 0 or M.halo_count(state, sid)
  rows[#rows + 1] = { text = resolved and "Past sight: resolved here" or string.format("Resolve past sight: %d system%s (%d s)", n,
      n == 1 and "" or "s", M.tune().resolve_seconds), enabled = not j and not resolved and n > 0,
    act = function(st, pl) M.start(st, pl, "resolve", ctx) end }
  for _, t in ipairs(M.targets(state)) do
    rows[#rows + 1] = { text = "Plot a route to " .. t.what, act = function(st, pl) M.plot(st, pl, t.sid, t.what, ctx) end }
  end
  local tuned = c.tuned == sid
  rows[#rows + 1] = { text = tuned and "Fold Core: tuned for the next jump" or string.format("Tune the Fold Core: -%d%% Charge (%d s)",
      math.floor(M.tune().tune_discount * 100 + 0.5), M.tune().tune_seconds), enabled = not j and not tuned,
    act = function(st, pl) M.start(st, pl, "tune", ctx) end }
  rows[#rows + 1] = { text = "Scan the sky for a lead", act = function(st, pl) annex().scan_lead(st, pl, ctx) end }
  if c.route then
    rows[#rows + 1] = { text = string.format("Route: %d jump%s to %s", #c.route.hops, #c.route.hops == 1 and "" or "s",
      galaxy().sector(state.seed, c.route.to).name), enabled = false }
  end
  rows[#rows + 1] = { text = "Close", act = function(_, pl) pl.panel = false end }
  return rows
end

-- ---------- Archivist ----------
function M.unfiled(state)
  local L = state.atlas_log
  if not L then return 0 end
  return math.max(0, (L.n or 0) - (state.crew and state.crew.filed or 0))
end

function M.file(state, p, ctx)
  local n = M.unfiled(state)
  if n <= 0 then return 0 end
  local c = M.of(state)
  c.filed = (c.filed or 0) + n
  local pay = n * M.tune().file_credits
  p.credits = (p.credits or 0) + pay
  if ctx then
    ctx.msg(state, p, string.format("Archivist: filed %d survey report%s for %d c.", n, n == 1 and "" or "s", pay))
    ctx.fx(state, p, "bank")
  end
  return pay
end

function M.lab_row(state, p, ctx)
  local n = M.unfiled(state)
  if n <= 0 then return nil end
  return { text = string.format("File the survey: %d discover%s (+%d c)", n, n == 1 and "y" or "ies", n * M.tune().file_credits),
           act = function(st, pl) M.file(st, pl, ctx) end }
end

-- ---------- Lookout ----------
-- the going-ons this saucer can log now: in open space, within range of their anchor, not logged before
function M.in_sight(state, p)
  if p.site ~= 0 or p.mode == "foot" then return {} end
  local gon = require("sim.goingons")
  local sid = state.sector_id or 1
  local out = {}
  for _, g in ipairs(gon.all(state)) do
    local key = sid .. ":" .. g.kind .. ":" .. g.anchor
    local seen = state.atlas_log and state.atlas_log.seen and state.atlas_log.seen["goingon:" .. key]
    local c = gon.anchor(state, g)
    if not seen and require("lib.vec").dist(p.ship.pos, c) <= gon.RANGE then out[#out + 1] = { g = g, key = key } end
  end
  return out
end

function M.log(state, p, ctx)
  local list = M.in_sight(state, p)
  if #list == 0 then return 0 end
  local names = {}
  for _, e in ipairs(list) do
    atlas().note(state, "goingon", e.key, e.g.name)
    names[#names + 1] = e.g.name
  end
  local pay = #list * M.tune().log_credits
  p.credits = (p.credits or 0) + pay
  if ctx then
    ctx.msg(state, p, string.format("Lookout: logged %s (+%d c).", table.concat(names, "; "), pay))
    ctx.fx(state, p, "scan")
  end
  return #list
end

function M.map_row(state, p, ctx)
  local list = M.in_sight(state, p)
  if #list == 0 then return nil end
  return { text = string.format("Log the going-ons in sight: %d (+%d c)", #list, #list * M.tune().log_credits),
           act = function(st, pl) M.log(st, pl, ctx) end }
end

-- ---------- Salvager ----------
-- in co-op, every regrow_seconds the system's Drift Gleaning regrows one find (up to glean_max); Home has none
function M.regrow(state)
  if #state.players < 2 then return end
  local sid = state.sector_id or 1
  if sid == 1 then return end
  local T = M.tune()
  local every = T.regrow_seconds * 60
  if (state.tick or 0) % every ~= 0 or (state.tick or 0) == 0 then return end
  local cache
  for _, c in ipairs(state.caches or {}) do if c.glean then cache = c break end end
  if cache and #cache.items >= T.glean_max then return end
  local fresh = require("sim.haven").gleaning(state.seed, sid, state.sector)
  if not fresh then return end
  local it = require("sim.loot").roll(saucer.seed_child(state.seed, "glean_regrow", sid * 100003 + (state.tick // every) % 100003), 1, 1)
  it.value = fresh.items[1].value
  it.name = "Drift " .. it.name
  it.glean = true
  if cache then
    cache.items[#cache.items + 1] = it
  else
    fresh.items = { it }
    state.caches = state.caches or {}
    state.caches[#state.caches + 1] = fresh
  end
  return it
end

require("sim.panel").register("navigator", { title = "OBSERVATORY: NAVIGATOR",
  rows = function(state, p) return M.rows(state, p, require("sim.game").ctx) end })

return M
