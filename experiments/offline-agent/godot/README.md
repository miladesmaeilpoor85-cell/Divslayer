# Godot runtime adapter

The opt-in adapter reads the real Player, Game, enemy groups, NPC group and
BossFx telegraph collection. Circle, lane and cone telegraphs are tested against
their actual geometry before being passed to the policy. Only the exact active
danger area is exposed as a defensive observation.

The adapter applies actions through existing Player methods and the existing
`joy` movement vector. It does not change enemy stats, boss health, damage,
cooldowns, player attributes, or game balance. It records JSONL decisions and a
summary plus final screenshot under `user://offline-agent/`.

For a headless runtime playtest, the test runner creates a normal level-1
warrior and a full-health Anvil Warden in the Trial arena, then runs the adapter
for up to 35 seconds. The run can end earlier if the boss is defeated or the
player dies. The result is a smoke-test artifact, not proof that all classes or
all bosses are beatable.
