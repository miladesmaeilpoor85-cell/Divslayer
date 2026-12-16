# Visual regression review | گزارش مقایسهٔ تصویری

The Godot CI workflow renders the same map checkpoints from the PR base revision and PR head revision on the same GitHub runner, Godot 4.7.2 build, Xvfb display size, and software OpenGL driver.

The comparison writes:
- the baseline screenshots,
- the PR screenshots,
- per-map pixel-difference images,
- a JSON report with changed-pixel percentage and mean channel delta.

This is a review aid, not an artistic quality score. Small and moderate visual changes are reported for human review rather than automatically rejected. The CI gate fails on missing screenshots, changed dimensions, or a near-total frame change (98% or more of pixels). That gate is designed to catch blank/black frames and broken rendering, not to decide whether new art is better.

The current capture set is the deterministic village, Whispering Forest, and bandit-camp set from `tests/v35mapshots.gd`. It hides the HUD, removes live enemies and exits, fixes the lighting phase, and disables weather before capturing. It does not measure Android GPU performance or replace native-device art review.
