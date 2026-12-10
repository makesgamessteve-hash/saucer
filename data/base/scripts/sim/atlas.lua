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

return M
