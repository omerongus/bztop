# Playtest review: The Newcomer
**Score:** 6/10 · **Played:** ~3 min of game time (about 100 s real time at 2x) · **Outcome:** unfinished. Game stopped at about 2:50 game time. My Foundry was at full health (1500/1500), I had 9 Blue units, and Red had not attacked yet.

## Summary
The first minute is workable once you know the loop: select the Foundry, press H to deploy it, then build a Harvester with key 1. Harvesters gather scrap on their own, and the build panel on the right is readable. The problem is that the game does not say what to do first. The tip box advances on a timer rather than on what you do, the key hints are dense abbreviations, and several things are greyed out with no reason given. I got the economy going, but I only found out the Harvester gathers by itself from tip 4, roughly a minute after I queued it. I had 195 scrap unspent at 2:24 because I did not realise I had to keep spending. Red did not attack during my session, so I could not judge the first-attack defense.

## What worked / was fun
- The first screen puts the Foundry on the left and the enemy to the east, and tip 1 states the win condition clearly ("Protect YOUR FOUNDRY (west) and destroy the ENEMY FOUNDRY (east)").
- The Foundry panel (top right) is the clearest part of the HUD. It shows the state ("PACKED: not building. Select it, then H = deploy here, E = drive + deploy"), each build with its cost, and a queue line.
- Once the Foundry is deployed, "Deploying 42%" and "Building Harvester 14%" appear as floating labels over the buildings, so progress is easy to follow.
- The "110 scrap unspent: build at your Foundry (number keys)" overlay was the best nudge in the whole session.
- Build queuing works: I could queue a Sentry while a Harvester was in progress, and the queue shows in the panel.
- Harvester rally and automatic gathering just worked once built. The "Harvester ready" toast is clear.
- The bottom "selected units" bar listing Foundry / Harvester / Sentry with counts gives a quick sense of what I have.

## What frustrated me
- **Tips run on a timer, not on progress.** Tip 1 stayed up about 20 s and then jumped to 3, 4, 5. Tip 3 told me to "drive your tank over yellow scrap", but I saw no yellow scrap on screen. Tip 5 (Factory, "rolls out packed") appeared about a minute before I had any Factory. Tip 10 (hop out, steal vehicles) came last, at 2:42, when most of it was no longer relevant. Nothing tells me which tip matters right now.
- **Scrap is never explained as a loop.** Tip 3 says "Scrap is money" and tip 4 says the Harvester gathers "by itself". Nothing ties "gather" to "spend", so I did not know my scrap was idle until the overlay appeared at 110.
- **"H = deploy here" vs "H hold".** The Foundry panel says "H = deploy here", but the bottom bar says "H hold". For a newcomer these read like two different actions. I only worked it out by trying H.
- **Greyed-out buildings with no reason.** "5 Factory 80" is greyed at the start and in several later screenshots, and "4 Constructor 00" is greyed at times. Nothing says why (no deployed Foundry? no Tech Center?), and the cost "00" for Constructor looks like a missing value or a free unit.
- **Dense key hints.** The bottom bar reads "E move/attack · V mode: Sweep (Alt: other) · F follow · H hold · G return · Esc clear". That is a lot of jargon with no way to look up what each key means. There is no controls screen I could find.
- **Selection vs control confusion.** I was driving the Light Tank with WASD, but the bottom bar kept saying "1 selected" for the Foundry. It was not clear whether my tank was selected or what the bar was describing.
- **Light Tank has no stated purpose.** Its panel reads "LIGHT TANK · Space: get out / Open ground". I did not know whether it was meant to go scrap-hunting, defend, or just be my avatar. Tip 3 suggested scrap, but I could not find any.
- **Long gaps with nothing to do.** Between about 1:00 and 2:20 I had nothing I was sure I should do next, so I wandered the tank. Scrap piled up at the same time.

