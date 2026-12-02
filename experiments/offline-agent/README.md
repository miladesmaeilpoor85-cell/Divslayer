# Offline player agent

This experiment contains a no-cost, deterministic game-playing policy and an
opt-in Godot runtime adapter. It is intentionally separate from production
gameplay code.

## What it currently exercises

- Real-time combat decisions using player state and boss telegraph geometry.
- Four-class Trial Anvil-Warden runs (Warrior, Mage, Rogue, Paladin).
- Seven staged story-boss encounters per class.
- Real NPC interaction through the Player interaction signal.
- The current quest destination supplied by the game's own compass.
- Data-defined quest-point interaction and quest-progress persistence.
- Nearby map pickups, collected only by the game's normal world pickup loop.
- Collision-aware navigation over the current map's real wall rectangles and exit Areas; the selected quest exit stays open while unrelated exits are treated as blockers.

The world-probe CI test uses the real Zal conversation, the actual
`forest_wagon` quest point, and a disposable herb pickup node. The herb count
and pickup key are checked after the regular world collector runs.

## Evidence and limits

Each runtime run emits structured event logs and a summary; the world probe
also emits `world-playtest.json`. These scenarios are controlled runtime
tests, not an end-to-end playthrough. The agent is not a screenshot-based
visual player and does not yet autonomously traverse every map, solve every
puzzle, select merchant/forge purchases, complete every quest branch, or test
on a physical Android device.

The route planner is a QA-only helper. It emits movement waypoints but never teleports the player or bypasses collision; each move still uses the normal Player movement path. If no safe route is found, the policy emits no movement instead of repeatedly pushing into geometry.

The policy has no external API requirement. Do not treat the restricted Godot
MCP proof-of-concept as a production capability: it is test-only and tightly
allowlisted.
