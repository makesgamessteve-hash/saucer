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

function M.water_mesh()
  if not cache.water then
    cache.water = select(1, kit.build("annex", { part = "water" }, 1))
  end
  return cache.water
end

function M.pool_floor_mesh()
  if not cache.floor then
    cache.floor = select(1, kit.build("annex", { part = "pool_floor" }, 1))
  end
  return cache.floor
end

function M.room_mesh(id, w, d, side)
  local key = string.format("room:%s:%.1f:%.1f:%s", id, w, d, side or "L")
  if not cache[key] then
    cache[key] = select(1, kit.build("annex", { part = id, w = w, d = d, side = side }, 1))
  end
  return cache[key]
end

-- a lit unit cube (A.unit is emissive, so it ignores lighting and looks flat)
function M.solid_mesh()
  if not cache.solid then
    cache.solid = saucer.mesh.build({ parts = { { kind = "box", min = { -0.5, -0.5, -0.5 },
      max = { 0.5, 0.5, 0.5 }, color = { 1, 1, 1 } } } })
  end
  return cache.solid
end

function M.water_slots()
  return {
    [1] = {
      kind = "water", reflect = 0.55, spec = 48, f0 = 0.02, ripple = 0.18, sparkle = 0.7,
      lo = { 0.02, 0.12, 0.28 }, hi = { 0.22, 0.55, 0.72 },
    },
  }
end

function M.apply_water(v, tick)
  if not v.materials then return end
  v:materials({ time = (tick or 0) / 60, slots = M.water_slots() })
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

local function parse_side(bay)
  local side, seg = annex.parse_bay(bay)
  return side, seg
end

-- a closed room with a doorway into the corridor bay mouth, not a solid wall there
local function room_shell(emit, A, host, bay, box, cols)
  local x0, z0, x1, z1 = box[1], box[2], box[3], box[4]
  local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
  local sx, sz = math.abs(x1 - x0), math.abs(z1 - z0)
  local h = cols.h or 3.1
  local wall, floor, ceil = cols.wall, cols.floor, cols.ceil
  local n = 0
  if not cols.no_floor then
    emit(M.solid_mesh(), { pos = { cx, -0.04, cz }, scale = { sx, 0.08, sz }, tint = floor })
    n = n + 1
  end
  if not cols.no_ceil then
    emit(M.solid_mesh(), { pos = { cx, h, cz }, scale = { sx, 0.10, sz }, tint = ceil })
    n = n + 1
  end
  -- far wall (away from the corridor) and the two z walls
  local side = parse_side(bay)
  local farx = side == "L" and x0 or x1
  local nearx = side == "L" and x1 or x0
  emit(M.solid_mesh(), { pos = { farx, h / 2, cz }, scale = { 0.14, h, sz }, tint = wall })
  emit(M.solid_mesh(), { pos = { cx, h / 2, z0 }, scale = { sx, h, 0.14 }, tint = wall })
  emit(M.solid_mesh(), { pos = { cx, h / 2, z1 }, scale = { sx, h, 0.14 }, tint = wall })
  n = n + 3
  -- corridor-side wall with a gap at the bay mouth
  local _, seg = annex.parse_bay(bay)
  local zc = ((seg or 1) - 1) * annex.SEG + annex.SEG / 2
  local mz0, mz1 = zc - 0.8, zc + 0.8
  local t = 0.14
  -- lintel
  emit(M.solid_mesh(), { pos = { nearx, (h + 2.4) / 2, (mz0 + mz1) / 2 },
                 scale = { t, h - 2.4, mz1 - mz0 }, tint = wall })
  n = n + 1
  -- wall slabs on either side of the mouth (if the room is longer than the mouth)
  if z0 < mz0 - 0.05 then
    emit(M.solid_mesh(), { pos = { nearx, h / 2, (z0 + mz0) / 2 },
                   scale = { t, h, mz0 - z0 }, tint = wall })
    n = n + 1
  end
  if z1 > mz1 + 0.05 then
    emit(M.solid_mesh(), { pos = { nearx, h / 2, (z1 + mz1) / 2 },
                   scale = { t, h, z1 - mz1 }, tint = wall })
    n = n + 1
  end
  return n
end

