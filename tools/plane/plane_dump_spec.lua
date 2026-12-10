-- SPDX-License-Identifier: MIT
-- add-endless-plane (Phase 0): dump a map of the plane (sim/plane.lua, sim/influence.lua) for tools/plane/plane_map.py,
-- and measure what a stub costs.
--   mkdir /tmp/p && cp tools/plane/plane_dump_spec.lua tests/lua/runner.lua /tmp/p/
--   SAUCER_PLANE_OUT=plane.txt saucer_headless --root . --test-lua /tmp/p && python3 tools/plane/plane_map.py plane.txt plane.png
-- SAUCER_PLANE_SEED (default 42), SAUCER_PLANE_R (half width in ly, default 200: a 400 ly map),
-- SAUCER_PLANE_STEP (ly per field sample, default 2).
local plane = require("sim.plane")
local influence = require("sim.influence")

local function count(fn)
  local n = 0
  debug.sethook(function() n = n + 1 end, "", 1)
  fn()
  debug.sethook()
  return n
end

describe("plane map", function()
  it("dumps", function()
    local seed = tonumber(os.getenv("SAUCER_PLANE_SEED") or "42")
    local R = tonumber(os.getenv("SAUCER_PLANE_R") or "200")
    local step = tonumber(os.getenv("SAUCER_PLANE_STEP") or "2")
    local out = io.open(os.getenv("SAUCER_PLANE_OUT") or "plane.txt", "w")
    plane.reset()
    influence.reset()
    out:write(string.format("plane %d %d %d %.6f\n", seed, R, step, plane.compass(seed)))
    for k, a in ipairs(plane.aspect_list()) do out:write(string.format("aspect %d %s %s\n", k, a.id, a.mark)) end
    -- stub cost: cold (empty caches, seats and existence included) and warm (seats cached, the reveal case)
    plane.build(seed, 1, 0)
    local cells = {}
    for k = 0, 255 do cells[#cells + 1] = { 37 + (k % 16), -21 + k // 16 } end
    plane.reset()
    influence.reset()
    local cold = count(function() for _, c in ipairs(cells) do plane.stub(seed, c[1], c[2]) end end)
    local nex = 0
    for _, c in ipairs(cells) do if plane.stub(seed, c[1], c[2]) then nex = nex + 1 end end
    plane.reset()
    local warm = count(function() for _, c in ipairs(cells) do plane.stub(seed, c[1], c[2]) end end)
    local t0 = os.clock()
    for rep = 1, 4 do
      plane.reset()
      for _, c in ipairs(cells) do plane.stub(seed, c[1], c[2]) end
    end
    local us = (os.clock() - t0) / (4 * #cells) * 1e6
    plane.reset()
    local reveal = {}
    for t = 1, 6 do
      local list
      local n = count(function() list = plane.reach_set(seed, 0, 0, plane.reach(t), plane.tune().halo) end)
      reveal[t] = { #list, n }
      plane.reset()
    end
    out:write(string.format("cost cells %d exist %d cold %.0f warm %.0f us %.1f\n", #cells, nex, cold / #cells,
      warm / #cells, us))
    for t = 1, 6 do
      out:write(string.format("reveal T%d %d %d systems %d instr\n", t, plane.reach(t), reveal[t][1], reveal[t][2]))
    end
    io.stderr:write(string.format("stub cost: %.0f VM instructions per cell cold, %.0f warm, %.1f us\n",
      cold / #cells, warm / #cells, us))
    for t = 1, 6 do
      io.stderr:write(string.format("  reveal T%d (%d ly) from Home: %d systems, %d instructions\n", t, plane.reach(t),
        reveal[t][1], reveal[t][2]))
    end
    -- seats
    local span = plane.tune().zones.province * plane.tune().cell
    local pn = R // span + 2
    for pj = -pn, pn do
      for pi = -pn, pn do
        local s = influence.seat(seed, pi, pj)
        if s then
          out:write(string.format("seat %d %d %d %s %s %.2f %.2f %.2f %.3f %d\n", pi, pj, s.civ, s.social, s.tech, s.x,
            s.y, s.r, s.s, s.cohort))
        end
      end
    end
    -- fields: aspect and zone on a grid
    for y = -R, R, step do
      for x = -R, R, step do
        local asp = plane.aspects(seed, x, y)
        local z = influence.at(seed, x, y, asp)
        out:write(string.format("f %d %d %d %.3f %.3f %d %s %d %s\n", x, y, asp.top, asp.purity, asp.s,
          z.civ[1] or 0, z.state, z.contested and 1 or 0, z.relation or "-"))
      end
    end
    -- systems
    local list = plane.reach_set(seed, 0, 0, R * 1.42)
    local reach = {}
    for _, s in ipairs(list) do
      local z = s.zone
      out:write(string.format("s %d %d %.3f %.3f %d %d %d %.3f %d %s %d %s %d %d %s %s %s %s\n", s.i, s.j, s.x, s.y,
        s.ring, s.aspect, s.aspect2, s.purity, z.civ[1] or 0, z.state, z.contested and 1 or 0, z.relation or "-",
        s.danger, s.haven and 1 or 0, s.wonder or "-", s.star, s.setting, s.name))
    end
    -- T1 connectivity from Home (breadth first over the plane, fixed order)
    local seen, queue, head = { ["0,0"] = true }, { plane.stub(seed, 0, 0) }, 1
    local lim = R * 1.42
    while head <= #queue do
      local s = queue[head]
      head = head + 1
      for _, n in ipairs((plane.reach_set(seed, s.x, s.y, plane.reach(1)))) do
        if not seen[n.key] and n.d <= lim then seen[n.key] = true; queue[#queue + 1] = n end
      end
    end
    out:write(string.format("connect T1 %d of %d\n", #queue, #list))
    io.stderr:write(string.format("T1 reachable from Home within %d ly: %d of %d systems\n", math.floor(lim), #queue, #list))
    out:close()
  end)
end)
