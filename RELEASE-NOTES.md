# AzurLua-Wardrobe 0.1.2

Fixes Tushan Xiaoyu's 桃兔绮乐 ultimate not responding by binding the outfit-specific skill to its native slot, while removing the conflicting base skill binding. Restore and disable return the original slot assignments; external level/slot updates are preserved. Missing skin skill entries inherit the original level and are removed safely on restore.

Xiaoyu's ultimate and correct outfit were confirmed in game; native restore/reapply were also verified. Tests cover value-type dictionary writeback, both base/variant mappings, partial creation cleanup, changed levels and third-party ownership.

Import `wardrobe.local-0.1.2.zip` in AzurLua Mod Manager. MIT · horizon8964.
