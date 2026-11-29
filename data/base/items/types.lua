-- SPDX-License-Identifier: MIT
-- Item base types: category x size class x base value (concept §5.5, §6).
return {
  { id = "lens",     name = "Lens",      category = "curio",    size = 1, value = 60,  domain = "optics" },
  { id = "coil",     name = "Coil",      category = "module",   size = 2, value = 90,  domain = "gravitics" },
  { id = "seedpod",  name = "Seed Pod",  category = "curio",    size = 1, value = 45,  domain = "bio" },
  { id = "plate",    name = "Hull Plate",category = "material", size = 2, value = 25,  domain = "gravitics" },
  { id = "foldcore", name = "Fold Shard",category = "module",   size = 2, value = 140, domain = "fold" },
  { id = "idol",     name = "Idol",      category = "curio",    size = 3, value = 200, domain = "optics" },
  { id = "probe",    name = "Probe",     category = "tool",     size = 1, value = 70,  domain = "bio" },
  -- add-fold-annex: not rolled. Relic vaults place it. It is not sold.
  { id = "fold_anchor", name = "Fold Anchor", category = "curio", size = 1, value = 0, domain = "fold", fixed = true },
}
