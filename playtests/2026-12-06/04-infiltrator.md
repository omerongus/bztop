# Playtest review: The Infiltrator
**Score:** 4/10 · **Played:** ~9 min of game time (two runs, the first ended in a debugger break) · **Outcome:** unfinished. Game stopped with my Light Tank at my base, Foundry at 984/1500, under attack by two Red tanks. I never completed the snipe → steal → infiltrate loop.

## Summary
The first-person view itself is readable: the crosshair sits at centre, the "SPACE get in the Light Tank" prompt shows, the pilot HUD (hull 40/40, rifle "ready") is clear, and the Light Tank is shown with "Space: get out". The on-foot layer is where I got stuck. Driving was blocked against a brown column near (-1228, -160) and only worked after routing south. Several Space and move cycles left me in a state I could not explain: the controlled vehicle and pilot changed names and positions (Tank_Blue → Tank_Blue2 → Tank_Blue, pilot at (-1560, -192) after I hopped out at (1062, 262)). I could not reach the Red Scout to test the rifle, the hatch-shot or the steal. Most of what I can say about snipe, steal and "Cover blown!" is untested.

## What worked / was fun
- Entering first person after Space on foot: the scene switches, the crosshair is centred, and the prompt "SPACE get in the Light Tank" appears in the middle of the screen.
- The HUD text is clear. "PILOT · ON FOOT · Space: get in", "ON FOOT · mouse look · Y top-down view" and the Light Tank panel ("Space: get out", "Open ground") tell you what state you are in.
- Tutorial tips arrive at useful moments. Tip 10/11 explains Space, the rifle, the front-hatch dot and "tanks run pilots over" before I needed them.
- Red's behaviour is visible: they built a Factory, drove Tank_Red units to my base, and the "Base under attack" and "Harvester lost" banners make it obvious when I am losing.
- The map and minimap give a good sense of the east/west layout.

## What frustrated me
- Driving into a wall: from around (-1228, -160), move_right did nothing for many seconds, and the tank did not respond to a ground order either. Moving south and then east got me past it. Players will read this as the tank being stuck.
- Pilot lifecycle is unclear. After hopping out at (1062, 262), the next query showed the pilot at (-1560, -192). Later the Light Tank node was at (-1596, -160) with hull 71/100, and it was firing on Red tanks near my Foundry. I do not know if I was ejected, respawned, or whether my reads hit different nodes. I could not tell from the game UI what happened.
- The first-person view has no ground reference beyond a grid and a flat floor. Vehicles are placeholder boxes, so it is hard to tell which box is a tank, a harvester or scrap.
- The "get in the Light Tank" prompt sits over the middle of the screen, which is exactly where the crosshair and the target are.
- Red sentries at (1570, 216) and (1482, 79) cover the approach to the Scout. Approaching the Scout meant getting close to sentry range, with no visible cover or indicator of sentry range.

## Bugs
1. **Tank pinned at (-1228, -160).** Reproduce: after the Foundry deploys, hold move_right from roughly (-1228, -160). Nothing happens. Hold move_down for 1.5 s and then move_right, and the tank gets past. Expected: the tank drives east or the obstacle is visible.
2. **Controlled vehicle and pilot change without a clear cause.** Reproduce: deploy the Foundry, drive to around (1062, 262), press Space once (hop out), then wait 1 s and query the player group. The pilot appears at (-1560, -192), not at the hop point. Expected: the pilot stays at the point where you left the tank. (Tool limit caveat: I used get_first_node_in_group, so a stale node could explain part of this. It still needs checking in the game.)
3. **Debugger break from an eval that reads a dead unit.** My eval read `get_first_node_in_group(Unit.PLAYER_GROUP).global_position` after the tank had been destroyed, which raised a runtime error and paused the game. This is partly my fault for not null-checking, but it shows that the player group can be empty during normal play.
4. **Possible double toggle of hop_out.** After one Space press, the state seemed to flip back to "get in the tank" within a few seconds in my first run. Not reproduced cleanly, so treat it as unconfirmed.

## Suggestions (ranked)
1. **Make the pilot/vehicle lifecycle visible and reliable.** When you hop out, show clearly where the pilot is, and if a tank is destroyed or taken, show a banner saying what happened. Fix or explain any respawn behaviour.
2. **Fix or explain the tank pinned against the brown column** at the middle-west edge, or add a visible collision hint. Ground orders that do nothing are the worst case.
3. **Make the first-person view more readable.** Add a clear ground marker or horizon, colour-code vehicles and hatches (the front hatch dot should stand out), and put the "get in" prompt off-centre so it does not hide the target.
4. **Show sentry range (or a warning) when the pilot is close to a Red sentry**, so the snipe approach is a choice and not a surprise.
5. **Confirm and document the rifle reach** with an on-screen range or a hit marker, so snipe attempts have feedback.

## Session log
- Run 1: Foundry selected and deployed with H (93% → deployed). Tank drove east; stuck at (-1228, -160) on move_right; order_here to a ground point also did nothing.
- Run 1: Moved south-then-east to (-345, 514). A debugger break followed when my eval read a dead unit. Game stopped.
- Run 2: Foundry deployed again. Tank moved south-then-east to (1072, 282). Red Scout seen at (1643, 1), Red sentries at (1570, 216), (1482, 79).
- Hop out at (1072, 282): first person showed the crosshair and "SPACE get in the Light Tank" prompt. The pilot HUD showed 40/40 and rifle ready.
- Walked the pilot with move_right for 2 s. The view switched back to top-down and the HUD showed the Light Tank; the controlled node was now Tank_Blue2 at (-1228, -160).
- Drove again: south, then east to (1062, 262). Hop out: pilot reported at (-1560, -192). Screenshot showed Red units nearby.
- Fired the rifle once (fire_primary, 0.3 s). The controlled node was now Tank_Blue at (-1596, -160), hull 71/100. "Base under attack", Foundry 984/1500, Red tanks at (240, 103), (146, 182), (-1387, -162).
- Game stopped. Snipe, steal, driving disguised and "Cover blown!" were not reached.
