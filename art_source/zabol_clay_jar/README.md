# Zabol clay jar: 3D authoring source

Original Divslayer study of the existing fictional jar; no third-party mesh
or texture. The 3D model is intentionally kept out of the game import/export
with `.gdignore`.

- Generate the editable GLB from Blender: `blender -b --factory-startup --python make_zabol_jar.py`.
- One-off Godot bake for the shipped PNG: orthographic size 1.58, target
  (0, 0.53, 0), camera offset (0, 2.85, 5), model in the same orientation as
  the GLB import, lighting from `visual3d/stage.gd`, transparent 144×168 target.
  Fit rendered alpha bounds to (8, 3, 55, 76) of the transparent 72×84 image
  with Lanczos. The PNG is referenced only at the village jar at (236, 352).
- Game asset: `assets/art/MapObjects/g_jar_zabol_3d.png`. It uses ordinary
  2D asset import, rendering and y-sort. This static-object workflow does not
  turn animated gameplay actors into pre-rendered props.
