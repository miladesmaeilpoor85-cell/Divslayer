# Mage Starter cast-front atlas — technical audit

**Status: imported as a candidate one-shot visual. Runtime acceptance is pending the dedicated Android workflow; human visual approval and commercial-use rights remain pending.**

## Asset contract

- Runtime file: `assets/art/Heroes/mage_starter_cast_front.webp`
- Dimensions: 640×855 pixels, RGBA lossless WebP
- Layout: 4 columns × 3 rows
- Cell size: 160×285 pixels (12 frames)
- SHA-256: `85ca84160b6a8b157023759604e0ffa4e0dd34efdf105fbf964430e566e61f60`
- Bytes: 546,846
- Frame rate: 8 FPS; one-shot; loop=false
- Feet pivot offset: `Vector2(-80, -270)`; display scale: 0.612

## Temporal samples

The frames sample the source clip at indices 16, 24, 32, 40, 48, 56, 64, 72, 80, 92, 104 and 120. Atlas rows are storage rows, not direction rows.

## Runtime scope

The overlay activates only after a successful spell cast while Mage Starter is stationary and facing down/front. Existing movement, attack and spell mechanics remain unchanged. Movement, dodge, block, stealth, death, tier change or world transition cancels the overlay. A dedicated Android runtime workflow checks the frame sequence, natural finish and movement cancellation.

## Acceptance boundaries

- A passing GDScript loader test proves atlas dimensions, frame count, FPS, loop state and feet offset.
- A passing Android runtime job proves all 12 frames play naturally and cancellation restores the base sprite on the emulator.
- These checks do not prove that the visual matches the broader art style at native phone size; owner review remains pending.
- This clip is not a directional attack atlas and does not satisfy the missing Paladin attack art.

## Rights

The media was supplied by the project owner, but the upstream provider/model terms and commercial-use status remain unverified. Keep this asset `UNVERIFIED`.