local function draw_room(v, A, host, bay, id, emit)
  emit = emit or function(mesh, opt) v:mesh(mesh, opt) end
  local box = annex.room_box(host, bay)
  if not box then return 0 end
  local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
  local sx, sz = math.abs(box[3] - box[1]), math.abs(box[4] - box[2])
  local side = parse_side(bay)
  -- room meshes are built with +x toward the far wall; yaw faces that axis
  local yaw = (side == "L") and math.pi or 0
  local n = 0
  local mesh = M.room_mesh(id, sx, sz, side)
  if mesh then
    emit(mesh, { pos = { cx, 0, cz }, yaw = yaw })
    n = n + 1
  end
  if id == "pool" then
    local vol = annex.water_volume(host, bay)
    if vol then
      local wx, wz = vol[4] - vol[1], vol[6] - vol[3]
      local wcx, wcz = (vol[1] + vol[4]) / 2, (vol[3] + vol[6]) / 2
      -- water material, no flat cyan tint: the slot's lo/hi and ripple carry the colour
      -- ghost so the water blends; otherwise the slab is an opaque pass and hides the basin
      emit(M.water_mesh(), { pos = { wcx, annex.WATER_SURFACE, wcz }, scale = { wx, 1, wz },
                             tint = { 1, 1, 1, 0.32 }, ghost = true })
      n = n + 1
    end
  elseif id == "aquarium" then
    for _, f in ipairs(annex.fish(host, bay, M._tick)) do
      local tint = f.kind == "alien" and { 0.85, 0.35, 0.95, 1 } or { 1.0, 0.55, 0.2, 1 }
      if f.kind == "fish" then tint = { 0.25, 0.8, 1.0, 1 } end
      emit(M.solid_mesh(), { pos = { f.x, f.y, f.z }, scale = { 0.50, 0.22, 0.18 }, tint = tint })
      n = n + 1
    end
  end
  return n
end

