## 1. Rail and wrist
- [x] 1.1 `view/rail.lua`: bars, nav, mission, status, log, strip and LED data; per-view wrist state (look down and Menu steps)
- [x] 1.2 Rail, cuff, strip, page with five tabs (HELP last), toasts; touch placement clear of the controls; compact and split fit
- [x] 1.3 `view/hud.lua`: draw the rail and wrist, drop the old corner stacks, the controls list on the HELP page, not a full-screen sheet
- [x] 1.4 `tests/lua/rail_spec.lua`; existing HUD specs raise the wrist (`rail.pin`) where they read its text
- [x] 1.5 Screenshots (`hud_concepts/ingame/`) and tests, coverage and replay hashes unchanged
