-- SPDX-License-Identifier: MIT
-- add-annex-rooms: corridor stub, P6 rooms, P7 rooms, bedroom portal.
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720 \
--     --script tools/shots/annex_rooms.lua --script-arg /workspace/saucer/shots_interior/p7fix5/
local T = saucer.test
local annex = require("sim.annex")
local avatar = require("sim.avatar")
local game = require("sim.game")
local layout = require("sim.layout")
local av = require("view.annex")
local hud = require("view.hud")
local sm = saucer.math

if saucer.render and saucer.render.settings then
  saucer.render.settings({ materials = "full", width = 1280, height = 720 })
end
hud.draw = function() return nil end

local freeze = false
local orig_step = annex.step
annex.step = function(...)
  if freeze then return end
  return orig_step(...)
end

local function p1() return T.state().players[1] end
local D = (T.arg and T.arg()) or "/workspace/saucer/shots_interior/p7fix5/"
if D:sub(-1) ~= "/" then D = D .. "/" end

local function mid(box) return (box[1] + box[3]) / 2, (box[2] + box[4]) / 2 end

-- room-local to world after the view's yaw (π for L, 0 for R)
local function world_of(box, side, lx, ly, lz)
  local cx, cz = mid(box)
  if side == "L" then return cx - lx, ly, cz - lz end
  return cx + lx, ly, cz + lz
end

local function log_frustum(label, body, pts)
  local eye = { body.pos[1], body.pos[2] + annex.EYE, body.pos[3] }
  local yaw, pitch = body.yaw or 0, body.pitch or 0
  local sy, cy = sm.sin(yaw), sm.cos(yaw)
  local sp, cp = sm.sin(pitch), sm.cos(pitch)
  local fx, fy, fz = sy * cp, sp, cy * cp
  for i, p in ipairs(pts) do
    local dx, dy, dz = p[1] - eye[1], p[2] - eye[2], p[3] - eye[3]
    local dist = sm.sqrt(dx * dx + dy * dy + dz * dz)
    local fwd = 0
    if dist > 0.001 then fwd = (dx * fx + dy * fy + dz * fz) / dist end
    -- sandbox has no acos; a forward dot > 0.64 is inside a ~50 degree cone
    saucer.log.info(string.format(
      "  %s %s dist=%.2f fwd=%.3f in_cone=%s",
      label, p.name or tostring(i), dist, fwd, tostring(fwd > 0.64)))
  end
end

local function look_at(body, from, to, pitch)
  body.pos = { from[1], from[2], from[3] }
  local dx, dy, dz = to[1] - from[1], (to[2] or 0) - (from[2] + annex.EYE), to[3] - from[3]
  body.yaw = sm.atan2(dx, dz)
  body.pitch = pitch or sm.atan2(dy, sm.sqrt(dx * dx + dz * dz))
end

local function log_pose(name, p)
  local b = p.annex_run and p.annex_run.body
  local host = annex.host_of(T.state(), p)
  local scale = av.unfurl_scale(host, T.state().tick)
  local nseg = host and annex.segments(host) or 0
  if b then
    local eye = { b.pos[1], b.pos[2] + annex.EYE, b.pos[3] }
    saucer.log.info(string.format(
      "SHOT %s body=%.2f,%.2f,%.2f eye=%.2f,%.2f,%.2f yaw=%.3f pitch=%.3f nseg=%d scale=%.3f unfurl=%s underwater=%s",
      name, b.pos[1], b.pos[2], b.pos[3], eye[1], eye[2], eye[3], b.yaw, b.pitch or 0,
      nseg, scale, tostring(host and host.home and host.home.annex and host.home.annex.unfurl),
      tostring(annex.underwater(T.state(), p))))
  else
    local body = p.body
    saucer.log.info(string.format("SHOT %s hull body=%.2f,%.2f,%.2f yaw=%.3f pitch=%.3f last_portal=%s",
      name, body.pos[1], body.pos[2], body.pos[3], body.yaw or 0, body.pitch or 0,
      tostring(av.last_portal)))
  end
end

local function shot(name, wait)
  log_pose(name, p1())
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  T.wait(12)
  saucer.log.info("annex rooms shot " .. name .. " last_portal=" .. tostring(av.last_portal))
end

local ctx = game.ctx
T.wait(4)
local p = p1()
p.mode, p.panel = "walk", false
p.ship.pos, p.ship.vel, p.ship.yaw = { 0, 40, 0 }, { 0, 0, 0 }, 0
p.body = avatar.new(layout.base(), { 5.2, -3.0, 2.2 }, 1.2)
T.wait(2)

