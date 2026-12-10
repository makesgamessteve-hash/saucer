-- SPDX-License-Identifier: MIT
-- add-slim-rail-wrist: the flat HUD's status as a slim rail along the top of the view (a collar
-- or canopy rim: three vitals bars, the credits, where you are and the nav item) and a cuff on the
-- left wrist. At rest the wrist shows a thin strip; looking down (on foot or walking the saucer)
-- or the Menu key (H / F1, the old help toggle) raises its screen with four pages: STAT, NAV, MSN
-- LOG and HELP. Each Menu press steps lowered -> STAT -> NAV -> MSN -> LOG -> HELP ->
-- lowered. The controls list lives on the HELP page (wrapped, auto-scrolled), never as a
-- full-screen sheet. Render only: the sim never reads any of this, and the per-view state below is view
-- state (like the hint timer in view/hud.lua), not sim state.
local configs = require("sim.config")
local vec = require("lib.vec")
local M = {}

local WHITE, DIM, GREEN, RED, AMBER, CYAN = { 1, 1, 1, 1 }, { 0.6, 0.65, 0.75, 1 }, { 0.4, 1, 0.5, 1 },
  { 1, 0.35, 0.3, 1 }, { 1, 0.8, 0.3, 1 }, { 0.4, 0.9, 1, 1 }
local BAR_BG = { 0.15, 0.15, 0.2, 1 }
-- the cuff in the Villa's hull greys (view/gear.lua HULL / RIM)
local MET_HI, MET, MET_MD, MET_LO, MET_DK = { 0.73, 0.75, 0.79, 1 }, { 0.52, 0.54, 0.6, 1 },
  { 0.35, 0.37, 0.43, 1 }, { 0.19, 0.2, 0.25, 1 }, { 0.09, 0.09, 0.13, 1 }
local GLASS, RIVET, LED_OFF = { 0, 0.02, 0.06, 0.92 }, { 0.86, 0.87, 0.9, 1 }, { 0.12, 0.16, 0.17, 1 }

M.RAIL_H = 13          -- px: the rail, its hairline included
M.LOOK_DOWN = -0.5     -- rad: looking at least this far down raises the wrist (on foot, walking)
M.TOAST_TICKS = 180    -- a new message shows as a toast for this long while the LOG page is down
M.TOAST_LINES = 2
M.TABS = { "STAT", "NAV", "MSN", "LOG", "HELP" }
M.STEPS = 6            -- Menu presses: 0 lowered, 1-5 a page (HELP last), then lowered
M.STRIP_W, M.STRIP_H = 116, 18
M.PAGE_W, M.PAGE_H = 184, 96

local function clamp01(x) return vec.clamp(x or 0, 0, 1) end
local function hud() return require("view.hud") end

-- ---------------------------------------------------------------- what the rail and the pages say

