-- SPDX-License-Identifier: MIT
-- The atlas (OpenSpec plane-under-the-game, endless plane Phase 1): which cells of the plane the party has revealed
-- and visited. It is the only part of the endless universe that is saved: everything else (stubs, zones, locales)
-- is regenerated from the seed. Cells are kept as run-length rows per y: state.atlas.rev["j"] = { i0, i1, i2, i3 ... }
-- (sorted, disjoint, inclusive intervals), so a band of neighbours collapses to two numbers.
-- The reveal happens in the sim on the jump tick (game.enter_sector), so every peer agrees; the map only reads it.
local M = {}

function M.new() return { rev = {}, vis = {} } end

-- add(rows, i, j) -> true when the cell was new
function M.add(rows, i, j)
  local key = tostring(j)
  local r = rows[key]
  if not r then
    rows[key] = { i, i }
    return true
  end
  local n = #r
  for k = 1, n, 2 do
    local a, b = r[k], r[k + 1]
    if i >= a and i <= b then return false end
    if i == a - 1 then -- grow left
      r[k] = i
      return true
    end
    if i == b + 1 then -- grow right, and merge with the next interval when they touch
      r[k + 1] = i
      if r[k + 2] and r[k + 2] == i + 1 then
        r[k + 1] = r[k + 3]
        table.remove(r, k + 2)
        table.remove(r, k + 2)
      end
      return true
    end
    if i < a then
      table.insert(r, k, i)
      table.insert(r, k + 1, i)
      return true
    end
  end
  r[n + 1], r[n + 2] = i, i
  return true
end

function M.has(rows, i, j)
  local r = rows and rows[tostring(j)]
  if not r then return false end
  for k = 1, #r, 2 do
    if i < r[k] then return false end
    if i <= r[k + 1] then return true end
  end
  return false
end

-- count(rows) -> number of cells
function M.count(rows)
  local n = 0
  for _, r in saucer.util.sorted_pairs(rows or {}) do
    for k = 1, #r, 2 do n = n + r[k + 1] - r[k] + 1 end
  end
  return n
end

local function ensure(state)
  state.atlas = state.atlas or M.new()
  return state.atlas
end

-- the reveal radius: the party's best Fold Core reach plus the sight halo
function M.radius(state)
  local galaxy = require("sim.galaxy")
  local best = galaxy.core({}).reach
  for _, p in ipairs(state.players or {}) do best = math.max(best, galaxy.core(p).reach) end
  return best + require("sim.plane").tune().halo
end

-- reveal(state, id[, R]) -> how many systems became known. Marks system `id` visited and every system within R
-- (default: the party's best reach plus the halo) revealed.
function M.reveal(state, id, R)
  local galaxy = require("sim.galaxy")
  local a = ensure(state)
  local here = galaxy.sector(state.seed, id)
  if not here then return 0 end
  M.add(a.vis, here.i, here.j)
  M.add(a.rev, here.i, here.j)
  local n = 0
  for _, s in ipairs(galaxy.reach(state.seed, id, R or M.radius(state))) do
    if M.add(a.rev, s.i, s.j) then n = n + 1 end
  end
  return n
end

function M.revealed(state, s) return s and M.has(state.atlas and state.atlas.rev, s.i, s.j) or false end
function M.visited(state, s) return s and M.has(state.atlas and state.atlas.vis, s.i, s.j) or false end

-- migrate26(state): a save from before the plane (VERSION 26 or older) has no atlas. Its 7 sectors are pinned on
-- the plane with the same ids, so it only needs the reveal round Home, the sector it is in and every sector it left.
function M.migrate26(state)
  ensure(state)
  M.reveal(state, 1)
  for key in saucer.util.sorted_pairs(state.visited or {}) do
    local id = math.tointeger(tonumber(key))
    if id then M.reveal(state, id) end
  end
  M.reveal(state, state.sector_id or 1)
  return state.atlas
end

-- ---------- add-story-pull (endless plane Phase 4): the discovery log and the atlas pages ----------
-- A discovery is a system, a site, a wonder, a clue, a civ met or a zone border crossed. Each is logged once, as
-- { t = tick, kind, key, text }, in state.atlas_log (saved): the pacing director (sim/pacing.lua) reads the tick of
-- the last one, the Xenoarchive panel lists the newest. survey[civ id] counts the systems visited in that civ's
-- zones: its atlas page (sim/archive.lua M.survey).
local function story_tune() return require("lib.data").load("galaxy/story.lua") end

function M.log_of(state)
  state.atlas_log = state.atlas_log or { last = 0, n = 0, e = {}, seen = {}, survey = {} }
  return state.atlas_log
end

-- note(state, kind, key, text) -> true when this is a new discovery
function M.note(state, kind, key, text)
  local L = M.log_of(state)
  local k = kind .. ":" .. tostring(key)
  if L.seen[k] then return false end
  L.seen[k] = true
  L.n = L.n + 1
  L.last = state.tick or 0
  L.e[#L.e + 1] = { t = state.tick or 0, kind = kind, key = tostring(key), text = text }
  local cap = story_tune().log
  while #L.e > cap do table.remove(L.e, 1) end
  return true
end

-- the tick of the last discovery (0 before any)
function M.last_discovery(state) return state.atlas_log and state.atlas_log.last or 0 end

-- a zone's identity for border crossings: its owner and depth ("dead" for dead space)
function M.zone_key(z)
  if not z or z.state == "dead" or not z.civ[1] then return "dead" end
  return (z.ancient and "ancient:" or z.state .. ":") .. z.civ[1]
end

-- arrive(state, from, to, ctx) -> the civs whose atlas page grew. Logs what arriving in system `to` discovers:
-- the system on a first visit (and its wonder), every civ of it not met before, and the zone border when the zone
-- differs from the one of `from`. Call before reveal() so a first visit still reads as one.
function M.arrive(state, from, to)
  local galaxy = require("sim.galaxy")
  local civs = require("sim.civs")
  local s = galaxy.sector(state.seed, to)
  if not s then return {} end
  local grew = {}
  local first = not M.visited(state, s)
  if first then
    M.note(state, "system", to, s.name)
    if s.wonder then M.note(state, "wonder", to, s.name .. ": a " .. s.wonder .. " wonder") end
    -- the atlas page of the zone's owner
    local z = s.zone
    if z and z.state ~= "dead" and z.civ[1] then
      local civ = civs.get(state.seed, civs.roster_of(state.seed, z.civ[1]))
      local L = M.log_of(state)
      L.survey[civ.id] = (L.survey[civ.id] or 0) + 1
      grew[#grew + 1] = civ
    end
  end
  for _, ci in ipairs(s.civs or {}) do
    local civ = civs.get(state.seed, ci)
    M.note(state, "civ", civ.id, "the " .. civ.name)
  end
  local a = from and galaxy.sector(state.seed, from)
  if s.zone and (not a or M.zone_key(a.zone) ~= M.zone_key(s.zone)) then
    M.note(state, "zone", M.zone_key(s.zone), require("view.map").zone_label(state.seed, s.zone))
  end
  return grew
end

-- log_rows(state, n) -> the n newest discoveries as panel lines, newest first
function M.log_rows(state, n)
  local rows = {}
  local e = state.atlas_log and state.atlas_log.e or {}
  for k = #e, math.max(1, #e - n + 1), -1 do
    local d = e[k]
    rows[#rows + 1] = { text = string.format("  %3dm %-6s %s", d.t // 3600, d.kind, d.text or d.key), enabled = false }
  end
  return rows
end

return M
