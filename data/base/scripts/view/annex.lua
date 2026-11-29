-- SPDX-License-Identifier: MIT
-- The Fold Annex as a view (add-fold-annex). The bedroom shows a shimmer
-- membrane in the fold door. Inside, the steady corridor is a repeated
-- segment mesh, two ghost segments fade into fog ahead of the last one, and
-- a fold shimmer stands at the end of what the anchors hold open.
local kit = require("lib.meshkit")
local annex = require("sim.annex")
local sm = saucer.math
local M = {}

M.GHOSTS = annex.GHOSTS
local cache = {}

function M.reset()
  for _, id in pairs(cache) do saucer.mesh.free(id) end
  cache = {}
end

-- the segment recipe (meshes/annex.lua), cached by which bays are open
function M.segment_mesh(left, right)
  local key = "seg:" .. (left or "sealed") .. ":" .. (right or "sealed")
  if not cache[key] then
    cache[key] = select(1, kit.build("annex", { part = "segment", left = left, right = right }, 1))
  end
  return cache[key]
end

function M.shimmer_mesh()
  if not cache.shimmer then
    cache.shimmer = select(1, kit.build("annex", { part = "shimmer" }, 1))
  end
  return cache.shimmer
end

function M.recipe(left, right)
  return kit.recipe("annex", { part = "segment", left = left, right = right }, 1)
end

local function side_mode(host, seg, side)
  local id = annex.room_of(host, seg .. ":" .. side)
  return id and "open" or "sealed"
end

-- how far the newest segment has unfurled, 0..1
function M.unfurl_scale(host, tick)
  local a = host and host.home and host.home.annex
  if not a or not a.unfurl or not tick then return 1 end
  local t = (tick - a.unfurl) / 90
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return t
end

-- the bedroom membrane. `world(local_pos)` maps hull-local metres into the view.
function M.membrane(v, A, host, world, tick, pose)
  local door = annex.door_of(host)
  if not door or not A or not A.unit then return 0 end
  local pulse = 0.28 + 0.12 * sm.sin((tick or 0) * 0.08)
  local c = door.at
  local sc = (pose and pose.scale) or 1
  v:mesh(A.unit, {
    pos = world({ c[1], c[2] + 1.35, c[3] }),
    yaw = (pose and pose.yaw) or 0, roll = (pose and pose.roll) or 0,
    scale = { 0.08 * sc, 2.2 * sc, 0.85 * sc },
    ghost = true, tint = { 0.45, 0.82, 1.0, pulse },
  })
  return 1
end

local function draw_room(v, A, host, bay, id)
  local box = annex.room_box(host, bay)
  if not box then return 0 end
  local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
  local sx, sz = math.abs(box[3] - box[1]), math.abs(box[4] - box[2])
  local tint = { 0.55, 0.58, 0.62, 1 }
  if id == "greenhouse" then tint = { 0.22, 0.62, 0.28, 1 }
  elseif id == "workshop" then tint = { 0.62, 0.5, 0.38, 1 }
  elseif id == "trophy" then tint = { 0.72, 0.66, 0.45, 1 } end
  v:mesh(A.unit, { pos = { cx, 0.06, cz }, scale = { sx, 0.12, sz }, tint = tint })
  v:mesh(A.unit, { pos = { box[1], 1.5, cz }, scale = { 0.16, 3.0, sz }, tint = { 0.75, 0.9, 0.78, 1 } })
  v:mesh(A.unit, { pos = { box[3], 1.5, cz }, scale = { 0.16, 3.0, sz }, tint = { 0.75, 0.9, 0.78, 1 } })
  local n = 3
  if id == "greenhouse" then
    for i = -1, 1 do
      v:mesh(A.unit, { pos = { cx + i * 2.4, 0.45, cz }, scale = { 1.8, 0.7, sz * 0.55 },
                       tint = { 0.15, 0.72, 0.22, 1 } })
      v:mesh(A.unit, { pos = { cx + i * 2.4, 1.15, cz }, scale = { 1.2, 0.7, 1.2 },
                       tint = { 0.2, 0.85, 0.28, 1 } })
      n = n + 2
    end
  elseif id == "workshop" then
    v:mesh(A.unit, { pos = { cx, 0.85, cz - 1.2 }, scale = { 3.2, 0.9, 1.1 }, tint = { 0.45, 0.38, 0.3, 1 } })
    n = n + 1
  elseif id == "trophy" then
    local shown = (annex.progress(host).trophies) or {}
    for i = 1, math.max(3, #shown) do
      local k = i - 1
      v:mesh(A.unit, { pos = { cx - 2 + (k % 5) * 1.1, 0.7, cz - 3 + math.floor(k / 5) * 1.6 },
                       scale = { 0.45, 1.1, 0.45 }, tint = { 0.86, 0.84, 0.78, 1 } })
      n = n + 1
    end
  end
  return n
end

-- render(v, state, p): camera, fog, corridor, ghosts, shimmer, fitted rooms
function M.render(v, state, p)
  local assets = require("view.assets")
  local A = assets.init()
  local host = annex.host_of(state, p)
  local run = p.annex_run
  if not host or not run or not run.body then return 0 end
  local eye, yaw, pitch = annex.viewpoint(state, p)
  M.cam = require("view.xr").adjust(v, { pos = eye, yaw = yaw, pitch = pitch, fov = 72, near = 0.08, far = 80 })
  v:camera(M.cam)
  v:fog({ color = { 0.55, 0.72, 0.9 }, density = 0.045, clear = { 0.62, 0.78, 0.95 },
          light = { 0.45, 0.7, 0.95 }, ambient = 0.72 })
  local nseg = annex.segments(host)
  local scale = M.unfurl_scale(host, state.tick)
  local n = 0
  for i = 1, nseg do
    local left, right = side_mode(host, i, "L"), side_mode(host, i, "R")
    local mesh = M.segment_mesh(left, right)
    local z0 = (i - 1) * annex.SEG
    local sz = (i == nseg and scale < 1) and math.max(0.05, scale) or 1
    v:mesh(mesh, { pos = { 0, 0, z0 }, scale = { 1, 1, sz } })
    n = n + 1
  end
  local endz = nseg * annex.SEG
  local pulse = 0.35 + 0.2 * sm.sin((state.tick or 0) * 0.09)
  v:mesh(M.shimmer_mesh(), { pos = { 0, 0, endz }, ghost = true, tint = { 0.5, 0.85, 1, pulse } })
  n = n + 1
  for g = 1, M.GHOSTS do
    local fade = 0.22 * (1 - (g - 1) / M.GHOSTS)
    local mesh = M.segment_mesh("sealed", "sealed")
    v:mesh(mesh, { pos = { 0, 0, endz + (g - 1) * annex.SEG }, ghost = true,
                   tint = { 0.55, 0.8, 1, fade } })
    n = n + 1
  end
  local keys = {}
  local prog = annex.progress(host)
  for bay, id in pairs(prog.rooms or {}) do keys[#keys + 1] = { bay = bay, id = id } end
  table.sort(keys, function(a, b) return a.bay < b.bay end)
  for _, e in ipairs(keys) do n = n + draw_room(v, A, host, e.bay, e.id) end
  for _, o in ipairs(state.players or {}) do
    if o.annex_run and o.annex_run.host == host.index and o.annex_run.body and A.person then
      local b = o.annex_run.body
      v:mesh(A.person, { pos = { b.pos[1], 0, b.pos[3] }, yaw = b.yaw })
      n = n + 1
    end
  end
  return n
end

return M