## Bugs
- **No confirmed hard bugs in this session.** The game stayed live the whole time, with no eval errors or log errors (the game log had only the helper registration line).
- **Possible: tip box does not match the state.** Tip 3 asks for "yellow scrap" that I could not find near my start. This could be fine if the scrap is further away. I did not find where it is, so treat this as unclear rather than broken: reproduce by checking whether yellow scrap is visible near the Harvester routes.
- **Possible: greyed buttons without a reason.** Repro: start the game, select the Foundry before it is deployed, and look at "5 Factory". Expected: a short reason on the greyed row (for example "needs deployed Foundry" or "needs Tech Center").
- **Possible: Constructor cost shows "00".** Repro: look at "4 Constructor" in the Foundry panel. Expected: a real cost, or no number at all.

## Suggestions (ranked)
1. **Make tips follow progress.** Show the next tip when the player completes the current step (Foundry deployed, first Harvester built, first scrap delivered, first Sentry built), not on a timer. Keep the timer as a fallback only.
2. **Add a "next step" line near the Foundry panel.** Something like "Next: build a Harvester (1)". Once scrap is above roughly 60 with nothing queued, switch it to "Spend your scrap: build (1) (3)".
3. **Use one word for one action.** Replace "H = deploy here" and "H hold" with the same verb ("H = deploy here" everywhere). The "H hold" label in the bottom bar means something else for a deployed unit, so use a different word there.
4. **Show a reason on greyed-out build rows.** On hover or inline, say what is missing (deployed Foundry, Tech Center, not enough scrap).
5. **Add a small "?" controls card** listing the key letters (Q, E, F, H, G, V, Esc) with one-line descriptions, reachable from the HUD.
6. **Explain the Light Tank.** One line on the first screen: "You are a tank. Drive over yellow scrap to earn scrap, or follow the Foundry."
7. **Fix the Constructor cost display** ("00").

## Session log
- 0:00: Launched on main scene. Player is a Light Tank. Foundry visible on the left. Tip 1/11 shown.
- 0:04: Selected the Foundry via the eval select helper. Foundry shows "PACKED: not building". Pressed H (hold). Deploy started, reached 42% after 2 s.
- 0:10: Pressed key 1 while deploying. Harvester queued ("Queued Harvester"), scrap 60 to 50.
- 0:19: Harvester built ("Harvester ready"). Tip 3/11 (scrap is money, drive over yellow scrap).
- 0:28: Scrap 110. Tip 4/11 ("Build from anywhere", list of 1-5). Overlay: "110 scrap unspent".
- 0:55: Scrap 110. Ordered Sentry (3) and Harvester (1). Tip 5/11 (Factory rolls out packed).
- 1:07: Sentry building. Tip 6/11 (Constructors: Z/C/T).
- 1:23: Ordered a Scout (2). Red had 2 Sentries, a Factory and a Scout at its base. Red Scout seen moving toward my side.
- 1:38: Drove the Light Tank east, pointing the mouse at the Red Scout. Tank went far south-east instead (overshoot, eval-driven movement). Ammo 200 to 167.
- 1:52: Scrap 150. Tip 7/11 (Artillery). Tank far from base.
- 2:07: Scrap 100 after more builds. Tip 8/11 (Move mode V). Tank drifting in middle of map.
- 2:24: Drove the tank back west toward the Foundry. Tip 9/11 (Q select, E order). Scrap 195. Red's Scout no longer in the list.
- 2:42: Ordered Scout and Sentry. Tip 10/11 (Space, first-person, stealing vehicles). Red had no combat units visible; Blue had 3 Sentries near the Foundry.
- 2:50: Checked state. Blue: Foundry 1500/1500, Light Tank 100/100, 2 Harvesters, 3 Sentries, 1 Scout. Red: Foundry 1500, Factory, 2 Sentries, 1 Scout at (1480, -68). No attack on my base yet.
- Stopped the game (project_manage stop, was_running=true).
