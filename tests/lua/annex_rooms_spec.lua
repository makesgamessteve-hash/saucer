-- SPDX-License-Identifier: MIT
-- add-annex-rooms: pool swimming, Refreshed, aquarium, observatory, larder,
-- sauna, and a docked guest using the new rooms. VERSION stays 26.
local annex = require("sim.annex")
local avatar = require("sim.avatar")
local buffs = require("sim.buffs")
local cooking = require("sim.cooking")
local game = require("sim.game")
local kitchen = require("sim.kitchen")
local layout = require("sim.layout")

local ctx = game.ctx

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  return st
end

local function on_foot(p)
  p.mode = "walk"
  p.panel = false
end

local function heard(p, text)
  for i = #p.msgs, 1, -1 do
    if p.msgs[i].text:find(text, 1, true) then return true end
  end
  return false
end

local function stick(o)
  return {
    axis = function(_, k) return o[k] or 0 end,
    held = function(_, k) return o.held == k end,
    pressed = function() return false end,
  }
end

describe("annex rooms", function()
  before_each(function() annex.reset_queue() end)

  it("aquarium, observatory, larder and sauna each cost one anchor", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    expect(game.VERSION).to_be(27)
    expect(annex.cost("aquarium")).to_be(1)
    expect(annex.cost("observatory")).to_be(1)
    expect(annex.cost("larder")).to_be(1)
    expect(annex.cost("sauna")).to_be(1)
    expect(annex.cost("pool")).to_be(2)
    annex.grant(p, 5)
    expect(annex.fit(st, p, "1:L", "aquarium", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "observatory", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "larder", ctx)).to_be(true)
    expect(annex.fit(st, p, "2:R", "sauna", ctx)).to_be(true)
    expect(annex.count(p)).to_be(0)
    expect(annex.larder_count(p)).to_be(1)
    expect(cooking.capacity(p)).to_be(cooking.BASE_CAP + cooking.LARDER_CAP)
    expect(p.credits).to_be(new_state().players[1].credits)
  end)

  it("float, dive and leave refreshed", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 2)
    expect(annex.fit(st, p, "1:L", "pool", ctx)).to_be(true)
    expect(annex.enter(st, p, ctx)).to_be(true)
    local vol, bay = annex.water_at(p, 0, 0)
    -- place the body in the water
    vol, bay = annex.water_at(p, (annex.room_box(p, "1:L")[1] + annex.room_box(p, "1:L")[3]) / 2,
                                 (annex.room_box(p, "1:L")[2] + annex.room_box(p, "1:L")[4]) / 2)
    expect(vol ~= nil).to_be(true)
    local mid_x = (vol[1] + vol[4]) / 2
    local mid_z = (vol[3] + vol[6]) / 2
    p.annex_run.body.pos = { mid_x, -0.1, mid_z }
    p.annex_run.body.yaw = 0
    p.annex_run.body.pitch = 0
    -- float: buoyancy lifts toward the float height, eyes stay above water
    annex.step(st, p, stick({}), 0.4, ctx)
    expect(p.annex_run.body.pos[2] <= 0).to_be(true)
    expect(annex.underwater(st, p)).to_be(false)
    local float_y = p.annex_run.body.pos[2]
    -- dive on look-down
    annex.step(st, p, stick({ look = -1 }), 1, ctx)
    expect(p.annex_run.body.pitch <= avatar.DIVE_PITCH).to_be(true)
    annex.step(st, p, stick({}), 1.2, ctx)
    expect(p.annex_run.body.pos[2] < float_y - 0.4).to_be(true)
    expect(annex.underwater(st, p)).to_be(true)
    -- nobody drowned; still in the Annex
    expect(p.annex_run ~= nil).to_be(true)
    -- a short swim, then walk out onto the walkway
    p.annex_run.swim_ticks = annex.REFRESH_TICKS
    p.annex_run.swam = true
    -- a point in the room but outside the water
    local box = annex.room_box(p, bay)
    p.annex_run.body.pos = { box[1] + 0.3, p.annex_run.body.pos[2], mid_z }
    annex.step(st, p, stick({}), 1 / 60, ctx)
    expect(buffs.active(st, p, "refreshed")).to_be(true)
    expect(heard(p, "You feel refreshed.")).to_be(true)
    expect(buffs.factor(st, p, "charge_regen")).to_be(1.2)
    local meal = buffs.defs().fed.stats.charge_regen
    expect(buffs.defs().refreshed.stats.charge_regen < meal).to_be(true)
  end)

  it("a short swim gives Refreshed, weaker than a meal", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 2)
    annex.fit(st, p, "1:L", "pool", ctx)
    annex.enter(st, p, ctx)
    local vol = annex.water_volume(p, "1:L")
    p.annex_run.body.pos = { (vol[1] + vol[4]) / 2, -0.2, (vol[3] + vol[6]) / 2 }
    for _ = 1, annex.REFRESH_TICKS do
      annex.step(st, p, stick({}), 1 / 60, ctx)
    end
    expect((p.annex_run.swim_ticks or 0) >= annex.REFRESH_TICKS).to_be(true)
    local box = annex.room_box(p, "1:L")
    p.annex_run.body.pos = { box[1] + 0.25, p.annex_run.body.pos[2], (vol[3] + vol[6]) / 2 }
    annex.step(st, p, stick({}), 1 / 60, ctx)
    expect(buffs.active(st, p, "refreshed")).to_be(true)
    expect(buffs.factor(st, p, "charge_regen") < buffs.defs().fed.stats.charge_regen).to_be(true)
  end)

  it("the observatory marks one lead per sector; the larder and sauna can be used", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 3)
    expect(annex.fit(st, p, "1:L", "observatory", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "larder", ctx)).to_be(true)
    annex.enter(st, p, ctx)
    p.annex_run.room = "1:L"
    local ok, site = annex.scan_lead(st, p, ctx)
    expect(ok).to_be(true)
    expect(type(site)).to_be("number")
    expect(p.leads[tostring(site)]).to_be(true)
    expect(p.obs_scan[st.sector_id or 1]).to_be(site)
    expect(annex.scan_lead(st, p, ctx)).to_be(false)
    expect(heard(p, "already marked")).to_be(true)
    p.annex_run.room = "1:R"
    kitchen.ensure(p)
    -- starter tea feeds leaf brew
    expect(annex.use_larder(st, p, ctx)).to_be(true)
    expect(cooking.busy(p, "annex:1:R") or heard(p, "cellar") or heard(p, "fermenting")).to_be(true)
    annex.grant(p, 1)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "sauna", ctx)).to_be(true)
    p.annex_run.room = "2:L"
    expect(annex.use_room(st, p, ctx)).to_be(true)
    expect(heard(p, "The steam eases the journey.")).to_be(true)
    p.annex_run.room = "1:L"
    -- aquarium use after a refit would cost an anchor; just call fish on a fake bay of the observatory is empty
    annex.grant(p, 1)
    expect(annex.fit(st, p, "2:R", "aquarium", ctx)).to_be(true)
    p.annex_run.room = "2:R"
    expect(annex.use_room(st, p, ctx)).to_be(true)
    expect(heard(p, "Fish and alien swimmers")).to_be(true)
    expect(#annex.fish(p, "2:R", 10) > 0).to_be(true)
    expect(game.VERSION).to_be(27)
  end)

  it("a guest fits the pool, swims and is refreshed", function()
    local st = new_state(2)
    local host, guest = st.players[1], st.players[2]
    on_foot(host)
    on_foot(guest)
    guest.visiting = 1
    guest.vbody = avatar.new(layout.base(), layout.base().nav.nodes.annex_door, 1.57)
    annex.grant(host, 3)
    local credits = host.credits
    expect(annex.enter(st, guest, ctx)).to_be(true)
    expect(annex.fit(st, guest, "1:L", "pool", ctx)).to_be(true)
    expect(annex.room_of(host, "1:L")).to_be("pool")
    expect(annex.count(host)).to_be(1)
    expect(host.credits).to_be(credits)
    expect(guest.home == nil or guest.home.annex == nil).to_be(true)
    local vol = annex.water_volume(host, "1:L")
    guest.annex_run.body.pos = { (vol[1] + vol[4]) / 2, -0.2, (vol[3] + vol[6]) / 2 }
    guest.annex_run.swim_ticks = annex.REFRESH_TICKS
    guest.annex_run.swam = true
    local box = annex.room_box(host, "1:L")
    guest.annex_run.body.pos = { box[1] + 0.25, -0.2, (vol[3] + vol[6]) / 2 }
    annex.step(st, guest, stick({}), 1 / 60, ctx)
    expect(buffs.active(st, guest, "refreshed")).to_be(true)
    expect(not buffs.active(st, host, "refreshed")).to_be(true)
    expect(annex.fit(st, guest, "1:R", "sauna", ctx)).to_be(true)
    expect(annex.room_of(host, "1:R")).to_be("sauna")
    expect(annex.count(host)).to_be(0)
    guest.annex_run.room = "1:R"
    expect(annex.use_room(st, guest, ctx)).to_be(true)
    expect(game.VERSION).to_be(27)
  end)

  it("fitted rooms on 5 segments have disjoint room_boxes with a gap", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(p)
    annex.grant(p, 20)
    local layout_fit = {
      { "1:L", "greenhouse" }, { "1:R", "workshop" },
      { "2:L", "trophy" },
      { "3:L", "pool" }, { "3:R", "observatory" },
      { "4:L", "aquarium" }, { "4:R", "larder" },
      { "5:L", "sauna" },
    }
    -- unfurl to 5, then fit the full set (planned depths would overlap on L)
    expect(annex.fit(st, p, "1:L", "greenhouse", ctx)).to_be(true)
    expect(annex.fit(st, p, "1:R", "workshop", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "2:L", "trophy", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "3:L", "pool", ctx)).to_be(true)
    expect(annex.fit(st, p, "3:R", "observatory", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "4:L", "aquarium", ctx)).to_be(true)
    expect(annex.fit(st, p, "4:R", "larder", ctx)).to_be(true)
    expect(annex.unfurl(st, p, ctx)).to_be(true)
    expect(annex.fit(st, p, "5:L", "sauna", ctx)).to_be(true)

    local boxes = {}
    for _, e in ipairs(layout_fit) do
      local box, room = annex.room_box(p, e[1])
      expect(box ~= nil).to_be(true)
      expect(room.id).to_be(e[2])
      -- planned x width is kept; corridor-axis depth is clamped to the bay
      local w, d = room.size[1], room.size[2]
      expect(math.abs((box[3] - box[1]) - w) < 1e-6).to_be(true)
      expect((box[4] - box[2]) <= d + 1e-6).to_be(true)
      expect(box[2] + 1e-6 >= annex.ROOM_Z0).to_be(true)
      expect(box[4] <= annex.segments(p) * annex.SEG + 1e-6).to_be(true)
      boxes[#boxes + 1] = { bay = e[1], id = e[2], box = box, side = e[1]:sub(-1) }
    end

    -- pairwise disjoint on the same side, with at least ROOM_GAP between z ranges
    for i = 1, #boxes do
      for j = i + 1, #boxes do
        local a, b = boxes[i], boxes[j]
        if a.side == b.side then
          local gap
          if a.box[4] <= b.box[2] then gap = b.box[2] - a.box[4]
          elseif b.box[4] <= a.box[2] then gap = a.box[2] - b.box[4]
          else gap = -1 end
          expect(gap + 1e-6 >= annex.ROOM_GAP).to_be(true)
        end
      end
    end

    -- a planned-depth trophy (14 m) is clamped so it no longer reaches into the pool
    local tbox = annex.room_box(p, "2:L")
    local pbox = annex.room_box(p, "3:L")
    expect(tbox[4] + annex.ROOM_GAP <= pbox[2] + 1e-6).to_be(true)
    expect(annex.room("trophy").size[2] > (tbox[4] - tbox[2]) + 0.5).to_be(true)
    -- fitting an overlapping planned size still succeeds; the box is clamped, not stacked
    expect(annex.room_of(p, "2:L")).to_be("trophy")
    expect(annex.room_of(p, "3:L")).to_be("pool")

    -- allowed / inside: no point is in two room boxes
    local function owners(x, z)
      local hit = {}
      for _, e in ipairs(boxes) do
        local box = e.box
        if x >= box[1] and x <= box[3] and z >= box[2] and z <= box[4] then
          hit[#hit + 1] = e.bay
        end
      end
      return hit
    end
    -- a dense grid over the L-side rooms and the gaps
    for x = -27, -1, 0.5 do
      for z = 0, 40, 0.25 do
        expect(#owners(x, z) <= 1).to_be(true)
      end
    end
    -- former overlap points now belong to at most one room
    expect(#owners(-14, 17) <= 1).to_be(true)
    expect(#owners(-14, 24.5) <= 1).to_be(true)
    -- a point in the pool/trophy gap is in neither room
    local mid_gap = (tbox[4] + pbox[2]) / 2
    expect(#owners(-8, mid_gap)).to_be(0)
    local ok, why = annex.allowed(p, -8, mid_gap)
    expect(ok).to_be(false)

    -- kit meshes build to the actual (clamped) boxes, under budget
    local kit = require("lib.meshkit")
    kit.violations = {}
    for _, e in ipairs(boxes) do
      local box = e.box
      local w, d = box[3] - box[1], box[4] - box[2]
      local mesh, _, stats = kit.build("annex", { part = e.id, w = w, d = d, side = e.side }, 1)
      expect(mesh ~= nil).to_be(true)
      expect(stats.over).to_be(false)
      saucer.mesh.free(mesh)
    end
    expect(#kit.violations).to_be(0)
    expect(game.VERSION).to_be(27)
  end)
end)
