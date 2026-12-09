# Experiment: the whole game in 3D, still pixel art (Dec 2026)

**Verdict: shelved.** The behind-tank view looked too 3D for the game's 2D sprite style. The game stays top-down 2D with sprites. The code is kept on branch `iter-42-single-view` (not merged into `main`).

## The idea
Something like Holstin, between 2D and 3D: one engine for the whole game instead of switching between a 2D view and a first-person 3D view. The simulation stays a 2D plane plus the `Heightfield`; only the drawing changes.

## What was built
- `view/three_d/`: `ThreeDView` (a `TopDownView` that keeps the marks, camera follow and HUD) and `ThreeDScene` (the 3D world, a `FirstPersonView`). `WorldView.Mode.THREE_D` selects it, Settings → View.
- Two camera angles as data, `ThreeDScene.ANGLES`: **command** (orthographic, 60° pitch, free mouse) and **chase** (behind your body, mouse look). Y cycles them. A new angle is a new entry.
- Command view: the camera snaps to the art-pixel grid (1 art px = 1.8 game px, 360 art rows). The 2D marks layer is laid over the 3D picture by an affine transform (valid because the camera is orthographic with no yaw), and `lift()` moves marks up hills.
- Ground: the heightfield meshed with pixel-snapped tiles, zone blending, slope scree, and cliff walls (`ground_3d.gdshader`).
- Models (`sf.py model`): bevelled extrusions painted with the sprite's own top-down pixels, with a PNG skin per OBJ. Keep `detect_3d/compress_to=0` in the skin `.import` files or Godot blurs them.
- Measured: click round trip within 2.2 px; about 125 fps (command) and 150 fps (chase) with 30 units, against about 240 in top-down, because the 2D world is still drawn under the 3D picture.

## What we saw
- Command view from above is close to the sprites (see `sprite-vs-model.png`, `command.png`).
- Chase view (`behind.png`) reads as a 3D game; that broke the look. Large floating unit names and a crosshair that reaches only 10–20 m on flat ground were also unresolved.
- Units looked busier than sprites; the sprites' dark outline is missing in 3D.
- Lessons: screen-space dither crawls unless offset by camera position; units drawn smaller than their sprites looked muddy; a hard exposure fix was needed (linear tonemap, sun 0.6).
- Not done: scrap field rings, headlight cones, damage looks; not tested: online, tutorial, web build. The models folder grew to 9.4 MB.

## If we come back to it
Start from the command angle only, add the dark outline, and keep any other angle close to top-down (steeper than the chase view) rather than a low camera behind the tank.
