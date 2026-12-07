# Playtest review: The Tank Ace
**Score:** 4/10 · **Played:** ~4 min of game time (three game launches) · **Outcome:** unfinished. Blue Foundry deployed and alive at 1500/1500. Red Foundry at 1500/1500 (one chip seen at 1499.9). No Red units killed.

## Summary
The tank itself feels usable: cruise speed is 260 u/s, boost takes it to 416 u/s, and the HUD names the terrain under the tank ("Open ground", "Swamp: speed 50% · spread +7° · sight -15%"), which is a good readout. The Foundry deploys with a clear progress bar and the build panel updates. The fight layer is where I could not get a real read. I never landed a confirmed hit on a Red unit, the cannon shots I took in the middle of the map did not visibly register, and my tank was destroyed on its first push into Red territory. Respawn works: a new Light Tank appears at the Blue Foundry with full hull and the scrap is kept. Two of my three game freezes were probably caused by my own eval scripts, but the third (a plain 3 s fire-and-drive) froze the game loop with no error, and that should be looked at.

## What worked / was fun
- Foundry deploy: select, H, and a "DEPLOYING 42%" bar with a clear build panel. Fast to get going.
- Terrain HUD in the bottom-left: "Open ground" and the swamp line with its speed, spread and sight penalties. Useful for a tank player.
- Boost is a real speed difference (260 to 416 u/s) and reads well on screen.
- Scrap pickup: driving over yellow scrap raised scrap from 60 to 150 with the cargo bar filling, and the tip text explains it.
- Ejection on death is clear: "Light Tank destroyed: you ejected! Get into an empty vehicle", and the view switches to first person on foot. The pilot has its own HP (10/40 here).
- Respawn: after a few seconds I was back in a fresh Light Tank at the Blue Foundry start (-1560,-160), full hull, scrap intact.
- The swamp (dark green area with "-" marks) is clearly visible, and the penalty appears on the HUD as soon as the tank enters it.

## What frustrated me
- **Blocked by a wall corner with no feedback.** Driving east at y=-160 stopped dead at x≈-1228. Moving down 60 units and then east worked. There is no visual cue on the brown block edges that they are solid, and the tank just sits there while the key is held.
- **Cannon shots that don't seem to register.** Aiming at a Red Harvester with the cannon held for 2 s while moving north with boost: the harvester took no damage (150/150), and a later shot from ~660 units away also left its HP unchanged. In a later attempt, ammo stayed at 173 while I held fire_primary, so the cannon may not have fired at all. I could not tell whether this is aim, range, the swamp spread (+7°) or a bug. The HUD shows LMB CANNON "0.1 s" (cooldown), which may have been the cause of the no-fire.
- **Pushing into the Red base kills the tank fast.** The tank went from 100 to 40 HP on the way to the Red Foundry area (near x≈1660), and was destroyed about 2 s later. I did not see the attacker in the screenshot: there was no obvious sentry or turret in frame, just a red wall and a dark area. The Red sentries at (1544,288) and (1485,80) were the closest defenders, but I was not close enough to see them fire. Hit feedback (flashes, shake) was not visible in the screenshots I took.
- **Mouse aim through the eval tool is clumsy.** Aiming with `warp_mouse` at a ground point works, but when the target is off-screen the aim goes to the screen edge, and I wasted shots this way. This is a tool limit, not a game bug.
- **Screenshot stalls.** Two game-loop stalls: the first after a runtime error (my eval assumed the tank was alive), the second after a compile-error eval that followed a fire-and-drive eval. Both left the screenshot showing a stale frame.

## Bugs
1. **Game loop freezes with no error (reproduced twice).** After an eval with a compile error that came right after a firing eval, `loop_live` went false, `EVAL_GAME_NOT_READY` was returned, and the screenshot was stale. `game_manage resume` did not unfreeze it. Repro: Foundry deployed, tank east of the wall, hold fire_primary + move_up + boost for 3 s, then run another eval; the loop stops. Expected: game keeps running. Restarting fixed it.
2. **Runtime error when the player tank is dead.** `get_first_node_in_group(PLAYER_GROUP)` returned null after the tank died, and a plain `me.health` access broke the debugger (game paused at a break). Not a player-facing bug, but it means a dead tank with no pilot-HP reference can break tooling. Expected: a graceful null state. (This one was my script's fault, but the game left the player group empty without a visible state.)
3. **Cannon fire not confirmed.** Ammo stayed at 173 while holding fire_primary for ~2 s after a warp_mouse aim. Expected: ammo decreases on every shot. Could be a cooldown, an off-screen aim, or a real bug; I could not isolate it.
4. **Harvester did not take damage from cannon hits I think were on target.** Expected: a hit on a 150 HP harvester visibly reduces HP or shows a hit flash.
5. **Wall corner blocks the tank with no visual cue.** Expected: either the blocking edges read as solid or the tank slides along the edge.

## Suggestions (ranked, most important first)
1. **Make hits readable.** Add a hit flash or spark on the target, screen shake on the shooter, and an explosion on kill. Right now I could not tell a hit from a miss.
2. **Show ammo and cooldown on the HUD near the weapon bar.** The "0.1 s" reload text is small. A visible "no fire" state (out of range, reloading, no ammo) would help me tell a bug from my own error.
3. **Show what killed the tank.** A short "destroyed by sentry at …" line or a kill-cam marker would make the first death less confusing.
4. **Fix or signal the wall-corner sticking.** Either slide along the edge or tint the blocking edge.
5. **Check the game-loop freeze.** Repro is in Bugs #1. It is the biggest blocker for playtesting and may affect real players if it is a physics or script hang.
6. **Keep the terrain HUD.** It is one of the best parts of the vehicle layer; consider a short swamp-entry tip so players learn the penalty.

## Session log
- Launched game. Blue Foundry at (-1750, 0), scrap 60, tank Light Tank at (-1560,-160).
- Selected Foundry, pressed H: deployed (42% then done). Scrap 60 to 90 from early harvest.
- Drove east: stuck on wall corner at y=-160, x≈-1228; moved down and east again. Boost measured at 416 u/s, cruise at 260 u/s.
- Went around the first block to the north, took hull damage to 64/100 near a Red Scout.
- Fired cannon and MG at a Red Scout; the eval errored (player tank null), the game broke into a debugger pause. Resume did not unfreeze it; stopped and restarted.
- Restarted: deployed Foundry, drove east/north-east, tank destroyed near x≈1660 by unseen attacker; ejected as pilot (10/40), first-person view on foot. Respawned as a new Light Tank at the Blue Foundry after ~4 s.
- Drove into the swamp near (300,-1100). HUD showed the swamp penalty. Cannon fired at a Red Harvester; no damage seen.
- A compile-error eval followed by a fire-and-drive eval froze the game loop; restarted the game.
- Final restart: deployed Foundry, drove east with boost, aimed at an off-screen Red Harvester; no confirmed fire. Stopped game.
- Zero Red units killed. Foundry alive at the end.
