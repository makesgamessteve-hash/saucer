## Why

Phase P4 of the approved Villa plan. Cooking does not get stronger. The stove keeps its six recipes and its small buffs. Variety is new dishes from the garden harvests, a slower oven and a grill that use those same buffs, a ferment crock, and meals shared with whoever is docked.

## What Changes

- ADDED `home-life`: Learned recipes, tags, and galley stations
- ADDED `home-life`: Home-grown quality
- ADDED `home-life`: Shared meals
- ADDED `home-decor`: Oven, grill and ferment crock
- ADDED `coop-local`: A guest may cook from the host pantry
- ADDED `save-system`: Lazy `p.home.pantry2`, no version bump
- ADDED `requests-reputation`: A dish request that does not change the posted list

New behaviour lives in `sim/cooking.lua`. `home/kitchen.lua` gains tags, about twenty ingredients and the learned recipes. VERSION stays 25. Seed-42 slice and co-op replays are not re-recorded.

## Impact

- Extends `home-life`, `home-decor`, `coop-local`, `save-system`, `requests-reputation`
- No state VERSION bump. A game that never learns a recipe, marks a fresh harvest, starts a crock, plates a meal or pockets a cookbook offer does not create `p.home.pantry2`.
- Buff stat multipliers stay as they are. A fresh harvest makes the same buff last longer. One serving applies at most two meal buffs.
- A crock is a function of the sim clock. The step does not walk the crocks.
- Dish requests use their own child seed. The three posted trader requests are unchanged.
- Ship systems stay host-only. Cooking is home-life, so a docked guest may do it. Ingredients and plated meals stay on the host. Recipe knowledge stays with the cook.
