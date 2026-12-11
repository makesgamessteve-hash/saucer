-- SPDX-License-Identifier: MIT
-- add-station-fauna phase F4 (first part, design.md §3.2): the creatures of a relic station, seen from the Villa.
-- Render-only like the phenomena (view/phenomena.lua): a relic's roster comes from its seed and builder civ, every
-- creature swims a slow loop through its room, and reacts to the eye only in the view: curious ones (the hall
-- leviathan, dome limpets, bale drifters) come alongside and hold at their distance, shy ones (lantern moths, trunk
-- shoals, the spire eel) part and flee from it. The poses live in sim/relicfauna.lua (pure), which also gives the
-- soft push on the saucer, the leviathan lying across a door and the limpets riding the dome.
local fauna = require("sim.fauna")
local vf = require("view.fauna")
local M = {}

local sim = require("sim.relicfauna")
M.KINDS = sim.KINDS
M.CAP = 120
M.of, M.pose, M.kinds_of = sim.of, sim.pose, sim.kinds_of

-- draw the creatures in the shown rooms, nearest first, whole or not at all under the cap -> draw calls
function M.draw(v, A, ruin, show, cam, time)
  local set = M.of(ruin)
  local list = {}
  for _, c in ipairs(set.herd) do
    if show[c.room] then
      local sp = fauna.species(c.sp)
      local pos, yaw, mode, scale = sim.pose_in(ruin, c, sp, time, cam.pos, cam.ship)
      local dx, dy, dz = pos[1] - cam.pos[1], pos[2] - cam.pos[2], pos[3] - cam.pos[3]
      list[#list + 1] = { c = { pos = pos, yaw = yaw, mode = mode, scale = scale, phase = c.phase }, sp = sp,
                          d2 = dx * dx + dy * dy + dz * dz }
    end
  end
  return vf.draw_herd(v, A, list, M.CAP, function(c, sp, lod) return M.self_lit(vf.parts(c, sp, time * 60, nil, lod)) end)
end

-- relic rooms are lit by a few dim glows, so lit bodies came out nearly black: in a relic the bodies glow softly
-- (emissive at SELF of their colour) and read as silhouettes against the dark
M.SELF = 0.6
local EMIT = { body = "glow", box = "lamp" }
function M.self_lit(parts)
  for _, q in ipairs(parts) do
    local e = EMIT[q.mesh]
    if e then
      local t = q.tint
      q.mesh, q.tint = e, { t[1] * M.SELF, t[2] * M.SELF, t[3] * M.SELF, t[4] or 1 }
    end
  end
  return parts
end

return M
