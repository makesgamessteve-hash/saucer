-- SPDX-License-Identifier: MIT
-- add-pets: species close-ups, villa, helm perch, habitat, sleep/sulk, care.
--   saucer --root REPO --seed 42 --windowed --width 1280 --height 720 \
--     --script tools/shots/pets.lua --script-arg /workspace/saucer/shots_interior/p8/
local T = saucer.test
local annex = require("sim.annex")
local avatar = require("sim.avatar")
local game = require("sim.game")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")
local pets = require("sim.pets")
local hud = require("view.hud")
local sm = saucer.math

if saucer.render and saucer.render.settings then
  saucer.render.settings({ materials = "full", width = 1280, height = 720 })
end
hud.draw = function() return nil end

local freeze = false
local orig_step = pets.step
pets.step = function(...)
  if freeze then return end
  return orig_step(...)
end

local function p1() return T.state().players[1] end
local D = (T.arg and T.arg()) or "/workspace/saucer/shots_interior/p8/"
if D:sub(-1) ~= "/" then D = D .. "/" end

local function look_at(body, from, to, pitch)
  body.pos = { from[1], from[2], from[3] }
  local eye_y = (from[2] or 0) + 1.62
  local dx, dy, dz = to[1] - from[1], (to[2] or 0) - eye_y, to[3] - from[3]
  body.yaw = sm.atan2(dx, dz)
  body.pitch = pitch or sm.atan2(dy, sm.sqrt(dx * dx + dz * dz))
end

-- p8b is a fix pass: only the shots that changed (puffball, newt close-up, sulk, and
-- any group/habitat frame that still has the puffball in it).
local P8B = {
  ["02_puffball"] = true, ["07_ember_newt"] = true, ["09_villa_pets"] = true,
  ["12_habitat"] = true, ["13_habitat_play"] = true,
  ["16_sulk"] = true, ["17_feeding"] = true,
}
local function shot(name, wait)
  if D:find("p8b", 1, true) and not P8B[name] then return end
  local p = p1()
  local body = (p.annex_run and p.annex_run.body) or p.body
  saucer.log.info(string.format(
    "SHOT %s area=%s body=%.2f,%.2f,%.2f yaw=%.3f pitch=%.3f pets=%d",
    name, p.annex_run and "annex" or "villa",
    body.pos[1], body.pos[2], body.pos[3], body.yaw or 0, body.pitch or 0,
    pets.count(p)))
  T.wait(wait or 8)
  T.screenshot(D .. name .. ".png")
  T.wait(10)
  saucer.log.info("pets shot " .. name)
end

-- park every villa pet off-camera (starboard aft nook, not in frame)
local function hide_villa(p)
  for pet in pets.each(p) do
    if pet.area ~= "annex" then
      pet.x, pet.z, pet.deck, pet.perch, pet.ai = 8.5, -5.5, 1, nil, "idle"
    end
  end
end

local function place(p, species, x, z, yaw, ai, perch)
  local pet
  for q in pets.each(p) do
    if q.species == species and q.area ~= "annex" then pet = q break end
  end
  if not pet then
    pet = pets.adopt(T.state(), p, species, "shop", { deck = 1, x = x, z = z })
  end
  pet.area, pet.deck, pet.x, pet.z = "villa", 1, x, z
  pet.yaw, pet.ai, pet.perch = yaw or 3.0, ai or "idle", perch
  pet.name = pets.species(species).name
  return pet
end

local ctx = game.ctx
T.wait(4)
local p = p1()
p.mode, p.panel = "walk", false
p.ship.pos, p.ship.vel, p.ship.yaw = { 0, 40, 0 }, { 0, 0, 0 }, 0
-- open dome walk toward the helm: clear floor, good light, no TV in frame
p.body = avatar.new(layout.base(), { 0, 0.6, 2.2 }, 0)
T.wait(2)
freeze = true

