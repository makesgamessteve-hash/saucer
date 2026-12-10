-- SPDX-License-Identifier: MIT
-- add-room-plans: presets, room swaps, finishes, reachability, guest apply.
-- A game that never accepts a plan keeps the shared base layout and no p.home.
local game = require("sim.game")
local layout = require("sim.layout")
local plans = require("sim.plans")
local avatar = require("sim.avatar")
local walkgrid = require("sim.walkgrid")
local homeedit = require("sim.homeedit")
local decor = require("sim.decor")
local assets = require("view.assets")

local function new_state(n)
  local st = {}
  game.init(st, { seed = 42, players = n or 1 })
  return st
end

local function on_foot(st)
  for _, p in ipairs(st.players) do
    p.mode, p.panel = "walk", false
  end
end

local function said(p, s)
  for _, m in ipairs(p.msgs or {}) do
    if m.text:find(s, 1, true) then return true end
  end
  return false
end

local function divider(L)
  for _, f in ipairs(L.furniture) do
    if f.deck == 2 and f.kind == "wall" and f.box and not f.plan then
      local w, d = f.box[3] - f.box[1], f.box[4] - f.box[2]
      if w < 0.4 and d > 4 then return f end
    end
  end
  return nil
end

local function count_tag(L, tag)
  local n = 0
  for _, f in ipairs(L.furniture) do
    if f.plan == tag then n = n + 1 end
  end
  return n
end