annex.enter(T.state(), p, ctx)
p = p1()
-- force the first segment fully unfurled (enter does not set unfurl; be explicit)
local host = annex.host_of(T.state(), p)
if host and host.home and host.home.annex then host.home.annex.unfurl = nil end
freeze = true

-- 11 empty stub: look down the kit corridor at the shimmer
p.annex_run.body.pos = { 0, 0, 1.3 }
p.annex_run.body.yaw = 0
p.annex_run.body.pitch = -0.12
shot("11_corridor_stub", 8)

freeze = false
annex.grant(p, 20)
assert(annex.fit(T.state(), p, "1:L", "greenhouse", ctx), "fit greenhouse")
assert(annex.fit(T.state(), p, "1:R", "workshop", ctx), "fit workshop")
assert(annex.unfurl(T.state(), p, ctx), "unfurl 2")
assert(annex.fit(T.state(), p, "2:L", "trophy", ctx), "fit trophy")
assert(annex.unfurl(T.state(), p, ctx), "unfurl 3")
assert(annex.fit(T.state(), p, "3:L", "pool", ctx), "fit pool")
assert(annex.fit(T.state(), p, "3:R", "observatory", ctx), "fit observatory")
assert(annex.unfurl(T.state(), p, ctx), "unfurl 4")
assert(annex.fit(T.state(), p, "4:L", "aquarium", ctx), "fit aquarium")
assert(annex.fit(T.state(), p, "4:R", "larder", ctx), "fit larder")
assert(annex.unfurl(T.state(), p, ctx), "unfurl 5")
assert(annex.fit(T.state(), p, "5:L", "sauna", ctx), "fit sauna")
T.wait(100) -- let the last unfurl finish (90 ticks)
freeze = true
p = p1()
host = annex.host_of(T.state(), p)
if host and host.home and host.home.annex then host.home.annex.unfurl = nil end

for _, bay in ipairs({ "1:L", "1:R", "2:L", "2:R", "3:L", "3:R", "4:L", "4:R", "5:L", "5:R" }) do
  local box, room = annex.room_box(p, bay)
  if box and room then
    saucer.log.info(string.format(
      "room_box %s %s x=%.2f..%.2f z=%.2f..%.2f w=%.2f d=%.2f planned_d=%.2f",
      bay, room.id, box[1], box[3], box[2], box[4],
      box[3] - box[1], box[4] - box[2], room.size[2]))
  else
    saucer.log.info("room_box " .. bay .. " empty")
  end
