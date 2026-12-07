# Playtest review: The Commander
**Score:** 5/10 · **Played:** ~6 min of game time (two sessions, time_scale 3) · **Outcome:** unfinished (game stopped; Blue Foundry at 1500/1500, Red Foundry untouched, no contact with Red's main force)

## Summary
The command layer reads well once you have units out: the selection chips and the bottom hint bar ("E move/attack · V mode · F follow · H hold · G return") are clear, and the order feedback (dashed/orange route lines from each selected unit to a flagged target, a SWEEP/ATTACK-style ring at the target, cyan routes in Rush) is legible in screenshots. The Foundry deploy, Factory roll-out, and the G-return/repair loop all behaved sensibly. The problems are mostly in the first minutes: the Factory rolls out packed into a spot it cannot deploy from, a Scout died without much warning, and my own tank dropped from 100 to 20 hull while I was busy issuing orders. Then the game froze (main loop stalled after a screenshot while the window was not focused), which cost me the army and the second half of the session. I could not get to a proper Red engagement, so the attack-order and hold-position checks are only partly done.

## What worked / was fun
- Selection roster at the bottom ("Foundry ×1 · Harvester ×1 · Scout ×1 · Sentry ×1") plus the big "1 selected" line makes it obvious what is being commanded. Good.
- FOLLOW: after F, the two selected units drew lines to my tank and the leader carried a "FOLLOW" tag. Immediate and readable.
- Sweep order: a route line from each selected unit to a flagged target with a dashed ring is clear at a glance (screenshot after E at -1200,-150).
- Rush vs Sweep: the toggle is announced in the HUD ("V mode: Rush (Alt other)") and the route colour changes (orange to cyan). Rush in the open ground went straight at the target as advertised.
- G (return): the Sentry walked home and was repaired from 158 to 170 at the Foundry area, with a "REPAIR · REARM" hint at the base.
- Alerts are helpful: "Foundry deployed: building, repairs and scrap processing online", "205 scrap unspent: build at your Foundry (number keys)", "Factory ready, packed: select it and press H to deploy". The unspent-scrap nudge is a nice touch for a commander.
- Factory deploy progress shows "DEPLOYING 45%" on the building and in the panel.

## What frustrated me
- Factory H at the roll-out spot failed with "Factory can't deploy here: too close to rocks or buildings", but the spot is right next to my Foundry and it is not obvious what to do. The message stayed on screen for a long time. I had to re-issue E to a clearer location, then H again.
- The factory rolled out packed directly against the Foundry footprint. The first roll-out location should be chosen with the rally/clear space in mind, or the rally point should be used.
- My own light tank took damage (100 to 64 to 20) while I was giving orders and never got a warning that I was under fire. The alert list did not tell me I was being hit; I only noticed from the hull bar.
- A Scout went missing between two of my orders with no alert (it simply was no longer in the group). I could not tell whether it died or was lost.
- When I gave an E order at a point off-screen, the route line ran off the screen edge with no target marker in view. The minimap does not show the target either, so I had to guess where it was going.
- The FOLLOW label sits over the leader (my tank), not over the units that carry the order. It reads as if the leader is the one with the order, which is confusing when the leader is the player.
- Q (select near) did not pick my own tank, so the "units near me" group never includes my own unit. That is probably intended but it is not stated.

## Bugs
1. **Game froze (main loop stalled, EVAL_GAME_NOT_READY) and never recovered.** Screenshot said "stale_frame: true, game window appears backgrounded", then game_eval failed with "main loop is not advancing". The game was still in a 3x time_scale and had been running several minutes. Reproduce: play with time_scale 3, take a game screenshot while the window is not focused, then run game_eval. Expected: the game keeps advancing or the helper reports a clear reason. (This may be a tool/focus limit, but the stall happened with no visible change in the screenshot.)
2. **Factory cannot be deployed in its roll-out spot.** Select the Factory after it rolls out next to the Foundry, press H. Result: "Factory can't deploy here: too close to rocks or buildings". Expected: either the roll-out spot is always deployable, or the game suggests where to move it. Workaround: E to a clear point, then H.
3. **Possible target offset on E.** I warped the mouse to (-600,-150) and pressed E with a Sentry selected. The route ran off-screen to the right, and when I checked after 5 s the Sentry had stopped at about (-364,-238), past the intended target. This may be a tool limit (the camera moved between warp and the order), but I could not confirm it. Expected: the unit stops at the clicked point, or the route is confirmed in the HUD.
4. **Off-screen route target.** Related to 3: when the target is outside the view, there is no edge marker or minimap indicator for the order target. Expected: an off-screen arrow or minimap ping for the order.

## Suggestions (ranked)
1. Fix the Factory roll-out so that it can always deploy at its roll-out spot, or auto-pick a nearby clear spot on H and say so in the HUD.
2. Add a clear damage alert for your own unit ("Your tank is under fire", with a direction marker) and, for lost units, a line in the alert list ("Scout lost").
3. Show off-screen order targets (edge arrow or minimap marker) so that E orders at a distance can be verified.
4. Move the FOLLOW label onto the followers, or add a second label that names the leader, so it is clear what carries the order.
5. Keep the "too close to rocks" message for a few seconds and point to the nearest valid spot.
6. State in the hint bar that Q selects other units only, not your own tank.

## Session log
- Session 1: started game, time_scale 3. Foundry is PACKED at (-1750, 0), scrap 60. Viewed the tip, selected the Foundry (select_where) and H: deployed, "Foundry deployed" alert.
- Built a Sentry (3), then a Scout (2). Scrap went 60 to 45 to 105. Built the Factory (5, cost 80); progress 47% then "ready, packed".
- Q (select_near) grabbed Sentry + Scout (not my own tank). F: FOLLOW labels and lines to my tank appeared.
- E at (-1200,-150) in Sweep: orange routes from both units to a flagged target; screenshot taken right after the order.
- V to Rush, then E at (-1000,150): the Sentry reached it; the Scout died somewhere on the way. My tank dropped to 20/100 hull.
- G (return) on the Sentry: it went home and repaired to 170. Factory H failed (too close to rocks/buildings); E to (-1450,120) moved it to (-1634,77); H deployed it at 45%.
- Game froze (main loop not advancing) when I tried the next Red target. Stopped and restarted the game.
- Session 2: restarted, deployed Foundry (H), built a Sentry. Selected the Sentry and gave an E order at (-600,-150) in Sweep; route left the screen; after 5 s the Sentry was at (-364,-238). Could not finish the Red-target attack, the HOLD check or the full return loop before stopping. Game stopped at scrap 115.
