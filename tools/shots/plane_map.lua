-- SPDX-License-Identifier: MIT
-- plane-under-the-game: a short play check and screenshot tour of the star map. Run from the folder that
-- should receive shots_plane/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/plane_map.lua
-- Opens the map at Home, pans the cursor to the nearest plane system, folds there through the panel row
-- (generated on the first jump), then shows the newly revealed frontier at both zooms. A shot is written on the
-- frame after T.screenshot, so each one is followed by a short wait before the scene changes.
local T = saucer.test
local ap = require("sim.autopilot")
local atlas = require("sim.atlas")
local galaxy = require("sim.galaxy")
local panel = require("sim.panel")
local get = function() return T.state().players[1] end
local D = "shots_plane/"
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st, p = T.state(), get()
print("PLAY start sector", st.sector_id, "revealed", atlas.count(st.atlas.rev), "plane_hash", st.plane_hash)
panel.open(p, "map")
T.wait(3)
T.screenshot(D .. "01_home_reach.png")
T.wait(2) -- the shot is taken on the next frame
-- pan: put the cursor on the nearest plane system
local rows, k = panel.rows(st, p), nil
for i, r in ipairs(rows) do
  if r.sector and galaxy.sector(st.seed, r.sector).plane and r.enabled then k = i break end
end
assert(k, "no plane system in reach")
local to = rows[k].sector
p.panel.sel = k
T.wait(3)
T.screenshot(D .. "02_cursor_panned.png")
T.wait(2) -- the shot is taken on the next frame
local before = atlas.count(st.atlas.rev)
rows[k].act(st, p)
print("PLAY proposed", to, galaxy.sector(st.seed, to).name, string.format("%.1f ly", galaxy.distance(st.seed, 1, to)))
for _ = 1, 900 do
  T.wait(1)
  if st.sector_id == to and not st.jump then break end
end
st = T.state()
print("PLAY arrived", st.sector_id, "sites", #st.sector.sites, "revealed", before, "->", atlas.count(st.atlas.rev),
  "visited", tostring(atlas.visited(st, galaxy.sector(st.seed, to))))
for _, m in ipairs(get().msgs or {}) do if m.text:find("Star map", 1, true) then print("PLAY msg", m.text) end end
T.wait(30)
p = get()
panel.open(p, "map")
T.wait(3)
T.screenshot(D .. "03_arrived_reach.png")
T.wait(2) -- the shot is taken on the next frame
p.panel.zoom = 2
T.wait(3)
T.screenshot(D .. "04_arrived_region.png")
T.wait(2) -- the shot is taken on the next frame
print("PLAY done")
