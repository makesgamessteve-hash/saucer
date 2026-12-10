-- SPDX-License-Identifier: MIT
-- The Xenoarchive (concept §6.2, §9; OpenSpec add-wider-dark): a per-player
-- catalog of every civ you have met. A civ's catalog is the item types of
-- its domains; identifying an item of that civ at the lab bench files its
-- type. At 25 / 50 / 100% you get a lore page on the shelf, a blueprint
-- (+15% when you sell that civ's relics) and the civ's signature piece.
-- The Witness Echo of the mystery only translates once a present player's
-- archive holds 25% of its civ. Plain data in p.archive and p.met (saved).
local data = require("lib.data")
local civs = require("sim.civs")
local M = {}

M.STEPS = { 25, 50, 100 }
M.BLUEPRINT_BONUS = 0.15

-- catalog(civ) -> sorted list of item type ids
function M.catalog(civ)
  local out = {}
  if not civ then return out end
  for _, t in ipairs(data.load("items/types.lua")) do
    for _, d in ipairs(civ.domains or {}) do
      if t.domain == d then
        out[#out + 1] = t.id
        break
      end
    end
  end
  return out
end

function M.ensure(p)
  p.archive = p.archive or {}
  p.met = p.met or {}
  p.archive_rewards = p.archive_rewards or {}
  return p.archive
end

function M.meet(p, civ)
  M.ensure(p)
  if not civ or p.met[civ.id] then return false end
  p.met[civ.id] = true
  return true
end

function M.percent(state, p, civ_id)
  local civ = civs.by_id(state.seed, civ_id)
  local cat = M.catalog(civ)
  if #cat == 0 then return 0 end
  local have = (p.archive or {})[civ_id] or {}
  local n = 0
  for _, t in ipairs(cat) do if have[t] then n = n + 1 end end
  return math.floor(n * 100 / #cat)
end

-- the best archive among the players present (the translation gate)
function M.best(state, civ_id)
  local best = 0
  for _, p in ipairs(state.players) do best = math.max(best, M.percent(state, p, civ_id)) end
  return best
end

function M.has_blueprint(p, civ_id)
  local r = p.archive_rewards and p.archive_rewards[civ_id]
  local s = p.survey_rewards and p.survey_rewards[civ_id] -- add-story-pull: an atlas page's blueprint counts too
  return (r ~= nil and r["50"] == true) or (s ~= nil and s["50"] == true)
end

-- the 25 / 50 / 100% rewards; `book` is "Xenoarchive" (p.archive_rewards) or "Atlas" (p.survey_rewards)
local function reward(state, p, civ, step, ctx, book)
  book = book or "Xenoarchive"
  local store = book == "Atlas" and "survey_rewards" or "archive_rewards"
  p[store] = p[store] or {}
  local r = p[store][civ.id] or {}
  p[store][civ.id] = r
  local k = tostring(step)
  if r[k] then return false end
  r[k] = true
  if step == 25 then
    require("sim.books").add(p, "lore:" .. civ.id)
    ctx.msg(state, p, book .. " 25%: a " .. civ.name .. " lore page is on your shelf")
  elseif step == 50 then
    ctx.msg(state, p, string.format("%s 50%%: %s blueprint, their relics sell for %d%% more", book, civ.name,
      math.floor(M.BLUEPRINT_BONUS * 100 + 0.5)))
  else
    local items = require("sim.items")
    local it = items.stamp(p, { type = "signature", name = civ.name .. " signature piece", size = 1, value = 260,
      rarity = "relic", category = "curio", ident = true, unique = true }, 3, civ.id)
    it.hot = false
    p.hold[#p.hold + 1] = it
    ctx.msg(state, p, book .. " 100%: the " .. civ.name .. " signature piece is in your hold")
  end
  ctx.fx(state, p, "echo")
  return true
end

-- record(state, p, item, ctx) -> true when a new entry was filed
function M.record(state, p, item, ctx)
  M.ensure(p)
  if not item or not item.civ or not item.type then return false end
  local civ = civs.by_id(state.seed, item.civ)
  if not civ then return false end
  p.met[civ.id] = true
  local inside = false
  for _, t in ipairs(M.catalog(civ)) do if t == item.type then inside = true end end
  if not inside then return false end
  local have = p.archive[civ.id] or {}
  p.archive[civ.id] = have
  if have[item.type] then return false end
  have[item.type] = true
  local pct = M.percent(state, p, civ.id)
  ctx.msg(state, p, string.format("Xenoarchive: %s filed under %s (%d%%)", item.type, civ.name, pct))
  for _, step in ipairs(M.STEPS) do
    if pct >= step then reward(state, p, civ, step, ctx) end
  end
  return true
end

-- add-story-pull (endless plane Phase 4): atlas pages. A civ's page fills with the systems the party has visited
-- in its zones (state.atlas_log.survey, sim/atlas.lua); a full page is tune().survey systems. The steps and
-- rewards are the Xenoarchive's (lore page, blueprint, signature piece).
function M.survey_count(state, civ_id)
  return state.atlas_log and state.atlas_log.survey and state.atlas_log.survey[civ_id] or 0
end
function M.survey(state, civ_id)
  local full = require("lib.data").load("galaxy/story.lua").survey
  return math.min(100, M.survey_count(state, civ_id) * 100 // full)
end

-- survey_record(state, civ, ctx): after the page of `civ` grew, every player gets the steps it has reached
function M.survey_record(state, civ, ctx)
  local pct = M.survey(state, civ.id)
  for _, p in ipairs(state.players) do
    for _, step in ipairs(M.STEPS) do
      if pct >= step then reward(state, p, civ, step, ctx, "Atlas") end
    end
  end
  return pct
end

-- panel rows: one line per civ met (percent and traits), then Close
function M.rows(state, p)
  local rows = {}
  -- add-civ-cohorts: the roster, then any far-cohort civ met (its id names its index)
  local list = {}
  for _, civ in ipairs(civs.universe(state.seed)) do list[#list + 1] = civ end
  for id in saucer.util.sorted_pairs(p.met or {}) do
    if type(id) == "string" and id:match("_c%d+$") then list[#list + 1] = civs.by_id(state.seed, id) end
  end
  for _, civ in ipairs(list) do
    if (p.met or {})[civ.id] then
      local pct = M.percent(state, p, civ.id)
      local cat = M.catalog(civ)
      local have = (p.archive or {})[civ.id] or {}
      local got = {}
      for _, t in ipairs(cat) do got[#got + 1] = have[t] and t or "?" end
      rows[#rows + 1] = { text = string.format("%-8s %3d%%  %s", civ.name, pct, table.concat(got, " ")), enabled = false }
      rows[#rows + 1] = { text = "  " .. civ.body .. " " .. civ.shape .. ", " .. civ.temperament .. ", " .. civ.fate,
        enabled = false }
      local n = M.survey_count(state, civ.id)
      if n > 0 then
        rows[#rows + 1] = { text = string.format("  atlas page %3d%%  %d system%s surveyed", M.survey(state, civ.id), n,
          n == 1 and "" or "s"), enabled = false }
      end
    end
  end
  if #rows == 0 then rows[1] = { text = "No civilizations met yet", enabled = false } end
  -- add-story-pull: the atlas log, newest first
  local log = require("sim.atlas").log_rows(state, 8)
  if #log > 0 then
    rows[#rows + 1] = { text = string.format("ATLAS LOG  %d discoveries", state.atlas_log.n), enabled = false }
    for _, r in ipairs(log) do rows[#rows + 1] = r end
  end
  rows[#rows + 1] = { text = "Close", act = function(_, pl) pl.panel = false end }
  return rows
end

return M
