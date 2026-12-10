-- SPDX-License-Identifier: MIT
-- add-story-pull: a screenshot tour of the story's pull. Run from the folder that should receive shots_pull/:
--   xvfb-run -a saucer --root REPO --seed 42 --windowed --width 1280 --height 720 --script REPO/tools/shots/pull.lua
-- The beacon cone toward the Witness at Home (Reach and Region zoom), the cone toward the Heart Key after a fold to
-- the Witness's system, toward the Heart, and the Xenoarchive panel with the atlas pages and the atlas log.
local T = saucer.test
local ap = require("sim.autopilot")
local game = require("sim.game")
local beacon = require("sim.beacon")
local mystery = require("sim.mystery")
local panel = require("sim.panel")
local get = function() return T.state().players[1] end
local D = "shots_pull/"
T.wait(20)
ap.wake(T, 1, get)
ap.take_helm(T, 1, get)
local st = T.state()
local m = st.mystery
m.vault_open, m.solved, m.act = true, true, 2
local c = beacon.cells(st.seed)
print("PULL cells", c.clue2, c.clue3, c.heart, "bearing", c.bearing)
local function map(zoom, name)
  local p = get()
  panel.open(p, "map")
  p.panel.zoom = zoom
  T.wait(6)
  T.screenshot(D .. name)
  T.wait(2)
  p.panel = false
  T.wait(2)
end
map(1, "01_witness_cone_reach.png")
map(2, "02_witness_cone_region.png")
-- fold to the Witness's system: the log fills, the signal reads 5; then the Witness is found and decoded
game.enter_sector(st, c.clue2)
T.wait(10)
st = T.state()
m = st.mystery
map(1, "03_at_witness.png")
local wi = mystery.index_of(m, "witness")
m.echoes[wi].found_by = 1
mystery.decode(m, wi)
print("PULL target", beacon.target(st))
map(2, "04_heart_key_cone_region.png")
local ki = mystery.index_of(m, "heart_key")
m.echoes[ki].found_by = 1
map(2, "05_heart_cone_region.png")
-- the Xenoarchive with the atlas pages and the log
local p = get()
for _, ci in ipairs(require("sim.galaxy").sector(st.seed, c.clue2).civs) do
  p.met = p.met or {}
  p.met[require("sim.civs").get(st.seed, ci).id] = true
end
panel.open(p, "archive")
T.wait(6)
T.screenshot(D .. "06_xenoarchive_atlas.png")
T.wait(2)
print("PULL done")