-- ---------- 8 species close-ups on the dome floor ----------
-- pet at (0, 3.4); camera ~1.7 m back, slightly to the side, looking down
local close = {
  { "glow_moth", "01_glow_moth" },
  { "puffball", "02_puffball" },
  { "shell_crab", "03_shell_crab" },
  { "float_jelly", "04_float_jelly" },
  { "dust_fox", "05_dust_fox" },
  { "moss_hopper", "06_moss_hopper" },
  { "ember_newt", "07_ember_newt" },
  { "glass_wisp", "08_glass_wisp" },
}
for _, row in ipairs(close) do
  hide_villa(p)
  local spec = pets.species(row[1])
  local ty = 0.6 + (spec.y_off or 0.2)
  local from, toward, yaw
  if row[1] == "ember_newt" then
    -- side-on and close, so the long body, head, legs and tail fill the frame
    from, toward = { 0.95, -0.12, 3.10 }, { 0.0, ty + 0.04, 3.50 }
    yaw = 0  -- face +z; the camera looks across the left side
  elseif row[1] == "puffball" then
    from, toward = { 0.20, -0.15, 2.35 }, { 0.0, ty, 3.45 }
    yaw = sm.atan2(from[1] - 0.0, from[3] - 3.45)  -- face the camera
  else
    from, toward = { 0.62, -0.15, 2.55 }, { 0.0, ty, 3.45 }
    yaw = sm.atan2(from[1] - 0.0, from[3] - 3.45)
  end
  place(p, row[1], 0.0, 3.45, yaw, "idle", nil)
  look_at(p.body, from, toward, nil)
  p.mode = "walk"
  p.annex_run = nil
  shot(row[2], 8)
end

-- ---------- villa group: four distinctive pets on the open walk ----------
hide_villa(p)
-- yaw faces the camera at (0.15, 1.55)
place(p, "puffball", -0.55, 3.3, sm.atan2(0.15 - (-0.55), 1.55 - 3.3))
place(p, "glow_moth", 0.35, 3.55, sm.atan2(0.15 - 0.35, 1.55 - 3.55))
place(p, "float_jelly", 0.85, 3.15, sm.atan2(0.15 - 0.85, 1.55 - 3.15))
place(p, "dust_fox", -0.15, 2.95, sm.atan2(0.15 - (-0.15), 1.55 - 2.95))
look_at(p.body, { 0.15, 0.6, 1.55 }, { 0.1, 0.95, 3.3 }, nil)
shot("09_villa_pets", 8)

-- ---------- helm co-pilot perch ----------
hide_villa(p)
place(p, "dust_fox", 0.55, 8.85, 3.14, "perch", "helm")
place(p, "glass_wisp", -0.50, 8.70, 3.14, "perch", "helm")
-- from the stand, looking at the desk
look_at(p.body, { 0.15, 0.6, 6.55 }, { 0.45, 1.12, 8.85 }, nil)
shot("10_helm_perch", 8)
-- from starboard, close enough to read the fox
look_at(p.body, { 1.55, 0.6, 7.55 }, { 0.50, 1.10, 8.80 }, nil)
shot("11_helm_perch_side", 8)

-- ---------- habitat ----------
freeze = false
if not p.annex_run then annex.enter(T.state(), p, ctx) end
p = p1()
local host = annex.host_of(T.state(), p)
if host and host.home and host.home.annex then host.home.annex.unfurl = nil end
annex.grant(p, 2)
assert(annex.fit(T.state(), p, "1:L", "habitat", ctx), "fit habitat")
T.wait(2)
freeze = true
p = p1()
local box = annex.room_box(p, "1:L")
local cx, cz = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
saucer.log.info(string.format("habitat box=%.2f,%.2f,%.2f,%.2f cx,cz=%.2f,%.2f",
  box[1], box[2], box[3], box[4], cx, cz))

local function annex_pet(id, ax, az, yaw, ai)
  local pet = pets.adopt(T.state(), p, id, "shop", { area = "annex", ax = ax, az = az })
  pet.area, pet.ax, pet.az, pet.ayaw, pet.ai = "annex", ax, az, yaw or 0, ai or "idle"
  return pet
