-- SPDX-License-Identifier: MIT
-- Hero meshes for the dome-home (OpenSpec add-home-among-stars): one recipe
-- per furniture `look` in home/decor.lua (centred on the origin, on the floor,
-- facing +z, sized by the piece's size and height), the garden's plants per
-- growth stage, and the small trophy that stands for a displayed find.
-- Pure functions of their inputs: the same def always gives the same mesh.
local props = require("lib.data").load("meshes/props.lua")
local kit = require("lib.meshkit")
local P = kit.part
local box, cyl = props.box, props.cyl
local M = {}

local function darker(c, f) return { c[1] * f, c[2] * f, c[3] * f } end
local WARM, DARK, STEEL, GLASS = { 1.0, 0.85, 0.55 }, { 0.16, 0.16, 0.2 }, { 0.62, 0.66, 0.72 }, { 0.55, 0.85, 1.0 }

local LOOK = {}
function LOOK.lamp(d)
  return { cyl(0, 0, 0, 0.22, 0.05, 10, DARK), cyl(0, 0.05, 0, 0.03, d.h - 0.4, 6, STEEL),
           P("cone", { c = { 0, d.h - 0.4, 0 }, r = 0.28, r1 = 0.14, h = 0.35, seg = 10, color = d.color, emissive = 0.8 }) }
end
function LOOK.blob(d)
  local w = d.size[1] / 2
  return { P("sphere", { c = { 0, 0.32, 0 }, r = w, h = 0.34, seg = 10, rings = 4, color = d.color }) }
end
function LOOK.chair(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  return { box(-w, 0, -dd, w, 0.42, dd, d.color), box(-w, 0.42, -dd, w, d.h, -dd + 0.2, darker(d.color, 0.85)),
           box(-w, 0.42, -dd, -w + 0.15, 0.65, dd, darker(d.color, 0.9)), box(w - 0.15, 0.42, -dd, w, 0.65, dd, darker(d.color, 0.9)) }
end
function LOOK.rug(d)
  return { cyl(0, 0, 0, d.size[1] / 2, 0.02, 16, d.color), cyl(0, 0.005, 0, d.size[1] / 2 - 0.25, 0.02, 16, darker(d.color, 1.3)) }
end
function LOOK.case(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  local out = { box(-w, 0, -dd, w, d.h, -dd + 0.04, d.color), box(-w, 0, -dd, -w + 0.04, d.h, dd, d.color),
                box(w - 0.04, 0, -dd, w, d.h, dd, d.color) }
  for k = 0, 4 do
    local y = k * (d.h - 0.04) / 4
    out[#out + 1] = box(-w, y, -dd, w, y + 0.04, dd, d.color)
    if k < 4 then
      for b = 0, 5 do
        local x = -w + 0.08 + b * (2 * w - 0.16) / 6
        local col = ({ { 0.7, 0.2, 0.2 }, { 0.2, 0.4, 0.7 }, { 0.8, 0.7, 0.3 }, { 0.3, 0.6, 0.35 } })[(b + k) % 4 + 1]
        out[#out + 1] = box(x, y + 0.04, -dd + 0.06, x + 0.12, y + 0.3 + (b % 2) * 0.06, dd - 0.04, col)
      end
    end
  end
  return out
end
function LOOK.tank(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  local out = { box(-w, 0, -dd, w, 0.55, dd, DARK),
                box(-w + 0.03, 0.55, -dd + 0.03, w - 0.03, d.h - 0.05, dd - 0.03, d.color, 0.5),
                box(-w, d.h - 0.05, -dd, w, d.h, dd, DARK) }
  for k = 0, 3 do
    out[#out + 1] = box(-w + 0.25 + k * 0.28, 0.75 + (k % 2) * 0.18, -0.05, -w + 0.37 + k * 0.28, 0.83 + (k % 2) * 0.18,
                        0.05, { 1.0, 0.55 + k * 0.1, 0.2 }, 0.8)
  end
  return out
end
function LOOK.scope(d)
  local out = {}
  for k = 0, 2 do
    local a = k * 2.0944
    out[#out + 1] = props.tube({ 0, 0, 0 }, { saucer.math.sin(a) * 0.3, 0, saucer.math.cos(a) * 0.3 }, 0.02, d.color, 4)
    out[#out + 1] = props.tube({ saucer.math.sin(a) * 0.3, 0, saucer.math.cos(a) * 0.3 }, { 0, 1.0, 0 }, 0.025, d.color, 6)
  end
  out[#out + 1] = props.tube({ 0, 0.95, -0.35 }, { 0, 1.45, 0.45 }, 0.09, d.color, 10)
  out[#out + 1] = props.tube({ 0, 1.42, 0.4 }, { 0, 1.5, 0.52 }, 0.1, GLASS, 10, 0.6)
  return out
end
function LOOK.hammock(d)
  local w = d.size[1] / 2
  return { props.tube({ -w, 0, 0 }, { -w, d.h, 0 }, 0.05, STEEL, 6), props.tube({ w, 0, 0 }, { w, d.h, 0 }, 0.05, STEEL, 6),
           props.bar({ -w + 0.05, d.h - 0.1, 0 }, { 0, 0.55, 0 }, 0.8, 0.04, d.color),
           props.bar({ 0, 0.55, 0 }, { w - 0.05, d.h - 0.1, 0 }, 0.8, 0.04, d.color) }
end
function LOOK.poster(d)
  local w, h = d.size[1] / 2, d.h
  return { box(-w, 0, -0.02, w, h, 0.02, d.color),
           box(-w + 0.04, 0.08, -0.025, w - 0.04, h - 0.08, -0.01, darker(d.color, 1.2)) }
end
function LOOK.hang(d)
  local r = d.size[1] / 2
  return { cyl(0, d.h - 0.08, 0, 0.03, 0.08, 8, STEEL),
           P("cone", { c = { 0, 0.1, 0 }, r = r, r1 = r * 0.4, h = d.h - 0.2, seg = 10, color = d.color, emissive = 0.7 }),
           P("sphere", { c = { 0, 0.12, 0 }, r = r * 0.35, h = 0.12, seg = 8, rings = 3, color = WARM, emissive = 1 }) }
end
function LOOK.figure(d)
  local r = d.size[1] / 2
  return { cyl(0, 0, 0, r * 1.1, 0.03, 8, DARK),
           P("sphere", { c = { 0, 0.1, 0 }, r = r * 0.7, h = 0.08, seg = 8, rings = 3, color = d.color }),
           P("cone", { c = { 0, 0.16, 0 }, r = r * 0.45, r1 = 0.01, h = d.h - 0.16, seg = 6, color = darker(d.color, 0.85) }) }
end
function LOOK.crystal(d)
  return { cyl(0, 0, 0, 0.28, 0.12, 8, DARK),
           P("cone", { c = { 0, 0.12, 0 }, r = 0.18, r1 = 0, h = d.h - 0.12, seg = 6, color = d.color, emissive = 0.9 }),
           P("cone", { c = { 0.12, 0.12, 0.05 }, r = 0.08, r1 = 0, h = 0.6, seg = 5, color = d.color, emissive = 0.9 }),
           P("cone", { c = { -0.1, 0.12, -0.08 }, r = 0.07, r1 = 0, h = 0.45, seg = 5, color = d.color, emissive = 0.9 }) }
end
function LOOK.pot(d)
  local r = d.size[1] / 2
  return {
    cyl(0, 0, 0, r * 0.72, 0.08, 10, darker(d.color, 0.7)),
    cyl(0, 0.08, 0, r * 0.85, d.h - 0.14, 12, d.color),
    cyl(0, d.h - 0.08, 0, r, 0.08, 12, darker(d.color, 1.15)),
    cyl(0, d.h - 0.1, 0, r * 0.72, 0.06, 10, { 0.28, 0.18, 0.1 }),
  }
end
function LOOK.planterbox(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  return {
    box(-w, 0, -dd, w, d.h, dd, d.color),
    box(-w + 0.06, d.h - 0.08, -dd + 0.06, w - 0.06, d.h, dd - 0.06, { 0.3, 0.2, 0.12 }),
    box(-w, d.h - 0.04, -dd, w, d.h + 0.04, -dd + 0.05, darker(d.color, 0.75)),
    box(-w, d.h - 0.04, dd - 0.05, w, d.h + 0.04, dd, darker(d.color, 0.75)),
  }
end
function LOOK.rack(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  local steel = { 0.78, 0.82, 0.86 }
  local out = {
    box(-w, 0, -dd, -w + 0.05, d.h, -dd + 0.05, steel),
    box(w - 0.05, 0, -dd, w, d.h, -dd + 0.05, steel),
    box(-w, 0, dd - 0.05, -w + 0.05, d.h, dd, steel),
    box(w - 0.05, 0, dd - 0.05, w, d.h, dd, steel),
    box(-w, 0, -dd, w, 0.06, dd, steel),
    box(-w + 0.12, d.h - 0.14, -dd, w - 0.12, d.h - 0.05, -dd + 0.07, { 0.3, 1.0, 0.45 }, 1),
  }
  for i = 0, 3 do
    local x = -w + 0.28 + i * (2 * w - 0.56) / 3
    out[#out + 1] = box(x - 0.16, 0.42, -dd + 0.05, x + 0.16, 0.5, dd - 0.05, { 0.12, 0.42, 0.5 }, 0.35)
    out[#out + 1] = box(x - 0.12, 0.5, -dd + 0.08, x + 0.12, 0.56, dd - 0.08, { 0.35, 0.95, 0.75 }, 0.85)
    out[#out + 1] = box(x - 0.015, 0.1, -0.015, x + 0.015, 0.42, 0.015, { 0.45, 0.9, 0.85 }, 0.4)
  end
  return out
end
function LOOK.growlamp(d)
  local r = d.size[1] / 2
  return {
    cyl(0, 0, 0, r, 0.06, 8, DARK),
    cyl(0, 0.06, 0, 0.04, d.h - 0.36, 6, STEEL),
    box(-r * 1.35, d.h - 0.22, -r * 0.85, r * 1.35, d.h - 0.04, r * 0.85, { 0.1, 0.12, 0.14 }),
    box(-r * 1.15, d.h - 0.28, -r * 0.65, r * 1.15, d.h - 0.2, r * 0.65, d.color, 1),
    P("sphere", { c = { 0, d.h - 0.36, 0 }, r = 0.07, h = 0.07, seg = 8, rings = 3, color = d.color, emissive = 1 }),
  }
end
function LOOK.oven(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  local body = d.color
  return {
    box(-w, 0, -dd, w, 0.12, dd, darker(body, 0.7)),
    box(-w, 0.12, -dd, w, d.h, dd, body),
    box(-w + 0.08, 0.28, dd - 0.06, w - 0.08, d.h - 0.1, dd + 0.02, { 0.2, 0.18, 0.16 }),
    box(-w + 0.16, 0.4, dd - 0.04, w - 0.16, d.h - 0.22, dd + 0.04, { 1.0, 0.55, 0.2 }, 0.9),
    box(-0.04, 0.32, dd - 0.02, 0.04, d.h - 0.28, dd + 0.06, STEEL),
  }
end
function LOOK.grill(d)
  local w, dd = d.size[1] / 2, d.size[2] / 2
  local out = {
    box(-w, 0, -dd, -w + 0.06, 0.45, -dd + 0.06, DARK),
    box(w - 0.06, 0, -dd, w, 0.45, -dd + 0.06, DARK),
    box(-w, 0, dd - 0.06, -w + 0.06, 0.45, dd, DARK),
    box(w - 0.06, 0, dd - 0.06, w, 0.45, dd, DARK),
    box(-w + 0.04, 0.28, -dd + 0.04, w - 0.04, 0.4, dd - 0.04, { 0.15, 0.08, 0.06 }),
    box(-w + 0.1, 0.32, -dd + 0.12, w - 0.1, 0.36, dd - 0.12, { 1.0, 0.35, 0.1 }, 0.7),
  }
  for i = 0, 4 do
    local z = -dd + 0.12 + i * (2 * dd - 0.24) / 4
    out[#out + 1] = box(-w + 0.06, 0.48, z, w - 0.06, 0.52, z + 0.04, STEEL)
  end
  return out
end
function LOOK.crock(d)
  local r = d.size[1] / 2
  return {
    cyl(0, 0, 0, r * 0.7, 0.08, 10, darker(d.color, 0.7)),
    cyl(0, 0.08, 0, r, d.h - 0.22, 12, d.color),
    cyl(0, d.h - 0.16, 0, r * 0.55, 0.08, 10, darker(d.color, 0.8)),
    cyl(0, d.h - 0.08, 0, r * 0.72, 0.1, 10, darker(d.color, 0.65)),
    P("sphere", { c = { 0, d.h - 0.02, 0 }, r = 0.06, h = 0.06, seg = 8, rings = 2, color = { 0.9, 0.75, 0.4 }, emissive = 0.4 }),
  }
end
function LOOK.bouquet(d)
  local c = d.color
  return {
    cyl(0, 0, 0, 0.06, 0.22, 6, { 0.35, 0.28, 0.18 }),
    P("sphere", { c = { 0, 0.32, 0 }, r = 0.1, h = 0.1, seg = 6, rings = 2, color = c, emissive = 0.25 }),
    P("sphere", { c = { 0.08, 0.38, 0.02 }, r = 0.07, h = 0.07, seg = 6, rings = 2, color = { 1, 0.8, 0.3 }, emissive = 0.3 }),
    P("sphere", { c = { -0.07, 0.36, -0.02 }, r = 0.07, h = 0.07, seg = 6, rings = 2, color = { 0.5, 0.8, 1 }, emissive = 0.3 }),
  }
end
local function band(d, y, h, col, em)
  local w = d.size[1] / 2
  return box(-w, y, -d.size[2] / 2, w, y + h, d.size[2] / 2, col, em)
end
function LOOK.curio(d)
  local c, a = d.color or { 0.7, 0.6, 0.5 }, d.accent or { 0.9, 0.8, 0.4 }
  local h, w = d.h or 0.8, (d.size and d.size[1] or 0.4) / 2
  local prim, edge = d.prim or "box", d.edge or "chamfer"
  local glow = d.glow or 0
  local out = {}
  if d.form == "plaque" or d.form == "hanging" then
    out[1] = box(-w, 0, -0.03, w, h, 0.03, c)
    local n = d.marks or 3
    for i = 0, n - 1 do
      local y = 0.08 + i * (h - 0.16) / math.max(1, n)
      out[#out + 1] = box(-w + 0.06, y, -0.04, w - 0.06, y + 0.04, -0.02, a, glow)
    end
    return out
  end
  out[1] = cyl(0, 0, 0, w * 0.95, 0.06, 8, DARK)
  if d.form == "lantern" or prim == "shard" or prim == "cyl" then
    out[#out + 1] = cyl(0, 0.06, 0, 0.04, h * 0.55, 6, a)
    out[#out + 1] = P("sphere", { c = { 0, h * 0.72, 0 }, r = w * 0.55, h = w * 0.55, seg = 8, rings = 3,
      color = c, emissive = math.max(glow, 0.45) })
  elseif prim == "sphere" or prim == "blob" or prim == "torus" then
    out[#out + 1] = P("sphere", { c = { 0, 0.22, 0 }, r = w * 0.7, h = 0.2, seg = 8, rings = 3, color = c })
    out[#out + 1] = P("sphere", { c = { 0, h * 0.62, 0 }, r = w * 0.45, h = w * 0.5, seg = 8, rings = 3, color = a, emissive = glow })
  else
    out[#out + 1] = box(-w * 0.8, 0.06, -w * 0.8, w * 0.8, h * 0.45, w * 0.8, c)
    out[#out + 1] = box(-w * 0.45, h * 0.45, -w * 0.45, w * 0.45, h, w * 0.45, a, glow)
  end
  if edge == "fluted" or edge == "round" then
    out[#out + 1] = cyl(0, h * 0.35, 0, w * 0.55, 0.05, 10, a, glow)
  elseif edge == "serrated" or edge == "hard" then
    out[#out + 1] = P("cone", { c = { w * 0.35, 0.08, 0 }, r = 0.06, r1 = 0, h = h * 0.35, seg = 4, color = a })
    out[#out + 1] = P("cone", { c = { -w * 0.35, 0.08, 0 }, r = 0.06, r1 = 0, h = h * 0.28, seg = 4, color = c })
  else
    out[#out + 1] = band(d, 0.06, 0.05, a, glow)
  end
  local n = math.min(d.sym or 1, 4)
  if n >= 2 then
    for i = 1, n do
      local ang = (i - 1) * 6.28318 / n
      local x = saucer.math.cos(ang) * w * 0.7
      local z = saucer.math.sin(ang) * w * 0.7
      out[#out + 1] = P("sphere", { c = { x, h * 0.4, z }, r = 0.04, h = 0.04, seg = 6, rings = 2, color = a, emissive = glow })
    end
  end
  return out
end
function LOOK.keepsake(d)
  local c, a = d.color or { 0.5, 0.5, 0.5 }, d.accent or { 0.8, 0.7, 0.4 }
  local h = d.h or 0.5
  if d.form == "crystal" then
    return {
      cyl(0, 0, 0, 0.16, 0.05, 6, DARK),
      P("cone", { c = { 0, 0.05, 0 }, r = 0.12, r1 = 0, h = h, seg = 5, color = c, emissive = d.glow or 0.7 }),
      P("cone", { c = { 0.08, 0.05, 0.02 }, r = 0.06, r1 = 0, h = h * 0.6, seg = 4, color = a, emissive = d.glow or 0.7 }),
    }
  elseif d.form == "frond" then
    return {
      cyl(0, 0, 0, 0.03, h * 0.7, 5, { 0.35, 0.28, 0.16 }),
      P("cone", { c = { 0.06, h * 0.35, 0 }, r = 0.1, r1 = 0.01, h = 0.16, seg = 4, color = c }),
      P("cone", { c = { -0.07, h * 0.5, 0.02 }, r = 0.09, r1 = 0.01, h = 0.14, seg = 4, color = a }),
      P("sphere", { c = { 0, h * 0.75, 0 }, r = 0.06, h = 0.06, seg = 6, rings = 2, color = c, emissive = d.glow or 0.1 }),
    }
  end
  return {
    box(-0.16, 0, -0.12, 0.14, h * 0.55, 0.12, c),
    box(-0.06, h * 0.4, -0.14, 0.16, h, 0.08, a),
    cyl(0, 0, 0, 0.18, 0.04, 7, DARK),
  }
end
M.LOOK = LOOK

function M.furniture(def)
  local f = LOOK[def.look] or function(d)
    local w, dd = d.size[1] / 2, d.size[2] / 2
    return { box(-w, 0, -dd, w, d.h, dd, d.color) }
  end
  return { parts = f(def) }
end

-- a plant at growth stage 1..4. Each `look` is a different silhouette so the
-- twelve species read apart in a row of pots. Stage 1 is the seed.
local PLANT = {}
local function stem(h, col, r)
  return cyl(0, 0, 0, r or 0.035, h, 6, { 0.22, 0.45, 0.22 })
end
local function head(x, y, z, r, h, col, em)
  return P("sphere", { c = { x, y, z }, r = r, h = h or r, seg = 8, rings = 3, color = col, emissive = em or 0.2 })
end
function PLANT.moss(_, stage, col)
  local n = stage <= 1 and 3 or (3 + stage)
  local out = {}
  for k = 0, n - 1 do
    local a = k * 1.3
    local rad = stage <= 1 and 0.07 or (0.09 + stage * 0.025)
    out[#out + 1] = head(saucer.math.cos(a) * 0.1, 0.08 + stage * 0.045, saucer.math.sin(a) * 0.08,
      rad, rad * 0.65, col, stage >= 4 and 0.95 or 0.55)
  end
  return out
end
function PLANT.vine(_, stage, col)
  local h = ({ 0.12, 0.35, 0.6, 0.85 })[stage]
  local out = { stem(h, col, 0.03) }
  for k = 1, stage + 1 do
    local y = h * k / (stage + 1)
    local s = (k % 2 == 0) and 1 or -1
    out[#out + 1] = P("cone", { c = { s * 0.02, y, 0 }, r = 0.09, r1 = 0.01, h = 0.12, seg = 5, color = { 0.3, 0.65, 0.25 } })
    if stage >= 3 then out[#out + 1] = head(s * 0.12, y + 0.08, 0, 0.06 + (stage - 3) * 0.02, 0.07, col, 0.35) end
  end
  return out
end
function PLANT.leaf(_, stage, col)
  local h = ({ 0.1, 0.28, 0.5, 0.75 })[stage]
  local out = { stem(h * 0.7, col, 0.04) }
  for k = 0, stage do
    local s = (k % 2 == 0) and 1 or -1
    out[#out + 1] = P("cone", { c = { s * 0.08, 0.08 + k * 0.12, 0 }, r = 0.16, r1 = 0.02, h = 0.08, seg = 4,
      color = k == stage and col or { 0.85, 0.28, 0.16 } })
  end
  return out
end
function PLANT.gourd(_, stage, col)
  local h = ({ 0.16, 0.28, 0.4, 0.48 })[stage]
  local r = ({ 0.07, 0.1, 0.13, 0.16 })[stage]
  return { stem(h * 0.7, col, 0.03), head(0, h * 0.55, 0, r, r * 0.75, col, stage >= 4 and 0.8 or 0.25),
           head(r * 0.7, h * 0.35, 0.02, r * 0.45, r * 0.4, darker(col, 0.85), 0.3) }
end
function PLANT.pod(_, stage, col)
  local out = { stem(0.15 + stage * 0.08, col, 0.03) }
  for k = 0, stage do
    out[#out + 1] = head((k - 1) * 0.09, 0.2 + stage * 0.06, (k % 2) * 0.05, 0.07 + stage * 0.015, 0.09, col, 0.25)
  end
  return out
end
function PLANT.cap(_, stage, col)
  local h = ({ 0.08, 0.22, 0.38, 0.55 })[stage]
  return {
    cyl(0, 0, 0, 0.04, h, 6, { 0.9, 0.86, 0.7 }),
    cyl(0, h, 0, 0.08 + stage * 0.04, 0.06 + stage * 0.02, 8, col),
    cyl(0, h + 0.02, 0, 0.05 + stage * 0.02, 0.04, 6, darker(col, 1.2)),
  }
end
function PLANT.fern(_, stage, col)
  local out = {}
  local n = 2 + stage
  for k = 0, n - 1 do
    local a = (k / n) * 6.0
    local len = 0.08 + stage * 0.08
    out[#out + 1] = P("cone", { c = { saucer.math.cos(a) * 0.04, 0.02, saucer.math.sin(a) * 0.04 },
      r = 0.02, r1 = 0.1 + stage * 0.02, h = len, seg = 4, color = col })
  end
  return out
end
function PLANT.kelp(_, stage, col)
  local h = ({ 0.15, 0.4, 0.7, 1.0 })[stage]
  local out = {}
  for k = -1, 1 do
    out[#out + 1] = box(-0.03 + k * 0.08, 0, -0.02, 0.03 + k * 0.08, h * (0.7 + k * 0.1), 0.02, col, stage >= 4 and 0.4 or 0.1)
  end
  return out
end
function PLANT.vineglow(_, stage, col)
  local h = ({ 0.12, 0.35, 0.6, 0.9 })[stage]
  local out = { stem(h, col, 0.025) }
  for k = 1, stage + 2 do
    local y = h * k / (stage + 2)
    local s = (k % 2 == 0) and 1 or -1
    out[#out + 1] = head(s * 0.1, y, 0, 0.045, 0.045, col, 0.9)
    out[#out + 1] = box(0, y - 0.04, -0.01, s * 0.1, y, 0.01, { 0.2, 0.15, 0.35 })
  end
  return out
end
function PLANT.bulb(_, stage, col)
  local h = ({ 0.1, 0.28, 0.45, 0.62 })[stage]
  local r = 0.06 + stage * 0.05
  return {
    stem(h, col, 0.03),
    head(0, h + r * 0.4, 0, r, r * 0.85, col, stage >= 3 and 0.85 or 0.3),
    cyl(0, h + r * 0.9, 0, r * 1.15, 0.02, 8, darker(col, 1.3)),
  }
end
function PLANT.crystal(_, stage, col)
  local h = ({ 0.1, 0.28, 0.48, 0.7 })[stage]
  local out = {}
  for k = 0, stage do
    local x = (k - 1) * 0.08
    out[#out + 1] = P("cone", { c = { x, 0, 0 }, r = 0.06, r1 = 0, h = h * (0.7 + (k % 2) * 0.3), seg = 5, color = col, emissive = 0.55 })
  end
  return out
end
function PLANT.puff(_, stage, col)
  local out = {}
  local n = stage + 1
  for k = 0, n - 1 do
    out[#out + 1] = head((k - n / 2) * 0.08, 0.08 + (k % 2) * 0.1 + stage * 0.04, 0,
      0.08 + stage * 0.02, 0.07, col, stage >= 4 and 0.6 or 0.2)
  end
  return out
end
function M.plant(seed, stage)
  stage = math.max(1, math.min(4, stage or 1))
  local col = seed.color or { 0.4, 0.8, 0.4 }
  local look = PLANT[seed.look] or PLANT.leaf
  local parts = look(seed, stage, col)
  if #parts == 0 then parts[1] = box(-0.05, 0, -0.05, 0.05, 0.08, 0.05, col) end
  return { parts = parts }
end

-- the trophy standing for a displayed find (tinted per category by the view)
function M.trophy()
  return { parts = {
    P("sphere", { c = { 0, 0.22, 0 }, r = 0.16, h = 0.16, seg = 8, rings = 3, color = { 1, 1, 1 }, emissive = 0.4 }),
    P("cone", { c = { 0, 0, 0 }, r = 0.12, r1 = 0.05, h = 0.1, seg = 6, color = { 0.8, 0.8, 0.85 } }),
    box(-0.03, 0.3, -0.03, 0.03, 0.5, 0.03, { 1, 1, 1 }, 0.6),
  } }
end

return M
