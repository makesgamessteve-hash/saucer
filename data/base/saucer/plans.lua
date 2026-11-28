-- SPDX-License-Identifier: MIT
-- Room-plan presets for the Villa (OpenSpec add-room-plans). Walls change
-- only through these presets. Furniture keeps moving freely in edit mode.
-- Ship systems (helm, engine, stairs, hatch, stove, lab) are not in here.
-- Floor and wall slots name records in civs/materials.lua; `mat` is the
-- interior mesh tag (wood, tile, metal, panel, fabric, floor).
return {
  -- lower deck: slide the bedroom/bathroom divider, or mirror those two rooms
  lower = {
    { id = "classic", name = "Classic", shift = 0, offer = true },
    { id = "shift_port", name = "Wide bedroom", shift = -1.5, offer = true },
    { id = "shift_starboard", name = "Wide bathroom", shift = 1.0, offer = true },
    -- plugs both cabin doors; the reachability check must refuse it
    { id = "sealed", name = "Sealed cabins", shift = 0, seal = true, offer = false },
  },
  -- dome deck: open plan (today) or a walled living room and kitchen
  dome = {
    { id = "open", name = "Open plan", offer = true },
    { id = "walled", name = "Walled rooms", offer = true, walls = {
      { box = { -2.65, -4.0, -2.45, 0.55 } },
      { box = { -2.65, 2.45, -2.45, 5.0 } },
      { box = { 2.45, -4.0, 2.65, -0.95 } },
      { box = { 2.45, 0.95, 2.65, 5.0 } },
    } },
  },
  -- the only pair whose sides may be swapped
  swap = { "Bedroom", "Bathroom" },
  -- rooms that take a floor, a wall finish and a cabin-light tint
  rooms = { "Helm", "Kitchen", "Living room", "Lab", "Bedroom", "Bathroom", "Engine room", "Holodeck" },
  floor = {
    { id = "plank", name = "Warm plank", mat = "wood", lib = "chitin" },
    { id = "marble_white", name = "White marble", mat = "tile", lib = "marble_white" },
    { id = "basalt", name = "Basalt", mat = "panel", lib = "basalt" },
    { id = "nacre", name = "Nacre", mat = "tile", lib = "nacre" },
    { id = "coral", name = "Coral", mat = "fabric", lib = "coral" },
  },
  wall = {
    { id = "panel", name = "Cabin panel", mat = "panel", color = { 0.70, 0.68, 0.62 } },
    { id = "gold", name = "Gold", mat = "metal", lib = "gold" },
    { id = "obsidian", name = "Obsidian", mat = "metal", lib = "obsidian" },
    { id = "ceramic", name = "Ceramic", mat = "tile", lib = "ceramic" },
    { id = "chitin", name = "Chitin", mat = "wood", lib = "chitin" },
  },
  tint = {
    { id = "warm", name = "Warm", color = { 1.0, 0.72, 0.40 } },
    { id = "cool", name = "Cool", color = { 0.40, 0.72, 1.0 } },
    { id = "rose", name = "Rose", color = { 1.0, 0.50, 0.62 } },
    { id = "verdant", name = "Verdant", color = { 0.50, 1.0, 0.62 } },
  },
}