end
-- Mesh is at (cx,cz) with yaw=pi on the L side, so world = (cx-lx, cz-lz).
-- Nests (local): (-0.90,-2.37), (1.50,-2.10), (-0.30,2.22), alcove (4.85,0)
-- Frame posts around local (±0.85, 0.15) → world (~-6.75, 3.87) and (~-8.45, 3.87)
local nest3 = { cx - (-0.30), cz - (2.22) }  -- window-side nest, world ~(-7.30, 1.80)
local nest1 = { cx - (-0.90), cz - (-2.37) } -- far-z nest, world ~(-6.70, 6.39)
local function annex_sleep(id, ax, az, yaw)
  local pet = annex_pet(id, ax, az, yaw, "sleep")
  pet.ay = 0.22
  return pet
end
annex_sleep("moss_hopper", nest3[1], nest3[2], 0.8)
annex_sleep("puffball", nest1[1], nest1[2], 2.05)
annex_pet("ember_newt", cx - 0.15, cz - 0.35 * 3.825, -0.5, "wander") -- near the log
annex_pet("float_jelly", cx + 0.9, cz + 0.2, 1.1, "idle")
annex_pet("glow_moth", cx + 1.4, cz - 0.4, -0.7, "idle")

-- 12: from the door, whole den (nests, frame, living wall, window)
look_at(p.annex_run.body, { box[3] - 1.35, 0, cz - 0.15 }, { box[1] + 2.2, 1.05, cz + 0.15 }, nil)
p.annex_run.room = "1:L"
shot("12_habitat", 8)

-- 13: play frame, slightly off-axis so posts don't fill the lens
look_at(p.annex_run.body, { box[3] - 2.6, 0, cz + 2.3 }, { cx + 0.1, 1.15, cz + 0.2 }, nil)
p.annex_run.room = "1:L"
shot("13_habitat_play", 8)

-- 14: window-side nest from the open aisle (stay clear of the frame at ~(-7.6, 4.0))
look_at(p.annex_run.body, { -5.05, 0, 3.15 }, { nest3[1], 0.28, nest3[2] }, nil)
p.annex_run.room = "1:L"
shot("14_habitat_nests", 8)

-- 15: sleep — close on the hopper in that nest
look_at(p.annex_run.body, { -5.55, 0, 2.85 }, { nest3[1], 0.32, nest3[2] }, nil)
p.annex_run.room = "1:L"
shot("15_habitat_sleep", 8)

-- ---------- back to the villa: sulk / feed / play ----------
annex.exit(T.state(), p, ctx)
p = p1()
p.mode, p.panel = "walk", false
p.body = avatar.new(layout.of(p), { 0, 0.6, 2.2 }, 0)
kitchen.ensure(p)
p.pantry.pet_crumbs = 2

-- 16: sulk/hide — moth tucked against the living-room armchair
-- armchair box is (-5.6, 2.7, -4.4, 3.9), front face at x=-4.4, z from 2.7
-- sit on the floor at the front corner, not on the seat
hide_villa(p)
-- tight against the front +x corner of the seat
local mx, mz = -4.22, 2.58
-- yaw ~0.8 is a side-on to the camera, so the drooped wings read
place(p, "glow_moth", mx, mz, 0.80, "hide", nil)
-- floor is 0.6; body y -0.55 puts the eye at 1.07, ~0.65 m from the moth
look_at(p.body, { -3.62, -0.55, 2.05 }, { -4.20, 0.78, 2.58 }, nil)
shot("16_sulk", 8)

-- 17: feeding close-up of the puffball (no feed animation; this is the pet in reach)
hide_villa(p)
local fy, fz = 0.20, 2.30
place(p, "puffball", 0.0, 3.35, sm.atan2(fy - 0.0, fz - 3.35), "follow", nil)
look_at(p.body, { fy, -0.15, fz }, { 0.0, 0.84, 3.35 }, nil)
shot("17_feeding", 8)

-- 18: play — crab and hopper mid-stride in the open
hide_villa(p)
place(p, "shell_crab", -0.35, 3.25, 1.8, "follow", nil)
place(p, "moss_hopper", 0.45, 3.4, -2.5, "wander", nil)
look_at(p.body, { 0.25, -0.15, 2.15 }, { 0.05, 0.78, 3.32 }, nil)
shot("18_play", 8)

saucer.log.info("pets shots done")
T.assert(true, "pets shots finished")
