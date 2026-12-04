## Why

The flat HUD is mostly stacked 8x8 text in three corners. The player chose "slim rail plus wrist": the vitals stay in view in a thin rail along the top, and everything else lives on a cuff on the left wrist, so the view stays first person and less of it is covered by text.

## What Changes

- ADDED `hud-readability`: Top rail (charge, shield, hull, credits, where, nav item)
- ADDED `hud-readability`: Wrist; Raising the wrist; Wrist with touch controls
- MODIFIED `hud-readability`: Message log readability (the log is the wrist's LOG page; new messages show as toasts)
- MODIFIED `hud-readability`: Mode hints (at most two lines, docked with the toasts, hidden while the wrist is up)
- The old top-left, top-centre and top-right text stacks are removed. The crosshair, centre alerts, suspicion arc, USE prompt, landing readout, beam scope and the helm's altitude tape stay in the world.
- Raise: looking down (pitch at or below -0.5 rad, on foot or walking the saucer) or the Menu key (H / F1), which steps lowered, STAT, NAV, MSN, LOG, HELP, lowered. The controls list is the wrist's HELP page (wrapped, auto-scrolled), never a full-screen sheet.

View only: `view/rail.lua` (new) and `view/hud.lua`. No sim, input or save change; VERSION stays 26; the seed-42 slice and co-op replay hashes are unchanged. `view/xr.lua` and its wrist bars are untouched.

## Impact

- Extends `hud-readability`
- Leftover: the `panel.rows` menus (trade, lab, map and so on) are unchanged and still cover the view.
