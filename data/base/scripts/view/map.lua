-- SPDX-License-Identifier: MIT
-- add-wider-dark: the sector map, drawn beside the map panel's rows and in
-- the spare quarter of a three-player split screen. Read only.
local galaxy = require("sim.galaxy")
local mystery = require("sim.mystery")
local M = {}

local WHITE, DIM, GREEN, AMBER, CYAN, PINK = { 1, 1, 1, 1 }, { 0.55, 0.6, 0.7, 1 }, { 0.4, 1, 0.5, 1 },
  { 1, 0.8, 0.3, 1 }, { 0.4, 0.9, 1, 1 }, { 1, 0.45, 0.65, 1 }
M.PCOL = { { 0.4, 0.9, 1, 1 }, { 1, 0.6, 0.3, 1 }, { 0.6, 1, 0.4, 1 }, { 1, 0.5, 0.9, 1 } }

local plane = require("sim.plane")
local atlas = require("sim.atlas")
-- the nine aspects' map hues (compass order) and the commons
M.ASPECT = { { 0.95, 0.42, 0.2, 1 }, { 0.72, 0.6, 0.45, 1 }, { 0.6, 0.45, 1, 1 }, { 0.55, 0.6, 0.8, 1 },
             { 0.7, 0.92, 1, 1 }, { 1, 0.55, 0.95, 1 }, { 0.35, 0.9, 0.8, 1 }, { 0.3, 0.6, 1, 1 },
             { 0.45, 0.9, 0.4, 1 } }
M.COMMONS = { 0.75, 0.75, 0.8, 1 }
-- add-zones-planner: the Zones view colours space by who holds it: a hue per roster civ, brighter toward the core,
-- dead space dark, an ancient zone (its civ long gone) a dim violet, a contested border striped with both civs
M.CIV = { { 0.95, 0.35, 0.35, 1 }, { 0.35, 0.75, 1, 1 }, { 0.95, 0.8, 0.3, 1 }, { 0.45, 0.95, 0.5, 1 },
          { 0.9, 0.45, 0.95, 1 }, { 0.3, 0.95, 0.9, 1 }, { 1, 0.6, 0.25, 1 }, { 0.65, 0.65, 1, 1 } }
M.DEAD = { 0.22, 0.22, 0.26, 1 }
M.ANCIENT = { 0.5, 0.4, 0.62, 1 }
M.DEPTH = { core = 1, march = 0.75, fringe = 0.5, dead = 0.3 }
function M.zone_of(seed, s)
  return s.zone or require("sim.influence").at(seed, s.x, s.y)
end
function M.civ_color(seed, num)
  local ci = require("sim.civs").roster_of(seed, num)
  return M.CIV[(ci - 1) % #M.CIV + 1]
end
-- "Velari core", "Oquun march, contested by Qamoum (war)", "dead space", "ancient Ixaaex ruins"
function M.zone_label(seed, z)
  local civs = require("sim.civs")
  if z.state == "dead" or not z.civ[1] then return "dead space" end
  local name = civs.get(seed, civs.roster_of(seed, z.civ[1])).name
  if z.ancient then return "ancient " .. name .. " ruins" end
  local out = name .. " " .. z.state
  if z.contested and z.civ[2] then
    out = out .. ", contested by " .. civs.get(seed, civs.roster_of(seed, z.civ[2])).name .. (z.relation and (" (" .. z.relation .. ")") or "")
  end
  return out
end
-- -> the fill colour of a system's zone cell and the stripe colour (contested) or nil
function M.zone_color(seed, z)
  if z.state == "dead" or not z.civ[1] then return M.DEAD end
  if z.ancient then return M.ANCIENT end
  local c = M.civ_color(seed, z.civ[1])
  local k = M.DEPTH[z.state] or 0.5
  local out = { c[1] * k, c[2] * k, c[3] * k, 1 }
  local stripe = z.contested and z.civ[2] and M.civ_color(seed, z.civ[2]) or nil
  return out, stripe
end

-- the system the map centres on: the one under the panel cursor (so moving the cursor pans the map), else here
function M.focus(state, viewer)
  local pn = viewer and viewer.panel
  if pn and pn.kind == "map" then
    local row = require("sim.panel").rows(state, viewer)[pn.sel or 1]
    if row and row.sector then return row.sector end
  end
  return state.sector_id or 1
end

-- a dotted line between two screen points
local function link(v, a, b, col)
  local n = math.max(2, math.floor(math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2])) / 3))
  for k = 0, n do
    local t = k / n
    v:rect(a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, 1, 1, col)
  end
end

-- a dotted circle of radius r px
local function ring(v, cx, cy, r, col)
  local n = math.max(16, math.floor(r * 1.6))
  for k = 0, n - 1 do
    local a = k * saucer.math.tau / n
    v:rect(cx + saucer.math.cos(a) * r - 1, cy - saucer.math.sin(a) * r - 1, 2, 2, col)
  end