end
local kit = require("lib.meshkit")
kit.violations = {}
for _, bay in ipairs({ "1:L", "1:R", "2:L", "3:L", "3:R", "4:L", "4:R", "5:L" }) do
  local box, room = annex.room_box(p, bay)
  local side = select(1, annex.parse_bay(bay))
  local w, d = box[3] - box[1], box[4] - box[2]
  local mesh, _, stats = kit.build("annex", { part = room.id, w = w, d = d, side = side }, 1)
  saucer.log.info(string.format("kit %s %s w=%.2f d=%.2f over=%s nviol=%d",
    bay, room.id, w, d, tostring(stats and stats.over), #(kit.violations or {})))
  if mesh then saucer.mesh.free(mesh) end
end
saucer.log.info("kit.violations=" .. tostring(#(kit.violations or {})))

local function from_door(bay, inset)
  local box = annex.room_box(p, bay)
  local cx, cz = mid(box)
  local side = select(1, annex.parse_bay(bay))
  inset = inset or 1.8
  local doorx = (side == "L") and (box[3] - inset) or (box[1] + inset)
  local aimx = (side == "L") and (box[1] + 1.2) or (box[3] - 1.2)
  return box, cx, cz, doorx, aimx, side
end

-- corridor after the five rooms are fitted, from the stub looking +z
p.annex_run.body.pos = { 0, 0, 1.3 }
p.annex_run.body.yaw = 0
p.annex_run.body.pitch = -0.12
p.annex_run.room = nil
shot("11_corridor_fitted", 8)

-- 08 greenhouse: from the -z aisle looking across the beds, not down a row of plants
local box, cx, cz, doorx, aimx, side = from_door("1:L", 1.8)
look_at(p.annex_run.body, { cx + 1.4, 0, box[2] + 1.25 }, { box[1] + 1.6, 1.15, cz + 1.2 }, -0.14)
p.annex_run.room = "1:L"
shot("08_greenhouse", 8)

-- 09 workshop: from the door, looking at the bench
box, cx, cz, doorx, aimx = from_door("1:R", 1.8)
look_at(p.annex_run.body, { doorx, 0, cz }, { aimx, 1.05, cz }, -0.14)
p.annex_run.room = "1:R"
shot("09_workshop", 8)

-- 10 trophy hall: down the runner at the plinths
box, cx, cz, doorx, aimx = from_door("2:L", 1.8)
look_at(p.annex_run.body, { doorx, 0, cz }, { aimx, 1.05, cz }, -0.14)
p.annex_run.room = "2:L"
shot("10_trophy", 8)

-- 01 pool: stand on the corner of the deck (corridor-end + long wall), look diagonally
-- across the water so near deck, basin, lane, ladder and far bench are all in frame
local vol = annex.water_volume(p, "3:L")
local wcx, wcz = (vol[1] + vol[4]) / 2, (vol[3] + vol[6]) / 2
local boxp = annex.room_box(p, "3:L")
local sidep = select(1, annex.parse_bay("3:L"))
-- pool recipe: hw=12.5, hd=6, walk=1.1; ladder at corridor end, bench on the far deck
local lx, ly, lz = world_of(boxp, sidep, -12.5 + 1.1 + 0.16, 0.60, 0)
local bx, by, bz = world_of(boxp, sidep, 12.5 - 0.55, 0.35, 0)
-- the pool is 12 m along z and sits between a 14 m trophy and a 10 m aquarium
-- (bays are 8 m apart), so z>=23 overlaps the aquarium tanks. Stand on the
-- corridor-end deck in the unique band (z ~ 20-22) and look along the long axis.
local from = { boxp[3] - 0.35, 0, wcz + 1.45 }
local aim = { bx, -0.6, bz }
local in_water = (from[1] >= vol[1] and from[1] <= vol[4] and from[3] >= vol[3] and from[3] <= vol[6])
saucer.log.info(string.format(
  "pool vol=%.2f,%.2f,%.2f .. %.2f,%.2f,%.2f from=%.2f,0,%.2f aim=%.2f,%.2f,%.2f in_water=%s",
  vol[1], vol[2], vol[3], vol[4], vol[5], vol[6], from[1], from[3], aim[1], aim[2], aim[3], tostring(in_water)))
saucer.log.info(string.format(
  "pool ladder=%.2f,%.2f,%.2f bench=%.2f,%.2f,%.2f (after L yaw π) wcx,wcz=%.2f,%.2f",
  lx, ly, lz, bx, by, bz, wcx, wcz))
look_at(p.annex_run.body, from, aim, -0.18)
p.annex_run.room = "3:L"
log_frustum("pool", p.annex_run.body, {
  { name = "ladder", lx, ly, lz }, { name = "bench", bx, by, bz },
  { name = "lane_mid", wcx, -2.6, wcz }, { name = "near_deck", from[1] - 0.4, 0.1, from[3] - 0.4 },
})
shot("01_pool", 8)

-- extra: from the corridor-end deck, look along the long axis at the bench
local from2 = { boxp[3] - 0.50, 0, wcz + 1.35 }
local aim2 = { bx, -0.4, bz }
local in2 = (from2[1] >= vol[1] and from2[1] <= vol[4] and from2[3] >= vol[3] and from2[3] <= vol[6])
saucer.log.info(string.format("pool_long from=%.2f,0,%.2f aim=%.2f,%.2f,%.2f in_water=%s",
  from2[1], from2[3], aim2[1], aim2[2], aim2[3], tostring(in2)))
look_at(p.annex_run.body, from2, aim2, -0.16)
p.annex_run.room = "3:L"
shot("01_pool_long", 8)

-- former overlap: from the corridor-end deck, look at the short walls that
-- now close the pool off from the trophy (2:L) and the aquarium (4:L)
look_at(p.annex_run.body, { boxp[3] - 0.45, 0, boxp[2] + 2.2 }, { wcx, 0.9, boxp[2] }, -0.12)
p.annex_run.room = "3:L"
saucer.log.info(string.format("wall trophy-side from=%.2f,0,%.2f wall_z=%.2f", boxp[3] - 0.45, boxp[2] + 2.2, boxp[2]))
shot("12_pool_trophy_wall", 8)
look_at(p.annex_run.body, { boxp[3] - 0.45, 0, boxp[4] - 2.2 }, { wcx, 0.9, boxp[4] }, -0.12)
p.annex_run.room = "3:L"
saucer.log.info(string.format("wall aquarium-side from=%.2f,0,%.2f wall_z=%.2f", boxp[3] - 0.45, boxp[4] - 2.2, boxp[4]))
shot("13_pool_aquarium_wall", 8)

-- 02 dive: camera mid-depth inside the basin (body.y = cam_y - EYE)
local cam_y = (annex.WATER_FLOOR + annex.WATER_SURFACE) * 0.5
local body_y = cam_y - annex.EYE
look_at(p.annex_run.body, { wcx, body_y, wcz },
        { wcx - 2.8, annex.WATER_SURFACE + 0.2, wcz - 1.2 }, 0.35)
p.annex_run.room = "3:L"
local vx, vz = p.annex_run.body.pos[1], p.annex_run.body.pos[3]
local inside = vol and vx >= vol[1] and vx <= vol[4] and vz >= vol[3] and vz <= vol[6]
saucer.log.info(string.format("dive cam_y=%.2f body_y=%.2f inside_vol=%s underwater=%s",
  cam_y, body_y, tostring(inside), tostring(annex.underwater(T.state(), p))))
shot("02_dive", 8)

-- 03 observatory: tube in the lower frame, open dome and stars above
box, cx, cz, doorx, aimx, side = from_door("3:R", 1.8)
look_at(p.annex_run.body, { box[1] + 2.8, 0, cz - 1.1 }, { cx + 1.0, 3.4, cz }, 0.48)
p.annex_run.room = "3:R"
shot("03_observatory", 8)

-- 05 aquarium: stand a few metres back from the far-wall tanks and look at them
box, cx, cz, doorx, aimx, side = from_door("4:L", 1.8)
-- tank fronts sit ~2.6 m off the far wall; stand ~4.5 m in front of that face
local tank_front = (side == "L") and (box[1] + 2.6) or (box[3] - 2.6)
local tank_back = (side == "L") and (box[1] + 0.3) or (box[3] - 0.3)
local from_aq = { box[1] + 8.0, 0, cz - 0.6 }
local aim_aq = { box[1] + 1.6, 1.05, cz + 0.2 }
look_at(p.annex_run.body, from_aq, aim_aq, -0.12)
local fish = annex.fish(p, "4:L", T.state().tick)
saucer.log.info(string.format(
  "aquarium box=%.2f,%.2f,%.2f,%.2f from=%.2f,0,%.2f aim=%.2f,%.2f,%.2f tank_front=%.2f tank_back=%.2f nfish=%d",
  box[1], box[2], box[3], box[4], from_aq[1], from_aq[3], aim_aq[1], aim_aq[2], aim_aq[3],
  tank_front, tank_back, #fish))
local pts = {}
for i, f in ipairs(fish) do
  local behind = (side == "L") and (f.x < tank_back) or (side ~= "L" and f.x > tank_back)
  local in_front_of_back = not behind
  saucer.log.info(string.format("  fish %d %s %.2f,%.2f,%.2f in_front_of_back=%s",
    i, f.kind, f.x, f.y, f.z, tostring(in_front_of_back)))
  pts[#pts + 1] = { name = "fish" .. i, f.x, f.y, f.z }
end
-- the side (+z local) tank centre, after L yaw
local sx, sy, sz = world_of(box, side, 0.1, 1.0, (box[4] - box[2]) / 2 - 1.25)
pts[#pts + 1] = { name = "side_tank", sx, sy, sz }
saucer.log.info(string.format("  side_tank=%.2f,%.2f,%.2f", sx, sy, sz))
log_frustum("aquarium", p.annex_run.body, pts)
p.annex_run.room = "4:L"
shot("05_aquarium", 8)

-- 06 larder: shelves now face the door; a slight side angle shows fronts and contents
box, cx, cz, doorx, aimx = from_door("4:R", 2.2)
look_at(p.annex_run.body, { doorx, 0, cz + 0.8 }, { aimx, 1.15, cz - 0.2 }, -0.08)
p.annex_run.room = "4:R"
shot("06_larder", 8)

-- 07 sauna: benches and heater
box, cx, cz, doorx, aimx = from_door("5:L", 1.8)
look_at(p.annex_run.body, { doorx, 0, cz }, { aimx, 0.85, cz }, -0.12)
p.annex_run.room = "5:L"
shot("07_sauna", 8)

-- 04 portal: from the bedroom, looking through the punched fold door
freeze = false
annex.exit(T.state(), p, ctx)
p = p1()
p.mode, p.panel = "walk", false
local door = layout.base().annex_door
-- stand a little further back and look level at mid-door so the floor is a thin sill, not a slab
local from = { 6.05, -3.0, 2.70 }
p.body = avatar.new(layout.base(), from, 1.2)
local eye_y = from[2] + layout.base().eye
local dx, dy, dz = door.at[1] - from[1], (door.at[2] + 1.50) - eye_y, door.at[3] - from[3]
p.body.yaw = sm.atan2(dx, dz)
p.body.pitch = sm.atan2(dy, sm.sqrt(dx * dx + dz * dz))
shot("04_portal", 8)
T.assert(true, "annex rooms shots written")