local function centre(f)
  local b = f.box
  return (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
end

local function near(a, b)
  return math.abs(a - b) < 1e-6
end

describe("room plan data", function()
  it("offers partition shifts, a swap pair and material slots", function()
    local cat = plans.data()
    expect(plans.preset("lower", "shift_port").shift).to_be(-1.5)
    expect(plans.preset("lower", "sealed").offer).to_be(false)
    expect(plans.preset("dome", "walled").walls).to_be_truthy()
    expect(plans.preset("dome", "missing")).to_be(nil)
    expect(plans.swap_pair("Bedroom", "Bathroom")).to_be(true)
    expect(plans.swap_pair("Kitchen", "Living room")).to_be(false)
    expect(plans.room_ok("Bedroom")).to_be(true)
    expect(plans.room_ok("Stairs")).to_be(false)
    expect(plans.finish_def("floor", "coral").lib).to_be("coral")
    expect(plans.finish_def("nope", "coral")).to_be(nil)
    expect(plans.finish_def("floor", nil)).to_be(nil)
    local coral = plans.color_of(plans.finish_def("floor", "coral"))
    expect(coral[1] > 0.9).to_be(true)
    expect(plans.color_of(nil)[1]).to_be(0.8)
    expect(plans.color_of({ color = { 0.2, 0.3, 0.4 } })[2]).to_be(0.3)
    expect(plans.color_of({ lib = "not-a-material" })[1]).to_be(0.8)
    expect(cat.rooms[1]).to_be("Helm")
    expect(game.VERSION).to_be(27)
  end)
end)

describe("layout.of with no plan", function()
  it("returns the base table and does not create p.home", function()
    local st = new_state()
    local p = st.players[1]
    expect(layout.of(p)).to_be(layout.base())
    expect(layout.plan_rev(p)).to_be(0)
    expect(layout.view_key(p)).to_be(nil)
    expect(p.home).to_be(nil)
    plans.resolve(st, game.ctx)
    for _ = 1, 3 do
      game.step(st, { saucer.input.command({}) }, 1 / 60)
    end
    expect(p.home).to_be(nil)
    expect(layout.of(p)).to_be(layout.base())
  end)

  it("refuses a plan while the player is still waking", function()
    local st = new_state()
    local p = st.players[1]
    expect(p.mode).to_be("wake")
    local ok = plans.apply(st, p, { lower = "shift_port" }, game.ctx)
    expect(ok).to_be(false)
    expect(p.home).to_be(nil)
    expect(said(p, "Can't change the plan")).to_be(true)
  end)

  it("applying the classic plan to an untouched Villa writes nothing", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    local ok, why = plans.apply(st, p, { lower = "classic", dome = "open" }, game.ctx)
    expect(ok).to_be(true)
    expect(why).to_be("already")
    expect(p.home).to_be(nil)
  end)
end)

describe("presets and swaps", function()
  it("slides the lower-deck partition and keeps ship systems put", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    local base = layout.base()
    expect(layout.piece(base, "sofa")).to_be_truthy()
    local function box_of(kind)
      for _, f in ipairs(base.furniture) do if f.kind == kind then return f.box and { f.box[1], f.box[2], f.box[3], f.box[4] } or { f.circle[1], f.circle[2] } end end
    end
    local saved = {
      helm = box_of("helm_desk"), engine = box_of("engine"), lab = box_of("lab_bench"), stove = box_of("counter"),
    }
    local nfurn = #base.furniture
    expect(plans.apply(st, p, { lower = "shift_port" }, game.ctx)).to_be(true)
    expect(p.home and p.home.plan and p.home.plan.lower).to_be("shift_port")
    expect(layout.of(p) == base).to_be(false)
    local div = divider(layout.of(p))
    local cx = centre(div)
    expect(near(cx, -1.5)).to_be(true)
    expect(#base.furniture).to_be(nfurn)
    expect(near(box_of("helm_desk")[1], saved.helm[1])).to_be(true)
    expect(near(box_of("engine")[1], saved.engine[1])).to_be(true)
    expect(near(box_of("lab_bench")[1], saved.lab[1])).to_be(true)
    expect(near(box_of("counter")[1], saved.stove[1])).to_be(true)
    -- the resolved layout's helm and engine stay on the base coordinates too
    local L = layout.of(p)
    local function live(kind)
      for _, f in ipairs(L.furniture) do if f.kind == kind then return f end end
    end
    expect(near(centre(live("helm_desk")), saved.helm[1] + (saved.helm[3] - saved.helm[1]) / 2)).to_be(true)
    expect(near(live("engine").circle[1], saved.engine[1])).to_be(true)
    expect(near(live("lab_bench").box[1], saved.lab[1])).to_be(true)
    local hatch
    for _, s in ipairs(L.stations) do if s.kind == "hatch" then hatch = s end end
    expect(near(hatch.pos[1], 0)).to_be(true)
    expect(near(hatch.pos[3], -7.4)).to_be(true)
    expect(walkgrid.stations_ok(L)).to_be(true)
  end)

  it("the wide bathroom, the walled dome and a cabin swap all stay reachable", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    expect(plans.apply(st, p, { lower = "shift_starboard" }, game.ctx)).to_be(true)
    expect(near(centre(divider(layout.of(p))), 1)).to_be(true)
    expect(plans.apply(st, p, { dome = "walled" }, game.ctx)).to_be(true)
    expect(count_tag(layout.of(p), "dome")).to_be(4)
    expect(p.home.plan.lower).to_be("shift_starboard")
    expect(walkgrid.stations_ok(layout.of(p))).to_be(true)
    expect(plans.swap_rooms(st, p, "Bedroom", "Bathroom", game.ctx)).to_be(true)
    expect(p.home.plan.swap).to_be(true)
    local L = layout.of(p)
    local bed = layout.piece(L, "bed")
    expect(centre(bed) < 0).to_be(true)
    local door
    for _, d in ipairs(L.doors) do if d.id == "bedroom" then door = d end end
    expect((door.box[1] + door.box[3]) / 2 < 0).to_be(true)
    local shower
    for _, s in ipairs(L.stations) do if s.kind == "shower" then shower = s end end
    expect(shower.pos[1] > 0).to_be(true)
    expect(L.nav.nodes.bed[1] < 0).to_be(true)
    expect(walkgrid.stations_ok(L)).to_be(true)
    -- swapping back restores the bed to starboard
    expect(plans.swap_rooms(st, p, "Bathroom", "Bedroom", game.ctx)).to_be(true)
    expect(centre(layout.piece(layout.of(p), "bed")) > 0).to_be(true)
    expect(plans.swap_rooms(st, p, "Kitchen", "Lab", game.ctx)).to_be(false)
    expect(said(p, "cannot be swapped")).to_be(true)
  end)

  it("refuses a plan that seals a cabin, and refuses one that buries someone", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    expect(plans.apply(st, p, { lower = "shift_port" }, game.ctx)).to_be(true)
    local ok = plans.apply(st, p, { lower = "sealed" }, game.ctx)
    expect(ok).to_be(false)
    expect(p.home.plan.lower).to_be("shift_port")
    expect(said(p, "That plan doesn't work")).to_be(true)
    expect(count_tag(layout.of(p), "seal")).to_be(0)
    -- stand inside the wall a walled dome would grow
    p.body.pos = { -2.55, 0.6, -2.0 }
    expect(plans.apply(st, p, { dome = "walled" }, game.ctx)).to_be(false)
    expect(p.home.plan.dome).to_be(nil)
    expect(said(p, "standing in the way")).to_be(true)
  end)

  it("unknown plans and finishes are refused without writing", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    expect(plans.apply(st, p, { lower = "nope" }, game.ctx)).to_be(false)
    expect(plans.apply(st, p, { dome = "nope" }, game.ctx)).to_be(false)
    expect(plans.apply(st, p, { finish = { room = "Stairs", floor = "coral" } }, game.ctx)).to_be(false)
    expect(plans.apply(st, p, { finish = { room = "Bedroom", floor = "velvet" } }, game.ctx)).to_be(false)
    expect(plans.apply(st, p, { finish = { room = "Bedroom", slot = "ceiling", id = "coral" } }, game.ctx)).to_be(false)
    local none, err = plans.preview(p, { lower = "nope" })
    expect(none).to_be(nil)
    expect(err).to_be("unknown room plan")
    expect(p.home).to_be(nil)
    -- a direct apply_to ignores an unknown id instead of crashing
    local L = layout.copy_layout()
    plans.apply_to(L, { lower = "nope", dome = "nope", finishes = { { room = "Nope", floor = "velvet" } } })
    expect(near(centre(divider(L)), 0)).to_be(true)
    expect(L.finishes).to_be(nil)
  end)
end)

describe("finishes and undo", function()
  it("paints a room, sorts finishes, and undo restores the previous plan", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    expect(plans.apply(st, p, { lower = "shift_port" }, game.ctx)).to_be(true)
    expect(plans.apply(st, p, {
      finish = { room = "Living room", floor = "nacre", wall = "ceramic" },
    }, game.ctx)).to_be(true)
    expect(plans.apply(st, p, {
      finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "cool" },
    }, game.ctx)).to_be(true)
    local plan = p.home.plan
    expect(plan.finishes[1].room).to_be("Bedroom")
    expect(plan.finishes[2].room).to_be("Living room")
    expect(plan.lower).to_be("shift_port")
    local L = layout.of(p)
    expect(L.finishes[1].floor).to_be("coral")
    expect(L.finishes[1].tint[3] > 0.9).to_be(true)
    local div = divider(L)
    expect(div.mat).to_be("metal")
    -- clear one slot, then the whole bedroom finish
    expect(plans.apply(st, p, { finish = { room = "Bedroom", slot = "tint", id = nil } }, game.ctx)).to_be(true)
    expect(p.home.plan.finishes[1].tint).to_be(nil)
    expect(plans.apply(st, p, { finish = { room = "Bedroom", floor = false, wall = false, tint = false } }, game.ctx)).to_be(true)
    expect(p.home.plan.finishes[1].room).to_be("Living room")
    -- undo back to the bedroom paint (the clear is one event; the slot clear is another)
    expect(homeedit.undo(st, p, game.ctx)).to_be(true)
    expect(said(p, "Undid the room plan")).to_be(true)
    expect(p.home.plan.finishes[1].room).to_be("Bedroom")
    -- opening the dome after a walled plan, then undoing, puts the walls back
    expect(plans.apply(st, p, { dome = "walled" }, game.ctx)).to_be(true)
    expect(count_tag(layout.of(p), "dome")).to_be(4)
    expect(plans.apply(st, p, { dome = "open" }, game.ctx)).to_be(true)
    expect(count_tag(layout.of(p), "dome")).to_be(0)
    expect(homeedit.undo(st, p, game.ctx)).to_be(true)
    expect(count_tag(layout.of(p), "dome")).to_be(4)
  end)

  it("clearing the only finish leaves the base layout", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    expect(plans.apply(st, p, { finish = { room = "Bedroom", floor = "coral" } }, game.ctx)).to_be(true)
    expect(plans.apply(st, p, { finish = { room = "Bedroom", floor = false, wall = false, tint = false } }, game.ctx)).to_be(true)
    expect(p.home.plan).to_be(nil)
    expect(layout.of(p)).to_be(layout.base())
    expect(homeedit.undo(st, p, game.ctx)).to_be(true)
    expect(p.home.plan.finishes[1].floor).to_be("coral")
  end)

  it("undo of the only plan removes p.home", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    plans.apply(st, p, { dome = "walled" }, game.ctx)
    expect(p.home).to_be_truthy()
    homeedit.undo(st, p, game.ctx)
    expect(p.home).to_be(nil)
    expect(layout.of(p)).to_be(layout.base())
    expect(homeedit.undo(st, p, game.ctx)).to_be(false)
  end)

  it("a moved sofa survives a later plan", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    local sofa = layout.home_pose("sofa")
    layout.set_move(p, "sofa", { deck = 1, x = -5.2, z = 0.8, turn = 6, w = sofa.w, d = sofa.d })
    plans.apply(st, p, { dome = "walled" }, game.ctx)
    local f = layout.piece(layout.of(p), "sofa")
    local cx = centre(f)
    expect(near(cx, -5.2)).to_be(true)
    expect(count_tag(layout.of(p), "dome")).to_be(4)
    -- preview of another move does not write a second plan
    local rev = p.home.plan.rev
    local trial = layout.preview(p, "sofa", { deck = 1, x = -4, z = 0.8, turn = 0, w = sofa.w, d = sofa.d })
    expect(near(centre(layout.piece(trial, "sofa")), -4)).to_be(true)
    expect(p.home.plan.rev).to_be(rev)
    local bare = plans.preview(p, { lower = "classic" })
    expect(bare == nil).to_be(false)
    expect(p.home.plan.lower).to_be(nil)
  end)
end)

describe("guests and the same tick", function()
  it("a docked guest's plan lands on the host, and the same tick picks one winner", function()
    local st = new_state(2)
    on_foot(st)
    local host, guest = st.players[1], st.players[2]
    guest.visiting = 1
    guest.vbody = avatar.new(layout.base(), layout.base().nav.nodes.dome, 0)
    expect(plans.apply(st, guest, { lower = "shift_port" }, game.ctx)).to_be(true)
    expect(host.home.plan.lower).to_be("shift_port")
    expect(guest.home).to_be(nil)
    expect(homeedit.guest_may("lab")).to_be(false)
    expect(homeedit.guest_may("planner")).to_be(true)
    -- both ask on the same tick; the tie-break keeps the host's wide bedroom
    plans.reset_queue()
    plans.request(st, host, { lower = "shift_starboard" })
    plans.request(st, guest, { dome = "walled" })
    plans.resolve(st, game.ctx)
    expect(host.home.plan.lower).to_be("shift_starboard")
    expect(host.home.plan.dome).to_be(nil)
    expect(said(guest, "Someone else changed the plan first")).to_be(true)
    -- a request for a different universe is ignored
    local other = new_state()
    on_foot(other)
    plans.reset_queue()
    plans.request(other, other.players[1], { lower = "shift_port" })
    plans.resolve(st, game.ctx)
    expect(other.players[1].home).to_be(nil)
  end)

  it("reads a plan through a render proxy", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    plans.apply(st, p, { lower = "shift_port", dome = "walled" }, game.ctx)
    local ro = saucer.util.readonly(p)
    expect(layout.plan_rev(ro) > 0).to_be(true)
    local div = divider(layout.of(ro))
    expect(near(centre(div), -1.5)).to_be(true)
    expect(count_tag(layout.of(ro), "dome")).to_be(4)
  end)

  it("counts placed furniture when checking a plan", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    local D = decor.ensure(p)
    D.placed[#D.placed + 1] = { id = 1, kind = "bookcase", deck = 1, x = -6.5, z = 3.2, turn = 0 }
    expect(plans.apply(st, p, { dome = "open" }, game.ctx)).to_be(true) -- already open, no write of a plan
    -- open is the default, so this is "already" unless the bookcase changed the spec. It did not.
    expect(plans.apply(st, p, { lower = "shift_port" }, game.ctx)).to_be(true)
    expect(walkgrid.stations_ok(layout.of(p))).to_be(true)
  end)
end)

describe("planner rows and meshes", function()
  it("queues a preset from the planner and repaints the room the body stands in", function()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    p.body = avatar.new(layout.base(), layout.base().nav.nodes.bed, 0)
    local rows = plans.planner_rows(st, p, game.ctx)
    local function row(prefix)
      for i = 1, #rows do
        if rows[i].text:find(prefix, 1, true) == 1 then return rows[i] end
      end
    end
    expect(row("Plans: walled dome")).to_be_truthy()
    row("Plans: walled dome").act(st, p)
    plans.resolve(st, game.ctx)
    expect(p.home.plan.dome).to_be("walled")
    p.body = avatar.new(layout.of(p), layout.base().nav.nodes.dome, 0)
    row("Plans: swap bedroom and bathroom").act(st, p)
    plans.resolve(st, game.ctx)
    expect(p.home.plan.swap).to_be(true)
    row("Plans: classic lower deck").act(st, p)
    plans.resolve(st, game.ctx)
    -- open floor in the port bedroom, clear of the mirrored bed
    p.body = avatar.new(layout.of(p), { -2.0, -3.0, 2.2 }, 0)
    row("Plans: repaint this room").act(st, p)
    plans.resolve(st, game.ctx)
    expect(p.home.plan.finishes[1].floor).to_be("coral")
    expect(p.home.plan.finishes[1].wall).to_be("obsidian")
    expect(p.home.plan.finishes[1].tint).to_be("cool")
    -- the same row clears a room that already wears that paint
    local again = plans.planner_rows(st, p, game.ctx)
    for i = 1, #again do
      if again[i].text == "Plans: repaint this room" then again[i].act(st, p) end
    end
    plans.resolve(st, game.ctx)
    expect(p.home.plan.finishes).to_be(nil)
    -- stairs cannot be painted
    p.body = avatar.new(layout.of(p), { 0, -3.0, -5.2 }, 0)
    local stair_rows = plans.planner_rows(st, p, game.ctx)
    for i = 1, #stair_rows do
      if stair_rows[i].text == "Plans: clear this room's finish" then stair_rows[i].act(st, p) end
    end
    expect(said(p, "cannot be repainted")).to_be(true)
    p.body = nil
    local nobody = plans.planner_rows(st, p, game.ctx)
    for i = 1, #nobody do
      if nobody[i].text == "Plans: repaint this room" then nobody[i].act(st, p) end
    end
    expect(said(p, "cannot be repainted")).to_be(true)
    local listed = decor.planner_rows(st, p, game.ctx)
    local found = false
    for i = 1, #listed do
      if listed[i].text == "Plans: wide bedroom" then found = true end
    end
    expect(found).to_be(true)
  end)

  it("rebuilds group meshes and door leaves for a plan, and tints the bedroom", function()
    assets.init()
    local st = new_state()
    local p = st.players[1]
    on_foot(st)
    local before_g = assets.groups_for(p)
    local before_d = assets.doors_for(p)
    plans.apply(st, p, {
      lower = "shift_port", dome = "walled",
      finish = { room = "Bedroom", floor = "coral", wall = "obsidian", tint = "cool" },
    }, game.ctx)
    local after_g = assets.groups_for(p)
    local after_d = assets.doors_for(p)
    expect(after_g ~= before_g).to_be(true)
    expect(assets.groups_for(p)).to_be(after_g)
    expect(after_d ~= before_d).to_be(true)
    expect(assets.doors_for(p)).to_be(after_d)
    local kit = require("lib.meshkit")
    local L = layout.of(p)
    local function coral_plate(parts)
      for _, part in ipairs(parts) do
        local c = part.color
        if c and part.mat == "fabric" and math.abs(c[1] - 1) < 0.02 and math.abs(c[2] - 0.55) < 0.05
            and math.abs(c[3] - 0.45) < 0.05 then
          return true
        end
      end
      return false
    end
    local bed = kit.recipe("interior", { part = "group", group = "2:Bedroom", layout = L }, 1)
    expect(coral_plate(bed.parts)).to_be(true)
    local deck = kit.recipe("interior", { part = "group", group = "2:deck", layout = L }, 1)
    local cool = false
    for _, part in ipairs(deck.parts) do
      local c = part.color
      if c and part.emissive and math.abs(c[1] - 0.40) < 0.05 and math.abs(c[2] - 0.72) < 0.05 and math.abs(c[3] - 1) < 0.05 then
        cool = true
      end
    end
    expect(cool).to_be(true)
    local plain = kit.recipe("interior", { part = "group", group = "2:Bedroom" }, 1)
    expect(coral_plate(plain.parts)).to_be(false)
    expect(#bed.parts > #plain.parts).to_be(true)
  end)
end)