-- render(v, state, p): camera, fog, corridor, ghosts, shimmer, fitted rooms
function M.draw_interior(v, state, p, host, emit)
  local assets = require("view.assets")
  local A = assets.init()
  emit = emit or function(mesh, opt) v:mesh(mesh, opt) end
  local nseg = annex.segments(host)
  local scale = M.unfurl_scale(host, state.tick)
  local n = 0
  for i = 1, nseg do
    local left, right = side_mode(host, i, "L"), side_mode(host, i, "R")
    local mesh = M.segment_mesh(left, right)
    local z0 = (i - 1) * annex.SEG
    local sz = (i == nseg and scale < 1) and math.max(0.05, scale) or 1
    emit(mesh, { pos = { 0, 0, z0 }, scale = { 1, 1, sz } })
    n = n + 1
  end
  -- floor apron through the fold door (fills the lower opening) and a thin sill lip
  emit(M.solid_mesh(), { pos = { 0, 0.05, -1.1 }, scale = { 3.2, 0.10, 2.6 },
                         tint = { 0.45, 0.48, 0.58 } })
  emit(M.solid_mesh(), { pos = { 0, 0.12, 0.0 }, scale = { 3.2, 0.04, 0.22 },
                         tint = { 0.40, 0.55, 0.72 } })
  n = n + 2
  local endz = nseg * annex.SEG
  local pulse = 0.35 + 0.2 * sm.sin((state.tick or 0) * 0.09)
  emit(M.shimmer_mesh(), { pos = { 0, 0, endz }, ghost = true, tint = { 0.5, 0.85, 1, pulse } })
  n = n + 1
  for g = 1, M.GHOSTS do
    local fade = 0.22 * (1 - (g - 1) / M.GHOSTS)
    local mesh = M.segment_mesh("sealed", "sealed")
    emit(mesh, { pos = { 0, 0, endz + (g - 1) * annex.SEG }, ghost = true,
                 tint = { 0.55, 0.8, 1, fade } })
    n = n + 1
  end
  local keys = {}
  local prog = annex.progress(host)
  for bay, id in pairs(prog.rooms or {}) do keys[#keys + 1] = { bay = bay, id = id } end
  table.sort(keys, function(a, b) return a.bay < b.bay end)
  for _, e in ipairs(keys) do n = n + draw_room(v, A, host, e.bay, e.id, emit) end
  for _, o in ipairs(state.players or {}) do
    if o.annex_run and o.annex_run.host == host.index and o.annex_run.body and A.person then
      local b = o.annex_run.body
      -- first-person: the camera sits inside the kit person; drawing it makes a faceted vault
      local self = (p and o == p) or (p and o.index and p.index and o.index == p.index)
      if not self then
        emit(A.person, { pos = { b.pos[1], b.pos[2] or 0, b.pos[3] }, yaw = b.yaw })
        n = n + 1
      end
    end
  end
  n = n + (require("view.pets").draw_annex(v, A, host, emit, state and state.tick or 0) or 0)
  return n
end

-- lamps for the corridor and every fitted room (mode-1 lighting, like the Villa)
function M.lights(v, host, tick)
  if not v or not v.lighting then return end
  -- Villa-style room lamps: intensity ~= 1.2 * (reach * 0.4)^2, one lamp per space
  v:lighting({ ambient = { 0.14, 0.14, 0.16 }, exposure = 1.0 })
  if not v.light then return end
  v:light({ kind = "sun", dir = { 0.18, 0.92, 0.35 }, color = { 1.0, 0.96, 0.90 }, intensity = 0.12 })
  local nseg = annex.segments(host)
  for i = 1, nseg do
    v:light({ kind = "point", pos = { 0, 2.45, (i - 0.5) * annex.SEG },
              color = { 0.85, 0.92, 1.0 }, intensity = 16, range = 11, haze = 0.05 })
  end
  local prog = annex.progress(host)
  for bay, id in pairs(prog.rooms or {}) do
    local box = annex.room_box(host, bay)
    if box then
      local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
      local col = { 1.0, 0.92, 0.8 }
      if id == "greenhouse" then col = { 0.75, 1.0, 0.75 }
      elseif id == "pool" or id == "aquarium" then col = { 0.6, 0.85, 1.0 }
      elseif id == "sauna" or id == "larder" then col = { 1.0, 0.75, 0.5 }
      elseif id == "observatory" then col = { 0.6, 0.7, 1.0 }
      end
      v:light({ kind = "point", pos = { cx, 2.4, cz }, color = col, intensity = 16, range = 11, haze = 0.04 })
      -- a second lamp so the pool basin and the far-wall tanks are lit
      if id == "pool" then
        local vol = annex.water_volume(host, bay)
        if vol then
          local wcx, wcz = (vol[1] + vol[4]) / 2, (vol[3] + vol[6]) / 2
          v:light({ kind = "point", pos = { wcx, 1.6, wcz }, color = { 0.7, 0.9, 1.0 },
                    intensity = 10, range = 10, haze = 0.03 })
        end
      elseif id == "aquarium" then
        local farx = (box[1] + (box[3] - box[1]) * 0.22)
        v:light({ kind = "point", pos = { farx, 2.0, cz }, color = { 0.6, 0.85, 1.0 },
                  intensity = 8, range = 7, haze = 0.03 })
      end
    end
  end
end

function M.render(v, state, p)
  local host = annex.host_of(state, p)
  local run = p.annex_run
  if not host or not run or not run.body then return 0 end
  M._tick = state.tick
  M.apply_water(v, state.tick)
  local eye, yaw, pitch = annex.viewpoint(state, p)
  M.cam = require("view.xr").adjust(v, { pos = eye, yaw = yaw, pitch = pitch, fov = 72, near = 0.08, far = 80 })
  v:camera(M.cam)
  M.lights(v, host, state.tick)
  if annex.underwater(state, p) then
    v:fog({ color = { 0.05, 0.22, 0.36 }, density = 0.07, clear = { 0.04, 0.16, 0.28 },
            light = { 0.2, 0.45, 0.65 }, ambient = 0.35 })
  else
    -- P6-like lit corridor; room lamps stay at 16 so interiors do not blow out
    v:fog({ color = { 0.55, 0.72, 0.9 }, density = 0.02, clear = { 0.62, 0.78, 0.95 },
            light = { 0.45, 0.7, 0.95 }, ambient = 0.45 })
  end
  return M.draw_interior(v, state, p, host)
end

-- true when the stencil portal should run (not XR, not lite/off, door in view)
function M.portal_ok(v, cam, door, world)
  if not v or v.xr then return false end
  local mats = "full"
  if saucer.render and saucer.render.settings then
    local ok, settings = pcall(saucer.render.settings)
    if ok and settings and settings.materials then mats = settings.materials end
  end
  if mats ~= "full" then return false end
  if not cam or not cam.pos or not door then return false end
  local at = world({ door.at[1], door.at[2] + 1.3, door.at[3] })
  local dx, dy, dz = at[1] - cam.pos[1], at[2] - cam.pos[2], at[3] - cam.pos[3]
  local dist2 = dx * dx + dy * dy + dz * dz
  if dist2 > 14 * 14 or dist2 < 0.04 then return false end
  local yaw, pitch = cam.yaw or 0, cam.pitch or 0
  local cy, sy = sm.cos(yaw), sm.sin(yaw)
  local cp, sp = sm.cos(pitch), sm.sin(pitch)
  -- yaw 0 looks +z, matching the camera
  local fx, fy, fz = sy * cp, sp, cy * cp
  local dist = sm.sqrt(dist2)
  if (dx * fx + dy * fy + dz * fz) / dist < 0.15 then return false end
  return true
end

-- map a hull-local point into annex metres through the fold door
function M.hull_to_annex(door, lp)
  local dx, dy, dz = lp[1] - door.at[1], lp[2] - door.at[2], lp[3] - door.at[3]
  local sy, cy = sm.sin(door.yaw), sm.cos(door.yaw)
  -- through = (sin, 0, cos), right = (cos, 0, -sin)
  local through = dx * sy + dz * cy
  local right = dx * cy - dz * sy
  return { right, dy, through }
end

function M.try_portal(v, A, host, world, tick, pose, cam, state)
  local door = annex.door_of(host)
  if not door or not A or not A.unit then return false end
  if not M.portal_ok(v, cam, door, world) then return false end
  if not v.portal then return false end
  local sc = (pose and pose.scale) or 1
  local c = door.at
  local eye_h = world({ cam._hull and cam._hull[1] or 0, 0, 0 }) -- unused fallback
  -- camera in hull-local is preferred when the caller passes cam.hull
  local hull = cam.hull
  local annex_eye, annex_yaw, annex_pitch
  if hull then
    annex_eye = M.hull_to_annex(door, hull)
    annex_yaw = (cam.hull_yaw or 0) - door.yaw
    annex_pitch = cam.pitch or 0
  else
    -- approximate: look through the door from just this side
    annex_eye = { 0, 1.62, -0.6 }
    annex_yaw, annex_pitch = 0, 0
  end
  -- a close eye (or a downward pitch) makes the first metres of corridor floor
  -- fill the lower quarter of the opening like a wall. Hold the portal camera
  -- a few metres back and keep the pitch nearly level so the floor is a thin sill.
  if annex_eye[3] > -3.2 then annex_eye[3] = -3.2 end
  -- a slight upward look keeps the corridor floor a thin band at the sill, not a slab
  if annex_pitch < 0.06 then annex_pitch = 0.06 end
  if annex_pitch > 0.12 then annex_pitch = 0.12 end
  M._tick = tick
  M.apply_water(v, tick)
  -- a slab a little larger than the opening, pushed a touch into the bedroom
  -- so it covers the hole even if the jambs overdraw the lip
  -- a thin slab flush with the new wall opening (floor to lintel)
  local door_pos = world({ c[1], c[2] + 1.12, c[3] })
  v:portal({
    door = {
      mesh = A.unit,
      pos = door_pos,
      yaw = (pose and pose.yaw) or 0,
      roll = (pose and pose.roll) or 0,
      scale = { 0.08 * sc, 2.25 * sc, 0.96 * sc },
    },
    camera = { pos = annex_eye, yaw = annex_yaw, pitch = annex_pitch, fov = cam.fov or 75,
               near = 0.08, far = 80 },
    -- include a short apron on the bedroom side so the annex floor meets the sill
    plane = { 0, 0, 1, 2.6 },
  })
  -- draw the annex into the portal list (emit goes to portal_mesh; never assign on userdata)
  local n = M.draw_interior(v, state or { tick = tick, players = {} }, { annex_run = false }, host,
                            function(mesh, opt) v:portal_mesh(mesh, opt) end)
  M.last_portal = n
  return n > 0
end

-- the bedroom doorway: a stencil portal when it can run, otherwise the membrane
function M.doorway(v, A, host, world, tick, pose, cam, state)
  if state and M.try_portal(v, A, host, world, tick, pose, cam, state) then return 1, "portal" end
  return M.membrane(v, A, host, world, tick, pose), "membrane"
end

return M
