# Effects, damage and icons

## Effects (`scripts/sfgfx/bursts.py`)

- **Same pixels as the world.** Fixed ramps, no see-through pixels, no soft edges. Things disappear by breaking up, not by fading.
- **Fire cools in order:** white, yellow, orange, dark red, smoke. White lasts a frame or two. Smoke is cool grey, lit from the upper left.
- **Nothing perfect.** Flash arms have uneven lengths, fireballs are tumbling lobes, trails are ragged. A clean circle or an even star looks digital.
- **Light sells it.** Anything hot lights the ground around it.
- **Size means danger.** Cannon flash about half a tank long, machine-gun flash a few pixels, a dying tank's blast about twice its width.
- **Short.** Hits about 0.3 s, small blasts 0.6 s, big ones 0.9 s. The owner found 1.2 s too slow. Players need to see the battlefield.
- **Colour keeps its meaning.** Orange is heat, blue-white is a torch, amber is scrap. Don't make explosions in team colours.

To add one, write a function `(t, size, angle) -> rgb, solid, glow`, add it to `BURSTS`, and put it in the `demo` scene. Judge it moving, at game size.

## Damage

Three states: fine, hurt, critical. The same drawing gets scorched patches with bare primer round them, and lights fail. Critical units also burn. They must stay recognisable and keep enough team colour to tell the owner, so don't go darker than `critical`.

## Icons (`scripts/sfgfx/icons.py`)

- **Orders:** 16x16, one colour, two-pixel strokes. The HUD tints them: green when ready, dark on green when pointed at, amber when selected, dim when unavailable.
- **Units and buildings:** green phosphor, like the scanner. The owner chose this over full colour. They're made from the part lists, facing right, so they always match the battlefield.
- One idea per icon. If two orders could be confused, change the shape, not the colour. Deploy and Pack are a pair: arrows out, arrows in.
