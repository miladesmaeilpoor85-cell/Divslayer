# Mage Starter front casting animation

## Scope

This is a one-shot visual overlay for the Mage Starter calling. It plays only after a successful spell cast while the Mage is stationary and facing down/front. It is not a replacement for the shared three-direction hero sheet and does not change spell damage, mana cost, cooldown, hit timing or movement.

Movement, attacks, blocking, dodging, stealth, death, a change of hero tier, or a switch away from the Starter Mage cancel the overlay and restore the normal sprite.

## Source and authored asset

The committed atlas derives from a user-provided Mage casting video (480×854, 24 FPS, 5.056 seconds). Twelve temporal samples are arranged as a 4×3 atlas; each cell is 160×285 pixels. The runtime clip plays at 8 FPS as a non-looping animation.

Atlas: `assets/art/Heroes/mage_starter_cast_front.webp`

## Runtime integration

`scripts/sheets.gd` validates the 640×855 atlas and creates 12 `cast_front` frames. `scripts/player.gd` connects to `caster.cast_done` and shows the overlay only for a successful, stationary, front-facing Mage Starter cast. The base directional sprite is hidden only for the duration of the overlay and is restored on natural completion or interruption.

The runtime Android test launches the actual spell path, observes all 12 natural frame changes in order, checks the natural animation-finished signal restores the base sprite, and checks movement cancels a second cast.

## Scope limitation

This is **not** a three-direction Mage attack atlas. It does not complete the Mage Starter attack animation task and does not add any Paladin attack frames. It is one spell-casting visual overlay only.

## Rights

The source is user-provided media, but provider/model provenance and the applicable commercial-use terms have not been independently verified. The exact atlas is recorded as `UNVERIFIED` in `docs/ASSET_RIGHTS_REGISTER.csv`. Technical validation is not rights clearance.
