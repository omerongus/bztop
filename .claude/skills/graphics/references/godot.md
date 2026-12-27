# Using the output in Godot

Godot 4.8, GDScript, GL Compatibility. Drawing code lives only in `view/` or `ui/`, and a test enforces it.

The shaders' code was run in a browser and matches the approved previews. Nothing here has been run inside Godot yet, so test it in the project first.

## Sprites

`sf.py export -o DIR` writes, for each unit or building:

- `heavy_hull_template.png` (and `_hurt`, `_critical`, `_glow`): the team paint is drawn in marker colours that the game swaps for any team colour (`team_paint.gdshader`, `TeamPalette`); `export --teams blue red` still writes fixed colours. One frame per heading, 8 per row, frame 0 facing +X, turning clockwise.
- `..._glow.png`: only the glowing pixels, same layout. Draw it on top with additive blending, or use it for flicker.
- `heavy_top_*.png`: the turret, 32 headings, also for buildings.
- `heavy.json`: frame size, headings, columns, plus fan and headlight positions, ground light and the muzzle distance in game px.

Team colours are already in the sheets, so these sprites don't need the magenta swap shader.

Use `assets/godot/heading_sprite.gd`: one node for the hull, one for the turret, both centred on the unit.

```gdscript
hull.setup(preload("res://assets/sprites/heavy_hull_blue.png"), 32, 8)
hull.face(tank_angle)
top.face(turret_angle)
```

Import with filter off and mipmaps off. The `scale` of 1.8 makes art pixels exactly 3 screen pixels at 1080p.

Shadow: the same frame in black at about 60% opacity, offset (6, 8) game px for hovering units and about (2, 3) for buildings, drawn under everything that casts.

Ground light: a soft additive blob in team colour under each fan, and a warm cone from each headlight. Use the positions in the JSON and turn them with the unit's real angle.

Mobile buildings are two sprites each, `foundry` / `foundry_packed` and `factory` / `factory_packed`, all in 32 headings. Keep the heading when they deploy, so they open facing the way they were driving. If the player gets to choose the direction later, show the deployed sprite at half opacity under the cursor, with its front light, and turn it in the same 32 steps.

`export --damage` also writes `_hurt` and `_critical` versions with matching glow. Swap sheets at about 60% and 30% health, and add the `fire` effect at critical.

## Effects and icons

`sf.py effects -o DIR` writes one sheet per effect plus `effects.json` (frame size, frame count, speed, looping). Muzzle flashes have one row per heading, with the muzzle at the frame centre. Draw them at scale 1.8 with nearest filtering, like the sprites. `dust` goes under the unit.

Explosions need a light to feel right: a warm additive blob about the size of the sheet, brightest on the first frame, gone by the middle.

Rocket smoke: drop a `smoke` puff every few px, nudge each one a little and turn it by a random multiple of 90 degrees. Evenly spaced puffs look like beads on a string.

`sf.py icons -o DIR` writes white 16x16 order icons to tint with `modulate`, and phosphor unit icons, 40x30.

## Screen effects

Put a full-rect `ColorRect` with the shader on a `CanvasLayer` above the world and below the HUD. Set `mouse_filter` to ignore, or it will swallow clicks. Show `tired_tube` in the top-down view. Tween `bad_feed`'s `strength` up and back to 0 on bad news, and hide its node at 0.

## First-person models

The first-person view is shelved (branch `first-person-view`): the game ships no models and no `field_glass`.

`sf.py model -o DIR` writes OBJ + MTL per layer and team: Y up, facing +X, 1 unit = 10 game px. To match the approved look, render the 3D view in a 640x360 `SubViewport`, scale it up with nearest filtering, keep materials flat and unshaded highlights off, and put Field Glass on top.