end

-- the Veil bands in view: each veil ring's inner and outer edge as a circle round Home, every dot a different
-- aspect hue, slowly turning -> how many bands drew
function M.veil_bands(v, state, focus, cx, cy, k, ly)
  local plane = require("sim.plane")
  local e = plane.tune().veil_every
  local hx, hy = cx - focus.x * k, cy + focus.y * k
  local df = saucer.math.sqrt(focus.x * focus.x + focus.y * focus.y)
  local n = 0
  for m = 1, 8 do
    local rg = e * m
    local r0, r1 = 8 * rg * rg, 8 * (rg + 1) * (rg + 1)
    if r1 >= df - ly * 1.5 and r0 <= df + ly * 1.5 then
      for _, r in ipairs({ r0, r1 }) do
        local px = r * k
        local steps = math.min(2400, math.max(64, math.floor(px * 0.8)))
        local turn = (state.tick or 0) * 0.0005
        for q = 0, steps - 1 do
          local a = q * saucer.math.tau / steps + turn
          local dx, dy = saucer.math.cos(a) * px, saucer.math.sin(a) * px
          local col = M.ASPECT[q % #M.ASPECT + 1]
          v:rect(hx + dx - 1, hy - dy - 1, 2, 2, { col[1], col[2], col[3], 0.8 })
        end
      end
      n = n + 1
    end
  end
  return n
end

-- draw(v, state, x, y, w, h, viewer): the star map of the plane: every revealed system round the focus (the
-- panel cursor), coloured by aspect, the viewer's Fold Core reach round where the party is, leads, the jump being
-- voted on and the party
function M.draw(v, state, x, y, w, h, viewer)
  local galaxy = require("sim.galaxy")
  local seed = state.seed
  local cur = state.sector_id or 1
  local here = galaxy.sector(seed, cur)
  local focus = galaxy.sector(seed, M.focus(state, viewer)) or here
  local zoom = galaxy.ZOOMS[viewer and viewer.panel and viewer.panel.zoom or 1] or galaxy.ZOOMS[1]
  local cx, cy = x + w / 2, y + 10 + (h - 10) / 2
  local k = (math.min(w, h - 10) / 2 - 4) / zoom.ly -- px per ly
  local function at(s) return { cx + (s.x - focus.x) * k, cy - (s.y - focus.y) * k } end
  local function inside(p) return p[1] >= x + 1 and p[1] < x + w - 1 and p[2] >= y + 10 and p[2] < y + h - 1 end
  local res = mystery.resonant_sectors(state.mystery)
  v:rect(x, y, w, h, { 0, 0.02, 0.07, 0.85 })
  v:text(x + 4, y + 2, "STAR MAP " .. zoom.name:upper(), AMBER)
  -- the viewer's reach round where the party is
  local core = galaxy.core(viewer or {})
  local hp = at(here)
  ring(v, hp[1], hp[2], core.reach * k, { 0.35, 0.85, 0.6, 1 })
  -- add-civ-cohorts: the Veil bands (rings 7, 14, 21 ...) round Home, dotted in the nine aspect hues
  M.veil_bands(v, state, focus, cx, cy, k, zoom.ly)
  -- every revealed system in view
  local C = plane.tune().cell
  local span = zoom.ly + C
  local rev = state.atlas and state.atlas.rev or {}
  for j = math.floor((focus.y - span) / C), math.ceil((focus.y + span) / C) do
    local r = rev[tostring(j)]
    if r then
      for q = 1, #r, 2 do
        for i = math.max(r[q], math.floor((focus.x - span) / C)), math.min(r[q + 1], math.ceil((focus.x + span) / C)) do
          local s = galaxy.sector(seed, galaxy.id_of(seed, i, j))
          local p = s and at(s)
          if p and inside(p) and zoom.zones then
            -- the zone's cell, then the system on it
            local zc, stripe = M.zone_color(seed, M.zone_of(seed, s))
            local cs = math.max(3, math.floor(C * k))
            v:rect(p[1] - cs / 2, p[2] - cs / 2, cs, cs, { zc[1], zc[2], zc[3], 0.55 })
            if stripe then v:rect(p[1] - cs / 2, p[2] - 1, cs, 2, { stripe[1], stripe[2], stripe[3], 0.9 }) end
            v:rect(p[1] - 1, p[2] - 1, 3, 3, atlas.visited(state, s) and WHITE or DIM)
          elseif p and inside(p) then
            local col = s.aspect and (s.ring or 0) >= 1 and M.ASPECT[s.aspect] or M.COMMONS
            if not atlas.visited(state, s) then col = { col[1] * 0.6, col[2] * 0.6, col[3] * 0.6, 1 } end
            local sz = s.plane and 2 or 3
            v:rect(p[1] - sz, p[2] - sz, sz * 2 + 1, sz * 2 + 1, col)
            if s.haven then -- add-havens-debt: a Haven wears a green ring (white once its relay is lit)
              local hc = require("sim.haven").lit(state, s.id) and WHITE or GREEN
              v:rect(p[1] - sz - 2, p[2] - sz - 2, sz * 2 + 5, 1, hc)
              v:rect(p[1] - sz - 2, p[2] + sz + 2, sz * 2 + 5, 1, hc)
              v:rect(p[1] - sz - 2, p[2] - sz - 2, 1, sz * 2 + 5, hc)
              v:rect(p[1] + sz + 2, p[2] - sz - 2, 1, sz * 2 + 5, hc)
            end
            if res[s.id] and state.tick % 40 < 28 then
              v:rect(p[1] - 4, p[2] - 4, 9, 1, s.heart and PINK or AMBER)
              v:rect(p[1] - 4, p[2] + 4, 9, 1, s.heart and PINK or AMBER)
            end
          end
        end
      end
    end
  end
  -- add-story-pull: the beacon cone from Home toward the story's next cell (its ring band as two arcs); the
  -- target's diamond shows once the signal reads 4 or the cell is revealed
  local cone = require("sim.beacon").cone(state)
  if cone then
    local home = galaxy.sector(seed, 1)
    local hp0 = at(home)
    local col = cone.kind == "heart" and PINK or AMBER
    local dim = { col[1], col[2], col[3], 0.55 }
    local function pt(r, a)
      local rad = a * saucer.math.tau / 360
      return { hp0[1] + saucer.math.cos(rad) * r * k, hp0[2] - saucer.math.sin(rad) * r * k }
    end
    local function dot(p, c) if inside(p) then v:rect(p[1], p[2], 1, 1, c) end end
    for _, a in ipairs({ cone.bearing - cone.half, cone.bearing + cone.half }) do
      local n = math.max(8, math.floor(cone.r1 * k / 3))
      for q = 0, n do dot(pt(cone.r1 * q / n, a), dim) end
    end
    for _, r in ipairs({ cone.r0, cone.r1 }) do
      local n = math.max(8, math.floor(r * k * cone.half * saucer.math.tau / 360 / 2))
      for q = 0, n do dot(pt(r, cone.bearing - cone.half + 2 * cone.half * q / n), col) end
    end
    local t = galaxy.sector(seed, cone.sid)
    local sig = require("sim.beacon").signal(state)
    if t and ((sig or 0) >= 4 or atlas.revealed(state, t)) then
      local tp = at(t)
      if inside(tp) then
        for q = -4, 4 do
          local w = 4 - math.abs(q)
          v:rect(tp[1] - w, tp[2] + q, 2 * w + 1, 1, state.tick % 40 < 28 and col or dim)
        end
      end
    end
    -- the bearing and ring band: beside the title on a wide map, under it on the game's narrow map panel
    local lbl = (cone.kind == "heart" and "HEART " or "CLUE ") .. require("sim.beacon").words(cone)
    if w >= 260 then v:text(x + w - 4 - #lbl * 8, y + 2, lbl, col)
    else v:text(x + 4, y + 12, require("sim.beacon").words(cone):sub(1, (w - 8) // 8), col) end
  end
  local j = state.jump
  if j then
    local t = galaxy.sector(seed, j.to)
    if t then link(v, hp, at(t), state.tick % 20 < 10 and CYAN or WHITE) end
  end
  -- here, the focus and its card
  if inside(hp) then v:rect(hp[1] - 3, hp[2] - 3, 7, 7, GREEN) end
  local fp = at(focus)
  v:rect(fp[1] - 5, fp[2] - 5, 11, 1, WHITE)
  v:rect(fp[1] - 5, fp[2] + 5, 11, 1, WHITE)
  v:rect(fp[1] - 5, fp[2] - 5, 1, 11, WHITE)
  v:rect(fp[1] + 5, fp[2] - 5, 1, 11, WHITE)
  local asp = focus.aspect and (focus.ring or 0) >= 1 and plane.aspect_list()[focus.aspect].name or "Commons"
  local d = galaxy.distance(seed, cur, focus.id)
  local label = string.format("%s R%d %s d%d %.0fly", focus.name, focus.ring or 0, asp, focus.danger, d)
  if zoom.zones then label = focus.name .. " " .. M.zone_label(seed, M.zone_of(seed, focus)) end
  if w < 200 then label = focus.name:sub(1, 10) end
  v:text(x + 4, y + h - 10, label:sub(1, (w - 8) // 8), focus.heart and PINK or (d <= core.reach and GREEN or DIM))
  -- the party: one dot per saucer at the current system
  for i, _ in ipairs(state.players) do
    if inside(hp) then v:rect(hp[1] - 6 + (i - 1) * 4, hp[2] + 6, 3, 3, M.PCOL[i] or WHITE) end
  end
end

-- the spare split-screen quarter: the map, the party and how to join
function M.spare(v, state)
  local W, H = v.width, v.height
  M.draw(v, state, 0, 0, W, H - 34, nil)
  local y = H - 32
  for i, p in ipairs(state.players) do
    local where = p.site ~= 0 and ("site " .. p.site) or (p.docked and "docked" or "open space")
    v:text(4, y, string.format("P%d %s CHG %d", i, where, p.ship.charge // 1), M.PCOL[i] or WHITE)
    y = y + 8
  end
  if #state.players < 4 then v:text(4, H - 9, "JOIN: gamepad A / F2 split keys", DIM) end
end

-- add-cities: the city map, a plan of the districts: green live, red dark, an amber dot on each
-- power coupling still to beam, the spaceport ringed, every saucer an arrow of its player colour
function M.city(v, state, x, y, w, h, viewer)
  local site = viewer and viewer.site or 0
  local ruin = site ~= 0 and require("sim.game").ruin(site) or nil
  if not (ruin and ruin.city) then return end
  local cities = require("sim.cities")
  local ds = ruin.city.districts
  local mn, mx = { math.huge, math.huge }, { -math.huge, -math.huge }
  for _, d in ipairs(ds) do
    mn[1], mn[2] = math.min(mn[1], d.pos[1]), math.min(mn[2], d.pos[3])
    mx[1], mx[2] = math.max(mx[1], d.pos[1]), math.max(mx[2], d.pos[3])
  end
  local pad = 18
  local span = math.max(mx[1] - mn[1], mx[2] - mn[2], 1)
  local sc = (math.min(w, h) - 2 * pad - 10) / span
  local ox = x + w / 2 - (mx[1] - mn[1]) * sc / 2
  local oy = y + 10 + (h - 10) / 2 + (mx[2] - mn[2]) * sc / 2
  local function at(pos) return ox + (pos[1] - mn[1]) * sc, oy - (pos[3] - mn[2]) * sc end -- +z is up the page
  v:rect(x, y, w, h, { 0, 0.02, 0.07, 0.85 })
  v:text(x + 4, y + 2, ruin.city.body:upper() .. " CITY MAP", AMBER)
  -- squares as wide as the districts' spacing (the spaceport sits off the grid: left out of the spacing)
  local gap = span
  for _, a in ipairs(ds) do
    for _, b in ipairs(ds) do
      if a.kind ~= "spaceport" and b.kind ~= "spaceport" then
        local m = math.max(math.abs(a.pos[1] - b.pos[1]), math.abs(a.pos[3] - b.pos[3]))
        if m > 1 and m < gap then gap = m end
      end
    end
  end
  local cell = gap * sc * 0.86
  for _, d in ipairs(ds) do
    local px, py = at(d.pos)
    local live = cities.powered(state, site, ruin, d.id)
    local col = live and { 0.25, 0.7, 0.4, 0.8 } or { 0.7, 0.25, 0.25, 0.8 }
    v:rect(px - cell / 2, py - cell / 2, cell, cell, { col[1] * 0.35, col[2] * 0.35, col[3] * 0.35, 0.9 })
    v:rect(px - cell / 2, py - cell / 2, cell, 1, col)
    v:rect(px - cell / 2, py + cell / 2 - 1, cell, 1, col)
    v:rect(px - cell / 2, py - cell / 2, 1, cell, col)
    v:rect(px + cell / 2 - 1, py - cell / 2, 1, cell, col)
    v:text(px - 4, py - 4, d.kind:sub(1, 1):upper(), WHITE)
    if d.kind == "spaceport" then v:rect(px - 2, py + cell / 2 - 6, 4, 3, CYAN) end
  end
  for _, c in ipairs(ruin.city.couplings) do
    if not cities.powered(state, site, ruin, c.district) then
      local px, py = at(c.pos)
      if state.tick % 40 < 28 then v:rect(px - 2, py - 2, 4, 4, AMBER) end
    end
  end
  for _, pl in ipairs(state.players) do
    if pl.site == site then
      local px, py = at(pl.ship.pos)
      local col = M.PCOL[pl.index] or WHITE
      v:rect(px - 2, py - 2, 5, 5, col)
      local a = pl.ship.yaw
      v:rect(px + saucer.math.sin(a) * 5, py - saucer.math.cos(a) * 5, 2, 2, WHITE)
    end
  end
  local on, n = cities.grid(state, site, ruin)
  v:text(x + 4, y + h - 10, string.format("GRID %d/%d   N UP", on, n), DIM)
end

return M
