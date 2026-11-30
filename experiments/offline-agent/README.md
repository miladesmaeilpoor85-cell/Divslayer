# Divslayer offline player-agent baseline

This folder contains the first API-free decision layer. It is intentionally
separate from the production game and does not change combat balance or game
scripts.

## Contract

The policy accepts one JSON observation with `schema_version: 1`:

- `player`: finite `x/y/hp/max_hp`, `dead`, `potions`,
  `attack_ready`, `dodge_ready`, and `block_ready`.
- `enemies`: stable string IDs, finite positions, optional `targetable` /
  `dead`, and optional telegraph `{active, x, y, radius}`.
- `interactables`: stable string IDs and finite positions.

It returns exactly one allowlisted action: `none`, `dodge`, `block`,
`heal`, `attack`, `move`, or `interact`. Movement vectors are normalized
and bounded to [-1, 1]. Invalid observations produce `none`.

## Priority

1. Leave an active boss telegraph (dodge; otherwise block if available).
2. Heal at or below 35% health when a potion exists.
3. Attack the nearest target in range or approach it.
4. Interact with the nearest nearby interactable.
5. Otherwise wait.

## Run tests

```sh
python3 -m unittest discover -s experiments/offline-agent -p 'test_*.py' -v
```

## Important integration boundary

This is a tested policy core, **not yet an autonomous in-game player**. It does
not connect to Godot, read screenshots, synthesize controller input, or prove
that a boss can be defeated. The next implementation step is a disposable-copy
Godot adapter that extracts the live `Game` / `Player` / `World` state into
this schema and maps only the allowlisted actions to existing player methods.
The adapter must not be added to the production autoload list. A future gameplay
run must save real observations, actions, outcomes, screenshots and a termination
reason before it can be called a playtest.
