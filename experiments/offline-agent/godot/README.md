# Godot runtime adapter

The opt-in adapter reads the real Player, Game, enemy groups, NPC group,
world-pickup group, quest compass and BossFx telegraph collection. Circle,
lane and cone telegraphs are tested against their actual geometry before being
passed to the policy. Only the exact active danger area is exposed as a
defensive observation.

The adapter applies actions through existing Player methods and the existing
`joy` movement vector. It does not change enemy stats, boss health, damage,
cooldowns, player attributes, inventory or game balance. NPC and quest-point
interactions use the player's existing interaction signal. The agent follows
the destination returned by `Game.compass_point()`; for cross-map destinations
this means moving to the game's real next exit. Nearby world pickups are
approached, then the existing `World._items_tick()` collector updates the
inventory and save state. The agent does not call `Game.collect()` itself.

It records JSONL decisions, a summary with quest-state and picked-item counts,
and a final screenshot under `user://offline-agent/`.

The CI suite has two separate controlled runtime probes:

- The combat matrix runs Warrior, Mage, Rogue and Paladin against the
  unmodified Anvil Warden in the Trial arena, and a separate scout exercises
  seven staged story-boss encounters per class.
- The world probe uses the real Zal dialogue and signal path, the real
  data-driven forest quest point, and a test-only herb pickup fixture. It
  checks that the agent observes and selects those targets, that dialogue
  advances q1, that the clue is recorded, and that the game's normal proximity
  collector grants the herb.

These are controlled QA scenarios, not a complete natural campaign run.
The world probe does not establish autonomous traversal of all 88 maps,
combat-aware route planning, all NPC dialogue branches, all item types,
merchant/forge choices, every quest branch, or screenshot/image perception.
The runtime agent uses structured game observations and an allowlisted action
adapter; it is not a visual player.