-- the three vitals: the saucer's charge, shield and hull; on foot the suit (and the EVA kit's
-- oxygen and fuel) -> { {frac, colour, key} } (key names the bar for tests)
function M.bars(state, p)
  if p.mode == "foot" and p.excursion then
    local eva = require("sim.eva")
    if state and eva.active(p) then
      local st = eva.status(state, p)
      local o, ig, fu = st.o2 / st.o2_max, st.integrity / st.integrity_max, st.fuel / st.fuel_max
      return { { o, o > 0.3 and CYAN or (o > 0.15 and AMBER or RED), "O2" },
               { ig, ig > 0.3 and GREEN or (ig > 0.15 and AMBER or RED), "SUIT" },
               { fu, fu > 0.3 and CYAN or (fu > 0.1 and AMBER or RED), "FUEL" } }
    end
    local T = require("sim.excursion").tune()
    local s = clamp01((p.suit or 0) / T.suit.max)
    return { { s, s > 0.3 and CYAN or (s > 0.1 and AMBER or RED), "SUIT" },
             { #(p.hands or {}) / T.hands, AMBER, "HANDS" },
             { M.charge(p), CYAN, "CHG" } }
  end
  local ship = p.ship
  local ch = M.charge(p)
  local sh, hu = clamp01((ship.shield or 100) / 100), clamp01((ship.hull or 100) / 100)
  return { { ch, ch > 0.3 and CYAN or RED, "CHG" }, { sh, CYAN, "SH" }, { hu, hu > 0.3 and GREEN or RED, "HU" } }
end

function M.charge(p)
  return clamp01(p.ship.charge / require("sim.ship").max_charge(p.ship))
end

local function strip_saucer(t) return (t:gsub("^SAUCER: ", "")) end

-- your caches at this site: which way and how far (two at most) -> list of text
function M.caches(state, p)
  local out = {}
  local e = p.excursion
  if not (state and e) then return out end
  local b = e.body
  for _, c in ipairs(state.caches or {}) do
    if c.owner == p.record_index and c.site == e.site and #out < 2 then
      local a = saucer.math.wrap(saucer.math.atan2(c.pos[1] - b.pos[1], c.pos[3] - b.pos[3]) - b.yaw)
      local dir = math.abs(a) < 0.4 and "AHEAD" or (math.abs(a) > 2.6 and "BEHIND" or (a > 0 and "LEFT" or "RIGHT"))
      out[#out + 1] = string.format("CACHE %s %dm", dir, vec.dist(c.pos, b.pos) // 1)
    end
  end
  return out
end

-- the navigation lines (the old top-centre stack) -> { {text, colour} }; the first is the rail's
function M.nav_lines(state, p)
  local H = hud()
  local out = {}
  if p.holo_run then return out end
  if p.mode == "foot" and p.station then
    local t, kind = require("sim.visit").coin_text(p)
    out[1] = { strip_saucer(t), kind == "alarm" and RED or (kind == "busy" and AMBER or GREEN) }
    return out
  end
  if p.mode == "foot" and p.excursion then
    local eva = require("sim.eva")
    if state and eva.active(p) then
      local st = eva.status(state, p)
      local up = st.dy > 2 and "ABOVE" or (st.dy < -2 and "BELOW" or "LEVEL")
      out[#out + 1] = { string.format("VILLA %dM %s", st.dist // 1, up), GREEN }
    end
    for _, c in ipairs(M.caches(state, p)) do out[#out + 1] = { c, AMBER } end
    local t, kind = require("sim.excursion").coin_text(p)
    out[#out + 1] = { strip_saucer(t), kind == "busy" and AMBER or GREEN }
    return out
  end
  local site = H.nav(state, p)
  if site then
    local c = H.site_center(state, site)
    if p.docked then out[#out + 1] = { "DOCKED AT THE TRADER", GREEN } end
    out[#out + 1] = { string.format("%s SITE %d %dm", H.bearing(p, c), site.id, vec.dist(c, p.ship.pos) // 1), CYAN }
    out[#out + 1] = { H.elevation_cue(p, c), CYAN }
  elseif p.site ~= 0 then
    local cr = require("sim.game").ruin(p.site)
    if cr and cr.city then
      local cities = require("sim.cities")
      local b = cities.beacon(state, p.site, cr, p.ship.pos)
      if b then
        out[#out + 1] = { string.format("%s %s %dM %s", H.bearing(p, b.pos), b.short, b.dist // 1,
          H.elevation_cue(p, b.pos)), CYAN }
      end
      local on, n = cities.grid(state, p.site, cr)
      out[#out + 1] = { string.format("%s CITY GRID %d/%d", cr.city.body:upper(), on, n), AMBER }
      out[#out + 1] = { cities.district_at(cr, p.ship.pos).label:upper(), AMBER }
    else
      out[#out + 1] = { "IN DERELICT " .. p.site, AMBER }
    end
    if (p.scan_until or 0) > state.tick then out[#out + 1] = { "SCANNING", CYAN } end
  end
  return out
end

-- the rail's nav item: the first nav line, or nil
function M.nav_item(state, p)
  local l = M.nav_lines(state, p)[1]
  if l then return l[1], l[2] end
  return nil
end

-- the sector you are in (the old top-right line) -> text, colour (nil without a galaxy)
function M.sector(state)
  local here = require("sim.galaxy").sector(state.seed, state.sector_id or 1)
  if not here then return nil end
  return here.name:upper(), here.heart and { 1, 0.45, 0.65, 1 } or DIM
end

-- the MSN page: the mystery, the story and the sector -> { {text, colour} }
function M.mission_lines(state, p, cols)
  local H = hud()
  local out = {}
  local m = state.mystery
  if m.mode == "off" then
    out[#out + 1] = { "SANDBOX", DIM }
  else
    local t = string.format("%s %d/%d", m.title:upper(), m.found, #m.echoes)
    for _, l in ipairs(H.wrap(t, cols, 2)) do out[#out + 1] = { l, m.solved and GREEN or AMBER } end
    local story = require("sim.story")
    local sc = story.counter(state)
    if sc then out[#out + 1] = { sc, m.solved and GREEN or AMBER } end
    local sh = story.hint(state)
    if sh then for _, l in ipairs(H.wrap(sh, cols, 3)) do out[#out + 1] = { l, CYAN } end end
  end
  local s, col = M.sector(state)
  if s then out[#out + 1] = { s, col } end
  -- add-story-pull: the beacon's signal and, while it blocks, the Witness's civ
  local sl, scol = H.signal_line(state)
  if sl then for _, l in ipairs(H.wrap(sl, cols, 2)) do out[#out + 1] = { l, scol } end end
  return out
end

-- the STAT page -> { {text, colour, bar = {frac, colour}} }
function M.status_lines(state, p, cols)
  cols = cols or 19
  local H = hud()
  local out = {}
  local function add(t, col, bar) out[#out + 1] = { t, col, bar = bar } end
  if p.mode == "foot" and p.excursion then
    local eva = require("sim.eva")
    if state and eva.active(p) then
      local st = eva.status(state, p)
      local bars = M.bars(state, p)
      add(st.breathable and "AIR OK" or string.format("O2 %d%%", st.o2 // 1), bars[1][2], bars[1])
      add(string.format("SUIT %d", st.integrity // 1), bars[2][2], bars[2])
      add(string.format("FUEL %d", st.fuel // 1), bars[3][2], bars[3])
      add(string.format("G %.2f  %+dC", st.g, st.temp // 1), DIM)
      add(string.format("RAD %.2f  LOOT %d", st.rad, st.loot), st.rad > 0.3 and AMBER or DIM)
      add(st.jet and (st.assist and "ASSIST" or "JET ON") or (st.refill and "REFILLING" or st.env:upper()),
        (st.jet or st.refill) and GREEN or DIM)
      if st.cool > 0 then add(string.format("HOME %d:%02d", st.cool // 60, st.cool % 60 // 1), DIM)
      else add("HOME READY", GREEN) end
    else
      local bars = M.bars(state, p)
      add(string.format("SUIT %d%%", (p.suit or 0) // 1), bars[1][2], bars[1])
    end
    local hands = {}
    local T = require("sim.excursion").tune()
    for i = 1, T.hands do
      local it = p.hands[i]
      hands[#hands + 1] = it and (it.name or "?"):sub(1, 1):upper() or "-"
    end
    add("HANDS " .. table.concat(hands, " "), DIM)
  else
    local ship = p.ship
    local c = configs.get(ship.size)
    add(c.name:upper(), WHITE)
    out[#out].ladder = true
    local bars = M.bars(state, p)
    add(string.format("CHG %d", ship.charge // 1), DIM, bars[1])
    add("SH", DIM, bars[2])
    add("HU", DIM, bars[3])
    local hot = 0
    for _, it in ipairs(p.hold) do if it.hot then hot = hot + 1 end end
    add(string.format("HOLD %d/%d HOT %d", #p.hold, require("sim.upgrades").hold_slots(p), hot), DIM)
    if (p.debt or 0) > 0 then -- add-havens-debt
      add(string.format("TOW DEBT %d C", p.debt), require("sim.haven").over_limit(p) and RED or AMBER)
    end
    add(string.format("BANK %dc", p.banked_value or 0), DIM)
    if (p.decoys or 0) > 0 then add(string.format("DECOYS %d", p.decoys), DIM) end
    local ml = require("sim.modules").line(p)
    if ml then add(ml, require("sim.modules").unknown(p) and AMBER or DIM) end
  end
  local ls = state and H.lab_status(state, p)
  if ls then for _, l in ipairs(H.wrap(ls, cols, 2)) do add(l, DIM) end end
  local li = H.lights_label(p, cols < 20)
  if li then add(li, CYAN) end
  for _, b in ipairs(state and require("sim.buffs").list(state, p) or {}) do
    add(string.format("%s %d:%02d", b.name:upper(), b.left // 60, (b.left % 60) // 1), GREEN)
  end
  -- add-wonders-coop: a co-op player's role, and a Navigator's job in progress
  if state and #(state.players or {}) > 1 and (p.index or 1) > 1 then
    local j = require("sim.crew").job(state, p)
    if j then add(string.format("NAV %s %d%%", j.kind == "resolve" and "RESOLVE" or "TUNE", math.floor((1 - j.left / j.total) * 100)), CYAN)
    else add("NAVIGATOR: ANNEX", CYAN) end
  end
  if state and state.hardcore then add("HARDCORE", RED) end
  return out
end

-- the HELP page: the controls list, wrapped to the page (auto-scrolled when drawn)
function M.help_lines(cols)
  local H = hud()
  local out = {}
  for i, line in ipairs(H.HELP) do
    local col = i == 1 and AMBER or WHITE
    for _, part in ipairs(H.wrap(line, cols)) do out[#out + 1] = { part, col } end
  end
  return out
end

-- the LOG page: every message still kept (not only the live ones), newest and most urgent first
M.LOG_TICKS = 60 * 60 * 10
function M.log_lines(state, p, cols, rows)
  return hud().message_lines(state, p, cols, rows, M.LOG_TICKS)
end

-- the strip's one line at rest: what most needs a glance -> text, colour
function M.strip_line(state, p)
  if p.shroud then
    local moving = vec.len(p.ship.vel or { 0, 0, 0 }) > require("sim.sentry").tune().shroud.still
    return moving and "SHROUD MOVING" or "SHROUD", moving and AMBER or CYAN
  end
  if (p.scan_until or 0) > state.tick then return "SCANNING", CYAN end
  if p.mode == "foot" and p.excursion and require("sim.eva").active(p) then
    local st = require("sim.eva").status(state, p)
    if st.cool > 0 then return string.format("HOME %d:%02d", st.cool // 60, st.cool % 60 // 1), DIM end
    return "HOME READY", GREEN
  end
  local ls = hud().lab_status(state, p)
  if ls then return ls, DIM end
  local m = state.mystery
  if m.mode == "off" then return "SANDBOX", DIM end
  -- the mystery's title without "THE": "THE EMPTY FLEET" -> "FLEET 0/5" fits the strip
  local title = m.title:upper():gsub("^THE ", "")
  local last = title:match("(%S+)$") or title
  return string.format("%s %d/%d", last, m.found, #m.echoes), m.solved and GREEN or AMBER
end

-- the strip's two lights: red while an urgent message is live, amber for advice
function M.leds(state, p)
  local u = 0
  for _, l in ipairs(hud().message_lines(state, p, 60, 5)) do u = math.max(u, l[2]) end
  return u >= 3, u == 2
end

-- ---------------------------------------------------------------- the wrist's per-view state

-- per game state and view (weak keys: a new game or a test's fresh state starts lowered)
local seen = setmetatable({}, { __mode = "k" })
function M.reset() seen = setmetatable({}, { __mode = "k" }) end

function M.help_offset(state, v, span)
  if span <= 1 then return 0 end
  local per = seen[state or M]
  local w = per and per[v and v.player or 0]
  local from = (w and w.help_at) or (state and state.tick) or 0
  return ((state.tick - from) // 120) % span
end


-- tests and screenshot tours: a Menu step to hold the wrist on (1-5 a page, 0 down)
M.pin = nil

-- is the wrist up, and on which page? Looking down raises it on foot and walking the saucer; each
-- Menu press (a flip of p.help) steps it. -> { raised, tab, looking }
function M.state(v, state, p)
  local k = v.player or 0
  local per = seen[state or M] or {}
  seen[state or M] = per
  local w = per[k]
  local help = p.help and true or false
  if not w then
    -- a view that joins mid-game takes the help flag as it finds it (no phantom press)
    w = { help = help, presses = 0, tab = 1 }
    per[k] = w
  end
  if help ~= w.help then
    w.help = help
    w.presses = w.presses + 1
  end
  local step = M.pin or w.presses % M.STEPS
  if step >= 1 and step <= #M.TABS then w.tab = step end
  if w.tab == 5 then
    if not w.help_at then w.help_at = state and state.tick or 0 end
  else
    w.help_at = nil
  end
  local looking = false
  local walking = p.mode == "walk" and not (p.beam_console or p.tv or p.reading or p.cooking)
  if (walking or p.mode == "foot") and not p.holo_run and not p.annex_run then
    local ok, _, _, pitch = pcall(require("sim.game").viewpoint, p, state)
    looking = ok and (pitch or 0) <= M.LOOK_DOWN
  end
  local raised = (step >= 1 and step <= #M.TABS) or looking
  return { raised = raised and not p.panel, tab = w.tab, looking = looking }
end

-- ---------------------------------------------------------------- drawing

-- a row-by-row trapezoid: the low-poly forearm (v has no polygons)
local function trap(v, y0, y1, l0, r0, l1, r1, col)
  local n = math.max(1, y1 - y0)
  for y = y0, y1 - 1 do
    local t = (y - y0) / n
    local l = math.floor(l0 + (l1 - l0) * t + 0.5)
    local r = math.floor(r0 + (r1 - r0) * t + 0.5)
    if r > l then v:rect(l, y, r - l, 1, col) end
  end
end

local function rivets(v, x, y, w, h)
  for _, q in ipairs({ { x - 1, y - 1 }, { x + w - 1, y - 1 }, { x - 1, y + h - 1 }, { x + w - 1, y + h - 1 } }) do
    v:rect(q[1], q[2], 2, 2, RIVET)
  end
end

-- the rail -> the text it drew (where and nav), for tests
function M.rail(v, state, p, compact)
  local H = hud()
  local W = v.width
  v:rect(0, 0, W, M.RAIL_H - 1, { 0, 0.016, 0.047, 0.86 })
  v:rect(0, M.RAIL_H - 1, W, 1, { 0.27, 0.35, 0.43, 0.8 })
  local bw = compact and 14 or 28
  local x = 3
  -- add-havens-debt: the return reserve, a tick on the CHG bar for the Charge to reach the last Haven docked at
  local rr = state and p.ship and p.mode ~= "foot" and require("sim.haven").return_reserve(state, p)
  for _, b in ipairs(M.bars(state, p)) do
    v:rect(x, 4, 2, 5, b[2])
    v:rect(x + 3, 4, bw, 5, BAR_BG)
    v:rect(x + 3, 4, math.floor(bw * clamp01(b[1]) + 0.5), 5, b[2])
    if rr and b[3] == "CHG" then
      local f = clamp01(rr / require("sim.ship").max_charge(p.ship))
      v:rect(x + 3 + math.floor(bw * f + 0.5), 2, 1, 9, WHITE)
    end
    x = x + bw + 7
  end
  local c = string.format("%dc", p.credits or 0)
  v:text(x + 1, 3, c, AMBER)
  x = x + 1 + #c * 8 + 8
  if state and state.hardcore then
    v:text(x, 3, "HC", RED)
    x = x + 24
  end
  -- add-story-pull: the signal badge (the beacon's strength here, 0 to 5 bars)
  local _, scol, sig = H.signal_line(state)
  if sig and not compact then
    -- (add-havens-debt polish: the strength as a digit too, and bars at least 3 px tall, so a weak signal reads)
    v:text(x, 3, "SIG" .. sig, scol)
    for k = 1, 5 do
      local h = k + 2
      v:rect(x + 34 + (k - 1) * 4, 10 - h, 3, h, k <= sig and CYAN or BAR_BG)
    end
    x = x + 34 + 24
  end
  local cols = math.max(0, (W - 4 - x) // 8)
  local where = H.status(p, state) or ""
  local nav, ncol = M.nav_item(state, p)
  if nav and #where + 2 + #nav > cols then
    local room = cols - #where - 2
    if room >= 8 then nav = nav:sub(1, room)
    elseif cols >= 18 then
      -- the nav matters more than a long room name: cut the where line instead
      where = where:sub(1, math.max(8, cols - 2 - #nav))
      nav = nav:sub(1, math.max(0, cols - 2 - #where))
      if #nav < 4 then nav = nil end
    else nav = nil end
  end
  where = where:sub(1, cols)
  if #where > 0 then v:text(x, 3, where, CYAN) end
  if nav then v:text(W - 4 - #nav * 8, 3, nav, ncol or CYAN) end
  return where, nav
end

-- where the wrist sits: a strip (rest) or a page (raised), low-left; with the touch controls up
-- it moves clear of them, and it is skipped if there is no room -> x, y, w, h or nil
function M.geometry(v, raised)
  local H = hud()
  local W, Hh = v.width, v.height
  local w, h, x, y
  if raised then
    w, h = math.min(M.PAGE_W, W - 24), math.min(M.PAGE_H, Hh - M.RAIL_H - 40)
    x = W < 400 and 10 or 28
    y = math.max(M.RAIL_H + 6, Hh - h - 56)
  else
    w, h = math.min(M.STRIP_W, W - 24), M.STRIP_H
    x, y = 10, Hh - h - 16
  end
  if H.clip then
    -- with the touch controls up the strip stays off (the clear column is the log's); the raised
    -- page, its cuff included, moves to the nearest spot clear of the controls
    if not raised then return nil end
    local bx, by = H.place(v, w + 40, h + 30, x - 16, y - 6)
    if not bx then return nil end
    x, y = bx + 16, by + 6
  end
  return x, y, w, h
end

-- the cuff around a screen at x, y, w, h (bezel, rivets, a band and the forearm under it)
local function cuff(v, x, y, w, h, raised)
  local Hh = v.height
  if hud().clip then Hh = y + h + (raised and 22 or 12) end
  local band = y + h + (raised and 5 or 3)
  local bh = raised and 13 or 7
  -- the forearm: two facets running off the bottom of the view
  local fl, fr = x - 14, x + w + (raised and 22 or 10)
  trap(v, band + bh - 2, Hh, fl, fr, raised and x - 20 or x - 30, raised and x + 70 or x + w - 8, MET_LO)
  trap(v, band + bh - 2, Hh, fl, x + (raised and 54 or 36), raised and x - 20 or x - 30, raised and x + 8 or x + 20, MET_MD)
  -- the band
  v:rect(x - 12, band, w + 26, bh, MET)
  v:rect(x - 12, band, w + 26, 1, MET_HI)
  v:rect(x - 12, band + bh - 1, w + 26, 1, MET_DK)
  if raised then
    v:rect(x + w - 16, band + 3, 10, 6, MET_DK)
    v:rect(x + w - 14, band + 5, 3, 3, CYAN)
  end
  -- the bezel
  local b = raised and 5 or 3
  v:rect(x - b, y - b, w + 2 * b, h + 2 * b, MET_DK)
  v:rect(x - b + 1, y - b + 1, w + 2 * b - 2, h + 2 * b - 2, MET)
  v:rect(x - b + 1, y - b + 1, w + 2 * b - 2, 1, MET_HI)
  rivets(v, x - b + 3, y - b + 3, w + 2 * b - 6, h + 2 * b - 6)
  v:rect(x, y, w, h, GLASS)
end

-- the strip at rest: two lights and one line
function M.strip(v, state, p, x, y, w, h)
  cuff(v, x, y, w, h, false)
  local red, amber = M.leds(state, p)
  v:rect(x + 2, y + 2, 3, 3, red and RED or LED_OFF)
  v:rect(x + 7, y + 2, 3, 3, amber and AMBER or LED_OFF)
  local t, col = M.strip_line(state, p)
  t = t:sub(1, math.max(1, (w - 14) // 8))
  v:text(x + 12, y + 5, t, col)
  return t
end

-- the raised page: tabs, then the page's lines -> the lines drawn
function M.page(v, state, p, x, y, w, h, tab)
  cuff(v, x, y, w, h, true)
  local n = #M.TABS
  local tw = (w - 4 - 2 * (n - 1)) // n
  for i, name in ipairs(M.TABS) do
    local tx = x + 2 + (i - 1) * (tw + 2)
    local label = name:sub(1, math.max(1, tw // 8))
    local lx = tx + math.max(0, (tw - 8 * #label) // 2)
    if i == tab then
      v:rect(tx, y + 1, tw, 10, { 0.08, 0.2, 0.13, 0.7 })
      v:rect(tx, y + 11, tw, 1, GREEN)
    end
    v:text(lx, y + 2, label, i == tab and GREEN or DIM)
  end
  local cols = math.max(4, (w - 8) // 8)
  local rows = math.max(1, (h - 16) // 10)
  local lines
  if tab == 1 then lines = M.status_lines(state, p, cols)
  elseif tab == 2 then
    lines = M.nav_lines(state, p)
    table.insert(lines, 1, { hud().status(p, state) or "", CYAN })
    local s, col = M.sector(state)
    if s then lines[#lines + 1] = { s, col } end
  elseif tab == 3 then lines = M.mission_lines(state, p, cols)
  elseif tab == 4 then
    lines = {}
    for _, l in ipairs(M.log_lines(state, p, cols, rows)) do
      lines[#lines + 1] = { l[1], l[2] == 3 and RED or (l[2] == 2 and AMBER or WHITE) }
    end
    if #lines == 0 then lines[1] = { "NO MESSAGES", DIM } end
  else
    lines = M.help_lines(cols)
  end
  -- long lines wrap onto a second row rather than being cut mid-word
  local fit = {}
  for _, l in ipairs(lines) do
    if l.bar or l.ladder or #l[1] <= cols then fit[#fit + 1] = l
    else
      for _, part in ipairs(hud().wrap(l[1], cols, 2)) do fit[#fit + 1] = { part, l[2] } end
    end
  end
  lines = fit
  -- the HELP list is longer than the page: keep the title, ease the rest down one line every two seconds
  if tab == 5 and state and #lines > rows then
    local body = rows - 1
    local off = M.help_offset(state, v, #lines - body)
    local slice = { lines[1] }
    for i = 1, body do slice[i + 1] = lines[1 + off + i] end
    lines = slice
  end
  local ly = y + 15
  local drawn = {}
  for i = 1, math.min(rows, #lines) do
    local l = lines[i]
    local t = l[1]:sub(1, cols)
    if l.bar then
      t = t:sub(1, 8)
      local bx = x + 4 + 9 * 8
      local bw = math.max(10, x + w - 4 - bx)
      v:rect(bx, ly + 2, bw, 5, BAR_BG)
      v:rect(bx, ly + 2, math.floor(bw * clamp01(l.bar[1]) + 0.5), 5, l.bar[2])
    end
    v:text(x + 4, ly, t, l[2])
    if l.ladder then
      local lx = x + 4 + (#t + 1) * 8
      for k, cfg in ipairs(configs.all()) do
        local col = DIM
        if k == p.ship.size then col = p.ship.morph and AMBER or GREEN end
        if lx + (k - 1) * 10 + 9 <= x + w then
          v:rect(lx + (k - 1) * 10, ly - 1, 9, 9, { col[1] * 0.3, col[2] * 0.3, col[3] * 0.3, 0.8 })
          v:text(lx + 1 + (k - 1) * 10, ly, cfg.name:sub(1, 1), col)
        end
      end
    end
    drawn[#drawn + 1] = t
    ly = ly + 10
  end
  return drawn
end

-- the toasts: the newest messages for a few seconds, one or two lines, beside the strip -> lines
function M.toasts(v, state, p, x0, cols, ybot)
  local H = hud()
  local lines = H.message_lines(state, p, math.max(4, cols), M.TOAST_LINES, M.TOAST_TICKS)
  if #lines == 0 then return 0 end
  local y = ybot - 10 * #lines
  local w = 0
  for _, l in ipairs(lines) do w = math.max(w, #l[1]) end
  v:rect(x0 - 3, y - 2, w * 8 + 6, 10 * #lines + 3, { 0, 0.02, 0.06, 0.55 })
  for _, l in ipairs(lines) do
    v:text(x0, y, l[1], l[2] == 3 and RED or (l[2] == 2 and AMBER or WHITE))
    y = y + 10
  end
  return #lines
end

-- the wrist and the toasts for this view -> the wrist state (for the hint dock)
function M.wrist(v, state, p, compact, tl)
  local ws = M.state(v, state, p)
  local W, Hh = v.width, v.height
  local x, y, w, h = M.geometry(v, ws.raised)
  if x then
    if ws.raised then M.page(v, state, p, x, y, w, h, ws.tab) else M.strip(v, state, p, x, y, w, h) end
  end
  ws.box = x and { x, y, w, h } or nil
  if p.panel then return ws end
  if ws.raised and ws.tab == 4 then return ws end
  -- toasts: right of the strip on a full view; above it in a narrow one; in the clear column on touch
  local tx, cols, ybot
  if tl then
    if ws.raised then return ws end
    tx, cols, ybot = tl.msg.x * W + 4, (tl.msg.w * W - 8) // 8, (tl.msg.y + tl.msg.h) * Hh
  elseif compact or not x or ws.raised then
    local top = x and y - 8 or Hh - 2
    tx, cols, ybot = 6, (W - 12) // 8, ws.raised and Hh - 2 or top
    if ws.raised and x then tx, cols = x + w + 10, (W - (x + w + 10) - 4) // 8 end
  else
    tx = x + w + 14
    cols, ybot = (W - tx - 4) // 8, Hh - 4
  end
  if cols >= 8 then ws.toasts = M.toasts(v, state, p, tx, cols, ybot) end
  return ws
end

return M
